class_name DeliveryVan
extends Node3D
## AegeanEats Lojistik kamyoneti: kargo saati gelince sokağın ucundan gelir, dükkânın önünde
## durur, korna çalar; koliler kapıya bırakılır (Game.receive_boxes), sonra yoluna devam eder.
## Model: kullanıcının AegeanEats-Kargo.blend panelvanı (tools/blender/kargo_araci_oyun.py),
## yoksa yedek: tools/blender/kamyonet.py. Durunca arka kapılar (kullanıcının animasyonu) açılır.
## Şoför: direksiyonda oturur (kemikler kodla oturma pozuna getirilir); araç durunca iner,
## arka kapıdan koliyi alır, dükkânın koli alanına taşır, geri binip yola devam eder.

const MODEL := "res://assets/models/store/dis/aegeaneats_kargo.glb"
const MODEL_FALLBACK := "res://assets/models/store/dis/kamyonet.glb"
const WHEEL_R := 0.41
const LANE_Z := 13.9
const STOP_X := 2.2
const START_X := -48.0
const END_X := 48.0
const DRIVER_MODEL := "res://assets/models/characters/musteri_erkek_04.glb"
## Kullanıcı modelinde şoför koltuğu (model uzayı, Godot ekseni): kalça noktası, burun -X
const SEAT_HIP := Vector3(-0.88, 1.27, 0.42)
## Şoförün yaya yolu (dünya): şoför kapısı, arka kapı yanı, koli alanının önü
const DOOR_OUT := Vector3(3.15, 0, 12.55)
const REAR_SIDE := Vector3(-0.95, 0, 12.6)

var _van: Node3D
var _wheels: Array = []
var _queue: Array = []        ## bekleyen teslimatlar (koli listeleri)
var _busy := false
var _speed := 0.0
var _anim: AnimationPlayer
var _user_model := false
var _seated: Node3D             ## direksiyondaki şoför (oturma pozu)
var _walker: Node3D             ## inip koli taşıyan şoför
var _walker_ap: AnimationPlayer
var _carry: Node3D
var _walk_off := 0.0            ## yürüyen modelin ön yönünün açısı (yaw)


func _ready() -> void:
	var path := MODEL if ResourceLoader.exists(MODEL) else MODEL_FALLBACK
	if ResourceLoader.exists(path):
		_user_model = path == MODEL
		_van = (load(path) as PackedScene).instantiate()
		add_child(_van)
		_van.visible = false
		# burun sokak boyunca +X yönüne: kullanıcı modeli -X'e, yedek model +Z'ye bakıyor
		_van.rotation.y = PI if _user_model else PI * 0.5
		for a in _van.find_children("*", "AnimationPlayer", true, false):
			_anim = a
			break
		# İki kapının ayrı animasyonları tek animasyonda birleşir (ikisi aynı anda açılsın)
		if _anim and not _anim.has_animation("kapilar"):
			var both := Animation.new()
			for n in _anim.get_animation_list():
				var src := _anim.get_animation(n)
				both.length = max(both.length, src.length)
				for ti in src.get_track_count():
					src.copy_track(ti, both)
			var lib := AnimationLibrary.new()
			lib.add_animation("kapilar", both)
			_anim.add_animation_library("arac", lib)
		for n in _van.find_children("Teker_*", "", true, false):
			_wheels.append(n)
		if _user_model:
			_make_driver.call_deferred()
	Game.delivery_due.connect(_on_due)


func _on_due(arrivals: Array) -> void:
	_queue.append(arrivals)
	if not _busy:
		_run()


