class_name Carton
extends Node3D
## Sipariş kolisi: oluklu mukavva gövde, bantlı dört kapak, içinde sıra sıra ürünler.
## Kapalı gelir; open() ile kapaklar sırayla açılır (önce bant kesilir, uzun kapaklar, sonra kısalar).
## take_one() en üstteki ürünü koliden alır (uçuş animasyonu için dünya dönüşümünü verir).

const W := 0.45
const H := 0.34
const D := 0.38
const T := 0.007          ## mukavva kalınlığı
const OPEN_TIME := 0.75

var pid := ""
var count := 0
var opened := 0.0          ## 0 kapalı, 1 açık (animasyon)
var _target := 0.0
var _flaps: Array = []     ## [düğüm, eksen, açık açı, gecikme]
var _tape: Node3D
var _items: Node3D
var _slots: Array = []     ## ürün düğümleri (alttan üste, sırayla)
var _shown := 0

static var _card_mat: Material
static var _card_in: Material
static var _tape_mat: Material
static var _print_mat: Material


static func _mats() -> void:
	if _card_mat:
		return
	_card_mat = MeshKit.shader_mat("res://shaders/cardboard.gdshader", {"base": Color(0.66, 0.5, 0.33), "inner": false}) if ResourceLoader.exists("res://shaders/cardboard.gdshader") else MeshKit.mat(Color(0.66, 0.5, 0.33), 0.9)
	_card_in = MeshKit.shader_mat("res://shaders/cardboard.gdshader", {"base": Color(0.6, 0.46, 0.3), "inner": true}) if ResourceLoader.exists("res://shaders/cardboard.gdshader") else MeshKit.mat(Color(0.58, 0.44, 0.29), 0.95)
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.78, 0.62, 0.38, 0.88)
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.roughness = 0.28
	tm.metallic_specular = 0.6
	_tape_mat = tm
	_print_mat = MeshKit.mat(Color(0.16, 0.13, 0.1), 0.85)


func setup(product_id: String, n: int, is_open: bool = false) -> Carton:
	pid = product_id
	count = n
	_mats()
	_build_shell()
	_items = Node3D.new()
	add_child(_items)
	if is_open:
		opened = 1.0
		_target = 1.0
		_fill()
	_apply()
	return self


func _wall(size: Vector3, pos: Vector3, outer: bool = true) -> MeshInstance3D:
	return MeshKit.box(self, size, pos, _card_mat if outer else _card_in)


