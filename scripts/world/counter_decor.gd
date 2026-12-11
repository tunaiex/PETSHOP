class_name CounterDecor
extends Node3D
## Kasa tezgâhının yaşanmışlık detayları (kodla çizilen küçük objeler, gölge atmaz):
## kartlı ödeme cihazı, ödül maması kavanozu, sokak hayvanları bağış kutusu, masa zili,
## sukulent saksı, kartvizitlik, tezgâh önü çiğneme çubuğu kupası, sarkıt lambalar,
## asılı "KASA" tabelası, kasiyer paspası ve yerde sıra çizgisi.
## Konumlar tezgâhın yerel ekseninde: müşteri +Z tarafında, kasiyer -Z tarafında.

## Tezgâh üst yüzeyi (checkout_aegean.glb, CheckoutPlates)
const TOP := 0.925

var _glass: StandardMaterial3D


func build(cfg: Dictionary = {}) -> CounterDecor:
	_glass = StandardMaterial3D.new()
	_glass.albedo_color = Color(0.9, 0.95, 1.0, 0.16)
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.roughness = 0.04
	_glass.metallic_specular = 0.9
	_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var at := func(key: String, fallback: Vector3) -> Vector3: return cfg.get(key, fallback)
	_card_terminal(at.call("terminal", Vector3(0.28, TOP, 0.2)))
	_treat_jar(at.call("jar", Vector3(-0.08, TOP, 0.24)))
	_donation_box(at.call("donation", Vector3(0.78, TOP, 0.2)))
	_bell(at.call("bell", Vector3(0.12, TOP, 0.28)))
	_succulent(at.call("plant", Vector3(-0.86, TOP, -0.2)))
	_card_holder(at.call("cards", Vector3(0.55, TOP, 0.26)))
	_chew_cup(at.call("chews", Vector3(-0.24, TOP, 0.27)))
	_pendants(at.call("lamps", Vector3(0, 0, 0.0)))
	_sign(at.call("sign", Vector3(0, 2.45, 0.05)))
	_mat(at.call("mat", Vector3(0, 0, -0.85)))
	_queue_line(at.call("queue", Vector3(0, 0, 1.35)))
	if cfg.has("front"):
		_cladding(cfg.front, cfg.get("side_z", Vector2.ZERO), cfg.get("side_x", 0.0))
	for c in find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return self


