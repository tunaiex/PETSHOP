class_name TirnakOyunu
extends Control
## Tırnak kesme mini oyunu (bakım istasyonu).
## Ekranda yakın çekim bir köpek patisi var. Bir tırnağa tıklayınca kamera o tırnağa yaklaşır.
## Fareyi tırnak boyunca gezdirince kesim halkası oraya gelir, tıklayınca o noktadan kesilir.
## Tırnağın içinde canlı damar var: açık renkli tırnakta pembe olarak görünür; siyah tırnakta
## görünmez, kesitin ortasında koyu nokta belirince durmak gerekir. Damar kesilirse kanar:
## pudra basmadan bitiremezsin. Acele edersen köpek huzursuzlanır ve ayağını çeker.
## Kullanılan Godot sayfaları:
##  https://docs.godotengine.org/en/stable/classes/class_subviewportcontainer.html
##  https://docs.godotengine.org/en/stable/classes/class_camera3d.html (unproject_position)
##  https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html

signal finished(result: Dictionary)

const PATI := "res://assets/models/bakim/pati.glb"
const META := "res://assets/models/bakim/pati_tirnak.json"
const FUR_SHADER := preload("res://shaders/kurk_kabuk.gdshader")
const STRAND_SHADER := preload("res://shaders/kurk_tel.gdshader")
const PAD_SHADER := preload("res://shaders/pati_yastik.gdshader")
const NAIL_SHADER := preload("res://shaders/tirnak.gdshader")
const PAD_TEX := "res://assets/models/bakim/yastik_normal.png"
const FUR_TEX := preload("res://assets/models/bakim/kurk_ornek.jpg")  ## kullanıcının gönderdiği tüy fotoğrafı

## Köpekler: tüy renkleri, tırnak koyuluğu (her tırnak için), sakinlik (1 uysal, 0 huysuz)
const DOGS := {
	"altin": {"ad": "Altın (Golden Retriever)", "root": Color(0.60, 0.36, 0.13), "tip": Color(0.94, 0.73, 0.43),
		"under": Color(0.88, 0.71, 0.46),
		"skin": Color(0.55, 0.42, 0.36), "len": 0.024, "dark": [0.0, 0.0, 0.0, 0.0, 0.0], "sakin": 1.0, "pink": 0.0, "patch": 0.0, "foto": 0.0, "var": 0.0},
	"kara": {"ad": "Kara (Labrador)", "root": Color(0.035, 0.032, 0.03), "tip": Color(0.13, 0.115, 0.10),
		"skin": Color(0.12, 0.10, 0.10), "len": 0.0068, "dark": [1.0, 1.0, 1.0, 1.0, 1.0], "sakin": 0.8, "pink": 0.0, "patch": 0.0},
	"pamuk": {"ad": "Pamuk (Jack Russell)", "root": Color(0.80, 0.78, 0.72), "tip": Color(0.97, 0.96, 0.92),
		"skin": Color(0.78, 0.60, 0.56), "len": 0.0075, "dark": [0.0, 1.0, 0.0, 0.0, 1.0], "sakin": 0.55, "pink": 0.8, "patch": 0.55},
}
## Tüy yükü grafik kalitesine göre (GameSettings.quality: 0 düşük .. 3 ultra); zayıf telefonda hafif
const SHELLS_BY_Q := [14, 24, 40, 40]
const STRANDS_BY_Q := [7000, 22000, 30000, 36000]
var SHELLS := 40
var STRANDS := 36000
const CLUMPS := 1600     ## tellerin toplandığı tutam sayısı   ## üst kat tek tek tel sayısı
const COMB := Vector3(0.0, -1.0, 0.55)  ## tüyün yattığı yön (model uzayı)
const GOOD_MIN := 0.03     ## damarın ucundan sonra ideal bölge (t cinsinden)
const GOOD_MAX := 0.16
const OK_MAX := 0.28