func _build_shell() -> void:
	# Dört duvar + taban (iç yüzleri biraz koyu; kapak açılınca görünür)
	_wall(Vector3(W, T, D), Vector3(0, T * 0.5, 0), false)
	for s in [-1.0, 1.0]:
		_wall(Vector3(W, H, T), Vector3(0, H * 0.5, s * (D - T) * 0.5))
		_wall(Vector3(T, H, D - 2 * T), Vector3(s * (W - T) * 0.5, H * 0.5, 0))
		# İç astar (koyu): dış duvarın hemen içinde
		_wall(Vector3(W - 2 * T, H - 0.01, 0.002), Vector3(0, H * 0.5, s * (D * 0.5 - T - 0.001)), false)
		_wall(Vector3(0.002, H - 0.01, D - 2 * T - 0.004), Vector3(s * (W * 0.5 - T - 0.001), H * 0.5, 0), false)
	# Kapaklar: uzun kapaklar (ön/arka kenarda menteşe) üstte, kısalar (yan kenarlarda) altta
	for s in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(0, H, s * D * 0.5)
		add_child(hinge)
		MeshKit.box(hinge, Vector3(W, T, D * 0.5), Vector3(0, T * 0.5 + 0.001, -s * D * 0.25), _card_mat)
		MeshKit.box(hinge, Vector3(W - 0.01, 0.002, D * 0.5 - 0.01), Vector3(0, -0.0005, -s * D * 0.25), _card_in)
		_flaps.append([hinge, Vector3.RIGHT, s * deg_to_rad(128.0), 0.08])
	for s in [-1.0, 1.0]:
		var hinge := Node3D.new()
		hinge.position = Vector3(s * W * 0.5, H - T, 0)
		add_child(hinge)
		MeshKit.box(hinge, Vector3(W * 0.42, T, D - 0.02), Vector3(-s * W * 0.21, T * 0.5, 0), _card_in)
		_flaps.append([hinge, Vector3.FORWARD, s * deg_to_rad(118.0), 0.32])
	# Koli bandı: üstte ortadan boydan boya, ön ve arka yüzden aşağı sarkar
	_tape = Node3D.new()
	add_child(_tape)
	MeshKit.box(_tape, Vector3(0.05, 0.0012, D + 0.003), Vector3(0, H + T + 0.0016, 0), _tape_mat)
	for s in [-1.0, 1.0]:
		MeshKit.box(_tape, Vector3(0.05, 0.07, 0.0012), Vector3(0, H - 0.035, s * (D * 0.5 + 0.0012)), _tape_mat)
	# Baskılar: "BU TARAF ÜST" okları ve ürün etiketi
	for s in [-1.0, 1.0]:
		var face := Node3D.new()
		face.position = Vector3(s * (W * 0.5 + 0.0015), H * 0.62, 0)
		face.rotation.y = s * PI * 0.5
		add_child(face)
		for k in [-0.03, 0.03]:
			MeshKit.box(face, Vector3(0.008, 0.05, 0.001), Vector3(k, 0, 0), _print_mat)
			var tip := MeshKit.box(face, Vector3(0.022, 0.006, 0.001), Vector3(k, 0.027, 0), _print_mat)
			tip.rotation.z = PI * 0.25
	var p: Dictionary = ProductDB.get_product(pid)
	if not p.is_empty():
		var lab := StandardMaterial3D.new()
		lab.albedo_color = Color(0.96, 0.95, 0.9)
		lab.roughness = 0.7
		MeshKit.box(self, Vector3(0.17, 0.1, 0.002), Vector3(W * 0.18, H * 0.55, D * 0.5 + 0.0015), lab)
		MeshKit.box(self, Vector3(0.04, 0.04, 0.0025), Vector3(W * 0.18 - 0.055, H * 0.55, D * 0.5 + 0.002), MeshKit.mat(p.get("color", Color.GRAY), 0.5))
		for i in 3:
			MeshKit.box(self, Vector3(0.09 - i * 0.02, 0.008, 0.0025), Vector3(W * 0.18 + 0.03, H * 0.55 + 0.025 - i * 0.022, D * 0.5 + 0.002), _print_mat)
		var icon := "res://assets/ui/icons/prod_%s.png" % pid
		if ResourceLoader.exists(icon):
			var im := StandardMaterial3D.new()
			im.albedo_texture = load(icon)
			im.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			im.roughness = 0.8
			var q := MeshKit.box(self, Vector3(0.1, 0.1, 0.001), Vector3(-W * 0.2, H * 0.52, D * 0.5 + 0.002), im)
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Ürünleri koliye katman katman dizer (en üst katman en son alınır gibi görünür).
func _fill() -> void:
	for c in _items.get_children():
		c.queue_free()
	_slots.clear()
	var p: Dictionary = ProductDB.get_product(pid)
	if p.is_empty() or count <= 0:
		_shown = 0
		return
	var h: float = float(p.get("h", 0.15))
	var probe: Node3D = ProductDB.instance_model(pid, h if h > 0.0 else -1.0)
	var size := Vector3(0.1, 0.16, 0.07)
	if probe:
		size = MeshKit.model_aabb(probe).size
		probe.free()
	var inner := Vector3(W - 2 * T - 0.012, H - T - 0.01, D - 2 * T - 0.012)
	# Koliye sığmayan uzun ürün küçültülmez; yatırılmaz: sadece taşmayacak kadar küçük göster
	var k: float = minf(1.0, minf(inner.y / maxf(size.y, 0.01), minf(inner.x / maxf(size.x, 0.01), inner.z / maxf(size.z, 0.01))))
	var fx: float = size.x * k + 0.006
	var fz: float = size.z * k + 0.006
	var fy: float = size.y * k + 0.002
	var cols: int = maxi(1, floori(inner.x / fx))
	var rows: int = maxi(1, floori(inner.z / fz))
	var layers: int = maxi(1, floori(inner.y / fy))
	var per: int = cols * rows
	_shown = mini(count, per * layers)
	var ox: float = -(cols - 1) * fx * 0.5
	var oz: float = -(rows - 1) * fz * 0.5
	for i in _shown:
		var layer: int = i / per
		var s: int = i % per
		var node: Node3D = ProductDB.instance_model(pid, h if h > 0.0 else -1.0)
		if node == null:
			node = Node3D.new()
			MeshKit.box(node, Vector3(0.1, 0.15, 0.07), Vector3(0, 0.075, 0), MeshKit.mat(p.get("color", Color.WHEAT), 0.5))
		node.scale = Vector3.ONE * k
		node.position = Vector3(ox + (s % cols) * fx, T + layer * fy, oz + (s / cols) * fz)
		node.rotation.y = randf_range(-0.05, 0.05)
		_items.add_child(node)
		_slots.append(node)
	# Birinci katmandan çok varsa alttakiler zaten görünmez: gölge maliyeti olmasın
	for c in _items.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func open() -> void:
	if _target >= 1.0:
		return
	_target = 1.0
	if _slots.is_empty():
		_fill()


func is_open() -> bool:
	return _target >= 1.0


func set_count(n: int) -> void:
	count = n
	# Görünen ürün sayısı: fazlası alttaki katmanlarda; azaldıkça üstten eksilir
	var want: int = mini(n, _slots.size())
	for i in _slots.size():
		(_slots[i] as Node3D).visible = i < want


## En üstteki görünür ürünü koliden alır: dünya dönüşümünü döndürür (yoksa null).
func take_one() -> Variant:
	for i in range(_slots.size() - 1, -1, -1):
		var n: Node3D = _slots[i]
		if n.visible:
			n.visible = false
			return n.global_transform
	return null


func _process(delta: float) -> void:
	if is_equal_approx(opened, _target):
		return
	opened = move_toward(opened, _target, delta / OPEN_TIME)
	_apply()


func _apply() -> void:
	var t := opened * OPEN_TIME
	if _tape:
		_tape.visible = t < 0.06
	for f in _flaps:
		var hinge: Node3D = f[0]
		var u: float = clampf((t - float(f[3])) / 0.38, 0.0, 1.0)
		# Hafif sekme: açılıp biraz geri oturur
		var e: float = 1.0 - pow(1.0 - u, 3.0)
		e += sin(u * PI) * 0.06
		hinge.quaternion = Quaternion(f[1], float(f[2]) * e)
	if _items:
		_items.visible = opened > 0.02
