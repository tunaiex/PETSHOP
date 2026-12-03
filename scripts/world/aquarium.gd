class_name Aquarium
extends Node3D
## Dolap üstünde akvaryum: cam, su, çakıl, bitki, kaya, kök, ışık, kabarcık ve balıklar.
## Verisi Game.tanks[tank_id] içinde. Görsel, veriyle düzenli aralıklarla eşitlenir.

const TW := 1.3
const TH := 0.55
const TD := 0.5
const STAND_H := 0.82
const GRAVEL := 0.07
const CABINET_MODEL := "res://assets/models/props/akvaryum_dolabi.glb"
const RACK_TANK_MODEL := "res://assets/models/props/isikli_akvaryum.glb"
## Raf akvaryumu iç ölçüleri (yaklaşık 95 × 50 × 52 cm cam tank)
const RACK_TW := 0.9
const RACK_TH := 0.48
const RACK_TD := 0.45

var tank_id: int = 0
var wood_stand: bool = false ## true: hazır ceviz dolap modeli, false: beyaz modern dolap
var _built_salt: bool = false
var _fish: Dictionary = {}  ## uid -> Fish
const CURRENT_DIR := Vector2(-0.94, 0.34)
var _grass_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _surface_mat: ShaderMaterial
var _glass_mat: ShaderMaterial
var _gravel_mat: ShaderMaterial
var _food_particles: CPUParticles3D
var _food_timer: float = 0.0
var _food_point: Vector3
var _label: Label3D
var _sign: Label3D
var _content: Node3D
var _light: Light3D
var _built_unlocked: bool = false
var _sync_timer: float = 0.0
var _tw: float = TW
var _th: float = TH
var _td: float = TD
var _y0: float = STAND_H + 0.025
var _water_h: float = TH - 0.06
## Raf akvaryumu ise kat numarası (0 alt kat), değilse -1
var rack_level: int = -1
## "hamster" / "civciv": suyu olmayan hayvan kafesi. "" ise akvaryum.
var pen: String = ""
const PEN_MODEL_CHICK := "res://assets/models/props/civciv_kafesi.glb"
const CHICK_D := 1.05      ## civciv kafesi çapı
const CHICK_FLOOR := 0.07  ## kafes tabanı yüksekliği
var _rack_size: Vector2 = Vector2.ZERO


var terrarium: bool = false


func setup(id: int, wood: bool = false, terra: bool = false) -> void:
	if not terra:
		var snd := Sfx.attach_aquarium(self, Vector3(0, 1.0, 0), -12.0)
		if snd:
			snd.pitch_scale = 0.9 + float(id % 9) * 0.025
	tank_id = id
	terrarium = terra
	if terra:
		_water_h = _th * 0.42
	wood_stand = wood and ResourceLoader.exists(CABINET_MODEL)
	_build_static()
	_rebuild_content()
	Game.tank_changed.connect(_on_tank_changed)
	Game.power_changed.connect(func(on):
		_update_current(on)
		if is_instance_valid(_light):
			_light.visible = on)


## 3 katlı rafın bir katındaki küçük ışıklı akvaryum. Düğüm kökü zemindedir,
## tank `y0` yüksekliğindeki raf tablasına oturur.
## Balıkçı tipi raf akvaryumları için görünüm: "bg" arka fon rengi, "led" ışık rengi, "sponge" sünger filtre
var rack_style: Dictionary = {}


func setup_rack(id: int, level: int, y0: float, rack_size: Vector2, dims: Vector3 = Vector3.ZERO, style: Dictionary = {}) -> void:
	rack_style = style
	rack_level = level
	_rack_size = rack_size
	if dims == Vector3.ZERO:
		dims = Vector3(RACK_TW, RACK_TH, RACK_TD)
	_tw = dims.x
	_th = dims.y
	_td = dims.z
	_y0 = y0 + 0.012
	_water_h = _th - 0.05
	setup(id)


## Mağaza rafının bir katına konan küçük ışıklı akvaryum (kök: raf ön yüzü, zeminde)
var shelf_level: int = -1


func setup_shelf(id: int, level: int, y0: float, size: Vector2, height: float) -> void:
	shelf_level = level
	rack_level = level   # ince çerçeveli raf akvaryumu görünümü ve tek satır etiket
	_rack_size = Vector2(size.x + 0.04, size.y + 0.04)
	_tw = size.x
	_td = size.y
	_th = clamp(height, 0.2, 0.4)
	_y0 = y0 + 0.01
	_water_h = _th - 0.04
	setup(id)


## Hamster / civciv kafesi kurulumu
var _pen_colors: Array = []
const PIPE_FILTER := "res://assets/models/aquarium_eq/pipo_filtre.glb"
const BIRD_CAGE_MODEL := "res://assets/models/props/kus_kafesi.glb"
const BIRD_STAND := 0.75   ## kuş kafesi sehpasının üst yüzeyi
const BIRD_W := 0.72       ## kafes tabanı genişliği


func setup_pen(id: int, kind: String, colors: Array = []) -> void:
	pen = kind
	_pen_colors = colors
	# Kafesin kendi sesi: kuş cıvıltısı, civciv, hamster çarkı (yaklaşınca duyulur)
	var loop_name: String = {"kus": "kus_civilti", "civciv": "civciv", "hamster": "hamster_carki", "kucuk_hayvan": "hamster_carki"}.get(kind, "")
	if loop_name != "":
		Sfx.attach_loop(self, loop_name, -14.0, 1.2)
	if kind == "kus":
		_tw = BIRD_W - 0.08
		_td = BIRD_W * 0.8 - 0.08
		_th = 0.55
		_y0 = BIRD_STAND + 0.105
	elif kind == "kucuk_hayvan":
		_tw = .85
		_td = .54
		_th = .53
		_y0 = .09
	elif kind == "hamster":
		_tw = RACK_TW
		_th = RACK_TH
		_td = RACK_TD
		_y0 = 0.78
	else:
		_tw = CHICK_D * 0.62
		_td = CHICK_D * 0.62
		_th = 0.42
		_y0 = CHICK_FLOOR
	_water_h = 0.06
	setup(id)


func _is_dry() -> bool:
	return pen != "" or TankSim.is_dry(data())


func data() -> Dictionary:
	return Game.tanks[tank_id]


func _on_tank_changed(id: int) -> void:
	if id == tank_id:
		sync()


# ------------------------------------------------------------------ İnşa

