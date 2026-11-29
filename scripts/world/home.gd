class_name Home
extends Node3D
## Oyuncunun evi: dükkândan uzakta küçük bir yatak odası. Akşam arabayla gelinir,
## yatağa uzanınca gün biter; sabah alarmla uyanılır ve arabayla dükkâna dönülür.
## Mobilyalar Blender'da yapıldı: tools/blender/ev_mobilya.py -> assets/models/home/ev_mobilya.glb
## Işık dokümanı: https://docs.godotengine.org/en/stable/tutorials/3d/lights_and_shadows.html

const POS := Vector3(400, 0, 0)     ## dünyada evin yeri (dükkândan uzak)
const W := 4.4                      ## oda genişliği (x)
const D := 4.8                      ## oda derinliği (z)
const H := 2.7
const MODEL := "res://assets/models/home/ev_mobilya.glb"
const SPAWN := Vector3(0.6, 0.05, 1.7)   ## kapının önü (yerel)

const SKY_SHADER := """
shader_type spatial;
render_mode unshaded;
// Pencereden görünen gökyüzü ve karşı apartmanlar: gece lacivert + yanan pencereler, sabah sıcak gök
uniform float morning = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	vec3 night = mix(vec3(0.02, 0.03, 0.07), vec3(0.06, 0.08, 0.16), uv.y);
	vec3 day = mix(vec3(1.0, 0.72, 0.45), vec3(0.55, 0.72, 0.95), smoothstep(0.0, 0.9, 1.0 - uv.y));
	vec3 col = mix(night, day, morning);
	// karşı binaların silueti
	float bx = floor(uv.x * 7.0);
	float top = 0.35 + hash(vec2(bx, 3.0)) * 0.35;
	if (1.0 - uv.y < top) {
		vec3 b = mix(vec3(0.015, 0.018, 0.03), vec3(0.55, 0.5, 0.48), morning);
		vec2 cell = floor(vec2(uv.x * 42.0, (1.0 - uv.y) * 30.0));
		float lit = step(0.62, hash(cell)) * (1.0 - morning);
		vec2 f = fract(vec2(uv.x * 42.0, (1.0 - uv.y) * 30.0));
		float win = step(0.25, f.x) * step(f.x, 0.75) * step(0.3, f.y) * step(f.y, 0.8);
		col = b + win * lit * vec3(1.0, 0.78, 0.45) * 0.9 + win * morning * vec3(0.12, 0.14, 0.16);
	}
	ALBEDO = col;
}
"""

var _sky_mat: ShaderMaterial
var _lamps: Array = []       ## OmniLight3D
var _sun: SpotLight3D
var _ceiling: OmniLight3D
var _bed_target: Interactable
var on_sleep: Callable       ## evening_drive bağlar


func _ready() -> void:
	position = POS
	_build_room()
	_furnish()
	set_morning(false)


# ------------------------------------------------------------------ Oda

