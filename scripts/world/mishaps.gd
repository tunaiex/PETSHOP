class_name Mishaps
extends Node3D
## Dükkânda arada çıkan küçük, komik olaylar. Oyuncu elle düzeltir; yayında "klip anı".
##  - Kaçan hamster: kafesten kaçar, dükkânda koşturur; yakalarsan itibar + XP, kaçırırsan şikâyet
##  - Çamurlu ayak izleri: yağmurlu günde müşteriler içeri çamur taşır; paspasla
##  - Dökülen mama: rafın önüne mama saçılır; süpür
## Pislik dururken itibar yavaşça düşer; görevli (bakımcı) varsa bir süre sonra kendisi temizler.

const HAMSTER_LEN := 0.15
const CHECK_EVERY := Vector2(70.0, 150.0)    ## olay denemesi aralığı (gerçek sn, dükkân açıkken)
const MESS_PENALTY_EVERY := 30.0

var shop: Shop
var _rng := RandomNumberGenerator.new()
var _t: float = 40.0
var _hamster: Node3D
var _ham_path: Array = []
var _ham_life: float = 0.0
var _ham_ap: AnimationPlayer
var _messes: Array = []        ## {"node", "kind", "age"}
var _penalty_t: float = 0.0
var _mud_mat: StandardMaterial3D
var _kibble_mat: StandardMaterial3D


func setup(s: Shop) -> void:
	shop = s
	_rng.randomize()
	_mud_mat = MeshKit.mat(Color(0.23, 0.15, 0.08, 0.78), 0.9)
	_mud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_kibble_mat = MeshKit.mat(Color(0.45, 0.27, 0.12), 0.7)


func _process(delta: float) -> void:
	if shop == null:
		return
	_tick_hamster(delta)
	_tick_messes(delta)
	if Game.phase != "open":
		return
	_t -= delta
	if _t > 0.0:
		return
	var mm: float = float(Game.mode_cfg().mishap)
	_t = _rng.randf_range(CHECK_EVERY.x, CHECK_EVERY.y) / mm
	var options: Array = []
	if _hamster == null and _has_hamster():
		options.append("hamster")
	if Game.weather == "yagmurlu" and not _messes.any(func(m): return m.kind == "mud"):
		options += ["mud", "mud"]
	if not shop.shelves.is_empty() and _messes.size() < 3:
		options.append("spill")
	if options.is_empty() or _rng.randf() < 0.35 / mm:
		return
	match str(options[_rng.randi_range(0, options.size() - 1)]):
		"hamster":
			spawn_hamster()
		"mud":
			spawn_mud()
		"spill":
			spawn_spill()


# ------------------------------------------------------------------ kaçan hamster

func _has_hamster() -> bool:
	for t in Game.tanks:
		if t.unlocked:
			for f in t.fish:
				if str(f.species) == "hamster":
					return true
	return false


func spawn_hamster() -> void:
	var cfg: Array = FishDB.LAND_MODELS.get("hamster", [])
	if cfg.is_empty() or not ResourceLoader.exists(cfg[0]):
		return
	_hamster = Node3D.new()
	_hamster.name = "KacanHamster"
	shop.add_child(_hamster)
	var m: Node3D = (load(cfg[0]) as PackedScene).instantiate()
	var box := MeshKit.model_aabb(m)
	var k: float = HAMSTER_LEN / maxf(maxf(box.size.x, box.size.z), 0.001)
	m.scale = Vector3.ONE * k
	m.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k
	var fwd: Vector3 = cfg[1]
	var holder := Node3D.new()
	holder.rotation.y = atan2(fwd.x, fwd.z) + PI     # baş -Z (ilerleme yönü)
	holder.add_child(m)
	_hamster.add_child(holder)
	for a in m.find_children("*", "AnimationPlayer", true, false):
		_ham_ap = a
		break
	if _ham_ap and _ham_ap.has_animation(cfg[2]):
		_ham_ap.get_animation(cfg[2]).loop_mode = Animation.LOOP_LINEAR
		_ham_ap.play(cfg[2])
		_ham_ap.speed_scale = 1.8
	_hamster.global_position = _floor_point()
	Interactable.create(_hamster, Vector3(0.55, 0.4, 0.55), Vector3(0, 0.15, 0), func(): return "Kaçan hamsteri yakala!", _catch_hamster)
	Shop.add_blob_shadow(_hamster, Vector2(0.12, 0.16), 0.4)
	_ham_life = 60.0
	Sfx.play3d("hamster_carki", _hamster.global_position, -10.0, 1.4)
	Game.notify.emit("Bir hamster kafesten kaçtı! Dükkânda koşturuyor, yakala!", "warn")


func _tick_hamster(delta: float) -> void:
	if _hamster == null:
		return
	_ham_life -= delta
	if _ham_life <= 0.0:
		Game.change_reputation(-2.0)
		Game.notify.emit("Hamster bir müşterinin ayağının dibinden geçti, çığlıklar... Sonunda kafesine kendi döndü. İtibar düştü.", "bad")
		_hamster.queue_free()
		_hamster = null
		return
	if _ham_path.is_empty():
		_ham_path = shop.path(_hamster.global_position, _floor_point())
		return
	var t: Vector3 = _ham_path[0]
	var to: Vector3 = t - _hamster.global_position
	to.y = 0.0
	var d := to.length()
	if d < 0.05:
		_ham_path.pop_front()
		return
	_hamster.global_position += to / d * minf(d, 0.9 * delta)
	_hamster.rotation.y = lerp_angle(_hamster.rotation.y, atan2(-to.x, -to.z), clampf(delta * 10.0, 0.0, 1.0))