var dog_key: String = "altin"
var dog: Dictionary = {}
var calm: float = 1.0
var treats: int = 3
var _vp: SubViewport
var _cam: Camera3D
var _paw: Node3D
var _root3d: Node3D
var _nails: Array = []        ## {mi, mat, meta, cut, bleed, powder, done}
var _sel: int = -1
var _guide: MeshInstance3D
var _guide_t: float = -1.0
var _orbit := Vector2(0.55, 0.30)   ## yaw, pitch
var _dist: float = 0.19
var _target := Vector3(0, 0.03, 0.012)
var _cam_goal := {"yaw": 0.55, "pitch": 0.30, "dist": 0.19, "target": Vector3(0, 0.035, 0.012)}
var _dragging := false
var _drag_moved := 0.0
var _last_cut_ms: int = -10000
var _jerk: float = 0.0
var _hud: Dictionary = {}
var _msg_time: float = 0.0
var _done := false
var _click: AudioStreamWAV
var _player: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func setup(key: String = "altin") -> void:
	dog_key = key if DOGS.has(key) else "altin"
	dog = DOGS[dog_key]
	calm = float(dog.sakin)


func _ready() -> void:
	if _vp != null:
		return   # testte elle çağrılmış olabilir
	var q: int = clampi(int(GameSettings.quality), 0, 3)
	SHELLS = SHELLS_BY_Q[q]
	STRANDS = STRANDS_BY_Q[q]
	if dog.is_empty():
		setup(dog_key)
	_rng.randomize()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var vc := SubViewportContainer.new()
	vc.stretch = true
	vc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vc)
	_vp = SubViewport.new()
	_vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][clampi(int(GameSettings.quality), 0, 3)]
	_vp.own_world_3d = true
	vc.add_child(_vp)
	_build_world()
	_build_hud()
	_click = _make_click()
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_say("Bir tırnağa tıkla. Sürükleyerek patiyi çevir, tekerlekle yakınlaş.")


# ------------------------------------------------------------------ 3B sahne
func _build_world() -> void:
	_root3d = Node3D.new()
	_vp.add_child(_root3d)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.20, 0.24, 0.27)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.72)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	_root3d.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.25
	key.light_color = Color(1.0, 0.96, 0.9)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 1.0
	key.rotation_degrees = Vector3(-52, 38, 0)
	_root3d.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_energy = 0.7
	rim.light_color = Color(0.75, 0.85, 1.0)
	rim.rotation_degrees = Vector3(-20, 200, 0)
	_root3d.add_child(rim)
	# bakımcının lambası: önden ve alttan yumuşak dolgu ışığı (parmak altları kapkara kalmasın)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.45
	fill.light_color = Color(1.0, 0.95, 0.88)
	fill.rotation_degrees = Vector3(18, 15, 0)
	_root3d.add_child(fill)
	# bakım masası: kaymaz kauçuk paspas
	var table := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.2, 1.2)
	table.mesh = pm
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.10, 0.16, 0.18)
	tm.roughness = 0.95
	table.material_override = tm
	table.position.y = -0.0008
	_root3d.add_child(table)

	_cam = Camera3D.new()
	_cam.fov = 38.0
	_cam.near = 0.005
	_cam.far = 10.0
	_root3d.add_child(_cam)

	_paw = (load(PATI) as PackedScene).instantiate()
	_root3d.add_child(_paw)
	var meta: Array = JSON.parse_string(FileAccess.get_file_as_string(META)).get("tirnaklar", [])
	var pad_tex: Texture2D = load(PAD_TEX)
	for mi in _find_meshes(_paw):
		var nm: String = mi.name
		if nm.begins_with("pati_govde"):
			_dress_fur(mi)
		elif nm.begins_with("pati_yastik"):
			var m := ShaderMaterial.new()
			m.shader = PAD_SHADER
			m.set_shader_parameter("bump_tex", pad_tex)
			m.set_shader_parameter("height_tex", pad_tex)
			m.set_shader_parameter("pink_amount", float(dog.pink))
			mi.material_override = m
		elif nm.begins_with("damar_"):
			mi.visible = false   # damar, tırnak shader'ında hesaplanıyor
	for i in meta.size():
		var md: Dictionary = meta[i]
		var mi := _paw.find_child(String(md.ad), true, false) as MeshInstance3D
		if mi == null:
			continue
		var m := ShaderMaterial.new()
		m.shader = NAIL_SHADER
		for k in ["L", "R", "phi0", "w0", "tq"]:
			m.set_shader_parameter(k, float(md[k]))
		m.set_shader_parameter("dark", float(dog.dark[i]))
		mi.material_override = m
		_nails.append({"mi": mi, "mat": m, "meta": md, "cut": 1.0, "bleed": 0.0, "powder": false, "done": false})
	# kesim halkası
	_guide = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.5
	tor.outer_radius = 0.56
	tor.rings = 24
	tor.ring_segments = 6
	_guide.mesh = tor
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(1, 1, 1, 0.85)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.no_depth_test = true
	_guide.material_override = gm
	_guide.visible = false
	_root3d.add_child(_guide)
	_apply_cam(true)


