class_name Mishaps
extends Node3D
## Dükkânda arada çıkan küçük, komik olaylar. Oyuncu elle düzeltir; yayında "klip anı".
##  - Kaçan hamster: kafesten kaçar, dükkânda koşturur; yakalarsan itibar + XP, kaçırırsan şikâyet
##  - Çamurlu ayak izleri: yağmurlu günde müşteriler içeri çamur taşır; paspasla
##  - Dökülen mama: rafın önüne paket devrilir, gerçek mama taneleri ve kırıntı saçılır; süpür
##  - Taşan akvaryum: akvaryumun önünde parlak su birikintisi; paspasla
## Ayak izleri ve lekeler zemine yansıtılan Decal'lerdir (gerçek doku + normal, tools/doku_kir.py).
## Islak zemin silinince yanına "DİKKAT KAYGAN ZEMİN" tabelası konur.
## Pislik dururken itibar yavaşça düşer; görevli (bakımcı) varsa bir süre sonra kendisi temizler.
## Temizlik arabası alınmışsa temizlik iki kat itibar verir, görevli çok daha hızlı temizler.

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
const KIR := "res://assets/textures/kir/"
const KIBBLE := "res://assets/models/props/mama_taneleri.glb"
const SIGN := "res://assets/models/props/kaygan_zemin.glb"
const SPILL_FOODS := ["kopek_etli", "kedi_etli", "kopek_somonlu", "kedi_somonlu"]
var _kibble_meshes: Array = []   ## [Mesh, Material]


func setup(s: Shop) -> void:
	shop = s
	_rng.randomize()
	if ResourceLoader.exists(KIBBLE):
		var k: Node = (load(KIBBLE) as PackedScene).instantiate()
		for mi in k.find_children("*", "MeshInstance3D", true, false):
			var mat: StandardMaterial3D = (mi as MeshInstance3D).mesh.surface_get_material(0).duplicate()
			mat.vertex_color_use_as_albedo = true
			_kibble_meshes.append([(mi as MeshInstance3D).mesh, mat])
		k.free()


func _decal(parent: Node3D, tex: String, size: Vector2, pos: Vector3, yaw: float, tint: Color = Color.WHITE) -> Decal:
	var d := Decal.new()
	d.texture_albedo = load(KIR + tex + "_color.png")
	if ResourceLoader.exists(KIR + tex + "_normal.png"):
		d.texture_normal = load(KIR + tex + "_normal.png")
	d.size = Vector3(size.x, 0.3, size.y)
	d.modulate = tint
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	d.normal_fade = 0.5
	parent.add_child(d)
	d.global_position = pos + Vector3(0, 0.05, 0)
	d.rotation.y = yaw
	return d


func _has_cart() -> bool:
	return Game.has_furniture("temizlik_arabasi")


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
	if not shop.aquariums.is_empty() and not _messes.any(func(m): return m.kind == "puddle"):
		options.append("puddle")
	if options.is_empty() or _rng.randf() < 0.35 / mm:
		return
	_spawn_option(str(options[_rng.randi_range(0, options.size() - 1)]))
	# Kaos modunda olaylar üst üste biner
	if Game.mode == "kaos" and options.size() > 1 and _rng.randf() < 0.45:
		_spawn_option(str(options[_rng.randi_range(0, options.size() - 1)]))


func _spawn_option(o: String) -> void:
	if o == "hamster" and _hamster != null:
		return
	match o:
		"hamster":
			spawn_hamster()
		"mud":
			spawn_mud()
		"spill":
			spawn_spill()
		"puddle":
			spawn_puddle()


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
	AnimalLook.apply(m, cfg[0])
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
	var dir := (to - from)
	dir.y = 0.0
	var dist := dir.length()
	dir = dir.normalized()
	var yaw := atan2(dir.x, dir.z)
	var steps := int(clamp(dist / 0.34, 6, 22))
	for i in steps:
		var u := float(i) / float(steps - 1)
		var p := from.lerp(to, u)
		var right := Vector3(dir.z, 0, -dir.x)
		var left_foot := i % 2 == 0
		var side := right * (-0.1 if left_foot else 0.1) + right * _rng.randf_range(-0.02, 0.02)
		# İz giderek silikleşir (ayakkabıdaki çamur azalır)
		var a: float = lerp(1.0, 0.5, u) * _rng.randf_range(0.85, 1.0)
		_decal(root, "ayak_izi" if left_foot else "ayak_izi_sag", Vector2(0.13, 0.28), p + side, yaw + _rng.randf_range(-0.12, 0.12), Color(1, 1, 1, a))
	# Kapı önünde sıçramış çamur
	for i in 2:
		_decal(root, "camur_lekesi", Vector2(0.7, 0.6), from + Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.5, 0.1)), _rng.randf() * TAU, Color(1, 1, 1, 0.8))
	var mid := from.lerp(to, 0.5)
	var hit := Node3D.new()
	root.add_child(hit)
	hit.global_position = mid
	hit.rotation.y = yaw
	Interactable.create(hit, Vector3(1.0, 0.3, maxf(1.2, dist)), Vector3(0, 0.15, 0), func(): return "Çamurlu ayak izlerini paspasla", _clean.bind(root))
	_messes.append({"node": root, "kind": "mud", "age": 0.0, "wet": true})
	Game.notify.emit("Yağmur yüzünden müşteriler içeri çamur taşıdı. Paspasla temizle!", "warn")


