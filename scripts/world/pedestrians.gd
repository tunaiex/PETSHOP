class_name Pedestrians
extends Node3D
## Kaldırımlarda yürüyen mahalle sakinleri (Rocketbox karakterleri):
##  - Herkes kendi yönündeki şeritten yürür (karşıdan gelenle iç içe geçmez), öndekine yetişince yavaşlar.
##  - Bazıları komşu dükkâna girer, çıkınca elinde gerçek poşet olur (beyaz poşet, ekmekli kâğıt torba, bez çanta).
##  - Köpeğini gezdirenler (tasmalı), yaya geçidinden karşıya geçenler (arabalar durur).
##  - Kaldırımda yem arayan güvercinler: biri yaklaşınca havalanıp uçar, sonra geri gelir.
## Gece azalır. Telefon performansı için en fazla MAX kişi, uzakta animasyon yavaşlar.

const CHAR_DIR := "res://assets/models/characters/"
const MAX := 9
## kaldırım şeritleri: z, yön (her şerit tek yön: karşıdan gelenle çarpışmaz)
const WALKS := [[6.25, 1.0], [7.05, -1.0], [19.55, 1.0], [20.3, -1.0]]
const X_END := 47.0
const DOORS_FAR := 20.95          ## karşı sıranın vitrin çizgisi (z)
const DOORS_NEAR := 4.85
const CROSS_X := 11.9             ## yaya geçidinin ortası
const CROSS_NEAR := 7.6
const CROSS_FAR := 19.0
const BAG_HANDLE := 0.33
const DOGS := [["res://assets/models/animals/labrador.glb", 0.5, 0.49], ["res://assets/models/animals/kopek_corgi.glb", 1.0, 0.62]]
const Carry := preload("res://scripts/world/customer_shopping.gd")
const CounterSale := preload("res://scripts/world/counter_sale.gd")

var traffic: Traffic
var _rng := RandomNumberGenerator.new()
var _people: Array = []       ## kişi sözlükleri
var _spawn_t := 1.0
var _pool: Array = []
var _pigeons: Array = []      ## {node, wings, home, state, t, vel}
var _coo_t := 6.0
var _birds: Array = []


func _ready() -> void:
	_rng.randomize()
	for i in range(1, 11):
		for g in ["kadin", "erkek"]:
			var p := CHAR_DIR + "musteri_%s_%02d.glb" % [g, i]
			if ResourceLoader.exists(p):
				_pool.append(p)
	for i in 5:
		_spawn(true)
	for spot in [Vector3(-21.0, 0.07, 6.6), Vector3(26.0, 0.07, 19.9), Vector3(-6.0, 0.07, 19.8)]:
		_flock(spot, _rng.randi_range(4, 7))
	# Karşı kaldırımdaki ağaçlarda serçe cıvıltısı (gündüz; yakından duyulur)
	for x in [-12.0, 2.0, 16.0]:
		var tree_spot := Node3D.new()
		tree_spot.position = Vector3(x, 4.0, 19.6)
		add_child(tree_spot)
		var pl := Sfx.attach_loop(tree_spot, "kus_civilti", -20.0, 2.5)
		if pl:
			pl.max_distance = 22.0
			_birds.append(pl)


# ------------------------------------------------------------------ insanlar

