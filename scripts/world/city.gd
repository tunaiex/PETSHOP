class_name City
extends Node3D
## Dükkânın çevresi: iki yanda bitişik apartmanlar, karşı kaldırımda bir sıra apartman,
## uzayan yol ve kaldırım, ağaçlar, sokak lambaları ve park etmiş arabalar.
## Apartmanlar Blender'da üretildi: tools/blender/apartman.py -> assets/models/city/apartman/
## Gece pencerelerin bir kısmı yanar (WINDOW_SHADER), tabelalar parlar.

const APT := "res://assets/models/city/apartman/apartman_%s.glb"
const WIDTH := {"a": 10.0, "b": 8.0, "c": 12.0, "d": 9.0}
const DEPTH := 9.0
const FRONT_Z := 4.8          ## dükkân cephesi
const FAR_Z := 21.2           ## karşı sıranın cephesi
## Kullanıcının "Simple Storefront Interiors" paketi (tools/blender/dukkan_icleri.py): vitrin arkası iç mekânlar
const INTERIORS := "res://assets/models/city/dukkan_ici/dukkan_icleri.glb"
const GOOD_INTERIORS := ["ic_03", "ic_04", "ic_05", "ic_06", "ic_07", "ic_08", "ic_09", "ic_12", "ic_13", "ic_15", "ic_16", "ic_17", "ic_18"]
const TREE := "res://assets/models/store/bina/tree_garden.glb"
const LAMP := "res://assets/models/store/bina/street_lamp.glb"
const CAR := "res://assets/models/store/bina/car_hatchback.glb"

const SHOP_SHADER := """
shader_type spatial;
// Komşu dükkân vitrini (sahte iç mekân): arkada raf sıraları, sıcak tavan ışığı, cam yansıması.
// Gündüz (open=1) aydınlık ve dolu; gece kapalı (karanlık).
uniform float open = 1.0;
uniform float night = 0.0;
varying vec3 wpos;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float x = wpos.x;
	float y = wpos.y;
	float shop = floor(x / 3.2);
	float seed = hash(vec2(shop, 7.0));
	vec3 wall = mix(vec3(0.82, 0.78, 0.7), vec3(0.75, 0.82, 0.8), step(0.5, seed));
	// raflar: yatay bantlar, üstlerinde renkli ürün lekeleri
	float sx = fract(x / 3.2);
	// derinlik hissi: vitrinin kenarları ve altı daha karanlık (iç mekânın gölgesi)
	float depth = smoothstep(0.0, 0.18, sx) * smoothstep(1.0, 0.82, sx) * smoothstep(0.1, 0.9, y);
	// arka duvarda raflar: dikmeler ve kat bantları
	float shelf = step(0.93, fract(y * 2.2)) * step(0.45, y) * step(y, 2.25);
	float upright = step(0.96, fract(x * 1.1));
	vec2 cell = floor(vec2(x * 14.0, y * 2.2));
	float inside = fract(x * 14.0);
	vec3 goods = mix(vec3(0.55), vec3(hash(cell), hash(cell + 3.1), hash(cell + 7.7)), 0.45);
	float has = step(0.3, hash(cell + 11.0)) * step(0.2, inside) * step(inside, 0.85) * step(0.5, y) * step(y, 2.2)
		* step(fract(y * 2.2), 0.7);
	vec3 col = mix(wall * 0.75, goods, has * 0.9);
	col = mix(col, vec3(0.25, 0.22, 0.2), max(shelf, upright * step(0.45, y)));
	// tezgâh (önde, alçak)
	col = mix(col, vec3(0.22, 0.18, 0.15), step(y, 1.0) * step(0.15, sx) * step(sx, 0.55));
	col *= (0.45 + 0.55 * depth) * (0.85 + 0.3 * smoothstep(1.2, 2.6, y)) * vec3(1.06, 1.0, 0.9);
	vec3 lit = col * mix(1.0, 1.25, night);
	EMISSION = lit * 0.35 * open;
	vec3 closed = vec3(0.03, 0.035, 0.04);
	vec3 c = mix(closed, lit, open);
	// cam yansıması (fresnel)
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// cam: gökyüzü ve karşı binaların yansıması
	float refl = 0.12 + fr * 0.4 + 0.08 * smoothstep(2.0, 2.8, y);
	vec3 sky = mix(vec3(0.55, 0.62, 0.7), vec3(0.08, 0.09, 0.12), night);
	ALBEDO = mix(c, sky, refl);
	ROUGHNESS = 0.05;
	SPECULAR = 0.9;
}
"""