func _build_static() -> void:
	if pen == "kucuk_hayvan":
		var cage: Node3D = preload("res://assets/models/props/kucuk_hayvan_kafesi.glb").instantiate()
		var box := MeshKit.model_aabb(cage)
		var factor := Vector3(1.15,.76,.75) / box.size
		cage.scale *= factor
		cage.position -= Vector3(box.get_center().x,box.position.y,box.get_center().z)*factor
		add_child(cage)
		_label = Label3D.new()
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.visible = false
		_label.pixel_size = .002
		_label.font_size = 23
		_label.position = Vector3.UP*.83
		add_child(_label)
		Interactable.create(self,Vector3(1.15,.76,.75),Vector3.UP*.38,get_prompt,interact)
		MeshKit.box(self,Vector3(1.15,.1,.75),Vector3.UP*.05,MeshKit.mat(Color("564838")),true)
		return
	if pen == "hamster":
		_build_hamster_stand()
		_build_rack_tank()
		return
	if pen == "civciv":
		_build_chick_cage()
		return
	if pen == "kus":
		_build_bird_cage()
		return
	if rack_level >= 0:
		_build_rack_tank()
		return
	var dark: Material = metal_trim()
	if wood_stand:
		# Hazır model: 1.304 x 0.894 x 0.62 (üst tabla). Tank ölçüsüne uydur.
		var cab: Node3D = (load(CABINET_MODEL) as PackedScene).instantiate()
		cab.scale = Vector3((_tw + 0.04) / 1.304, (STAND_H + 0.025) / 0.894, (_td + 0.04) / 0.62)
		add_child(cab)
	else:
		var cabinet := MeshKit.mat(Color(0.87, 0.87, 0.85), 0.45)
		var seam := MeshKit.mat(Color(0.55, 0.55, 0.53), 0.6)
		MeshKit.box(self, Vector3(_tw + 0.04, STAND_H - 0.06, _td + 0.04), Vector3(0, STAND_H * 0.5 + 0.03, 0), cabinet)
		MeshKit.box(self, Vector3(_tw, 0.06, _td), Vector3(0, 0.03, -0.01), dark)
		# Dolap kapakları
		for i in 2:
			var x: float = -_tw / 6.0 + i * _tw / 3.0
			MeshKit.box(self, Vector3(0.004, STAND_H - 0.1, 0.004), Vector3(x, STAND_H * 0.5 + 0.03, _td * 0.5 + 0.021), seam)
		for i in 3:
			var x: float = -_tw / 3.0 + i * _tw / 3.0
			MeshKit.box(self, Vector3(0.012, 0.12, 0.012), Vector3(x + 0.12, STAND_H * 0.62, _td * 0.5 + 0.028), MeshKit.mat(Color(0.7, 0.7, 0.72), 0.25, 0.9))
		MeshKit.box(self, Vector3(_tw + 0.05, 0.025, _td + 0.05), Vector3(0, STAND_H + 0.0125, 0), dark)

	# Cam kenar çerçeveleri (siyah silikon görünümü)
	var y0 := _y0
	MeshKit.box(self, Vector3(_tw + 0.012, 0.022, _td + 0.012), Vector3(0, y0 + 0.011, 0), dark)
	for z in [-_td * 0.5, _td * 0.5]:
		MeshKit.box(self, Vector3(_tw + 0.012, 0.012, 0.014), Vector3(0, y0 + _th - 0.006, z), dark)
	for x in [-_tw * 0.5, _tw * 0.5]:
		MeshKit.box(self, Vector3(0.014, 0.012, _td + 0.012), Vector3(x, y0 + _th - 0.006, 0), dark)
		for z in [-_td * 0.5, _td * 0.5]:
			MeshKit.box(self, Vector3(0.012, _th, 0.012), Vector3(x, y0 + _th * 0.5, z), dark)

	# Arka fon (koyu lacivert, gerçek akvaryumlardaki gibi)
	var backing: Color = rack_style.get("bg", Color(0.02, 0.05, 0.07))
	var bg: Material = MeshKit.mat(backing, 0.85)
	if rack_style.get("bg_glow", false):
		bg = MeshKit.shader_mat("res://shaders/tank_back.gdshader", {"backing": backing, "phase": float(tank_id)})
	MeshKit.box(self, Vector3(_tw - 0.01, _th - 0.01, 0.004), Vector3(0, y0 + _th * 0.5, -_td * 0.5 - 0.004), bg)

	# Kapak / lamba
	var hood := MeshKit.box(self, Vector3(_tw + 0.03, 0.07, _td + 0.03), Vector3(0, y0 + _th + 0.035, 0), dark)
	hood.name = "Hood"
	# Küçük dijital gösterge
	var lcd := StandardMaterial3D.new()
	lcd.albedo_color = Color(0.1, 0.2, 0.35)
	lcd.emission_enabled = true
	lcd.emission = Color(0.3, 0.6, 1.0)
	lcd.emission_energy_multiplier = 1.5
	MeshKit.box(self, Vector3(0.09, 0.025, 0.004), Vector3(0, y0 + _th + 0.04, _td * 0.5 + 0.017), lcd)

	# Cam paneller
	_glass_mat = MeshKit.shader_mat("res://shaders/glass.gdshader")
	MeshKit.box(self, Vector3(_tw, _th, 0.008), Vector3(0, y0 + _th * 0.5, _td * 0.5), _glass_mat)
	MeshKit.box(self, Vector3(0.008, _th, _td), Vector3(-_tw * 0.5, y0 + _th * 0.5, 0), _glass_mat)
	MeshKit.box(self, Vector3(0.008, _th, _td), Vector3(_tw * 0.5, y0 + _th * 0.5, 0), _glass_mat)

	# Etiket
	_label = Label3D.new()
	_label.font_size = 26
	_label.pixel_size = 0.0011
	_label.outline_size = 0
	_label.modulate = Color(0.15, 0.15, 0.17)
	_label.position = Vector3(0, STAND_H - 0.1, _td * 0.5 + (0.045 if wood_stand else 0.022))
	if wood_stand:
		_label.modulate = Color(0.95, 0.9, 0.8)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_label.double_sided = false
	add_child(_label)

	# Çarpışma + etkileşim
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(_tw + 0.06, y0 + _th + 0.08, _td + 0.06)
	cs.shape = shape
	cs.position = Vector3(0, shape.size.y * 0.5, 0)
	body.add_child(cs)
	body.set_meta("interact", self)
	add_child(body)


## Raf akvaryumu: oyuncunun tasarladığı siyah çerçeveli model + oyunun cam, su ve LED'i.
func _build_rack_tank() -> void:
	var y0 := _y0
	if ResourceLoader.exists(RACK_TANK_MODEL):
		var m: Node3D = (load(RACK_TANK_MODEL) as PackedScene).instantiate()
		# Modelin kumunu ve camlarını gizle: kum, cam ve su oyunda çiziliyor.
		for c in m.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = c
			var mat = mi.get_active_material(0)
			if mat is BaseMaterial3D and (mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mat.albedo_texture != null):
				mi.visible = false
		var box: AABB = MeshKit.model_aabb(m)
		# Model uzun kenarı Z'de: 90° döndürüp tank ölçüsüne uydur.
		var holder := Node3D.new()
		holder.rotation_degrees.y = 90.0
		m.scale = Vector3((_td + 0.03) / box.size.x, (_th + 0.025) / box.size.y, (_tw + 0.03) / box.size.z)
		m.position = -Vector3(box.get_center().x * m.scale.x, box.position.y * m.scale.y, box.get_center().z * m.scale.z)
		holder.position = Vector3(0, y0 - 0.012, 0)
		holder.add_child(m)
		add_child(holder)
	else:
		var dark: Material = metal_trim()
		for x in [-_tw * 0.5, _tw * 0.5]:
			for z in [-_td * 0.5, _td * 0.5]:
				MeshKit.box(self, Vector3(0.02, _th, 0.02), Vector3(x, y0 + _th * 0.5, z), dark)

	# Arka fon
	var bg := StandardMaterial3D.new()
	bg.albedo_color = rack_style.get("bg", Color(0.02, 0.05, 0.07))
	if rack_style.get("bg_glow", false):
		# Arkadan aydınlatılmış mavi fon (fotoğraflardaki parlak mavi)
		bg.emission_enabled = true
		bg.emission = bg.albedo_color
		bg.emission_energy_multiplier = 0.9
	bg.roughness = 0.9
	MeshKit.box(self, Vector3(_tw - 0.01, _th - 0.01, 0.004), Vector3(0, y0 + _th * 0.5, -_td * 0.5 - 0.004), bg)

	# Cam paneller
	_glass_mat = MeshKit.shader_mat("res://shaders/glass.gdshader")
	MeshKit.box(self, Vector3(_tw, _th, 0.006), Vector3(0, y0 + _th * 0.5, _td * 0.5), _glass_mat)
	MeshKit.box(self, Vector3(0.006, _th, _td), Vector3(-_tw * 0.5, y0 + _th * 0.5, 0), _glass_mat)
	MeshKit.box(self, Vector3(0.006, _th, _td), Vector3(_tw * 0.5, y0 + _th * 0.5, 0), _glass_mat)

	# Dahili LED bar: ön üst kenarda ince ışık şeridi (lamba her zaman takılı gelir)
	var bar := MeshKit.mat(Color(0.08, 0.08, 0.09), 0.3, 0.6)
	MeshKit.box(self, Vector3(_tw - 0.04, 0.018, 0.05), Vector3(0, y0 + _th + 0.022, _td * 0.18), bar)
	var led := StandardMaterial3D.new()
	led.albedo_color = Color(0.85, 0.95, 1.0)
	led.emission_enabled = true
	led.emission = rack_style.get("led", Color(0.7, 0.88, 1.0))
	led.albedo_color = rack_style.get("led", Color(0.85, 0.95, 1.0))
	led.emission_energy_multiplier = 4.0
	var strip := MeshKit.box(self, Vector3(_tw - 0.06, 0.004, 0.035), Vector3(0, y0 + _th + 0.011, _td * 0.18), led)
	strip.name = "LedStrip"
	for side in [-1.0, 1.0]:
		MeshKit.box(self, Vector3(0.02, 0.03, _td * 0.6), Vector3(side * (_tw * 0.5 - 0.05), y0 + _th + 0.02, _td * 0.05), bar)

	# Etiket: ön camın alt kenarında, tek satır
	_label = Label3D.new()
	_label.font_size = 22
	_label.pixel_size = 0.00072
	_label.outline_size = 5
	_label.outline_modulate = Color(0, 0, 0, 0.8)
	_label.modulate = Color(0.95, 0.95, 0.92)
	_label.position = Vector3(0, y0 + 0.012, _td * 0.5 + 0.008)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.double_sided = false
	_label.no_depth_test = false
	add_child(_label)

	# Çarpışma + etkileşim: bu katın tamamı
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	var fp: Vector2 = _rack_size if _rack_size != Vector2.ZERO else Vector2(_tw + 0.06, _td + 0.06)
	shape.size = Vector3(fp.x, _th + 0.07, fp.y)
	cs.shape = shape
	cs.position = Vector3(0, y0 + shape.size.y * 0.5 - 0.02, 0)
	body.add_child(cs)
	body.set_meta("interact", self)
	add_child(body)