func _spawn(anywhere: bool = false) -> void:
	if _pool.is_empty():
		return
	var li: int = _rng.randi_range(0, WALKS.size() - 1)
	var lane: Array = WALKS[li]
	var dir: float = float(lane[1])
	var x: float = _rng.randf_range(-X_END + 2.0, X_END - 2.0) if anywhere else (-X_END if dir > 0 else X_END)
	# giriş noktası dolu mu
	for o in _people:
		if int(o.lane) == li and absf((o.node as Node3D).position.x - x) < 2.5:
			return
	var n := Node3D.new()
	var m: Node3D = (load(_pool[_rng.randi_range(0, _pool.size() - 1)]) as PackedScene).instantiate()
	m.rotation.y = PI
	n.add_child(m)
	add_child(n)
	var ap := RocketboxAnim.setup(m, _rng)
	n.position = Vector3(x, 0.07, float(lane[0]) + _rng.randf_range(-0.12, 0.12))
	n.rotation.y = -PI * 0.5 if dir > 0 else PI * 0.5
	MeshKit.person_shadow(n)
	var sk: Skeleton3D = null
	for c in m.find_children("*", "Skeleton3D", true, false):
		sk = c
		break
	var p := {"node": n, "ap": ap, "sk": sk, "lane": li, "z": n.position.z, "dir": dir, "speed": _rng.randf_range(1.0, 1.35),
		"cur": 0.0, "state": "walk", "timer": _rng.randf_range(6.0, 25.0), "door_x": 0.0, "door_z": 0.0, "bag": null,
		"dog": null, "dog_ap": null, "leash": null, "cross": false}
	p.cur = p.speed
	var r := _rng.randf()
	if r < 0.22:
		_give_bag(p)
	elif r < 0.34 and not _has_dog_nearby():
		_give_dog(p)
	# Bazıları yaya geçidinden karşıya geçer
	p.cross = _rng.randf() < 0.3 and absf(x - CROSS_X) > 6.0
	_people.append(p)
	_play_walk(p)


func _has_dog_nearby() -> bool:
	var k := 0
	for o in _people:
		if o.dog != null:
			k += 1
	return k >= 2


func _play_walk(p: Dictionary) -> void:
	var ap: AnimationPlayer = p.ap
	if ap == null:
		return
	var want := "walk_poset" if p.bag != null and ap.has_animation("walk_poset") else "walk"
	if ap.has_animation(want) and ap.current_animation != want:
		ap.play(want, 0.3)
	# Adım boyu yürüme hızına uysun (kayma olmasın)
	ap.speed_scale = clampf(float(p.cur) / RocketboxAnim.WALK_SPEED, 0.4, 1.3)


## Komşu dükkândan çıkan kişinin elinde gerçek poşet
func _give_bag(p: Dictionary) -> void:
	if p.bag != null:
		return
	var holder := Node3D.new()
	var kind := _rng.randi_range(0, 2)
	match kind:
		0:
			holder.add_child(CounterSale.make_bag())
		1:
			_kraft_bag(holder, _rng.randf() < 0.6)
		_:
			Carry.build_tote(holder, _rng.randi_range(0, 4))
	add_child(holder)
	holder.top_level = true
	for c in holder.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.bag = holder
	(p.node as Node3D).tree_exiting.connect(holder.queue_free)


## Kraft kâğıt torba (fırın/manav): ağzı kıvrık, isteğe bağlı içinden ekmek uzanır
static func _kraft_bag(parent: Node3D, bread: bool) -> void:
	var kraft := MeshKit.mat(Color(0.62, 0.45, 0.27), 0.93)
	var w := 0.24
	var d := 0.14
	var h := 0.3
	for side in [-1.0, 1.0]:
		MeshKit.box(parent, Vector3(w, h, 0.006), Vector3(0, h * 0.5, side * d * 0.5), kraft)
		MeshKit.box(parent, Vector3(0.006, h, d), Vector3(side * w * 0.5, h * 0.5, 0), kraft)
		# kıvrılmış ağız
		MeshKit.box(parent, Vector3(w + 0.006, 0.025, 0.01), Vector3(0, h - 0.012, side * (d * 0.5 + 0.002)), MeshKit.mat(Color(0.56, 0.4, 0.23), 0.95))
		# ip saplar
		for x in [-0.05, 0.05]:
			MeshKit.box(parent, Vector3(0.008, 0.1, 0.008), Vector3(x, h + 0.04, side * d * 0.35), kraft)
		MeshKit.box(parent, Vector3(0.11, 0.008, 0.008), Vector3(0, h + 0.09, side * d * 0.35), kraft)
	if bread:
		var crust := MeshKit.mat(Color(0.78, 0.52, 0.24), 0.8)
		var loaf := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.04
		cm.height = 0.42
		loaf.mesh = cm
		loaf.material_override = crust
		loaf.position = Vector3(0.04, h + 0.02, 0)
		loaf.rotation_degrees = Vector3(0, 0, -18)
		parent.add_child(loaf)