const SHUTTER_SHADER := """
shader_type spatial;
// Kepenk: kapalıyken görünür (gece), açıkken toplanmış (kaybolur)
uniform float closed = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (closed < 0.5) { discard; }
	float slat = 0.5 + 0.5 * sin(wpos.y * 70.0);
	ALBEDO = vec3(0.55, 0.56, 0.57) * (0.85 + 0.15 * slat);
	METALLIC = 0.8;
	ROUGHNESS = 0.45;
}
"""

const WINDOW_SHADER := """
shader_type spatial;
// Apartman pencereleri: gündüz gök yansıması, gece rastgele odalar sarı ışıkla yanar
uniform float night = 0.0;
varying vec3 wpos;
float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 cell = floor(wpos / vec3(1.4, 2.9, 1.4));
	float h = hash(cell);
	float lit = step(0.55, h) * night;
	vec3 room = mix(vec3(1.0, 0.72, 0.42), vec3(0.75, 0.85, 1.0), step(0.85, h));
	ALBEDO = mix(vec3(0.1, 0.12, 0.14), room * 0.25, lit);
	ROUGHNESS = 0.06;
	METALLIC = 0.4;
	SPECULAR = 0.8;
	EMISSION = room * lit * (0.8 + 0.6 * hash(cell + 3.1));
}
"""

var _win_mat: ShaderMaterial
var _shop_mat: ShaderMaterial      ## komşu dükkân vitrini: gündüz aydınlık iç mekân
var _shutter_mat: ShaderMaterial   ## kepenk: sadece kapalıyken (gece) görünür
var _signs: Array = []        ## StandardMaterial3D
var _lamps: Array = []        ## [OmniLight3D, StandardMaterial3D or null]
var _plaster: Dictionary = {}
var _interiors: Dictionary = {}    ## ad -> Node3D şablonu
var _ic_i := 0
var _glass_mat: StandardMaterial3D
var _sign_i: int = 0
## Komşu dükkânların tabelaları (Türk mahallesi esnafı)
const SHOP_NAMES := ["FIRIN", "ECZANE", "BAKKAL", "KUAFÖR", "BÜFE", "KIRTASİYE", "MANAV", "TERZİ", "ÇİÇEKÇİ", "KASAP",
	"TEKNOLOJİ", "OPTİK", "KURUYEMİŞ", "PASTANE", "EMLAK", "KAFE"]


func build() -> void:
	_win_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WINDOW_SHADER
	_win_mat.shader = sh
	_shop_mat = ShaderMaterial.new()
	var sh2 := Shader.new()
	sh2.code = SHOP_SHADER
	_shop_mat.shader = sh2
	_shutter_mat = ShaderMaterial.new()
	var sh3 := Shader.new()
	sh3.code = SHUTTER_SHADER
	_shutter_mat.shader = sh3
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.albedo_color = Color(0.7, 0.78, 0.82, 0.18)
	_glass_mat.roughness = 0.03
	_glass_mat.metallic_specular = 1.0
	if ResourceLoader.exists(INTERIORS):
		var src: Node3D = (load(INTERIORS) as PackedScene).instantiate()
		for c in src.get_children():
			_interiors[String(c.name)] = c
		add_child(src)
		src.visible = false
	_ground()
	# Dükkânın iki yanı (cephe dükkânla aynı hizada)
	var x := -7.45
	for k in ["b", "a", "d", "c"]:
		_apt(k, Vector3(x - WIDTH[k] / 2.0, 0, FRONT_Z - DEPTH / 2.0), 0.0)
		x -= WIDTH[k] + 0.15
	x = 7.45
	for k in ["c", "a", "b", "d"]:
		_apt(k, Vector3(x + WIDTH[k] / 2.0, 0, FRONT_Z - DEPTH / 2.0), 0.0)
		x += WIDTH[k] + 0.15
	# Karşı sıra (yola bakar)
	x = -44.0
	var seq := ["d", "a", "c", "b", "a", "d", "b", "c", "a"]
	var i := 0
	while x < 44.0:
		var k: String = seq[i % seq.size()]
		_apt(k, Vector3(x + WIDTH[k] / 2.0, 0, FAR_Z + DEPTH / 2.0), PI)
		x += WIDTH[k] + 0.15
		i += 1
	# Sokağın iki ucu: yola dik apartmanlar görüşü kapatsın (boşluğa bakılmasın)
	for sx in [-1.0, 1.0]:
		var z := -3.0
		for k in ["a", "d", "b", "c"]:
			_apt(k, Vector3(sx * (50.0 + DEPTH / 2.0), 0, z + WIDTH[k] / 2.0), -sx * PI * 0.5)
			z += WIDTH[k] + 0.15
	_street_props()
	Game.time_changed.connect(func(_m): update_night())
	update_night()