func _find_meshes(n: Node) -> Array:
	var out: Array = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_find_meshes(c))
	return out


func _dress_fur(mi: MeshInstance3D) -> void:
	## Aynı ağı SHELLS kez çiz: her kopya bir tüy katmanı. Malzemeler katmana göre farklı.
	var base := _fur_mat(0.0)
	mi.material_override = base
	for i in range(1, SHELLS + 1):
		var s := MeshInstance3D.new()
		s.mesh = mi.mesh
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if i > 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		s.material_override = _fur_mat(float(i) / SHELLS)
		mi.add_child(s)
	var hair := MeshInstance3D.new()
	hair.mesh = _build_strands(mi.mesh)
	hair.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var hm := ShaderMaterial.new()
	hm.shader = STRAND_SHADER
	hm.set_shader_parameter("root_color", dog.root)
	hm.set_shader_parameter("tip_color", dog.tip)
	hm.set_shader_parameter("strand_tex", FUR_TEX)
	hm.set_shader_parameter("tex_mix", float(dog.get("foto", 0.0)))
	hm.set_shader_parameter("tex_var", float(dog.get("var", 0.6)))
	hair.material_override = hm
	mi.add_child(hair)


func _build_strands(src: Mesh) -> ArrayMesh:
	## Gövde yüzeyinden, tüy maskesine ve üçgen alanına göre rastgele kök noktaları seçip her köke
	## 4 parçalı ince bir şerit (tel) ekler. Tel önce yüzeyden kalkar, sonra tarama yönüne yatar.
	var a: Array = src.surface_get_arrays(0)
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var C: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var tri := I.size() / 3
	var cum := PackedFloat32Array()
	cum.resize(tri)
	var total := 0.0
	for k in tri:
		var i0 := I[k * 3]
		var i1 := I[k * 3 + 1]
		var i2 := I[k * 3 + 2]
		var m := (C[i0].r + C[i1].r + C[i2].r) / 3.0 if C.size() > 0 else 1.0
		total += (V[i1] - V[i0]).cross(V[i2] - V[i0]).length() * 0.5 * maxf(m - 0.08, 0.0)
		cum[k] = total
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var seg := 6
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var puv := PackedVector2Array()
	var pc := PackedColorArray()
	var idx := PackedInt32Array()
	var flen: float = float(dog.len)
	# Tutamlar: önce tutam kökleri seçilir; her tel en yakın tutama doğru toplanır, ucu tutamın
	# ucuna yaklaşır. Aynı tutamdaki teller birlikte dalgalanır -> gerçek tüy kilitleri.
	var clumps: Array = []
	var grid := {}
	const CELL := 0.004
	for c in CLUMPS:
		var smp := _sample_surface(V, N, C, I, cum, total, rng)
		var key := Vector3i((smp[0] / CELL).floor())
		if not grid.has(key):
			grid[key] = []
		grid[key].append(clumps.size())
		clumps.append({"p": smp[0], "phase": rng.randf() * TAU, "sway": rng.randf_range(-0.45, 0.45), "wave": rng.randf_range(0.04, 0.12)})
	for s in STRANDS:
		var smp := _sample_surface(V, N, C, I, cum, total, rng)
		var p: Vector3 = smp[0]
		var n: Vector3 = smp[1]
		var m: float = smp[2]
		var cl: Dictionary = {}
		var bd := 1e9
		var kc := Vector3i((p / CELL).floor())
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					for ci in grid.get(kc + Vector3i(dx, dy, dz), []):
						var dd: float = (clumps[ci].p - p).length_squared()
						if dd < bd:
							bd = dd
							cl = clumps[ci]
		var to_clump: Vector3 = (cl.p - p) if not cl.is_empty() else Vector3.ZERO
		var sway: float = cl.get("sway", 0.0)
		var phase: float = cl.get("phase", 0.0)
		var wave: float = cl.get("wave", 0.06)
		var ct := COMB - n * COMB.dot(n)
		ct = ct.normalized() if ct.length() > 0.01 else Vector3(0, -1, 0)
		var side := n.cross(ct).normalized()
		var lat := side * (sway + rng.randf_range(-0.12, 0.12))
		var d0 := (n * rng.randf_range(0.22, 0.55) + ct).normalized()
		var L := flen * m * rng.randf_range(0.6, 1.35)
		var id := rng.randf()
		var thick := rng.randf_range(0.7, 1.3)
		if rng.randf() < 0.04:
			L *= 1.4   # ara sıra uzun, kaba kılavuz tel
			thick *= 1.3
		var base := pv.size()
		var prev := p
		for j in seg + 1:
			var t := float(j) / seg
			var bend := (ct - d0 + lat) * 0.45 * t * t
			var q := p + (d0 * t + bend) * L
			q += to_clump * 0.75 * pow(t, 1.4)                      # tutama toplan
			q += side * sin(t * PI * 1.6 + phase) * wave * L * t    # hafif dalga
			q.y = maxf(q.y, 0.0006 + t * 0.0008)  # masaya girmesin, üstünde kıvrılsın
			var tan := (q - prev).normalized() if j > 0 else d0
			prev = q
			for sd in [-1.0, 1.0]:
				pv.append(q)
				pn.append(tan)
				puv.append(Vector2(sd, t))
				pc.append(Color(id, thick, 0, 1))
		# ilk köşe çiftinin yönünü ikinci noktaya göre düzelt
		pn[base] = (pv[base + 2] - pv[base]).normalized()
		pn[base + 1] = pn[base]
		for j in seg:
			var b := base + j * 2
			idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_NORMAL] = pn
	arr[Mesh.ARRAY_TEX_UV] = puv
	arr[Mesh.ARRAY_COLOR] = pc
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