## Köpeğini gezdiren: tasmalı köpek yanında yürür
func _give_dog(p: Dictionary) -> void:
	var spec: Array = DOGS[_rng.randi_range(0, DOGS.size() - 1)]
	if not ResourceLoader.exists(spec[0]):
		return
	var dog := Node3D.new()
	var m: Node3D = (load(spec[0]) as PackedScene).instantiate()
	AnimalLook.apply(m, spec[0])
	m.rotation.y = PI
	m.scale = Vector3.ONE * float(spec[1])
	dog.add_child(m)
	add_child(dog)
	MeshKit.blob_shadow(dog, Vector2(0.35, 0.8), 0.45, 0.7)
	var dap: AnimationPlayer = null
	for a in m.find_children("*", "AnimationPlayer", true, false):
		dap = a
		break
	if dap and dap.has_animation("Walk"):
		dap.get_animation("Walk").loop_mode = Animation.LOOP_LINEAR
		dap.play("Walk")
	var leash := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.005
	lm.bottom_radius = 0.005
	lm.height = 1.0
	lm.radial_segments = 5
	leash.mesh = lm
	leash.material_override = MeshKit.mat(Color(0.75, 0.12, 0.1), 0.6)
	leash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(leash)
	leash.top_level = true
	p.dog = dog
	p.dog_ap = dap
	p.dog_walk = float(spec[2])
	p.leash = leash
	p.speed = minf(float(p.speed), 1.05)
	var pn: Node3D = p.node
	dog.position = pn.position + Vector3(float(p.dir) * 0.9, 0, 0.35 if float(p.lane) < 2 else -0.35)
	pn.tree_exiting.connect(func():
		dog.queue_free()
		leash.queue_free())


func _hand(p: Dictionary, side: String, fallback: Vector3) -> Vector3:
	var sk: Skeleton3D = p.sk
	if is_instance_valid(sk):
		var b := sk.find_bone("Bip01 %s Finger2" % side)
		if b < 0:
			b = sk.find_bone("Bip01 %s Hand" % side)
		if b >= 0:
			return sk.global_transform * sk.get_bone_global_pose(b).origin
	return (p.node as Node3D).to_global(fallback)


func _tick_props(p: Dictionary, delta: float) -> void:
	var n: Node3D = p.node
	if p.bag != null and is_instance_valid(p.bag):
		var bag: Node3D = p.bag
		bag.visible = n.visible
		var at := _hand(p, "R", Vector3(0.3, 0.8, 0)) - Vector3.UP * BAG_HANDLE
		# vücudun içine girmesin: yana doğru en az 0.27 m
		var side := n.global_transform.basis.x.normalized()
		var lat := (at - n.global_position).dot(side)
		if absf(lat) < 0.27:
			at += side * ((0.27 if lat >= 0.0 else -0.27) - lat)
		at.y = maxf(at.y, n.global_position.y + 0.05)
		bag.global_position = at
		bag.global_rotation.y = n.global_rotation.y + PI * 0.5
	if p.dog != null and is_instance_valid(p.dog):
		var dog: Node3D = p.dog
		dog.visible = n.visible
		# köpek sahibinin önünde, yol tarafının ters yanında, tasma boyu kadar
		var fwd := -n.global_transform.basis.z
		fwd.y = 0
		fwd = fwd.normalized()
		var right := n.global_transform.basis.x
		right.y = 0
		var curb_side: float = -1.0 if float(n.position.z) < 12.0 else 1.0   # yola uzak taraf
		var want := n.global_position + fwd * 0.75 + right.normalized() * 0.35 * curb_side * signf(right.z if absf(right.z) > 0.01 else 1.0)
		want.y = n.global_position.y - 0.07 + 0.0
		var to := want - dog.global_position
		to.y = 0
		var sp: float = to.length() / maxf(delta, 0.001)
		dog.global_position = dog.global_position.lerp(want, 1.0 - exp(-delta * 3.0))
		dog.global_position.y = n.global_position.y
		if to.length() > 0.02:
			dog.global_rotation.y = lerp_angle(dog.global_rotation.y, atan2(-to.x, -to.z) if to.length() > 0.15 else n.global_rotation.y, 1.0 - exp(-delta * 5.0))
		var dap: AnimationPlayer = p.dog_ap
		if dap:
			dap.speed_scale = clampf(minf(sp, float(p.cur) * 1.2) / float(p.get("dog_walk", 0.5)), 0.0, 2.2)
		var leash: MeshInstance3D = p.leash
		leash.visible = n.visible
		var a := _hand(p, "L", Vector3(-0.3, 0.8, 0))
		var b := dog.to_global(Vector3(0, 0.42 if float(p.get("dog_walk", 0.5)) < 0.55 else 0.3, -0.25))
		var mid := (a + b) * 0.5 + Vector3.DOWN * 0.06
		leash.global_position = mid
		var len := a.distance_to(b)
		var dirv := (b - a).normalized()
		leash.global_basis = Basis(Quaternion(Vector3.UP, dirv)).scaled(Vector3(1, len, 1))