## Taşan akvaryum: önünde parlak, yansımalı su birikintisi
func spawn_puddle() -> void:
	var at: Vector3 = _floor_point()
	if not shop.aquariums.is_empty():
		var aq: Node3D = shop.aquariums[_rng.randi_range(0, shop.aquariums.size() - 1)]
		var nav := NavigationServer3D.map_get_closest_point(shop.get_world_3d().navigation_map, aq.global_position + aq.global_transform.basis.z * 0.8)
		at = Vector3(nav.x, 0.0, nav.z)
	var root := Node3D.new()
	root.name = "SuBirikintisi"
	shop.add_child(root)
	root.global_position = at
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var sz := Vector2(_rng.randf_range(0.9, 1.4), _rng.randf_range(0.7, 1.1))
	pm.size = sz
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(KIR + "su_birikintisi_color.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.normal_enabled = true
	m.normal_texture = load(KIR + "su_birikintisi_normal.png")
	m.normal_scale = 0.4
	m.roughness = 0.0
	m.metallic = 0.0
	m.metallic_specular = 1.0
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.0
	m.refraction_enabled = false
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, 0.004, 0)
	mi.rotation.y = _rng.randf() * TAU
	root.add_child(mi)
	Interactable.create(root, Vector3(sz.x, 0.3, sz.y), Vector3(0, 0.15, 0), func(): return "Su birikintisini paspasla", _clean.bind(root))
	_messes.append({"node": root, "kind": "puddle", "age": 0.0, "wet": true})
	Sfx.play3d("su_sicrama", at + Vector3(0, 0.3, 0), -8.0)
	Game.notify.emit("Akvaryumdan su taştı, yerde gölcük var! Biri kaymadan paspasla.", "warn")


func spawn_spill() -> void:
	var sh: Node3D = shop.shelves[_rng.randi_range(0, shop.shelves.size() - 1)]
	var root := Node3D.new()
	root.name = "DokulenMama"
	shop.add_child(root)
	var front: Vector3 = sh.global_position + sh.global_transform.basis.z * 0.75
	var nav := NavigationServer3D.map_get_closest_point(shop.get_world_3d().navigation_map, front)
	root.global_position = Vector3(nav.x, 0.0, nav.z)
	var yaw := _rng.randf() * TAU
	# Kırıntı ve toz lekesi
	_decal(root, "mama_kirintisi", Vector2(0.9, 0.75), root.global_position, yaw)
	# Gerçek mama taneleri: üç şekil, rastgele dönük, renk tonları farklı; paketten dışarı yelpaze gibi saçılır
	var spread := Vector3(sin(yaw), 0, cos(yaw))
	for km in _kibble_meshes:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = km[0]
		mm.instance_count = 60
		for i in mm.instance_count:
			var along := absf(_rng.randfn(0.0, 0.18))
			var lat := _rng.randfn(0.0, 0.08 + along * 0.4)
			var p := spread * along + Vector3(spread.z, 0, -spread.x) * lat
			var b := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, _rng.randf_range(-0.3, 0.3))
			b = b.scaled(Vector3.ONE * _rng.randf_range(1.2, 1.7))
			mm.set_instance_transform(i, Transform3D(b, p + Vector3(0, 0.004, 0)))
			var tone := _rng.randf_range(0.8, 1.15)
			mm.set_instance_color(i, Color(tone, tone * _rng.randf_range(0.92, 1.0), tone * 0.95))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = km[1]
		root.add_child(mi)
	# Devrilmiş, ağzı açık mama paketi
	var pid: String = SPILL_FOODS[_rng.randi_range(0, SPILL_FOODS.size() - 1)]
	var bag := ProductDB.instance_fit(pid, 0.32)
	if bag:
		var holder := Node3D.new()
		root.add_child(holder)
		holder.add_child(bag)
		# Paket yan yatmış: önce yatır (z ekseni), sonra saçılma yönüne çevir
		holder.basis = Basis(Vector3.UP, yaw + PI * 0.5) * Basis(Vector3.BACK, PI * 0.5)
		var bb := MeshKit.model_aabb(bag)
		holder.position = -spread * 0.12 + Vector3(0, minf(bb.size.x, bb.size.z) * bag.scale.x * 0.5, 0)
	Interactable.create(root, Vector3(0.9, 0.35, 0.8), Vector3(0, 0.15, 0), func(): return "Dökülen mamayı süpür", _clean.bind(root))
	_messes.append({"node": root, "kind": "spill", "age": 0.0})
	Sfx.play3d("koli", root.global_position, -12.0, 1.3)
	Game.notify.emit("Bir müşteri mama paketini düşürdü, yere saçıldı. Süpür!", "warn")