func _sample_surface(V: PackedVector3Array, N: PackedVector3Array, C: PackedColorArray, I: PackedInt32Array,
		cum: PackedFloat32Array, total: float, rng: RandomNumberGenerator) -> Array:
	## alan ve tüy maskesine göre yüzeyde rastgele nokta: [konum, normal, maske]
	var tri := I.size() / 3
	var k := mini(cum.bsearch(rng.randf() * total), tri - 1)
	var i0 := I[k * 3]
	var i1 := I[k * 3 + 1]
	var i2 := I[k * 3 + 2]
	var u := rng.randf()
	var v := rng.randf()
	if u + v > 1.0:
		u = 1.0 - u
		v = 1.0 - v
	var w := 1.0 - u - v
	return [V[i0] * w + V[i1] * u + V[i2] * v, (N[i0] * w + N[i1] * u + N[i2] * v).normalized(),
		C[i0].r * w + C[i1].r * u + C[i2].r * v]


func _fur_mat(layer: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FUR_SHADER
	m.set_shader_parameter("layer", layer)
	m.set_shader_parameter("fur_len", float(dog.len) * 0.6)  # alt tüy: kısa ve yoğun
	m.set_shader_parameter("root_color", dog.root)
	m.set_shader_parameter("tip_color", dog.get("under", dog.tip))
	m.set_shader_parameter("skin_color", dog.skin)
	m.set_shader_parameter("tex_var", float(dog.get("var", 0.6)))
	m.set_shader_parameter("patch_amount", float(dog.patch))
	m.set_shader_parameter("patch_color", Color(0.62, 0.38, 0.18))
	m.set_shader_parameter("strand_tex", FUR_TEX)
	m.set_shader_parameter("tex_mix", float(dog.get("foto", 0.0)))
	m.render_priority = int(layer * SHELLS)
	return m


# ------------------------------------------------------------------ tırnak geometrisi
func _curve_local(md: Dictionary, t: float) -> Array:
	## [nokta, teğet, sırt yönü] tırnağın kendi yerel uzayında (Godot ekseni)
	var R: float = md.R
	var p0: float = md.phi0
	var phi: float = p0 + t * float(md.L) / R
	var p := Vector3(0, R * (cos(phi) - cos(p0)), R * (sin(phi) - sin(p0)))
	return [p, Vector3(0, -sin(phi), cos(phi)), Vector3(0, cos(phi), sin(phi))]


func _nail_point(i: int, t: float) -> Array:
	var mi: MeshInstance3D = _nails[i].mi
	var c := _curve_local(_nails[i].meta, t)
	var gt := mi.global_transform
	return [gt * c[0], (gt.basis * c[1]).normalized(), (gt.basis * c[2]).normalized()]


func _width(md: Dictionary, t: float) -> float:
	return float(md.w0) * pow(maxf(1.0 - t, 0.0), 0.45) + 0.0021


# ------------------------------------------------------------------ kamera
func _apply_cam(snap: bool = false) -> void:
	var w := 1.0 if snap else 0.18
	_orbit.x = lerp_angle(_orbit.x, float(_cam_goal.yaw), w)
	_orbit.y = lerpf(_orbit.y, float(_cam_goal.pitch), w)
	_dist = lerpf(_dist, float(_cam_goal.dist), w)
	_target = _target.lerp(_cam_goal.target, w)
	var dir := Vector3(sin(_orbit.x) * cos(_orbit.y), sin(_orbit.y), cos(_orbit.x) * cos(_orbit.y))
	var shake := Vector3.ZERO
	if _jerk > 0.0:
		shake = Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0) * _jerk * 0.006
	_cam.look_at_from_position(_target + dir * _dist + shake, _target + shake * 0.5, Vector3.UP)