## Hamster kafesinin altındaki ahşap sehpa
func _build_hamster_stand() -> void:
	var wood := MeshKit.shader_mat("res://shaders/wood_floor.gdshader", {"wood_a": Color(0.62, 0.45, 0.28), "wood_b": Color(0.5, 0.35, 0.2), "plank": Vector2(4.0, 0.5)})
	var top_y: float = _y0 - 0.012
	MeshKit.box(self, Vector3(_tw + 0.1, 0.04, _td + 0.12), Vector3(0, top_y - 0.02, 0), wood)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			MeshKit.box(self, Vector3(0.05, top_y - 0.04, 0.05), Vector3(x * (_tw * 0.5 - 0.0), (top_y - 0.04) * 0.5, z * (_td * 0.5 - 0.0)), wood)
	MeshKit.box(self, Vector3(_tw, 0.025, _td), Vector3(0, 0.18, 0), wood)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(_tw + 0.1, top_y, _td + 0.12)
	cs.shape = shape
	cs.position.y = top_y * 0.5
	body.add_child(cs)
	body.set_meta("interact", self)
	add_child(body)
	# Altta yedek talaş paketleri
	var bag := MeshKit.mat(Color(0.9, 0.82, 0.55), 0.8)
	for i in 2:
		var b := MeshKit.box(self, Vector3(0.22, 0.26, 0.14), Vector3(-0.2 + i * 0.26, 0.32, 0), bag)
		b.rotation_degrees.y = 8 - i * 14


## Kuş kafesi: ahşap sehpa + oyuncunun modelinin tabanı, kabı, tünekleri (renkli) + hafif tel
func _build_bird_cage() -> void:
	var wood := MeshKit.shader_mat("res://shaders/wood_floor.gdshader", {"wood_a": Color(0.55, 0.38, 0.22), "wood_b": Color(0.45, 0.3, 0.17), "plank": Vector2(4.0, 0.5)})
	var sw: float = BIRD_W + 0.08
	var sd: float = BIRD_W * 0.8 + 0.08
	MeshKit.box(self, Vector3(sw, 0.04, sd), Vector3(0, BIRD_STAND - 0.02, 0), wood)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			MeshKit.box(self, Vector3(0.04, BIRD_STAND - 0.04, 0.04), Vector3(x * (sw * 0.5 - 0.04), (BIRD_STAND - 0.04) * 0.5, z * (sd * 0.5 - 0.04)), wood)
	MeshKit.box(self, Vector3(sw - 0.08, 0.02, sd - 0.08), Vector3(0, 0.2, 0), wood)
	var top_h := 0.62
	if ResourceLoader.exists(BIRD_CAGE_MODEL):
		var m: Node3D = (load(BIRD_CAGE_MODEL) as PackedScene).instantiate()
		for c in m.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = c
			var mat = mi.get_active_material(0)
			var mn: String = str(mat.resource_name) if mat else ""
			if mn == "cage_bar_mat":
				mi.visible = false   # teller: aşağıda hafif tel ile çizilir
			elif mat is BaseMaterial3D and _pen_colors.size() == 2 and (mn == "Base_Mat" or mn == "Bowl_Mat"):
				var d: BaseMaterial3D = mat.duplicate()
				d.albedo_color = _pen_colors[0] if mn == "Base_Mat" else _pen_colors[1]
				mi.material_override = d
		var box: AABB = MeshKit.model_aabb(m)
		var k: float = BIRD_W / max(box.size.x, 0.001)
		m.scale = Vector3.ONE * k
		m.position = Vector3(-box.get_center().x * k, BIRD_STAND - box.position.y * k, -box.get_center().z * k)
		add_child(m)
	# Teller: dikey çubuklu dört yüz ve üst
	var bars := MeshKit.shader_mat("res://shaders/wire_net.gdshader", {"wire_color": Color(0.92, 0.92, 0.9), "cells_u": 40.0, "cells_v": 3.0, "thickness": 0.12})
	var y_lo: float = _y0 - 0.01
	var w: float = BIRD_W - 0.02
	var d: float = BIRD_W * 0.8 - 0.02
	for face in [[Vector3(w, top_h, 0.002), Vector3(0, y_lo + top_h * 0.5, d * 0.5)], [Vector3(w, top_h, 0.002), Vector3(0, y_lo + top_h * 0.5, -d * 0.5)],
			[Vector3(0.002, top_h, d), Vector3(w * 0.5, y_lo + top_h * 0.5, 0)], [Vector3(0.002, top_h, d), Vector3(-w * 0.5, y_lo + top_h * 0.5, 0)],
			[Vector3(w, 0.002, d), Vector3(0, y_lo + top_h, 0)]]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		var sz: Vector3 = face[0]
		if sz.y < 0.01:
			qm.size = Vector2(sz.x, sz.z)
			q.rotation_degrees.x = -90
		elif sz.x < 0.01:
			qm.size = Vector2(sz.z, sz.y)
			q.rotation_degrees.y = 90
		else:
			qm.size = Vector2(sz.x, sz.y)
		q.mesh = qm
		q.material_override = bars
		q.position = face[1]
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)
	MeshKit.box(self, Vector3(0.03, 0.03, 0.03), Vector3(0, y_lo + top_h + 0.02, 0), MeshKit.mat(Color(0.9, 0.9, 0.88), 0.3, 0.6))
	_glass_mat = null
	_label = Label3D.new()
	_label.font_size = 22
	_label.pixel_size = 0.00072
	_label.outline_size = 5
	_label.outline_modulate = Color(0, 0, 0, 0.8)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.visible = false
	_label.position = Vector3(0, y_lo + top_h + 0.15, 0)
	add_child(_label)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(sw, y_lo + top_h, sd)
	cs.shape = shape
	cs.position.y = shape.size.y * 0.5
	body.add_child(cs)
	body.set_meta("interact", self)
	add_child(body)