func _catch_hamster(_p: Node) -> void:
	if _hamster == null:
		return
	_hamster.queue_free()
	_hamster = null
	_ham_path.clear()
	Game.change_reputation(1.0)
	Game.add_xp(25, "hamster")
	Sfx.play("good")
	Game.notify.emit("Yakaladın! Hamster kafesine döndü. Müşteriler alkışladı (+itibar).", "good")


# ------------------------------------------------------------------ çamur ve dökülen mama

func spawn_mud() -> void:
	var root := Node3D.new()
	root.name = "CamurIzleri"
	shop.add_child(root)
	var from: Vector3 = shop.entrance + Vector3(0, 0, 0.3)
	var to: Vector3 = _floor_point()
	var steps := 14
	for i in steps:
		var u := float(i) / float(steps - 1)
		var p := from.lerp(to, u)
		var dir := (to - from).normalized()
		var side := Vector3(-dir.z, 0, dir.x) * (0.09 if i % 2 == 0 else -0.09)
		var q := MeshInstance3D.new()
		var pm := CylinderMesh.new()     # oval ayakkabı izi: yassı silindir, boyuna uzatılmış
		pm.top_radius = 0.045
		pm.bottom_radius = 0.045
		pm.height = 0.002
		pm.radial_segments = 12
		q.mesh = pm
		q.scale = Vector3(1.0, 1.0, 2.3)
		q.material_override = _mud_mat
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(q)
		q.global_position = p + side + Vector3(0, 0.012, 0)
		q.rotation.y = atan2(dir.x, dir.z)
	var mid := from.lerp(to, 0.5)
	var hit := Node3D.new()
	root.add_child(hit)
	hit.global_position = mid
	Interactable.create(hit, Vector3(maxf(1.2, from.distance_to(to)), 0.3, 1.2), Vector3(0, 0.15, 0), func(): return "Çamurlu ayak izlerini paspasla", _clean.bind(root))
	_messes.append({"node": root, "kind": "mud", "age": 0.0})
	Game.notify.emit("Yağmur yüzünden müşteriler içeri çamur taşıdı. Paspasla temizle!", "warn")


func spawn_spill() -> void:
	var sh: Node3D = shop.shelves[_rng.randi_range(0, shop.shelves.size() - 1)]
	var root := Node3D.new()
	root.name = "DokulenMama"
	shop.add_child(root)
	var front: Vector3 = sh.global_position + sh.global_transform.basis.z * 0.75
	var nav := NavigationServer3D.map_get_closest_point(shop.get_world_3d().navigation_map, front)
	root.global_position = Vector3(nav.x, 0.0, nav.z)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var sm := SphereMesh.new()
	sm.radius = 0.011
	sm.height = 0.016
	sm.radial_segments = 6
	sm.rings = 3
	mm.mesh = sm
	mm.instance_count = 70
	for i in mm.instance_count:
		var a := _rng.randf() * TAU
		var r := sqrt(_rng.randf()) * 0.32
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(cos(a) * r, 0.008, sin(a) * r * 0.7)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _kibble_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	Interactable.create(root, Vector3(0.8, 0.3, 0.7), Vector3(0, 0.15, 0), func(): return "Dökülen mamayı süpür", _clean.bind(root))
	_messes.append({"node": root, "kind": "spill", "age": 0.0})
	Sfx.play3d("koli", root.global_position, -12.0, 1.3)
	Game.notify.emit("Bir müşteri mama paketini düşürdü, yere saçıldı. Süpür!", "warn")


func _clean(_p: Node, root: Node3D) -> void:
	for m in _messes.duplicate():
		if m.node == root:
			_messes.erase(m)
	if is_instance_valid(root):
		root.queue_free()
	Game.change_reputation(0.5)
	Game.add_xp(10, "temizlik")
	Sfx.play("click")
	Game.notify.emit("Tertemiz! Müşteriler fark etti (+itibar).", "good")


func _tick_messes(delta: float) -> void:
	if _messes.is_empty():
		return
	var cleaner: bool = bool(Game.employees.get("bakimci", false))
	for m in _messes.duplicate():
		m.age = float(m.age) + delta
		if cleaner and float(m.age) > 45.0:
			_messes.erase(m)
			if is_instance_valid(m.node):
				m.node.queue_free()
			Game.notify.emit("Görevli yerleri temizledi.", "info")
	if Game.phase != "open" or _messes.is_empty():
		return
	_penalty_t += delta
	if _penalty_t >= MESS_PENALTY_EVERY:
		_penalty_t = 0.0
		Game.change_reputation(-0.4 * _messes.size())


func _floor_point() -> Vector3:
	var r := Shop.ROOM
	var p := Vector3(_rng.randf_range(r.position.x + 0.8, r.end.x - 0.8), 0.0, _rng.randf_range(r.position.y + 0.8, r.end.y - 0.8))
	var q := NavigationServer3D.map_get_closest_point(shop.get_world_3d().navigation_map, p)
	return Vector3(q.x, 0.0, q.z)