func _process(delta: float) -> void:
	var night: bool = Game.minute >= 20.5 * 60.0 or Game.minute < 7.5 * 60.0
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = _rng.randf_range(2.0, 4.5)
		if _people.size() < (3 if night else MAX):
			_spawn()
	var cam := get_viewport().get_camera_3d()
	var crossing := 0
	for p in _people.duplicate():
		var n: Node3D = p.node
		var ap: AnimationPlayer = p.ap
		var near: bool = cam != null and cam.global_position.distance_to(n.global_position) < 25.0
		match str(p.state):
			"walk":
				# Öndekine (aynı şerit, aynı yön) yetişince onun hızına iner
				var want_sp: float = float(p.speed)
				for o in _people:
					if o == p or int(o.lane) != int(p.lane) or str(o.state) != "walk":
						continue
					var d: float = ((o.node as Node3D).position.x - n.position.x) * float(p.dir)
					if d > 0.0 and d < 1.6:
						want_sp = minf(want_sp, float(o.cur) * clampf((d - 0.7) / 0.9, 0.0, 1.0))
				p.cur = move_toward(float(p.cur), want_sp, delta * 1.5)
				n.position.x += float(p.dir) * float(p.cur) * delta
				n.position.z = move_toward(n.position.z, float(p.z), delta * 0.5)
				p.timer = float(p.timer) - delta
				# Yaya geçidinin başına geldiyse karşıya geçer
				if bool(p.cross) and absf(n.position.x - CROSS_X) < 0.3:
					p.state = "cross"
					p.cross = false
					var far: bool = float(p.z) > 12.0
					p.cross_to = CROSS_NEAR if far else CROSS_FAR
				# Ara sıra bir komşu dükkâna girer (dükkânımızın önünde değil)
				elif float(p.timer) <= 0.0 and not night and abs(n.position.x) > 9.0 and p.dog == null:
					p.state = "to_door"
					p.door_x = n.position.x + float(p.dir) * 1.0
					var far2: bool = float(p.z) > 12.0
					p.door_z = DOORS_FAR - 0.2 if far2 else DOORS_NEAR + 0.3
				if n.position.x > X_END + 1.0 or n.position.x < -X_END - 1.0:
					_people.erase(p)
					n.queue_free()
					continue
			"cross":
				crossing += 1
				var tz: float = float(p.cross_to)
				var dz: float = tz - n.position.z
				p.cur = move_toward(float(p.cur), float(p.speed) * 1.1, delta * 1.5)
				if absf(dz) < 0.05:
					# Karşı kaldırımda kendi yönündeki şeride geçer
					var li: int = (2 if tz > 12.0 else 0) + (0 if float(p.dir) > 0 else 1)
					p.lane = li
					p.z = float(WALKS[li][0])
					p.state = "walk"
					n.rotation.y = -PI * 0.5 if float(p.dir) > 0 else PI * 0.5
				else:
					n.position.z += signf(dz) * minf(absf(dz), float(p.cur) * delta)
					n.rotation.y = lerp_angle(n.rotation.y, 0.0 if dz < 0.0 else PI, 1.0 - exp(-delta * 8.0))
			"to_door":
				var target := Vector3(float(p.door_x), 0.07, float(p.door_z))
				var to := target - n.position
				to.y = 0
				if to.length() < 0.1:
					p.state = "inside"
					p.timer = _rng.randf_range(8.0, 20.0)
					n.visible = false
				else:
					n.position += to.normalized() * min(to.length(), float(p.speed) * 0.8 * delta)
					n.rotation.y = lerp_angle(n.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-delta * 8.0))
			"inside":
				p.timer = float(p.timer) - delta
				if float(p.timer) <= 0.0:
					n.visible = true
					p.state = "out"
					# çıkınca çoğu zaman elinde poşet (ekmek, manav, eczane...)
					if _rng.randf() < 0.7:
						_give_bag(p)
			"out":
				var target2 := Vector3(n.position.x, 0.07, float(p.z))
				var to2 := target2 - n.position
				if to2.length() < 0.1:
					p.state = "walk"
					p.timer = 999.0
					n.rotation.y = -PI * 0.5 if float(p.dir) > 0 else PI * 0.5
				else:
					n.position += to2.normalized() * min(to2.length(), float(p.speed) * delta)
					n.rotation.y = lerp_angle(n.rotation.y, atan2(-to2.x, -to2.z), 1.0 - exp(-delta * 8.0))
		if ap:
			_play_walk(p)
			if not near:
				ap.speed_scale *= 0.5
		_tick_props(p, delta)
	if traffic:
		traffic.crossing = crossing
	_tick_pigeons(delta, night)
	for pl in _birds:
		(pl as AudioStreamPlayer3D).stream_paused = night