func _node(pos: Vector3, yaw_deg: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw_deg
	add_child(n)
	return n


func _label(parent: Node3D, text: String, pos: Vector3, size: int, color: Color, px: float = 0.0006) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = px
	l.modulate = color
	l.outline_size = 0
	l.position = pos
	l.double_sided = false
	l.shaded = true
	parent.add_child(l)
	return l


## Temassız kart cihazı: eğik gövde, küçük renkli ekran, tuş takımı, fiş çıktısı
func _card_terminal(pos: Vector3) -> void:
	var n := _node(pos, 180.0 + 12.0)   # ekranı müşteriye dönük
	var body := MeshKit.mat(Color(0.09, 0.09, 0.1), 0.35)
	var base := MeshKit.box(n, Vector3(0.085, 0.03, 0.17), Vector3(0, 0.015, 0), body)
	base.rotation_degrees.x = -8
	var head := MeshKit.box(n, Vector3(0.08, 0.02, 0.075), Vector3(0, 0.043, 0.045), body)
	head.rotation_degrees.x = -22
	var scr := StandardMaterial3D.new()
	scr.albedo_color = Color(0.25, 0.65, 0.95)
	scr.emission_enabled = true
	scr.emission = Color(0.3, 0.7, 1.0)
	scr.emission_energy_multiplier = 0.9
	var s := MeshKit.box(n, Vector3(0.06, 0.002, 0.048), Vector3(0, 0.055, 0.046), scr)
	s.rotation_degrees.x = -22
	var keys := MeshKit.mat(Color(0.75, 0.76, 0.78), 0.45)
	for r in 4:
		for c in 3:
			var k := MeshKit.box(n, Vector3(0.016, 0.004, 0.011), Vector3((c - 1) * 0.022, 0.032 - r * 0.0025, -0.012 - r * 0.016), keys)
			k.rotation_degrees.x = -8
	MeshKit.box(n, Vector3(0.016, 0.005, 0.011), Vector3(0.022, 0.024, -0.075), MeshKit.mat(Color(0.2, 0.7, 0.3), 0.4))
	var paper := MeshKit.box(n, Vector3(0.05, 0.035, 0.002), Vector3(0, 0.06, 0.085), MeshKit.mat(Color(0.97, 0.97, 0.95), 0.8))
	paper.rotation_degrees.x = 15
	# Temassız ödeme etiketi
	var sticker := StandardMaterial3D.new()
	sticker.albedo_color = Color(0.95, 0.95, 0.95)
	var st := MeshKit.box(n, Vector3(0.05, 0.03, 0.001), Vector3(0, 0.03, -0.087), sticker)
	_label(st, "))) TEMASSIZ", Vector3(0, 0, -0.001), 30, Color(0.1, 0.3, 0.6), 0.00045).rotation.y = PI


## Cam kavanoz içinde kemik bisküviler, ahşap kapak, el yazısı etiket
func _treat_jar(pos: Vector3) -> void:
	var n := _node(pos)
	var r := 0.055
	var h := 0.15
	MeshKit.cylinder(n, r, h, Vector3(0, h * 0.5, 0), _glass, 24)
	MeshKit.cylinder(n, r * 0.85, 0.008, Vector3(0, 0.004, 0), MeshKit.mat(Color(0.85, 0.9, 0.95), 0.1), 20)
	MeshKit.cylinder(n, r + 0.004, 0.022, Vector3(0, h + 0.011, 0), MeshKit.mat(Color(0.55, 0.38, 0.22), 0.6), 24)
	MeshKit.cylinder(n, 0.016, 0.02, Vector3(0, h + 0.03, 0), MeshKit.mat(Color(0.5, 0.34, 0.2), 0.5), 12)
	var bisc := [MeshKit.mat(Color(0.72, 0.5, 0.28), 0.85), MeshKit.mat(Color(0.6, 0.38, 0.2), 0.85), MeshKit.mat(Color(0.82, 0.66, 0.42), 0.85)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 26:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * (r - 0.016)
		var y := 0.016 + rng.randf() * (h * 0.62)
		var b := Node3D.new()
		b.position = Vector3(cos(a) * d, y, sin(a) * d)
		b.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		n.add_child(b)
		var m: Material = bisc[i % 3]
		MeshKit.box(b, Vector3(0.026, 0.008, 0.009), Vector3.ZERO, m)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				MeshKit.cylinder(b, 0.0052, 0.008, Vector3(sx * 0.014, 0, sz * 0.004), m, 8)
	var tag := MeshKit.box(n, Vector3(0.06, 0.035, 0.002), Vector3(0, h * 0.62, r + 0.002), MeshKit.mat(Color(0.95, 0.9, 0.78), 0.8))
	_label(tag, "ÖDÜL\n5 ₺", Vector3(0, 0, 0.0015), 30, Color(0.35, 0.18, 0.1), 0.0005)


## Bağış kutusu: şeffaf kutu, içinde bozuk para ve kâğıt para, ön yüzde yazı
func _donation_box(pos: Vector3) -> void:
	var n := _node(pos, 180.0)
	var w := 0.13
	var h := 0.16
	var d := 0.1
	MeshKit.box(n, Vector3(w, h, d), Vector3(0, h * 0.5, 0), _glass)
	MeshKit.box(n, Vector3(w + 0.006, 0.01, d + 0.006), Vector3(0, h + 0.005, 0), MeshKit.mat(Color(0.95, 0.55, 0.15), 0.4))
	MeshKit.box(n, Vector3(0.05, 0.002, 0.008), Vector3(0, h + 0.0105, 0), MeshKit.mat(Color(0.05, 0.05, 0.05), 0.6))
	var coin := MeshKit.mat(Color(0.8, 0.65, 0.3), 0.3, 0.9)
	var silver := MeshKit.mat(Color(0.78, 0.78, 0.8), 0.3, 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 18:
		var c := MeshKit.cylinder(n, 0.011, 0.002, Vector3(rng.randf_range(-0.05, 0.05), 0.004 + rng.randf() * 0.025, rng.randf_range(-0.035, 0.035)), coin if i % 3 else silver, 12)
		c.rotation = Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
	var bills := [Color(0.55, 0.75, 0.55), Color(0.85, 0.5, 0.6), Color(0.6, 0.6, 0.85)]
	for i in 4:
		var b := MeshKit.box(n, Vector3(0.07, 0.001, 0.035), Vector3(rng.randf_range(-0.02, 0.02), 0.03 + i * 0.008, rng.randf_range(-0.02, 0.02)), MeshKit.mat(bills[i % 3], 0.8))
		b.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))
	var card := MeshKit.box(n, Vector3(w - 0.01, 0.06, 0.001), Vector3(0, h * 0.68, -d * 0.5 - 0.002), MeshKit.mat(Color(0.98, 0.96, 0.9), 0.8))
	_label(card, "SOKAK DOSTLARIMIZ\nİÇİN BAĞIŞ", Vector3(0, 0.006, -0.001), 30, Color(0.75, 0.3, 0.1), 0.00052).rotation.y = PI
	_label(card, "🐾", Vector3(0, -0.019, -0.001), 30, Color(0.75, 0.3, 0.1), 0.0006).rotation.y = PI


## Masa zili: krom kubbe, siyah taban, üstte düğme
func _bell(pos: Vector3) -> void:
	var n := _node(pos)
	MeshKit.cylinder(n, 0.042, 0.012, Vector3(0, 0.006, 0), MeshKit.mat(Color(0.06, 0.06, 0.07), 0.5), 24)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.036
	sm.height = 0.036
	sm.is_hemisphere = true
	dome.mesh = sm
	dome.material_override = MeshKit.mat(Color(0.86, 0.86, 0.88), 0.12, 1.0)
	dome.position = Vector3(0, 0.012, 0)
	n.add_child(dome)
	MeshKit.cylinder(n, 0.004, 0.014, Vector3(0, 0.052, 0), MeshKit.mat(Color(0.8, 0.8, 0.82), 0.2, 1.0), 8)
	MeshKit.cylinder(n, 0.008, 0.004, Vector3(0, 0.06, 0), MeshKit.mat(Color(0.8, 0.8, 0.82), 0.2, 1.0), 10)


## Terakota saksıda sukulent (eçeveria): katmanlı dolgun yapraklar
func _succulent(pos: Vector3) -> void:
	var n := _node(pos)
	var pot := MeshKit.mat(Color(0.72, 0.38, 0.24), 0.85)
	var potm := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.055
	cm.bottom_radius = 0.042
	cm.height = 0.085
	cm.radial_segments = 20
	potm.mesh = cm
	potm.material_override = pot
	potm.position = Vector3(0, 0.0425, 0)
	n.add_child(potm)
	MeshKit.cylinder(n, 0.058, 0.014, Vector3(0, 0.08, 0), pot, 20)
	MeshKit.cylinder(n, 0.05, 0.004, Vector3(0, 0.084, 0), MeshKit.mat(Color(0.25, 0.18, 0.12), 0.95), 18)
	var leaf_mats := [MeshKit.mat(Color(0.48, 0.62, 0.52), 0.55), MeshKit.mat(Color(0.55, 0.68, 0.58), 0.55), MeshKit.mat(Color(0.62, 0.55, 0.6), 0.55)]
	var rings := [[8, 0.034, 55.0, 0.0], [6, 0.024, 38.0, 0.4], [5, 0.014, 18.0, 0.9]]
	for ri in rings.size():
		var ring: Array = rings[ri]
		for i in int(ring[0]):
			var a: float = TAU * i / float(ring[0]) + float(ring[3])
			var lf := MeshInstance3D.new()
			var lm := SphereMesh.new()
			lm.radius = 0.012
			lm.height = 0.024
			lm.radial_segments = 10
			lm.rings = 5
			lf.mesh = lm
			lf.material_override = leaf_mats[ri]
			lf.scale = Vector3(1.0, 0.45, 2.0)
			lf.position = Vector3(cos(a) * float(ring[1]), 0.095 + ri * 0.008, sin(a) * float(ring[1]))
			lf.rotation = Vector3(0, -a + PI * 0.5, 0)
			lf.rotate_object_local(Vector3.RIGHT, -deg_to_rad(float(ring[2])))
			n.add_child(lf)


## Akrilik kartvizitlik
func _card_holder(pos: Vector3) -> void:
	var n := _node(pos, 180.0 - 10.0)
	MeshKit.box(n, Vector3(0.095, 0.008, 0.04), Vector3(0, 0.004, 0), _glass)
	var back := MeshKit.box(n, Vector3(0.095, 0.04, 0.003), Vector3(0, 0.022, -0.016), _glass)
	back.rotation_degrees.x = -12
	var cards := MeshKit.box(n, Vector3(0.088, 0.052, 0.008), Vector3(0, 0.03, -0.008), MeshKit.mat(Color(0.12, 0.3, 0.32), 0.7))
	cards.rotation_degrees.x = -12
	_label(cards, "AEGEAN\nPET SHOP", Vector3(0, 0.005, 0.0045), 30, Color(0.95, 0.88, 0.65), 0.00042)


## Tezgâh önünde kupa içinde çiğneme çubukları (anlık alım)
func _chew_cup(pos: Vector3) -> void:
	var n := _node(pos)
	MeshKit.cylinder(n, 0.04, 0.09, Vector3(0, 0.045, 0), MeshKit.mat(Color(0.93, 0.92, 0.88), 0.35), 20)
	MeshKit.cylinder(n, 0.041, 0.025, Vector3(0, 0.05, 0), MeshKit.mat(Color(0.12, 0.42, 0.48), 0.6), 20)
	var chew := [MeshKit.mat(Color(0.78, 0.55, 0.32), 0.8), MeshKit.mat(Color(0.62, 0.36, 0.2), 0.8), MeshKit.mat(Color(0.88, 0.75, 0.55), 0.8)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 9:
		var a := TAU * i / 9.0
		var s := MeshKit.cylinder(n, 0.0065, 0.15, Vector3(cos(a) * 0.022, 0.1, sin(a) * 0.022), chew[i % 3], 8)
		s.rotation = Vector3(sin(a) * 0.18, 0, -cos(a) * 0.18) * rng.randf_range(0.6, 1.2)


## Tezgâhın üstünde iki sarkıt lamba: sıcak ışık, yuvarlak cam kubbeli
func _pendants(pos: Vector3) -> void:
	var metal := MeshKit.mat(Color(0.1, 0.1, 0.1), 0.45, 0.6)
	var brass := MeshKit.mat(Color(0.75, 0.58, 0.32), 0.3, 1.0)
	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color(1.0, 0.85, 0.6)
	bulb.emission_enabled = true
	bulb.emission = Color(1.0, 0.75, 0.45)
	bulb.emission_energy_multiplier = 4.0
	for x in [-0.5, 0.5]:
		var n := _node(pos + Vector3(x, 0, 0))
		var drop := 3.2 - 2.05
		MeshKit.cylinder(n, 0.0025, drop, Vector3(0, 3.2 - drop * 0.5, 0), metal, 6)
		MeshKit.cylinder(n, 0.035, 0.012, Vector3(0, 3.195, 0), metal, 14)
		var shade := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.035
		cm.bottom_radius = 0.13
		cm.height = 0.16
		cm.radial_segments = 24
		cm.cap_bottom = false
		shade.mesh = cm
		var sm := MeshKit.mat(Color(0.12, 0.25, 0.24), 0.5, 0.3)
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		shade.material_override = sm
		shade.position = Vector3(0, 2.0, 0)
		n.add_child(shade)
		MeshKit.cylinder(n, 0.02, 0.03, Vector3(0, 2.07, 0), brass, 12)
		var b := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.032
		bm.height = 0.064
		b.mesh = bm
		b.material_override = bulb
		b.position = Vector3(0, 1.94, 0)
		n.add_child(b)
	# Tek sıcak ışık (iki lamba arasında): tezgâh üstü parlasın, gölge yok (mobil)
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, 1.85, 0)
	l.light_color = Color(1.0, 0.8, 0.55)
	l.light_energy = 0.9
	l.omni_range = 2.4
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	add_child(l)


## Tavandan zincirle asılı ahşap "KASA" tabelası
func _sign(pos: Vector3) -> void:
	var n := _node(pos)
	var wood := MeshKit.mat(Color(0.5, 0.33, 0.2), 0.7)
	var chain := MeshKit.mat(Color(0.3, 0.3, 0.32), 0.35, 1.0)
	MeshKit.box(n, Vector3(0.7, 0.2, 0.03), Vector3.ZERO, wood)
	MeshKit.box(n, Vector3(0.66, 0.16, 0.032), Vector3.ZERO, MeshKit.mat(Color(0.12, 0.3, 0.3), 0.6))
	for x in [-0.28, 0.28]:
		MeshKit.cylinder(n, 0.004, 3.2 - pos.y - 0.1, Vector3(x, (3.2 - pos.y) * 0.5 + 0.05, 0), chain, 6)
	for side in [1.0, -1.0]:
		var l := _label(n, "KASA", Vector3(0, 0.0, side * 0.017), 110, Color(0.98, 0.86, 0.55), 0.0012)
		if side < 0:
			l.rotation.y = PI
		_label(n, "🐾", Vector3(-0.25, 0.0, side * 0.017), 70, Color(0.98, 0.86, 0.55), 0.0011).rotation.y = 0.0 if side > 0 else PI
		_label(n, "🐾", Vector3(0.25, 0.0, side * 0.017), 70, Color(0.98, 0.86, 0.55), 0.0011).rotation.y = 0.0 if side > 0 else PI


## Tezgâh ön ve yan yüzüne ahşap çıta kaplama, altta koyu süpürgelik, önde pirinç logo plakası.
## front: Vector4(x0, x1, z, üst y); side_z: yan yüzün z aralığı; side_x: yan yüzlerin x'i (±)
func _cladding(front: Vector4, side_z: Vector2, side_x: float) -> void:
	var top: float = front.w
	var kick := 0.09
	var h: float = top - kick
	var plank := func(vertical_z: bool) -> ShaderMaterial:
		return MeshKit.shader_mat("res://shaders/slats.gdshader", {"along_z": vertical_z})
	var dark := MeshKit.mat(Color(0.07, 0.07, 0.075), 0.6)
	var w: float = front.y - front.x
	var cx: float = (front.x + front.y) * 0.5
	MeshKit.box(self, Vector3(w, h, 0.016), Vector3(cx, kick + h * 0.5, front.z + 0.008), plank.call(false))
	MeshKit.box(self, Vector3(w, kick, 0.012), Vector3(cx, kick * 0.5, front.z + 0.002), dark)
	if side_x > 0.0:
		var dz: float = side_z.y - side_z.x
		var cz: float = (side_z.x + side_z.y) * 0.5
		for s in [-1.0, 1.0]:
			MeshKit.box(self, Vector3(0.016, h, dz + 0.016), Vector3(s * (side_x + 0.008), kick + h * 0.5, cz + 0.008), plank.call(true))
			MeshKit.box(self, Vector3(0.012, kick, dz), Vector3(s * (side_x + 0.002), kick * 0.5, cz), dark)
	# Logo plakası: koyu yeşil zemin, pirinç çerçeve, iki yanında pati
	var plate := _node(Vector3(cx, kick + h * 0.56, front.z + 0.018))
	MeshKit.box(plate, Vector3(0.9, 0.2, 0.012), Vector3.ZERO, MeshKit.mat(Color(0.78, 0.6, 0.32), 0.3, 1.0))
	MeshKit.box(plate, Vector3(0.87, 0.17, 0.014), Vector3.ZERO, MeshKit.mat(Color(0.1, 0.24, 0.23), 0.55))
	_label(plate, "AEGEAN PET SHOP", Vector3(0, 0.012, 0.0085), 64, Color(0.95, 0.82, 0.52), 0.0011)
	_label(plate, "balık · kuş · kedi · köpek · mama", Vector3(0, -0.048, 0.0085), 34, Color(0.85, 0.78, 0.62), 0.0009)
	# Ön yüz alt kenarında sıcak LED şerit (tezgâh "havada" durur gibi)
	var led := StandardMaterial3D.new()
	led.albedo_color = Color(1.0, 0.8, 0.5)
	led.emission_enabled = true
	led.emission = Color(1.0, 0.72, 0.4)
	led.emission_energy_multiplier = 2.5
	MeshKit.box(self, Vector3(w - 0.04, 0.008, 0.008), Vector3(cx, kick + 0.004, front.z + 0.02), led)


## Kasiyerin durduğu yerde yorgunluk önleyici kauçuk paspas
func _mat(pos: Vector3) -> void:
	var n := _node(pos)
	MeshKit.box(n, Vector3(1.1, 0.012, 0.6), Vector3(0, 0.006, 0), MeshKit.shader_mat("res://shaders/wire_net.gdshader", {}) if false else MeshKit.mat(Color(0.08, 0.08, 0.085), 0.92))
	MeshKit.box(n, Vector3(1.04, 0.0125, 0.54), Vector3(0, 0.0065, 0), MeshKit.mat(Color(0.12, 0.12, 0.13), 0.85))


## Yerde sıra bekleme çizgisi ve yazısı (müşteri tarafı)
func _queue_line(pos: Vector3) -> void:
	var n := _node(pos)
	var tape := MeshKit.mat(Color(0.95, 0.72, 0.12), 0.5)
	for i in 8:
		MeshKit.box(n, Vector3(0.12, 0.002, 0.05), Vector3(-0.49 + i * 0.14, 0.002, 0), tape)
	var l := _label(n, "LÜTFEN BURADA BEKLEYİNİZ", Vector3(0, 0.003, 0.12), 60, Color(0.95, 0.72, 0.12), 0.0011)
	l.rotation_degrees.x = -90
	l.rotation_degrees.y = 180