## Yuvarlak tel civciv kafesi: oyuncunun modeli (ahşap taban + kapak) + hafif tel örgü
func _build_chick_cage() -> void:
	var h := 0.5
	if ResourceLoader.exists(PEN_MODEL_CHICK):
		var m: Node3D = (load(PEN_MODEL_CHICK) as PackedScene).instantiate()
		var box: AABB = MeshKit.model_aabb(m)
		var k: float = CHICK_D / max(box.size.x, box.size.z)
		m.scale = Vector3.ONE * k
		# Ahşap kapağın ortasını aç: içerideki civcivler görünsün
		for c in m.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = c
			var ma: AABB = mi.get_aabb()
			if ma.size.x < 1.5:
				mi.visible = false   # yanlış yere düşen kapı parçaları
				continue
			var src = mi.get_active_material(0)
			var cut := MeshKit.shader_mat("res://shaders/cut_top.gdshader", {
				"cut_y": ma.position.y + ma.size.y * 0.88,
				"keep_r": ma.size.x * 0.5 * 0.86,
				"center": Vector2(ma.get_center().x, ma.get_center().z),
				"core_r": ma.size.x * 0.5 * 0.3,
				"core_y": ma.position.y + ma.size.y * 0.12,
			})
			if src is BaseMaterial3D:
				cut.set_shader_parameter("albedo_tex", (src as BaseMaterial3D).albedo_texture)
				cut.set_shader_parameter("has_tex", (src as BaseMaterial3D).albedo_texture != null)
				cut.set_shader_parameter("albedo_color", (src as BaseMaterial3D).albedo_color)
			mi.material_override = cut
		m.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k
		add_child(m)
		h = box.size.y * k
	var net := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = CHICK_D * 0.5 - 0.02
	cm.bottom_radius = CHICK_D * 0.5 - 0.02
	cm.height = h - CHICK_FLOOR - 0.03
	cm.radial_segments = 40
	cm.cap_top = false
	cm.cap_bottom = false
	net.mesh = cm
	net.material_override = MeshKit.shader_mat("res://shaders/wire_net.gdshader")
	net.position.y = CHICK_FLOOR + cm.height * 0.5
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(net)
	_glass_mat = null
	_label = Label3D.new()
	_label.font_size = 22
	_label.pixel_size = 0.00072
	_label.outline_size = 5
	_label.outline_modulate = Color(0, 0, 0, 0.8)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.visible = false
	_label.position = Vector3(0, h + 0.12, 0)
	add_child(_label)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = CHICK_D * 0.5
	shape.height = h + 0.05
	cs.shape = shape
	cs.position.y = shape.height * 0.5
	body.add_child(cs)
	body.set_meta("interact", self)
	add_child(body)


## Suyu olmayan bölmelerin içi: talaş / toprak zemin, eşyalar, ışık
func _rebuild_dry_content(d: Dictionary) -> void:
	var y0 := _y0
	var gh := 0.03
	_gravel_mat = MeshKit.shader_mat("res://shaders/gravel.gdshader")
	if pen != "":
		# Talaş
		_gravel_mat.set_shader_parameter("color_a", Color(0.93, 0.82, 0.58))
		_gravel_mat.set_shader_parameter("color_b", Color(0.82, 0.66, 0.4))
		_gravel_mat.set_shader_parameter("scale", 60.0)
	else:
		# Toprak
		_gravel_mat.set_shader_parameter("color_a", Color(0.36, 0.26, 0.17))
		_gravel_mat.set_shader_parameter("color_b", Color(0.25, 0.18, 0.12))
		_gravel_mat.set_shader_parameter("scale", 40.0)
	if pen == "civciv":
		var floor_mi := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = CHICK_D * 0.5 - 0.03
		fm.bottom_radius = fm.top_radius
		fm.height = gh
		floor_mi.mesh = fm
		floor_mi.material_override = _gravel_mat
		floor_mi.position.y = y0 + gh * 0.5
		_content.add_child(floor_mi)
	else:
		MeshKit.box(_content, Vector3(_tw - 0.016, gh, _td - 0.016), Vector3(0, y0 + gh * 0.5, 0), _gravel_mat)
	var yf: float = y0 + gh
	match pen:
		"hamster":
			_build_hamster_props(yf)
		"civciv":
			_build_chick_props(yf)
		"kus":
			pass   # tünek, kap: kafes modelinde
		_:
			_build_decor(RandomNumberGenerator.new())
	# Işık (hamster kafesinde LED, kuru teraryumda lamba alınmışsa)
	if pen == "" and d.get("light", false) or pen == "hamster":
		_light = SpotLight3D.new()
		_light.position = Vector3(0, y0 + _th - 0.02, 0)
		_light.rotation_degrees = Vector3(-90, 0, 0)
		_light.spot_range = _th + 0.3
		_light.spot_angle = 70.0
		_light.light_energy = 1.6
		_light.light_color = Color(1.0, 0.95, 0.85)
		_light.shadow_enabled = false
		_light.visible = not Game.power_out
		_content.add_child(_light)
	_build_food_particles()


func _build_hamster_props(yf: float) -> void:
	var white := MeshKit.mat(Color(0.92, 0.92, 0.9), 0.4)
	var blue := MeshKit.mat(Color(0.3, 0.6, 0.9), 0.35)
	var red := MeshKit.mat(Color(0.85, 0.25, 0.2), 0.45)
	# Çark (sağ arka)
	var wheel := Node3D.new()
	wheel.position = Vector3(_tw * 0.5 - 0.14, yf + 0.13, -_td * 0.5 + 0.12)
	_content.add_child(wheel)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.105
	tm.outer_radius = 0.12
	tm.rings = 24
	ring.mesh = tm
	ring.material_override = blue
	ring.rotation_degrees.x = 90
	wheel.add_child(ring)
	var back := MeshKit.cylinder(wheel, 0.115, 0.01, Vector3(0, 0, -0.04), blue, 24)
	back.rotation_degrees.x = 90
	MeshKit.box(wheel, Vector3(0.03, 0.14, 0.03), Vector3(0, -0.07, -0.05), white)
	# Ev (sol)
	var house := Node3D.new()
	house.position = Vector3(-_tw * 0.5 + 0.13, yf, -0.05)
	_content.add_child(house)
	MeshKit.box(house, Vector3(0.16, 0.1, 0.14), Vector3(0, 0.05, 0), MeshKit.mat(Color(0.95, 0.85, 0.6), 0.6))
	var roof := MeshKit.box(house, Vector3(0.1, 0.012, 0.16), Vector3(-0.035, 0.12, 0), red)
	roof.rotation_degrees.z = 32
	var roof2 := MeshKit.box(house, Vector3(0.1, 0.012, 0.16), Vector3(0.035, 0.12, 0), red)
	roof2.rotation_degrees.z = -32
	MeshKit.box(house, Vector3(0.05, 0.05, 0.004), Vector3(0, 0.03, 0.071), MeshKit.mat(Color(0.15, 0.1, 0.06), 0.9))
	# Suluk (arka cama asılı)
	MeshKit.cylinder(_content, 0.025, 0.14, Vector3(0.05, yf + 0.2, -_td * 0.5 + 0.03), MeshKit.mat(Color(0.7, 0.85, 1.0), 0.1), 12)
	var spout := MeshKit.cylinder(_content, 0.005, 0.06, Vector3(0.05, yf + 0.11, -_td * 0.5 + 0.045), white, 6)
	spout.rotation_degrees.x = 25
	# Yem kabı
	MeshKit.cylinder(_content, 0.045, 0.025, Vector3(-0.05, yf + 0.012, 0.1), red, 16)
	MeshKit.cylinder(_content, 0.038, 0.012, Vector3(-0.05, yf + 0.022, 0.1), MeshKit.mat(Color(0.7, 0.55, 0.25), 0.9), 16)


func _build_chick_props(yf: float) -> void:
	var red := MeshKit.mat(Color(0.8, 0.2, 0.18), 0.45)
	# Yemlik ve suluk
	MeshKit.cylinder(_content, 0.07, 0.03, Vector3(-0.18, yf + 0.015, 0.05), red, 18)
	MeshKit.cylinder(_content, 0.05, 0.1, Vector3(-0.18, yf + 0.08, 0.05), MeshKit.mat(Color(0.9, 0.9, 0.85, 1.0), 0.3), 14)
	MeshKit.cylinder(_content, 0.07, 0.025, Vector3(0.2, yf + 0.012, -0.1), MeshKit.mat(Color(0.25, 0.5, 0.85), 0.3), 18)
	# Isı lambası (kapağın altında kırmızı ampul)
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.35, 0.2)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.3, 0.15)
	bulb_mat.emission_energy_multiplier = 3.0
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.045
	sm.height = 0.09
	bulb.mesh = sm
	bulb.material_override = bulb_mat
	bulb.position = Vector3(0, _y0 + _th, 0)
	_content.add_child(bulb)
	var heat := OmniLight3D.new()
	heat.position = bulb.position - Vector3(0, 0.06, 0)
	heat.light_color = Color(1.0, 0.55, 0.3)
	heat.light_energy = 1.2
	heat.omni_range = 0.7
	heat.visible = not Game.power_out
	_content.add_child(heat)
	_light = heat


var furniture_uid: int = 0
var _equip_sig: String = ""