func _tex_mat(albedo: String, normal: String, uv: Vector3, tint := Color.WHITE, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists(albedo):
		m.albedo_texture = load(albedo)
	if normal != "" and ResourceLoader.exists(normal):
		m.normal_enabled = true
		m.normal_texture = load(normal)
	m.albedo_color = tint
	m.roughness = rough
	m.uv1_scale = uv
	m.uv1_triplanar = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _slab(size: Vector3, pos: Vector3, mat: Material, collide := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		sb.position = pos
		add_child(sb)
	return mi


func _build_room() -> void:
	var parquet := _tex_mat("res://assets/textures/ahsap_lambri_color.jpg", "res://assets/textures/ahsap_lambri_normal.png",
		Vector3(1.4, 1.4, 1.4), Color(0.78, 0.62, 0.48), 0.55)
	var plaster := _tex_mat("res://assets/textures/plaster_color.jpg", "res://assets/textures/plaster_normal.png",
		Vector3(0.6, 0.6, 0.6), Color(0.86, 0.8, 0.72), 0.9)
	var accent := _tex_mat("res://assets/textures/plaster_color.jpg", "res://assets/textures/plaster_normal.png",
		Vector3(0.6, 0.6, 0.6), Color(0.33, 0.42, 0.44), 0.9)
	var ceiling := StandardMaterial3D.new()
	ceiling.albedo_color = Color(0.92, 0.91, 0.88)
	var skirting := StandardMaterial3D.new()
	skirting.albedo_color = Color(0.94, 0.93, 0.9)
	skirting.roughness = 0.4
	var t := 0.2
	_slab(Vector3(W + 2 * t, t, D + 2 * t), Vector3(0, -t / 2, 0), parquet)
	_slab(Vector3(W + 2 * t, t, D + 2 * t), Vector3(0, H + t / 2, 0), ceiling)
	# Arka duvar (yatak başı, koyu yeşil vurgu), ön duvar (kapı), sağ duvar (gardırop)
	_slab(Vector3(W, H, t), Vector3(0, H / 2, -D / 2 - t / 2), accent)
	_slab(Vector3(W, H, t), Vector3(0, H / 2, D / 2 + t / 2), plaster)
	_slab(Vector3(t, H, D), Vector3(W / 2 + t / 2, H / 2, 0), plaster)
	# Sol duvar: pencere boşluğu (z 0.3 ± 0.7, y 0.9 .. 2.3)
	var x := -W / 2 - t / 2
	var wz0 := 0.3 - 0.7
	var wz1 := 0.3 + 0.7
	_slab(Vector3(t, H, wz0 + D / 2), Vector3(x, H / 2, (-D / 2 + wz0) / 2), plaster)
	_slab(Vector3(t, H, D / 2 - wz1), Vector3(x, H / 2, (wz1 + D / 2) / 2), plaster)
	_slab(Vector3(t, 0.9, 1.4), Vector3(x, 0.45, 0.3), plaster)
	_slab(Vector3(t, H - 2.3, 1.4), Vector3(x, (H + 2.3) / 2, 0.3), plaster)
	# Cam (görünmez çarpışma + hafif yansıma) ve dışarıdaki gökyüzü
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.8, 0.9, 1.0, 0.08)
	glass.roughness = 0.02
	glass.metallic_specular = 1.0
	_slab(Vector3(0.02, 1.4, 1.4), Vector3(x, 1.6, 0.3), glass)
	_sky_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SKY_SHADER
	_sky_mat.shader = sh
	var sky := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(6.0, 4.0)
	sky.mesh = q
	sky.material_override = _sky_mat
	sky.position = Vector3(-W / 2 - 1.8, 1.7, 0.3)
	sky.rotation.y = PI / 2
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	# Süpürgelikler
	_slab(Vector3(W, 0.08, 0.015), Vector3(0, 0.04, -D / 2 + 0.008), skirting, false)
	_slab(Vector3(W, 0.08, 0.015), Vector3(0, 0.04, D / 2 - 0.008), skirting, false)
	_slab(Vector3(0.015, 0.08, D), Vector3(W / 2 - 0.008, 0.04, 0), skirting, false)
	_slab(Vector3(0.015, 0.08, D), Vector3(-W / 2 + 0.008, 0.04, 0), skirting, false)
	# Kapı (ön duvar, sağda): ahşap kanat, pervaz ve pirinç kol
	var door := _tex_mat("res://assets/models/store/magaza_wood_walnut.jpg", "", Vector3(1, 1, 1), Color(0.85, 0.8, 0.75), 0.5)
	_slab(Vector3(0.9, 2.05, 0.04), Vector3(1.3, 1.025, D / 2 - 0.02), door, false)
	_slab(Vector3(1.04, 0.07, 0.03), Vector3(1.3, 2.085, D / 2 - 0.03), skirting, false)
	for sx in [-1, 1]:
		_slab(Vector3(0.07, 2.12, 0.03), Vector3(1.3 + sx * 0.485, 1.06, D / 2 - 0.03), skirting, false)
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.78, 0.6, 0.32)
	brass.metallic = 1.0
	brass.roughness = 0.3
	_slab(Vector3(0.12, 0.02, 0.05), Vector3(0.95, 1.0, D / 2 - 0.06), brass, false)
	# Tablolar: ön duvarda ve yatak üstünde, basit çerçeve + renkli soyut iç
	_frame(Vector3(0, 1.75, -D / 2 + 0.02), Vector2(1.0, 0.6), 0.0, Color(0.85, 0.55, 0.35))
	_frame(Vector3(-0.8, 1.5, D / 2 - 0.02), Vector2(0.5, 0.7), PI, Color(0.3, 0.5, 0.6))
	# Işıklar: iki abajur (sıcak), tavan lambası, sabah pencereden giren güneş
	for sx in [-1, 1]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.42)
		l.light_energy = 1.1
		l.omni_range = 3.6
		l.omni_attenuation = 1.4
		l.shadow_enabled = sx < 0
		l.position = Vector3(sx * 1.15, 0.95, -D / 2 + 0.3)
		add_child(l)
		_lamps.append(l)
	_ceiling = OmniLight3D.new()
	_ceiling.light_color = Color(1.0, 0.95, 0.88)
	_ceiling.omni_range = 5.0
	_ceiling.light_energy = 0.35
	_ceiling.position = Vector3(0, H - 0.3, 0)
	add_child(_ceiling)
	_sun = SpotLight3D.new()
	_sun.light_color = Color(1.0, 0.82, 0.6)
	_sun.light_energy = 6.0
	_sun.spot_range = 9.0
	_sun.spot_angle = 28.0
	_sun.shadow_enabled = true
	_sun.position = Vector3(-W / 2 - 2.5, 3.2, 1.2)
	add_child(_sun)