func _focus(i: int) -> void:
	_sel = i
	for k in _nails.size():
		_nails[k].mat.set_shader_parameter("highlight", 1.0 if k == i else 0.0)
	if i < 0:
		_cam_goal = {"yaw": 0.55, "pitch": 0.30, "dist": 0.19, "target": Vector3(0, 0.035, 0.012)}
		_guide.visible = false
		_say("Bir tırnağa tıkla.")
		return
	var mid: Array = _nail_point(i, 0.55)
	var side: Vector3 = (_nails[i].mi.global_transform.basis.x).normalized()
	var p: Vector3 = mid[0]
	# dış parmaklar yandan, orta parmaklar önden-çapraz görünür
	var sgn := signf(p.x) if absf(p.x) > 0.004 else 1.0
	var v := (side * sgn * 0.75 + Vector3(0, 0.15, 1.0) * 0.65).normalized()
	if i == 4:
		v = (Vector3(1, 0.1, 0.25)).normalized()
	_cam_goal = {"yaw": atan2(v.x, v.z), "pitch": asin(v.y), "dist": 0.085, "target": p}
	var dark: float = dog.dark[i]
	if dark > 0.5:
		_say("Siyah tırnak: damar görünmüyor. Ucundan azar azar kes, kesitte koyu nokta görünce dur.")
	else:
		_say("Açık tırnak: pembe kısım damar. Pembenin birkaç milim önünden kes.")