## Ekipman/dekor değişince görünümün yeniden kurulması gerekir.
func _signature() -> String:
	var d: Dictionary = data()
	return "%s|%s|%s|%s|%s|%s|%s|%s" % [d.get("kind", ""), d.get("salt", false), d.get("gravel", ""), d.get("light", false), d.get("air", false), d.get("heater_on", false), d.filter, ",".join(PackedStringArray(d.get("decor", [])))]


func _gravel_h() -> float:
	return GRAVEL if str(data().get("gravel", "")) != "" else 0.008


func _rebuild_content() -> void:
	if _content:
		_content.queue_free()
	_grass_mat = null
	_fish.clear()
	_content = Node3D.new()
	add_child(_content)
	var d: Dictionary = data()
	_built_unlocked = d.unlocked
	_built_salt = bool(d.get("salt", false))
	_equip_sig = _signature()
	if _is_dry():
		_water_mat = null
		_surface_mat = null
		_rebuild_dry_content(d)
		sync()
		return
	var y0 := _y0
	var gh := _gravel_h()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 + tank_id * 131

	# Taban: çakıl / kum ya da çıplak cam
	_gravel_mat = MeshKit.shader_mat("res://shaders/gravel.gdshader", {
		"scanned": str(d.get("gravel", "")) != "",
		"bed_color": load("res://assets/textures/aquarium/coral_gravel_diff.jpg"),
		"bed_normal": load("res://assets/textures/aquarium/coral_gravel_nor_gl.jpg"),
		"bed_roughness": load("res://assets/textures/aquarium/coral_gravel_rough.jpg")})
	match str(d.get("gravel", "")):
		"white":
			_gravel_mat.set_shader_parameter("color_a", Color(0.95, 0.92, 0.85))
			_gravel_mat.set_shader_parameter("color_b", Color(0.84, 0.81, 0.74))
			_gravel_mat.set_shader_parameter("scale", 95.0)
		"natural":
			# Kullanıcı tasarımı: açık renk dere kumu + serpiştirilmiş çakıllar (tools/doku_dere_kumu.py)
			_gravel_mat.set_shader_parameter("bed_color", load("res://assets/textures/aquarium/dere_kumu_color.jpg"))
			_gravel_mat.set_shader_parameter("bed_normal", load("res://assets/textures/aquarium/dere_kumu_normal.png"))
			_gravel_mat.set_shader_parameter("bed_roughness", load("res://assets/textures/aquarium/dere_kumu_rough.jpg"))
			_gravel_mat.set_shader_parameter("color_a", Color(0.84, 0.78, 0.66))
			_gravel_mat.set_shader_parameter("color_b", Color(0.8, 0.74, 0.6))
		_:
			_gravel_mat.set_shader_parameter("color_a", Color(0.12, 0.14, 0.15))
			_gravel_mat.set_shader_parameter("color_b", Color(0.08, 0.09, 0.1))
			_gravel_mat.set_shader_parameter("scale", 2.0)
	MeshKit.box(_content, Vector3(_tw - 0.016, gh, _td - 0.016), Vector3(0, y0 + gh * 0.5, 0), _gravel_mat)

	# Su
	_water_mat = MeshKit.shader_mat("res://shaders/water.gdshader")
	_surface_mat = MeshKit.shader_mat("res://shaders/water.gdshader", {"is_surface": true, "current_dir": CURRENT_DIR})
	if _built_salt:
		_water_mat.set_shader_parameter("clean_color", Color(0.35, 0.7, 0.95))
		_surface_mat.set_shader_parameter("clean_color", Color(0.35, 0.7, 0.95))
	MeshKit.box(_content, Vector3(_tw - 0.016, _water_h - gh, _td - 0.016), Vector3(0, y0 + gh + (_water_h - gh) * 0.5, 0), _water_mat)
	var surf := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(_tw - 0.016, _td - 0.016)
	pm.subdivide_width = 24
	pm.subdivide_depth = 10
	surf.mesh = pm
	surf.material_override = _surface_mat
	surf.position = Vector3(0, y0 + _water_h, 0)
	_content.add_child(surf)

	# Lamba
	if d.get("light", false):
		var led := StandardMaterial3D.new()
		led.albedo_color = Color(0.9, 0.95, 1.0)
		led.emission_enabled = true
		led.emission = Color(0.85, 0.95, 1.0)
		led.emission_energy_multiplier = 3.0
		MeshKit.box(_content, Vector3(_tw - 0.12, 0.004, 0.05), Vector3(0, y0 + _th - 0.002, 0), led)
		# Çok tanklı duvarlarda tank başına ayrı ışık yok (telefonda performans): parlak şerit + mavi fon yeter
		if not rack_style.get("no_spot", false):
			_light = SpotLight3D.new()
			_light.position = Vector3(0, y0 + _th - 0.02, 0)
			_light.rotation_degrees = Vector3(-90, 0, 0)
			_light.spot_range = 1.2 if rack_level < 0 else _th + 0.25
			_light.spot_angle = 65.0
			_light.light_energy = 3.0
			_light.light_color = rack_style.get("led", Color(0.85, 0.95, 1.0)).lerp(Color.WHITE, 0.15)
			if rack_style.has("led"):
				_light.light_energy = 3.0
			_light.shadow_enabled = false
			_light.visible = not Game.power_out
			_content.add_child(_light)
			# Suya süzülen ışık hüzmeleri
			for k in 3:
				var shaft := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = Vector2(0.38 * _tw / TW, _water_h - _gravel_h())
				shaft.mesh = qm
				shaft.material_override = MeshKit.shader_mat("res://shaders/lightshaft.gdshader", {"seed": float(tank_id * 7 + k * 3), "strength": 0.16 if not _built_salt else 0.2})
				shaft.position = Vector3((-0.38 + k * 0.38) * _tw / TW, y0 + _gravel_h() + (_water_h - _gravel_h()) * 0.5, -0.05 + k * 0.05)
				shaft.rotation_degrees = Vector3(0, 12.0 * (k - 1), 8.0 * (k - 1))
				shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_content.add_child(shaft)
	_gravel_mat.set_shader_parameter("caustic_strength", 0.35 if d.get("light", false) else 0.0)
	if _water_mat:
		_water_mat.set_shader_parameter("light_on", 1.0 if d.get("light", false) else 0.0)

	# Görünür ekipman: ısıtıcı (sol arka), filtre (sağ arka)
	var black := MeshKit.mat(Color(0.06, 0.06, 0.07), 0.3)
	if d.get("heater_on", false):
		var h := MeshKit.cylinder(_content, 0.012, 0.3, Vector3(-_tw * 0.5 + 0.04, y0 + gh + 0.18, -_td * 0.5 + 0.03), MeshKit.mat(Color(0.75, 0.85, 0.9, 1.0), 0.1), 12)
		h.rotation_degrees.z = 8
		MeshKit.box(_content, Vector3(0.03, 0.03, 0.02), Vector3(-_tw * 0.5 + 0.04, y0 + _water_h + 0.01, -_td * 0.5 + 0.03), black)
	# Filtre: kullanıcının siyah pipo (sünger) filtresi, gerçek boyutunda (16 cm), sağ arka köşede.
	# Hava ile çalışır: çıkış borusundan kabarcık yükselir, yüzeyde dalga halkaları oluşur.
	var fl: int = int(d.filter)
	if (fl > 0 or rack_style.get("sponge", false)) and ResourceLoader.exists(PIPE_FILTER):
		var pf: Node3D = (load(PIPE_FILTER) as PackedScene).instantiate()
		var k: float = clampf((_water_h - gh) / 0.26, 0.75, 1.15)
		pf.scale = Vector3.ONE * k
		pf.position = Vector3(_tw * 0.5 - 0.07, y0 + gh - 0.004, -_td * 0.5 + 0.07)
		pf.rotation.y = -PI * 0.75          # çıkış ağzı tankın ortasına baksın
		_content.add_child(pf)
		var outlet := pf.find_child("WaterOutlet", true, false) as Node3D
		var out_pos: Vector3 = outlet.global_position if outlet else pf.global_position + Vector3(0, 0.15 * k, 0)
		var surf_y: float = global_position.y + y0 + _water_h
		_add_bubbles(_content.to_local(out_pos), surf_y - out_pos.y)
		if _surface_mat:
			_surface_mat.set_shader_parameter("ripple_at", Vector2(out_pos.x, out_pos.z))
			_surface_mat.set_shader_parameter("ripple_amp", 1.0)

	if terrarium:
		_build_island()
	_build_decor(rng)
	if d.get("air", false):
		_build_particles()
	else:
		_build_food_particles()
	sync()