const MOP := "res://assets/models/props/paspas.glb"
var _cleaning: Dictionary = {}     ## temizlenmekte olan pislik kökleri


## Paspas animasyonu: yere yatık flat mop pisliğin üstünde ileri geri 3 kez gider, sonra pislik kalkar
func _clean(p: Node, root: Node3D) -> void:
	if not is_instance_valid(root) or _cleaning.has(root.get_instance_id()):
		return
	if not ResourceLoader.exists(MOP) or not is_inside_tree():
		_finish_clean(p, root)
		return
	_cleaning[root.get_instance_id()] = true
	var mop: Node3D = (load(MOP) as PackedScene).instantiate()
	add_child(mop)
	var c: Vector3 = root.global_position
	var yaw := _rng.randf() * TAU
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	mop.global_position = c - fwd * 0.25
	# sap kullanıcıya doğru 55° eğik (başlık yerde düz)
	mop.rotation = Vector3(0, yaw, 0)
	mop.rotate_object_local(Vector3.RIGHT, deg_to_rad(-55))
	var tw := mop.create_tween()
	for i in 3:
		tw.tween_property(mop, "global_position", c + fwd * 0.3 + Vector3(sin(yaw + PI * 0.5), 0, cos(yaw + PI * 0.5)) * (i - 1) * 0.12, 0.22).set_trans(Tween.TRANS_SINE)
		tw.tween_property(mop, "global_position", c - fwd * 0.3, 0.22).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		mop.queue_free()
		_cleaning.erase(root.get_instance_id())
		_finish_clean(p, root))
	Sfx.play3d("su_sicrama", c + Vector3(0, 0.2, 0), -18.0, 1.5)
	# pislik silinirken yavaşça kaybolur
	for d in root.find_children("*", "Decal", true, false):
		d.create_tween().tween_property(d, "modulate:a", 0.0, 1.3)


func _finish_clean(_p: Node, root: Node3D) -> void:
	var wet := false
	for m in _messes.duplicate():
		if m.node == root:
			wet = bool(m.get("wet", false))
			_messes.erase(m)
	if is_instance_valid(root):
		if wet:
			_wet_sign(root.global_position)
		root.queue_free()
	Game.change_reputation(1.0 if _has_cart() else 0.5)
	Game.add_xp(10, "temizlik")
	Sfx.play("click")
	Game.notify.emit("Tertemiz! Müşteriler fark etti (+itibar).", "good")


## Silinen yer bir süre ıslak: "DİKKAT KAYGAN ZEMİN" tabelası
func _wet_sign(at: Vector3) -> void:
	if not ResourceLoader.exists(SIGN):
		return
	var sg: Node3D = (load(SIGN) as PackedScene).instantiate()
	shop.add_child(sg)
	sg.global_position = Vector3(at.x + 0.35, 0.0, at.z + 0.2)
	sg.rotation.y = _rng.randf_range(-0.6, 0.6)
	var wr: WeakRef = weakref(sg)
	get_tree().create_timer(25.0).timeout.connect(func():
		var n := wr.get_ref() as Node3D
		if n:
			n.queue_free())


func _tick_messes(delta: float) -> void:
	if _messes.is_empty():
		return
	var cleaner: bool = bool(Game.employees.get("bakimci", false))
	for m in _messes.duplicate():
		m.age = float(m.age) + delta
		if cleaner and float(m.age) > (18.0 if _has_cart() else 45.0) * (1.5 - Game.skill("bakimci", "temizlik")):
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