# ------------------------------------------------------------------ giriş
func _gui_input(ev: InputEvent) -> void:
	if _done:
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_cam_goal.dist = maxf(0.05, float(_cam_goal.dist) * 0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_cam_goal.dist = minf(0.4, float(_cam_goal.dist) * 1.1)
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_focus(-1)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_moved = 0.0
			else:
				_dragging = false
				if _drag_moved < 6.0:
					_click_at(mb.position)
		accept_event()
	elif ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		if _dragging and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_drag_moved += mm.relative.length()
			if _drag_moved >= 6.0:
				_cam_goal.yaw = float(_cam_goal.yaw) - mm.relative.x * 0.008
				_cam_goal.pitch = clampf(float(_cam_goal.pitch) + mm.relative.y * 0.006, -0.9, 1.2)
		_update_guide(mm.position)


func _unhandled_key_input(ev: InputEvent) -> void:
	if _done or not (ev is InputEventKey) or not ev.pressed:
		return
	match (ev as InputEventKey).keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			_focus(int((ev as InputEventKey).keycode - KEY_1))
		KEY_ESCAPE:
			_focus(-1)
		KEY_T:
			give_treat()
		KEY_P:
			apply_powder()


func _to_vp(pos: Vector2) -> Vector2:
	return pos * Vector2(_vp.size) / size


func _click_at(pos: Vector2) -> void:
	var vp := _to_vp(pos)
	if _sel >= 0:
		_update_guide(pos)   # dokunmatikte fare gezdirme yok: dokunulan noktayı kesim yeri yap
	if _sel >= 0 and _guide_t >= 0.0:
		cut(_sel, _guide_t)
		return
	var best := -1
	var bd := 70.0 * float(_vp.size.y) / 720.0
	for i in _nails.size():
		for t in [0.4, 0.6, 0.8]:
			var sp := _cam.unproject_position(_nail_point(i, minf(t, _nails[i].cut))[0])
			var d := sp.distance_to(vp)
			if d < bd:
				bd = d
				best = i
	if best >= 0:
		_focus(best)


func _update_guide(pos: Vector2) -> void:
	_guide_t = -1.0
	if _sel < 0:
		_guide.visible = false
		return
	var n: Dictionary = _nails[_sel]
	var vp := _to_vp(pos)
	var best := 1e9
	var bt := -1.0
	var lo := 0.22
	var hi: float = float(n.cut) - 0.015
	var steps := 70
	for k in steps + 1:
		var t := lerpf(lo, hi, float(k) / steps)
		var d := _cam.unproject_position(_nail_point(_sel, t)[0]).distance_to(vp)
		if d < best:
			best = d
			bt = t
	if hi <= lo or best > 90.0 * float(_vp.size.y) / 720.0:
		_guide.visible = false
		return
	_guide_t = bt
	var np: Array = _nail_point(_sel, bt)
	var w := _width(n.meta, bt)
	var tan: Vector3 = np[1]
	var up: Vector3 = np[2]
	var b := Basis(up.cross(tan).normalized(), tan, up)   # torus Y ekseni = tırnak yönü
	_guide.global_transform = Transform3D(b.scaled(Vector3(w * 1.05, w * 0.5, w * 1.4)), np[0])
	_guide.visible = true


# ------------------------------------------------------------------ eylemler
func cut(i: int, t: float) -> void:
	var n: Dictionary = _nails[i]
	if t >= float(n.cut) - 0.01:
		return
	var now := Time.get_ticks_msec()
	var hasty := now - _last_cut_ms < 900
	_last_cut_ms = now
	# huzursuz köpek ayağını çeker: kesim köke doğru kayar
	var jerk_chance := pow(1.0 - calm, 2.0) * 0.7
	if _rng.randf() < jerk_chance:
		t = maxf(0.2, t - _rng.randf_range(0.03, 0.12))
		_jerk = 1.0
		_sfx("kopek_hirlama", -8.0)
		_say("Köpek ayağını çekti! Önce sakinleştir (T: ödül maması).", Color(1, 0.6, 0.4))
	var old: float = n.cut
	n.cut = t
	n.mat.set_shader_parameter("cut_t", t)
	_spawn_piece(i, t, old)
	_play_click()
	calm = clampf(calm - 0.05 - (0.10 if hasty else 0.0), 0.0, 1.0)
	var tq: float = n.meta.tq
	if t < tq and float(n.bleed) <= 0.0:
		n.bleed = 1.0
		n.mat.set_shader_parameter("bleeding", 1.0)
		if is_inside_tree():
			var fx := KanamaEfekti.new()
			_root3d.add_child(fx)
			fx.setup(func(): return _nail_point(i, float(n.cut)))
			n.fx = fx
		calm = clampf(calm - 0.35, 0.0, 1.0)
		_jerk = 1.3
		_sfx("kopek_sizlanma", -2.0)
		_say("Damar kesildi, kanıyor! Hemen pudra bas (P).", Color(1, 0.35, 0.35))
	elif t < tq + GOOD_MAX:
		n.done = true
		if _jerk <= 0.0:
			_say("Tamam, bu tırnak oldu. Daha fazla kesme.", Color(0.6, 1, 0.6))
	elif t < tq + OK_MAX:
		n.done = true
		if _jerk <= 0.0:
			_say("Kabul edilir, ama biraz daha kısaltabilirsin.")
	_refresh_hud()


func give_treat() -> void:
	if treats <= 0:
		_say("Ödül maması kalmadı.")
		return
	treats -= 1
	calm = clampf(calm + 0.32, 0.0, 1.0)
	_sfx("kopek_mama", -6.0)
	_say("Hav! Ödülü yedi, sakinleşti.", Color(0.7, 1, 0.7))
	_refresh_hud()


func apply_powder() -> void:
	var any := false
	for n in _nails:
		if float(n.bleed) > 0.0 and not n.powder:
			n.powder = true
			n.mat.set_shader_parameter("powder", 1.0)
			if n.has("fx"):
				n.fx.stop()
			any = true
	if any:
		_say("Pudra bastın, kanama durdu.", Color(0.9, 0.9, 0.6))
	else:
		_say("Kanayan tırnak yok.")
	_refresh_hud()


func finish() -> void:
	if _done:
		return
	for n in _nails:
		if float(n.bleed) > 0.0 and not n.powder:
			_say("Kanayan tırnak var! Önce pudra bas (P).", Color(1, 0.4, 0.4))
			return
	_done = true
	var res := score()
	_say("Bitti! Puan: %d / 100" % int(res.puan), Color(0.7, 1, 0.7))
	finished.emit(res)


func score() -> Dictionary:
	## Her tırnak 20 puan. İdeal bölge tam puan, uzun kalan az, kanayan sıfır. Sakinlik bonusu.
	var total := 0.0
	var notes: Array = []
	for i in _nails.size():
		var n: Dictionary = _nails[i]
		var d: float = float(n.cut) - float(n.meta.tq)
		var p := 0.0
		if float(n.bleed) > 0.0:
			p = 0.0
			notes.append("%d: damar kesildi" % (i + 1))
		elif d <= GOOD_MAX and d >= GOOD_MIN:
			p = 20.0
		elif d < GOOD_MIN:
			p = 15.0   # çok yakın ama kanamadı
		elif d <= OK_MAX:
			p = 12.0
		elif float(n.cut) < 0.99:
			p = 5.0
			notes.append("%d: hâlâ uzun" % (i + 1))
		else:
			notes.append("%d: hiç kesilmedi" % (i + 1))
		total += p
	total = total * (0.85 + 0.15 * calm)
	return {"puan": int(round(total)), "sakinlik": calm, "notlar": notes, "kopek": dog_key}


# ------------------------------------------------------------------ efektler
func _spawn_piece(i: int, t: float, old: float) -> void:
	if not is_inside_tree():
		return
	var n: Dictionary = _nails[i]
	var src: MeshInstance3D = n.mi
	var piece := MeshInstance3D.new()
	piece.mesh = src.mesh
	var m: ShaderMaterial = n.mat.duplicate()
	m.set_shader_parameter("is_piece", 1.0)
	m.set_shader_parameter("keep_min", t)
	m.set_shader_parameter("cut_t", old)
	m.set_shader_parameter("highlight", 0.0)
	piece.material_override = m
	_root3d.add_child(piece)
	piece.global_transform = src.global_transform
	var start := piece.global_position
	var tip: Vector3 = _nail_point(i, (t + old) * 0.5)[0]
	var tw := create_tween().set_parallel(true)
	var fall := Vector3(_rng.randf_range(-0.02, 0.02), -tip.y - 0.002, _rng.randf_range(0.0, 0.03))
	tw.tween_property(piece, "global_position", start + fall, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(piece, "rotation", piece.rotation + Vector3(_rng.randf_range(-2, 2), _rng.randf_range(-3, 3), _rng.randf_range(-2, 2)), 0.45)
	tw.chain().tween_interval(2.5)
	tw.chain().tween_callback(piece.queue_free)


func _process(delta: float) -> void:
	_apply_cam()
	_jerk = maxf(0.0, _jerk - delta * 2.5)
	if not _done and Time.get_ticks_msec() - _last_cut_ms > 2500:
		calm = clampf(calm + delta * 0.012, 0.0, float(dog.get("sakin", 1.0)))
	if _msg_time > 0.0:
		_msg_time -= delta
	_hud.calm.value = calm * 100.0
	_hud.calm.modulate = Color(1, 0.4, 0.35).lerp(Color(0.5, 1, 0.55), calm)


func _sfx(name: String, db: float) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx and sfx.has_method("play"):
		sfx.play(name, db)


func _make_click() -> AudioStreamWAV:
	## "çıt" sesi: çok kısa, keskin bir tık ve arkasından kuru bir kırılma
	var rate := 22050
	var n := int(rate * 0.09)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var prev := 0.0
	for k in n:
		var t := float(k) / rate
		var env := exp(-t * 90.0) + 0.35 * exp(-maxf(t - 0.012, 0.0) * 140.0) * float(t > 0.012)
		var white := rng.randf_range(-1.0, 1.0)
		var hp := white - prev * 0.6
		prev = white
		var v := clampf((hp * 0.7 + sin(t * 2.0 * PI * 3200.0) * 0.3) * env, -1.0, 1.0)
		data.encode_s16(k * 2, int(v * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


func _play_click() -> void:
	if not _player.is_inside_tree():
		return
	_player.stream = _click
	_player.pitch_scale = _rng.randf_range(0.92, 1.1)
	_player.play()


# ------------------------------------------------------------------ arayüz
func _build_hud() -> void:
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.09, 0.72)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	top.add_theme_stylebox_override("panel", sb)
	add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	top.add_child(row)
	var title := Label.new()
	title.text = "Tırnak kesimi — %s" % String(dog.ad)
	title.add_theme_font_size_override("font_size", 22)
	row.add_child(title)
	var cl := Label.new()
	cl.text = "Sakinlik"
	row.add_child(cl)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(180, 22)
	bar.show_percentage = false
	row.add_child(bar)
	_hud.calm = bar
	var nails := Label.new()
	nails.add_theme_font_size_override("font_size", 20)
	row.add_child(nails)
	_hud.nails = nails
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp)
	_hud.treat = _button(row, "", give_treat)
	_button(row, "Pudra (P)", apply_powder)
	_button(row, "Bitir", finish)

	var msg := Label.new()
	msg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	msg.offset_top = -64
	msg.offset_bottom = -20
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg.add_theme_font_size_override("font_size", 22)
	msg.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	msg.add_theme_constant_override("outline_size", 6)
	msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(msg)
	_hud.msg = msg
	_refresh_hud()


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _refresh_hud() -> void:
	var s := ""
	for i in _nails.size():
		var n: Dictionary = _nails[i]
		var mark := "○"
		if float(n.bleed) > 0.0:
			mark = "✚" if n.powder else "●"
		elif n.done:
			mark = "✔"
		s += "%d%s  " % [i + 1, mark]
	_hud.nails.text = s
	_hud.treat.text = "Ödül (T) ×%d" % treats


func _say(text: String, col: Color = Color(1, 1, 1)) -> void:
	if _hud.has("msg"):
		_hud.msg.text = text
		_hud.msg.add_theme_color_override("font_color", col)
		_msg_time = 4.0