const DECOR_MODEL := "res://assets/models/decor/%s.glb"
## Keep the return near the rear right clear. Coordinates and footprints are in metres.
func _decor_position(target: Vector2, used: Array[Vector3], bed: Rect2, radius: float) -> Vector3:
	var best := Vector3.ZERO
	var best_score := -INF
	for col in 23:
		for row in 11:
			var point := bed.position + bed.size * Vector2((col + 0.5) / 23.0, (row + 0.5) / 11.0)
			var edge := point - bed.position
			var room := minf(minf(edge.x, bed.size.x - edge.x), minf(edge.y, bed.size.y - edge.y))
			for item in used:
				room = minf(room, point.distance_to(Vector2(item.x, item.y)) - item.z - 0.005)
			var score := minf(room - radius, 0.0) * 100.0 - point.distance_to(target)
			if score > best_score:
				best_score = score
				best = Vector3(point.x, point.y, clampf(room, 0.001, radius))
	return best


func _update_current(powered: bool) -> void:
	var flow := 0.21
	if powered and not _is_dry():
		flow += 0.16 * float(data().filter)
		if rack_style.get("sponge", false) or data().get("air", false):
			flow += 0.30
	for mat in [_surface_mat, _grass_mat]:
		if mat:
			mat.set_shader_parameter("flow", minf(flow, 1.0))


func _plant_carpet(bed: Rect2, used: Array[Vector3], y: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17189 + tank_id * 101
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_custom_data = true
	instances.mesh = MeshKit.hairgrass_tuft()
	# Halı camdan cama, baştan sona: kum yatağının tamamı (kenar payı yok, patika yok)
	bed = bed.grow(0.02)
	var step := 0.019
	var nx := maxi(1, floori(bed.size.x / step))
	var nz := maxi(1, floori(bed.size.y / step))
	instances.instance_count = nx * nz
	var count := 0
	for ix in nx:
		for iz in nz:
			var uv := Vector2((ix + rng.randf_range(0.1, 0.9)) / nx, (iz + rng.randf_range(0.1, 0.9)) / nz)
			var point := bed.position + bed.size * uv
			var bank := 0.5 + 0.5 * sin(uv.x * 8.0 + uv.y * 3.0 + float(tank_id))
			# yalnız kaya/kök/bitki dibinin tam ortasına çıkmasın
			var blocked := false
			for item in used:
				if point.distance_squared_to(Vector2(item.x, item.y)) < item.z * item.z * 0.16:
					blocked = true
					break
			if blocked:
				continue
			var scale_y := rng.randf_range(0.64, 1.12) * lerpf(0.82, 1.18, bank)
			var xf := Transform3D(Basis.from_scale(Vector3(1, scale_y, 1)), Vector3(point.x, y, point.y))
			instances.set_instance_transform(count, xf)
			instances.set_instance_custom_data(count, Color(point.dot(CURRENT_DIR), rng.randf(), rng.randf(), 1))
			count += 1
	instances.visible_instance_count = count
	var carpet := MultiMeshInstance3D.new()
	carpet.name = "SuCimi"
	carpet.multimesh = instances
	carpet.extra_cull_margin = 0.04
	carpet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grass_mat = MeshKit.shader_mat("res://shaders/hairgrass.gdshader", {"current_dir": CURRENT_DIR})
	carpet.material_override = _grass_mat
	_content.add_child(carpet)


## Hazır dekor modelini en uzun kenarı `size` olacak şekilde zemine koyar. Model yoksa false.
static var _metal_trim: ShaderMaterial


## Çerçeve, kapak ve alt bant için paylaşılan fırçalanmış metal (bütün tanklar tek malzeme)
static func metal_trim() -> ShaderMaterial:
	if _metal_trim == null:
		_metal_trim = MeshKit.shader_mat("res://shaders/brushed_metal.gdshader")
	return _metal_trim


const PLANTS := ["bitki", "kilic_bitki", "anubias", "egrelti"]
const PLANT_SHADER := "res://shaders/plant_tex.gdshader"


## Blender'da yapılmış dokulu bitkiyi yerleştirir: boyu (m) verilir, akıntıda salınır.
func _place_plant(name_id: String, height: float, pos: Vector3, rot: float, sway: float = 1.0, gloss: float = 0.0) -> bool:
	var path := DECOR_MODEL % name_id
	if not ResourceLoader.exists(path):
		return false
	var n := Node3D.new()
	n.add_child((load(path) as PackedScene).instantiate())
	var box := MeshKit.model_aabb(n)
	if box.size.y < 0.0001:
		n.free()
		return false
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var src := m.get_active_material(0)
		var mat := ShaderMaterial.new()
		mat.shader = load(PLANT_SHADER)
		if src is BaseMaterial3D:
			mat.set_shader_parameter("leaf_tex", (src as BaseMaterial3D).albedo_texture)
		mat.set_shader_parameter("plant_h", box.size.y)
		mat.set_shader_parameter("sway", 0.0 if _is_dry() else sway)
		mat.set_shader_parameter("gloss", gloss)
		mat.set_shader_parameter("current_dir", CURRENT_DIR)
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.scale = Vector3.ONE * (height / box.size.y)
	n.rotation.y = rot
	n.position = pos
	_content.add_child(n)
	return true


## Model bulunamazsa eski kodla çizilen bitki
func _legacy_plant(id: String, rng: RandomNumberGenerator, slot: Vector2, y0: float, fit: float, rot: float) -> void:
	var mi := MeshInstance3D.new()
	if id == "bitki":
		mi.mesh = MeshKit.grass_clump(rng.randi() % 1000, rng.randi_range(13, 18), rng.randf_range(0.28, _water_h - 0.12))
		mi.material_override = MeshKit.shader_mat("res://shaders/plant.gdshader", {"sway": 0.0 if _is_dry() else 1.0})
	else:
		mi.mesh = MeshKit.sword_plant(rng.randi() % 1000, rng.randi_range(10, 14), rng.randf_range(0.17, 0.23))
		mi.material_override = MeshKit.shader_mat("res://shaders/plant.gdshader", {"sway": 0.0 if _is_dry() else 0.48, "broadleaf": true})
	mi.position = Vector3(slot.x, y0 - 0.006, slot.y)
	mi.scale = Vector3.ONE * fit
	mi.rotation.y = rot
	_content.add_child(mi)


func _place_decor(name_id: String, size: float, pos: Vector3, rot: float) -> bool:
	var path := DECOR_MODEL % name_id
	if not ResourceLoader.exists(path):
		return false
	var n := Node3D.new()
	n.add_child((load(path) as PackedScene).instantiate())
	var box := MeshKit.model_aabb(n)
	if box.size.length_squared() < 0.000001:
		n.free()
		return false
	var k: float = size / max(box.size.x, max(box.size.y, box.size.z))
	n.scale = Vector3.ONE * k
	n.rotation.y = rot
	var c := Vector3(box.get_center().x, 0, box.get_center().z) * k
	n.position = pos - c.rotated(Vector3.UP, rot) - Vector3(0, box.position.y * k + 0.005, 0)
	_content.add_child(n)
	return true


func decor_bed() -> Rect2:
	var bed := Rect2(-_tw * .5 + .032, -_td * .5 + .032, _tw - .064, _td - .064)
	if terrarium:
		bed.size.x = maxf(.10, bed.size.x - ISLAND_W - .15)
	return bed


func decor_floor() -> float:
	return _y0 + _gravel_h()


func decor_view_height() -> float:
	return clampf(_water_h - _gravel_h() - .025, .075, .34)


func _build_decor(rng: RandomNumberGenerator) -> void:
	var y0 := decor_floor()
	var decor: Array = data().get("decor", [])
	var layout: Dictionary = data().get("decor_layout", {})
	var bed := decor_bed()
	var used: Array[Vector3] = []
	if data().filter > 0 or rack_style.get("sponge", false):
		used.append(Vector3(_tw * 0.5 - 0.07, -_td * 0.5 + 0.065, 0.06))
	var ordered: Array = []
	for group in [["kok"], ["resif", "kaya", "kirik_kaya", "amfora", "deniz_yildizi", "kabuk", "kestane"], PLANTS]:
		for idx in decor.size():
			if decor[idx] in group:
				ordered.append(idx)
	var mirror := 1.0 if tank_id % 2 == 0 else -1.0
	for i in ordered.size():
		var id: String = decor[ordered[i]]
		var info: Dictionary = FurnitureDB.DECOR.get(id, {})
		if info.is_empty():
			continue
		var plant := id in PLANTS
		var span := minf(float(info.size), minf(_td * 0.80, bed.size.x * 0.50))
		if id == "kok":
			span = minf(span, _water_h * 0.94)
		var radius := minf(span * (0.35 if plant else 0.62), bed.size.y * 0.47)
		var flank := -1.0 if i % 2 == 0 else 1.0
		var target := bed.get_center() + bed.size * Vector2(flank * mirror * 0.27, -0.31 if plant else (0.13 if i % 2 else -0.14))
		var entry: Dictionary = layout.get(str(ordered[i]), {})
		var footprint: Vector3
		if entry.is_empty():
			footprint = _decor_position(target, used, bed, radius)
		else:
			var edge := Vector2.ONE * minf(radius, minf(bed.size.x,bed.size.y)*.48)
			var chosen := Vector2(float(entry.x),float(entry.z)).clamp(bed.position+edge,bed.end-edge)
			footprint = Vector3(chosen.x,chosen.y,radius)
		used.append(footprint)
		var slot := Vector2(footprint.x, footprint.y)
		var fit := minf(1.0, footprint.z / radius)
		var rot: float = rng.randf() * TAU
		rot = float(entry.get("rot",rot))
		match id:
			"bitki":
				# Vallisneria öbeği: boyu su yüksekliğine göre
				var h: float = rng.randf_range(0.28, maxf(0.3, _water_h - 0.08)) * fit
				if not _place_plant("vallisneria_%d" % (1 + rng.randi() % 3), h, Vector3(slot.x, y0 - 0.006, slot.y), rot):
					_legacy_plant(id, rng, slot, y0, fit, rot)
			"kilic_bitki":
				var red := rng.randf() < 0.35
				var model := "kirmizi_kilic" if red else "amazon_kilici_%d" % (1 + rng.randi() % 2)
				if not _place_plant(model, rng.randf_range(0.15, 0.21) * fit, Vector3(slot.x, y0 - 0.005, slot.y), rot):
					_legacy_plant(id, rng, slot, y0, fit, rot)
			"anubias":
				_place_plant("anubias", 0.085 * fit, Vector3(slot.x, y0 - 0.002, slot.y), rot, 0.6, 1.0)
			"egrelti":
				_place_plant("cava_egrelti", 0.15 * fit, Vector3(slot.x, y0 - 0.002, slot.y), rot, 0.85, 0.0)
			"kok":
				_place_decor("dalgac_koku", span * fit, Vector3(slot.x, y0 - 0.003, slot.y), rot)
			_:
				var size := span * fit
				# Dere kayası: kullanıcının Akvaryum.blend tasarımındaki yosunlu dere taşları (4 çeşit)
				var model_id: String = ("aegean_tasi_%d" % (1 + rng.randi() % 4)) if id == "kaya" else info.model
				if not _place_decor(model_id, size, Vector3(slot.x, y0, slot.y), rot):
					var mi := MeshInstance3D.new()
					mi.mesh = MeshKit.rock(rng.randi(), Vector3(size, size * 0.6, size * 0.7))
					mi.material_override = MeshKit.mat(Color(0.5, 0.5, 0.48), 0.85)
					mi.position = Vector3(slot.x, y0, slot.y)
					_content.add_child(mi)

	var chicks: bool = (data().get("fish", []) as Array).any(func(f): return str(f.get("species", "")) == "civciv")
	if (not _is_dry() or chicks) and str(data().get("gravel", "")) != "":
		_plant_carpet(bed, used, y0 - 0.002)   # civciv tankında da çim halısı
	_update_current(not Game.power_out)


const ISLAND_W := 0.42


## Teraryum: sağ tarafta kara parçası ve üstünde ısı lambası
func _build_island() -> void:
	var gh := _gravel_h()
	var top: float = _water_h + 0.05
	var stone := MeshKit.mat(Color(0.42, 0.38, 0.33), 0.9)
	MeshKit.box(_content, Vector3(ISLAND_W, top - gh, _td - 0.03), Vector3(_tw * 0.5 - ISLAND_W * 0.5 - 0.012, _y0 + gh + (top - gh) * 0.5, 0), stone)
	# Rampa
	var ramp := MeshKit.box(_content, Vector3(0.3, 0.02, 0.22), Vector3(_tw * 0.5 - ISLAND_W - 0.1, _y0 + gh + (top - gh) * 0.55, 0.05), stone)
	ramp.rotation.z = deg_to_rad(-28)
	_place_decor("kirik_kaya", 0.2, Vector3(_tw * 0.5 - 0.18, _y0 + top, -0.12), 0.7)
	# Isı lambası (kapağın altında, turuncu)
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.6, 0.3)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.5, 0.2)
	lamp_mat.emission_energy_multiplier = 4.0
	var bulb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05
	sm.height = 0.1
	bulb.mesh = sm
	bulb.material_override = lamp_mat
	bulb.position = Vector3(_tw * 0.5 - ISLAND_W * 0.5, _y0 + _th - 0.06, 0)
	_content.add_child(bulb)
	var heat := OmniLight3D.new()
	heat.position = bulb.position - Vector3(0, 0.05, 0)
	heat.light_color = Color(1.0, 0.6, 0.3)
	heat.light_energy = 1.5
	heat.omni_range = 0.7
	heat.visible = not Game.power_out
	_content.add_child(heat)