# ------------------------------------------------------------------ güvercinler

func _pigeon_mesh() -> Dictionary:
	var root := Node3D.new()
	var grey := MeshKit.mat(Color(0.52, 0.55, 0.62).lerp(Color(0.42, 0.42, 0.45), _rng.randf()), 0.75)
	var dark := MeshKit.mat(Color(0.25, 0.26, 0.3), 0.7)
	var neck := MeshKit.mat(Color(0.3, 0.45, 0.4), 0.35, 0.4)
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	sm.radial_segments = 10
	sm.rings = 6
	body.mesh = sm
	body.material_override = grey
	body.scale = Vector3(0.85, 0.8, 1.45)
	body.position = Vector3(0, 0.085, 0)
	root.add_child(body)
	var head := Node3D.new()
	head.position = Vector3(0, 0.13, -0.07)
	root.add_child(head)
	var hm := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.028
	hs.height = 0.056
	hs.radial_segments = 8
	hs.rings = 5
	hm.mesh = hs
	hm.material_override = grey
	head.add_child(hm)
	var nk := MeshInstance3D.new()
	var ns := SphereMesh.new()
	ns.radius = 0.033
	ns.height = 0.06
	ns.radial_segments = 8
	ns.rings = 4
	nk.mesh = ns
	nk.material_override = neck
	nk.position = Vector3(0, -0.03, 0.02)
	head.add_child(nk)
	MeshKit.box(head, Vector3(0.008, 0.008, 0.022), Vector3(0, -0.004, -0.032), MeshKit.mat(Color(0.2, 0.18, 0.18), 0.5))
	MeshKit.box(root, Vector3(0.06, 0.012, 0.09), Vector3(0, 0.08, 0.12), dark)
	var wings: Array = []
	for s in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(s * 0.045, 0.11, -0.01)
		root.add_child(w)
		var wm := MeshKit.box(w, Vector3(0.13, 0.008, 0.11), Vector3(s * 0.055, 0, 0.02), grey)
		MeshKit.box(w, Vector3(0.1, 0.009, 0.015), Vector3(s * 0.05, 0.001, 0.035), dark)
		wm.rotation_degrees.z = 0
		w.rotation_degrees.z = s * -78.0   # kapalı: gövdeye yapışık
		wings.append(w)
	for s in [-1.0, 1.0]:
		MeshKit.box(root, Vector3(0.006, 0.035, 0.006), Vector3(s * 0.018, 0.018, 0), MeshKit.mat(Color(0.8, 0.4, 0.4), 0.6))
	for c in root.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"node": root, "wings": wings, "head": head}