func _run() -> void:
	if _queue.is_empty():
		_busy = false
		return
	_busy = true
	var arrivals: Array = _queue.pop_front()
	if _van == null:
		Game.receive_boxes(arrivals)
		_run()
		return
	_van.visible = true
	_van.position = Vector3(START_X, 0, LANE_Z)
	Sfx.play3d("araba", Vector3(-12, 1, LANE_Z), -6.0)
	var t := create_tween()
	t.tween_method(_drive.bind(START_X, STOP_X), 0.0, 1.0, 7.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await t.finished
	Sfx.play3d("kapi_zili", Vector3(STOP_X, 1, LANE_Z), -10.0)
	if _walker:
		await _deliver_on_foot(arrivals)
	else:
		_doors(true)
		await get_tree().create_timer(1.6).timeout
		Sfx.play3d("koli", Shop.DELIVERY + Vector3(0, 0.5, 0), -6.0)
		Game.receive_boxes(arrivals)
		await get_tree().create_timer(1.6).timeout
		_doors(false)
		await get_tree().create_timer(1.4).timeout
	var t2 := create_tween()
	t2.tween_method(_drive.bind(STOP_X, END_X), 0.0, 1.0, 6.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await t2.finished
	_van.visible = false
	_run()


## Arka kapılar: kullanıcının menteşe animasyonları (aç: ileri, kapa: geri)
func _doors(open: bool) -> void:
	if _anim == null:
		return
	if open:
		_anim.play("arac/kapilar", -1, 1.6)
	else:
		_anim.play_backwards("arac/kapilar")


func _drive(k: float, from: float, to: float) -> void:
	var x: float = lerp(from, to, k)
	var dx: float = x - _van.position.x
	_van.position.x = x
	for w in _wheels:
		if _user_model:
			(w as Node3D).rotate_object_local(Vector3.BACK, dx / WHEEL_R)
		else:
			(w as Node3D).rotate_object_local(Vector3.RIGHT, dx / 0.33)



# ------------------------------------------------------------------ şoför

func _make_driver() -> void:
	if not ResourceLoader.exists(DRIVER_MODEL):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	# Direksiyondaki şoför: animasyonsuz, kemikleri oturma pozunda
	_seated = (load(DRIVER_MODEL) as PackedScene).instantiate()
	_van.add_child(_seated)
	var ap := RocketboxAnim.setup(_seated, rng)
	if ap:
		ap.stop()
		ap.active = false
	var sk: Skeleton3D = _seated.find_children("*", "Skeleton3D", true, false)[0]
	var f_sk := _skel_forward(sk)
	_sit_pose(sk, f_sk)
	var xf := _rel(sk, _seated)
	var f := xf.basis * f_sk
	# araçta burun model -X yönünde
	_seated.rotation.y = atan2(-1.0, 0.0) - atan2(f.x, f.z)
	var hip := sk.get_bone_global_pose(sk.find_bone("Bip01 Pelvis")).origin
	_seated.position = SEAT_HIP - _seated.basis * (xf * hip)
	# Yürüyen şoför (iner, koli taşır)
	_walker = Node3D.new()
	_walker.name = "Sofor"
	add_child(_walker)
	var m: Node3D = (load(DRIVER_MODEL) as PackedScene).instantiate()
	m.rotation.y = PI
	_walker.add_child(m)
	_walker_ap = RocketboxAnim.setup(m, rng)
	var wsk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var wf: Vector3 = m.basis * (_rel(wsk, m).basis * _skel_forward(wsk))
	_walk_off = atan2(wf.x, wf.z)
	Shop.add_blob_shadow(_walker, Vector2(0.6, 0.6), 0.35)
	_walker.visible = false
	var fw := Vector3(sin(_walk_off), 0, cos(_walk_off))
	_carry = MeshKit.box(_walker, Vector3(0.46, 0.34, 0.36), Vector3(0, 1.02, 0) + fw * 0.34, MeshKit.mat(Color(0.66, 0.5, 0.33), 0.85))
	_carry.visible = false


## Oturma pozu: uyluklar öne, baldırlar aşağı, kollar direksiyona. Kemik eksenleri modelden
## modele değişebildiği için her kemik "baş->çocuk" yönü hedef yöne çevrilerek döndürülür.
func _sit_pose(sk: Skeleton3D, fwd: Vector3) -> void:
	sk.reset_bone_poses()
	var down := Vector3.DOWN
	for side in ["L", "R"]:
		_aim(sk, "Bip01 %s Thigh" % side, "Bip01 %s Calf" % side, (fwd + down * 0.12).normalized())
		_aim(sk, "Bip01 %s Calf" % side, "Bip01 %s Foot" % side, (down + fwd * 0.25).normalized())
		_aim(sk, "Bip01 %s UpperArm" % side, "Bip01 %s Forearm" % side, (fwd * 0.55 + down * 0.8).normalized())
		_aim(sk, "Bip01 %s Forearm" % side, "Bip01 %s Hand" % side, (fwd + down * 0.15).normalized())


## İskelet uzayında karakterin ön yönü: ayak bileğinden parmağa (yatay)
func _skel_forward(sk: Skeleton3D) -> Vector3:
	var foot := sk.find_bone("Bip01 L Foot")
	var toe := sk.find_bone("Bip01 L Toe0")
	if foot < 0 or toe < 0:
		return Vector3(0, 0, -1)
	var v := sk.get_bone_global_rest(toe).origin - sk.get_bone_global_rest(foot).origin
	v.y = 0
	return v.normalized() if v.length() > 0.001 else Vector3(0, 0, -1)


## `node`un `root`a göre dönüşümü
func _rel(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D()
	var n: Node = node
	while n and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


func _aim(sk: Skeleton3D, bone: String, child: String, target: Vector3) -> void:
	var b := sk.find_bone(bone)
	var c := sk.find_bone(child)
	if b < 0 or c < 0:
		return
	var g := sk.get_bone_global_pose(b)
	var dir := sk.get_bone_global_pose(c).origin - g.origin
	if dir.length() < 0.001:
		return
	var q := Quaternion(dir.normalized(), target)
	sk.set_bone_global_pose(b, Transform3D(Basis(q) * g.basis, g.origin))


func _walk_to(to: Vector3) -> void:
	var from := _walker.position
	var d := from.distance_to(to)
	if d < 0.05:
		return
	_walker.rotation.y = atan2(to.x - from.x, to.z - from.z) - _walk_off
	if _walker_ap:
		_walker_ap.play("walk", 0.2)
	var t := create_tween()
	t.tween_property(_walker, "position", to, d / RocketboxAnim.WALK_SPEED)
	await t.finished
	if _walker_ap:
		_walker_ap.play("idle", 0.2)


func _face(to: Vector3) -> void:
	_walker.rotation.y = atan2(to.x - _walker.position.x, to.z - _walker.position.z) - _walk_off


## Şoför iner, arka kapıyı açar, koliyi alıp dükkânın koli alanına bırakır, geri biner.
func _deliver_on_foot(arrivals: Array) -> void:
	_seated.visible = false
	_walker.position = DOOR_OUT
	_walker.visible = true
	Sfx.play3d("kapi", DOOR_OUT + Vector3(0, 1, 0), -8.0)
	await _walk_to(REAR_SIDE)
	_face(REAR_SIDE + Vector3.RIGHT)
	_doors(true)
	await get_tree().create_timer(1.2).timeout
	if _walker_ap:
		_walker_ap.play("al_orta", 0.2)
	await get_tree().create_timer(0.9).timeout
	_carry.visible = true
	_doors(false)
	var drop := Shop.DELIVERY + Vector3(0.6, 0, 1.15)
	await _walk_to(drop)
	_face(Shop.DELIVERY)
	if _walker_ap:
		_walker_ap.play("al_alcak", 0.2)
	await get_tree().create_timer(0.7).timeout
	_carry.visible = false
	Sfx.play3d("koli", Shop.DELIVERY + Vector3(0, 0.5, 0), -6.0)
	Game.receive_boxes(arrivals)
	await get_tree().create_timer(0.6).timeout
	await _walk_to(DOOR_OUT)
	Sfx.play3d("kapi", DOOR_OUT + Vector3(0, 1, 0), -8.0)
	_walker.visible = false
	_seated.visible = true
	await get_tree().create_timer(0.8).timeout