## Kaplumbağanın dinlendiği nokta (kara üstü, yerel uzay)
func island_point() -> Vector3:
	return Vector3(_tw * 0.5 - ISLAND_W * 0.5 - 0.03, _y0 + _water_h + 0.05 + 0.04, 0.05)


func _build_food_particles() -> void:
	var flake := QuadMesh.new()
	flake.size = Vector2(0.008, 0.008)
	var flake_mat := StandardMaterial3D.new()
	flake_mat.albedo_color = Color(0.85, 0.45, 0.2)
	flake_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flake.material = flake_mat
	_food_particles = CPUParticles3D.new()
	_food_particles.mesh = flake
	_food_particles.amount = 60
	_food_particles.lifetime = 6.0
	_food_particles.one_shot = true
	_food_particles.emitting = false
	_food_particles.explosiveness = 0.85
	_food_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_food_particles.emission_box_extents = Vector3(0.08, 0.002, 0.06)
	_food_particles.gravity = Vector3(0, -0.012, 0)
	_food_particles.initial_velocity_max = 0.01
	_content.add_child(_food_particles)


func _build_particles() -> void:
	var bubble_mat := StandardMaterial3D.new()
	bubble_mat.albedo_color = Color(0.9, 0.97, 1.0, 0.45)
	bubble_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bubble_mat.roughness = 0.05
	bubble_mat.metallic_specular = 1.0
	var bm := SphereMesh.new()
	bm.radius = 0.004
	bm.height = 0.008
	bm.radial_segments = 8
	bm.rings = 4
	bm.material = bubble_mat
	var bubbles := CPUParticles3D.new()
	bubbles.mesh = bm
	bubbles.amount = 40
	bubbles.lifetime = 2.6
	bubbles.position = Vector3(_tw * 0.5 - 0.08, _y0 + _gravel_h() + 0.13, -_td * 0.5 + 0.08) if rack_style.get("sponge", false) else Vector3(_tw * 0.3, _y0 + _gravel_h() + 0.01, -_td * 0.35)
	bubbles.direction = Vector3.UP
	bubbles.spread = 6.0
	bubbles.gravity = Vector3(0, 0.05, 0)
	bubbles.initial_velocity_min = 0.14
	bubbles.initial_velocity_max = 0.2
	bubbles.scale_amount_min = 0.5
	bubbles.scale_amount_max = 1.6
	bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bubbles.emission_sphere_radius = 0.01
	_content.add_child(bubbles)
	# Hava taşı
	MeshKit.cylinder(_content, 0.018, 0.02, bubbles.position, MeshKit.mat(Color(0.3, 0.3, 0.32), 0.9), 12)

	var flake := QuadMesh.new()
	flake.size = Vector2(0.008, 0.008)
	var flake_mat := StandardMaterial3D.new()
	flake_mat.albedo_color = Color(0.85, 0.45, 0.2)
	flake_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flake.material = flake_mat
	_food_particles = CPUParticles3D.new()
	_food_particles.mesh = flake
	_food_particles.amount = 60
	_food_particles.lifetime = 6.0
	_food_particles.one_shot = true
	_food_particles.emitting = false
	_food_particles.explosiveness = 0.85
	_food_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_food_particles.emission_box_extents = Vector3(0.08, 0.002, 0.06)
	_food_particles.gravity = Vector3(0, -0.012, 0)
	_food_particles.initial_velocity_max = 0.01
	_food_particles.angular_velocity_min = -90
	_food_particles.angular_velocity_max = 90
	_food_particles.particle_flag_rotate_y = true
	_content.add_child(_food_particles)


