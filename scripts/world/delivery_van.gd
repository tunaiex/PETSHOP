class_name DeliveryVan
extends Node3D
## AegeanEats Lojistik kamyoneti: kargo saati gelince sokağın ucundan gelir, dükkânın önünde
## durur, korna çalar; koliler kapıya bırakılır (Game.receive_boxes), sonra yoluna devam eder.
## Model: kullanıcının AegeanEats-Kargo.blend panelvanı (tools/blender/kargo_araci_oyun.py),
## yoksa yedek: tools/blender/kamyonet.py. Durunca arka kapılar (kullanıcının animasyonu) açılır.

const MODEL := "res://assets/models/store/dis/aegeaneats_kargo.glb"
const MODEL_FALLBACK := "res://assets/models/store/dis/kamyonet.glb"
const WHEEL_R := 0.41
const LANE_Z := 13.9
const STOP_X := 2.2
const START_X := -48.0
const END_X := 48.0

var _van: Node3D
var _wheels: Array = []
var _queue: Array = []        ## bekleyen teslimatlar (koli listeleri)
var _busy := false
var _speed := 0.0
var _anim: AnimationPlayer
var _user_model := false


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