func _frame(pos: Vector3, size: Vector2, rot: float, col: Color) -> void:
	var fr := StandardMaterial3D.new()
	fr.albedo_color = Color(0.12, 0.1, 0.09)
	fr.roughness = 0.5
	var mi := _slab(Vector3(size.x + 0.06, size.y + 0.06, 0.03), pos, fr, false)
	mi.rotation.y = rot
	var art := StandardMaterial3D.new()
	var g := Gradient.new()
	g.set_color(0, col)
	g.set_color(1, col.lerp(Color(0.95, 0.92, 0.85), 0.7))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.3, 0.7)
	gt.fill_to = Vector2(1.0, 0.0)
	art.albedo_texture = gt
	art.roughness = 0.8
	var inner := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	inner.mesh = q
	inner.material_override = art
	inner.position = pos + Vector3(0, 0, 0.017 if rot == 0.0 else -0.017)
	inner.rotation.y = rot
	add_child(inner)


# ------------------------------------------------------------------ Mobilya

func _furnish() -> void:
	if not ResourceLoader.exists(MODEL):
		return
	var src: Node3D = (load(MODEL) as PackedScene).instantiate()
	var parts := {}
	for c in src.get_children():
		parts[String(c.name)] = c
	var place := func(name: String, pos: Vector3, rot_deg: float) -> Node3D:
		if not parts.has(name):
			return null
		var n: Node3D = (parts[name] as Node3D).duplicate()
		n.position = pos
		n.rotation = Vector3(0, deg_to_rad(rot_deg), 0)
		add_child(n)
		return n
	var bed_z := -D / 2 + 1.1
	place.call("yatak", Vector3(0, 0, bed_z), 0.0)
	for sx in [-1, 1]:
		place.call("komodin", Vector3(sx * 1.15, 0, -D / 2 + 0.25), 0.0)
		place.call("abajur", Vector3(sx * 1.15, 0.55, -D / 2 + 0.25), 0.0)
	place.call("gardirop", Vector3(W / 2 - 0.32, 0, 0.6), -90.0)
	place.call("pencere", Vector3(-W / 2 + 0.02, 0.9, 0.3), 90.0)
	place.call("perde", Vector3(-W / 2 + 0.14, 0, 0.3), 90.0)
	place.call("hali", Vector3(0, 0, 0.35), 0.0)
	src.queue_free()
	# Çarpışmalar: yatak, komodinler, gardırop
	_collider(Vector3(1.7, 0.6, 2.15), Vector3(0, 0.3, bed_z))
	for sx in [-1, 1]:
		_collider(Vector3(0.5, 0.6, 0.4), Vector3(sx * 1.15, 0.3, -D / 2 + 0.25))
	_collider(Vector3(0.6, 2.1, 1.2), Vector3(W / 2 - 0.32, 1.05, 0.6))
	# Yatağa uzan
	_bed_target = Interactable.create(self, Vector3(1.8, 0.9, 2.2), Vector3(0, 0.55, bed_z),
		func(): return "Yatağa uzan • Uyu" if visible and on_sleep.is_valid() else "",
		func(_a): _sleep_pressed())


func _sleep_pressed() -> void:
	if on_sleep.is_valid():
		on_sleep.call()


func _collider(size: Vector3, pos: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	sb.position = pos
	add_child(sb)


## Gece: abajurlar yanık, pencere karanlık. Sabah: güneş pencereden girer, lambalar söner.
func set_morning(on: bool) -> void:
	_sky_mat.set_shader_parameter("morning", 1.0 if on else 0.0)
	for l in _lamps:
		(l as OmniLight3D).visible = not on
	_ceiling.light_energy = 0.15 if on else 0.35
	_sun.visible = on
	if is_inside_tree():
		_sun.look_at(global_position + Vector3(0.4, 0.4, -0.6))


## Yatakta yatan bakış noktası (dünya koordinatında): göz yastıkta, tavana bakar
func bed_eye() -> Vector3:
	return global_position + Vector3(0.38, 0.85, -D / 2 + 0.45)


func spawn_point() -> Vector3:
	return global_position + SPAWN