# ------------------------------------------------------------------ Eşitleme

func swim_bounds() -> AABB:
	if _is_dry():
		var floor_y: float = _y0 + 0.03
		var m := 0.05
		return AABB(Vector3(-_tw * 0.5 + m, floor_y, -_td * 0.5 + m), Vector3(_tw - 2 * m, 0.08, _td - 2 * m))
	var lo := Vector3(-_tw * 0.5 + 0.07, _y0 + _gravel_h() + 0.06, -_td * 0.5 + 0.07)
	var hi := Vector3(_tw * 0.5 - 0.07 - (ISLAND_W if terrarium else 0.0), _y0 + _water_h - 0.04, _td * 0.5 - 0.07)
	return AABB(lo, hi - lo)


func sync() -> void:
	var d: Dictionary = data()
	if not d.unlocked:
		return
	if _signature() != _equip_sig:
		_rebuild_content()
		return
	var seen := {}
	for f in d.fish:
		var uid: int = int(f.uid)
		seen[uid] = true
		if not _fish.has(uid):
			var node := Fish.new()
			_content.add_child(node)
			node.setup(f, self, swim_bounds())
			_fish[uid] = node
		else:
			_fish[uid].apply_state(f)
		_fish[uid].set_sick(d.sick_level if d.sick else 0.0)
	for uid in _fish.keys():
		if not seen.has(uid):
			_fish[uid].queue_free()
			_fish.erase(uid)
	var dirt: float = d.dirt
	if _water_mat:
		_water_mat.set_shader_parameter("dirt", dirt)
		_surface_mat.set_shader_parameter("dirt", dirt)
	if _gravel_mat:
		_gravel_mat.set_shader_parameter("dirt", dirt)
	if _glass_mat:
		_glass_mat.set_shader_parameter("algae", clamp((dirt - 40.0) / 60.0, 0.0, 1.0) * (0.0 if _is_dry() else 1.0))
	_update_label()


func _update_label() -> void:
	# Tank üstü bilgi yazısı kaldırıldı (kullanıcı isteği): bilgi tanka bakınca panelde
	if _label:
		_label.visible = false
	var d: Dictionary = data()
	var counts := {}
	for f in TankSim.living(d):
		counts[f.species] = counts.get(f.species, 0) + 1
	var lines: Array = ["TANK %d %s  %.1f°C" % [tank_id + 1, "(TUZLU)" if d.get("salt", false) else "", d.temp]]
	for sp in counts:
		lines.append("%s ×%d" % [FishDB.display_name(sp), counts[sp]])
	if counts.is_empty():
		lines.append("(boş)")
	if pen != "":
		lines[0] = "%s %d" % [{"hamster": "HAMSTER", "civciv": "CİVCİV", "kus": "KUŞ"}.get(pen, "KAFES"), tank_id + 1]
		_label.text = "  •  ".join(lines) if pen == "hamster" else "\n".join(lines)
		return
	if rack_level >= 0:
		lines[0] = "TANK %d%s %.1f°C" % [tank_id + 1, " TUZLU" if d.get("salt", false) else "", d.temp]
		_label.text = "  •  ".join(lines)
		return
	_label.text = "\n".join(lines)


func _process(delta: float) -> void:
	_sync_timer -= delta
	if _sync_timer <= 0.0:
		_sync_timer = 1.0
		if Game.tanks.size() > tank_id:
			sync()
	if _food_timer > 0.0:
		_food_timer -= delta


func scare() -> void:
	for f in _fish.values():
		f.scare()


func fish_nodes() -> Array:
	return _fish.values()


func fish_node(uid: int) -> Fish:
	return _fish.get(uid)


func get_food_point() -> Vector3:
	if _food_timer > 0.0:
		return _food_point
	return Vector3.INF


func play_feed() -> void:
	if not _food_particles:
		return
	_food_point = Vector3(randf_range(-0.3, 0.3) * _tw / TW, _y0 + _water_h - 0.06, randf_range(-0.05, 0.1))
	if _is_dry():
		_food_point.y = _y0 + 0.035
	_food_particles.position = _food_point + Vector3(0, 0.05, 0)
	_food_particles.restart()
	_food_particles.emitting = true
	_food_timer = 7.0


## Müşterinin baktığı nokta (dünya uzayında)
func view_point() -> Vector3:
	return to_global(Vector3(0, 0, _td * 0.5 + 0.9))


func look_target() -> Vector3:
	return to_global(Vector3(0, _y0 + _th * 0.5, 0))


func get_prompt() -> String:
	var d := data()
	if Game.is_animal_box(Game.carrying):
		return "Tank %d: %s ×%d içine bırak" % [tank_id + 1, FishDB.display_name(Game.carrying.species), int(Game.carrying.n)]
	if pen != "":
		return "%s %d: İncele" % [{"hamster": "Hamster kafesi", "civciv": "Civciv kafesi", "kus": "Kuş kafesi", "kucuk_hayvan": "Küçük Hayvan Kafesi"}.get(pen, "Kafes"), tank_id + 1]
	if TankSim.living(d).is_empty() and str(d.get("gravel", "")) == "":
		return "Tank %d: Kur (kum, filtre, ısıtıcı, lamba...)" % (tank_id + 1)
	return "Tank %d: İncele" % (tank_id + 1)


func interact(player: Node) -> void:
	if Game.is_animal_box(Game.carrying):
		var sp: String = Game.carrying.species
		var n0: int = int(Game.carrying.n)
		var err: String = Game.release_to_tank(tank_id)
		if err != "":
			Game.notify.emit(err, "bad")
			Sfx.play("bad")
			return
		var left: int = int(Game.carrying.get("n", 0)) if Game.is_animal_box(Game.carrying) else 0
		Game.notify.emit("%d %s bırakıldı%s." % [n0 - left, FishDB.display_name(sp), (", %d tanesi sığmadı" % left) if left > 0 else ""], "good")
		Sfx.play("splash" if not TankSim.is_dry(data()) else "click")
		return
	player.hud.open_tank(self)


static func _fmt(v: int) -> String:
	var s := str(abs(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


## Pipo filtre kabarcıkları: çıkıştan yüzeye yükselen, sallanan küçük hava kabarcıkları
func _add_bubbles(at: Vector3, rise: float) -> void:
	if rise <= 0.02:
		return
	var bm := SphereMesh.new()
	bm.radius = 0.0035
	bm.height = 0.007
	bm.radial_segments = 6
	bm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.9, 0.96, 1.0, 0.55)
	mat.roughness = 0.05
	mat.metallic_specular = 1.0
	mat.rim_enabled = true
	mat.rim = 0.8
	bm.material = mat
	var p := CPUParticles3D.new()
	p.mesh = bm
	p.amount = 40
	var speed := 0.22
	p.lifetime = rise / speed
	p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.006
	p.direction = Vector3.UP
	p.spread = 6.0
	p.gravity = Vector3(0, 0.02, 0)
	p.initial_velocity_min = speed * 0.8
	p.initial_velocity_max = speed * 1.2
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	p.tangential_accel_min = -0.02
	p.tangential_accel_max = 0.02
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content.add_child(p)