func _apt(kind: String, pos: Vector3, rot: float) -> void:
	var path := APT % kind
	if not ResourceLoader.exists(path):
		return
	var n: Node3D = (load(path) as PackedScene).instantiate()
	n.position = pos
	n.rotation.y = rot
	add_child(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		for s in m.get_surface_override_material_count():
			var mat := m.mesh.surface_get_material(s) as StandardMaterial3D
			if mat == null:
				continue
			var nm := mat.resource_name
			if nm.begins_with("Pencere"):
				m.set_surface_override_material(s, _win_mat)
			elif nm.begins_with("Vitrin"):
				m.set_surface_override_material(s, _glass_mat if not _interiors.is_empty() else _shop_mat)
			elif nm.begins_with("Kepenk"):
				m.set_surface_override_material(s, _shutter_mat)
			elif nm.begins_with("Siva"):
				m.set_surface_override_material(s, _plaster_for(mat.albedo_color))
			elif nm.begins_with("Tabela"):
				var t := mat.duplicate() as StandardMaterial3D
				t.emission_enabled = true
				t.emission = mat.albedo_color
				t.emission_energy_multiplier = 0.0
				m.set_surface_override_material(s, t)
				_signs.append(t)
	# Zemin kattaki dükkân tabelaları (Blender'daki tabela kutularının önü)
	var nshop: int = max(1, int(WIDTH[kind] / 5.0))
	var sw: float = WIDTH[kind] / nshop
	for i in nshop:
		var l := Label3D.new()
		l.text = SHOP_NAMES[_sign_i % SHOP_NAMES.size()]
		_sign_i += 1
		l.font_size = 96
		l.pixel_size = 0.0045
		l.outline_size = 0
		l.modulate = Color(1, 1, 1)
		l.double_sided = false
		l.position = Vector3(-WIDTH[kind] / 2.0 + sw * (i + 0.5), 3.0, DEPTH / 2.0 + 0.215)
		n.add_child(l)
		# Vitrinin arkasına gerçek iç mekân (zemin katı içi boş apartman modeli)
		if not _interiors.is_empty():
			var key: String = GOOD_INTERIORS[_ic_i % GOOD_INTERIORS.size()]
			_ic_i += 1
			var tpl: Node3D = _interiors.get(key)
			if tpl:
				var ic: Node3D = tpl.duplicate()
				ic.visible = true
				var bb: AABB = (ic as MeshInstance3D).get_aabb() if ic is MeshInstance3D else MeshKit.model_aabb(ic)
				var ww: float = sw - 0.82
				ic.scale = Vector3(ww / max(bb.size.x, 0.01), 2.45 / max(bb.size.y, 0.01), min(2.55 / max(bb.size.z, 0.01), 1.4))
				ic.position = Vector3(-WIDTH[kind] / 2.0 + sw * (i + 0.5), 0.07, DEPTH / 2.0 - 0.06)
				n.add_child(ic)
	# Arka cephe çarpışması yok (oyuncu oraya gitmez); ön cepheye ince duvar
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(WIDTH[kind], 4.0, DEPTH)
	cs.shape = bx
	sb.add_child(cs)
	sb.position = pos + Vector3(0, 2.0, 0)
	add_child(sb)


## Sıva: renkli, dünya koordinatlı (triplanar) sıva dokusu
func _plaster_for(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if _plaster.has(key):
		return _plaster[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/plaster_color.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/plaster_normal.png")
	m.normal_scale = 1.2
	m.albedo_color = col
	m.roughness = 0.92
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.35, 0.35, 0.35)
	_plaster[key] = m
	return m


func _slab(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _ground() -> void:
	var asphalt := Shop.pbr("asphalt")
	var paving := Shop.pbr("paver")
	# Yol: dükkân önündeki otoparkın iki yanına uzar
	for sx in [-1, 1]:
		_slab(Vector3(34, 0.05, 10.0), Vector3(sx * 29.0, -0.035, 13.4), asphalt)
		# Dükkânın iki yanındaki kaldırım
		_slab(Vector3(34, 0.14, 3.6), Vector3(sx * 27.8, 0.0, 6.6), paving)
	# Karşı kaldırım (bordürlü)
	_slab(Vector3(92, 0.14, 2.8), Vector3(0, 0.0, 19.8), paving)
	var curb := StandardMaterial3D.new()
	curb.albedo_color = Color(0.62, 0.62, 0.6)
	curb.roughness = 0.8
	_slab(Vector3(92, 0.16, 0.18), Vector3(0, 0.0, 18.45), curb)
	# Şerit çizgileri (kesikli, beyaz)
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.9, 0.9, 0.86)
	paint.roughness = 0.7
	var x := -44.0
	while x < 44.0:
		_slab(Vector3(2.0, 0.012, 0.14), Vector3(x, -0.004, 15.9), paint)
		x += 4.5
	# Yaya geçidi (dükkân kapısının karşısında)
	for k in 7:
		_slab(Vector3(0.5, 0.012, 4.6), Vector3(9.2 + k * 0.9, -0.004, 15.95), paint)


func _street_props() -> void:
	var tree: PackedScene = load(TREE) if ResourceLoader.exists(TREE) else null
	var lamp: PackedScene = load(LAMP) if ResourceLoader.exists(LAMP) else null
	var car: PackedScene = load(CAR) if ResourceLoader.exists(CAR) else null
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var x := -40.0
	var i := 0
	while x < 41.0:
		if tree and abs(x - 9.2) > 3.5:
			var t: Node3D = tree.instantiate()
			t.position = Vector3(x + rng.randf_range(-0.4, 0.4), 0.07, 19.6)
			t.rotation.y = rng.randf() * TAU
			t.scale = Vector3.ONE * rng.randf_range(0.85, 1.15)
			add_child(t)
		if lamp and i % 2 == 1:
			_lamp(lamp, Vector3(x + 3.5, 0.07, 18.9), PI)
			if abs(x) > 14.0:
				_lamp(lamp, Vector3(x + 3.5, 0.07, 7.4), 0.0)
		x += 7.0
		i += 1
	# Park etmiş arabalar (karşı kaldırım boyunca)
	if car and not ResourceLoader.exists("res://assets/models/araclar/araclar.json"):   # yeni paket varsa Traffic park ettirir
		for cx in [-30.0, -17.5, -6.0, 22.0, 34.5]:
			var c: Node3D = car.instantiate()
			c.position = Vector3(cx, 0, 17.3)
			c.rotation.y = PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5
			add_child(c)
			CarPaint.apply(c, CarPaint.random_color(rng))


func _lamp(scene: PackedScene, pos: Vector3, rot: float) -> void:
	var n: Node3D = scene.instantiate()
	n.position = pos
	n.rotation.y = rot
	add_child(n)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.5)
	l.light_energy = 1.4
	l.omni_range = 9.0
	l.position = pos + Vector3(0, 4.6, 0)
	l.visible = false
	add_child(l)
	_lamps.append(l)


func update_night() -> void:
	var m: float = Game.minute
	var night: float = smoothstep(17.5 * 60.0, 20.0 * 60.0, m)
	_win_mat.set_shader_parameter("night", night)
	# Esnaf 08:30-20:30 açık
	var open: bool = m >= 8.5 * 60.0 and m < 20.5 * 60.0
	_shop_mat.set_shader_parameter("open", 1.0 if open else 0.0)
	_shop_mat.set_shader_parameter("night", night)
	_shutter_mat.set_shader_parameter("closed", 0.0 if open else 1.0)
	for t in _signs:
		(t as StandardMaterial3D).emission_energy_multiplier = 1.6 * night
	for l in _lamps:
		(l as OmniLight3D).visible = night > 0.4