func _flock(center: Vector3, count: int) -> void:
	for i in count:
		var b := _pigeon_mesh()
		var home := center + Vector3(_rng.randf_range(-1.2, 1.2), 0, _rng.randf_range(-0.4, 0.4))
		var n: Node3D = b.node
		n.position = home
		n.rotation.y = _rng.randf() * TAU
		add_child(n)
		MeshKit.blob_shadow(n, Vector2(0.14, 0.2), 0.35, 0.7)
		_pigeons.append({"node": n, "wings": b.wings, "head": b.head, "home": home, "center": center,
			"state": "peck", "t": _rng.randf_range(0.5, 3.0), "vel": Vector3.ZERO, "phase": _rng.randf() * TAU})


func _threat_near(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam and Vector2(cam.global_position.x - p.x, cam.global_position.z - p.z).length() < 2.4:
		return true
	for o in _people:
		var n: Node3D = o.node
		if n.visible and Vector2(n.position.x - p.x, n.position.z - p.z).length() < 1.3:
			return true
		if o.dog != null and is_instance_valid(o.dog) and (o.dog as Node3D).position.distance_to(p) < 2.0:
			return true
	return false


func _tick_pigeons(delta: float, night: bool) -> void:
	_coo_t -= delta
	for b in _pigeons:
		var n: Node3D = b.node
		b.phase = float(b.phase) + delta
		match str(b.state):
			"peck":
				# yerde gagalar, arada iki adım seker, yön değiştirir
				var head: Node3D = b.head
				var bob: float = maxf(0.0, sin(float(b.phase) * 7.0))
				head.position = Vector3(0, 0.13 - bob * 0.06, -0.07 - bob * 0.03)
				b.t = float(b.t) - delta
				if float(b.t) <= 0.0:
					b.t = _rng.randf_range(0.6, 2.4)
					var step := Vector3(_rng.randf_range(-0.25, 0.25), 0, _rng.randf_range(-0.2, 0.2))
					var target: Vector3 = b.home + step
					if target.distance_to(b.center) < 1.8:
						b.home = target
					n.rotation.y = _rng.randf() * TAU
				n.position = n.position.lerp(b.home, 1.0 - exp(-delta * 4.0))
				if night or _threat_near(n.position):
					b.state = "fly"
					var away := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()
					b.vel = away * _rng.randf_range(2.5, 4.0) + Vector3.UP * _rng.randf_range(2.2, 3.2)
					b.t = _rng.randf_range(5.0, 9.0)
					n.rotation.y = atan2(-away.x, -away.z)
					if _coo_t <= 0.0:
						_coo_t = 3.0
						Sfx.play3d("kanat", n.global_position, -14.0)
			"fly":
				b.t = float(b.t) - delta
				b.vel = (b.vel as Vector3).lerp(Vector3((b.vel as Vector3).x, 0.6, (b.vel as Vector3).z) * 1.02, delta * 0.8)
				n.position += (b.vel as Vector3) * delta
				for i in 2:
					var w: Node3D = b.wings[i]
					var s: float = -1.0 if i == 0 else 1.0
					w.rotation_degrees.z = s * (sin(float(b.phase) * 26.0) * 55.0)
				if float(b.t) <= 0.0 or n.position.y > 9.0:
					# görünmeden geri döner (çatıya kondu, sonra yere iner)
					b.state = "land"
					n.position = b.center + Vector3(_rng.randf_range(-1.5, 1.5), 6.0, _rng.randf_range(-0.5, 0.5))
					b.t = _rng.randf_range(4.0, 12.0)
					n.visible = false
			"land":
				b.t = float(b.t) - delta
				if float(b.t) <= 0.0 and not night:
					n.visible = true
					var to: Vector3 = b.home - n.position
					if to.length() < 0.05 or n.position.y <= 0.075:
						n.position = Vector3(n.position.x, 0.07, n.position.z)
						b.home = n.position
						if (b.home as Vector3).distance_to(b.center) > 1.8:
							b.home = b.center + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-0.4, 0.4))
						b.state = "peck"
						for i in 2:
							(b.wings[i] as Node3D).rotation_degrees.z = (-1.0 if i == 0 else 1.0) * -78.0
					else:
						n.position = n.position.move_toward(b.home, delta * 2.5)
						for i in 2:
							var w2: Node3D = b.wings[i]
							w2.rotation_degrees.z = (-1.0 if i == 0 else 1.0) * (sin(float(b.phase) * 20.0) * 40.0)
