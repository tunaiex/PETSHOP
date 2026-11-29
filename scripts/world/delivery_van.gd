class_name DeliveryVan
extends Node3D
## AegeanEats Lojistik kamyoneti: kargo saati gelince sokağın ucundan gelir, dükkânın önünde
## durur, korna çalar; koliler kapıya bırakılır (Game.receive_boxes), sonra yoluna devam eder.
## Model: tools/blender/kamyonet.py -> assets/models/store/dis/kamyonet.glb

const MODEL := "res://assets/models/store/dis/kamyonet.glb"
const LANE_Z := 15.2
const STOP_X := 2.2
const START_X := -48.0
const END_X := 48.0

var _van: Node3D
var _wheels: Array = []
var _queue: Array = []        ## bekleyen teslimatlar (koli listeleri)
var _busy := false
var _speed := 0.0


func _ready() -> void:
	if ResourceLoader.exists(MODEL):
		_van = (load(MODEL) as PackedScene).instantiate()
		add_child(_van)
		_van.visible = false
		_van.rotation.y = PI * 0.5        # burun +X yönüne (sokak boyunca)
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
	await get_tree().create_timer(1.2).timeout
	Sfx.play3d("koli", Shop.DELIVERY + Vector3(0, 0.5, 0), -6.0)
	Game.receive_boxes(arrivals)
	await get_tree().create_timer(2.0).timeout
	var t2 := create_tween()
	t2.tween_method(_drive.bind(STOP_X, END_X), 0.0, 1.0, 6.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await t2.finished
	_van.visible = false
	_run()


func _drive(k: float, from: float, to: float) -> void:
	var x: float = lerp(from, to, k)
	var dx: float = x - _van.position.x
	_van.position.x = x
	for w in _wheels:
		(w as Node3D).rotate_object_local(Vector3.RIGHT, dx / 0.33)
