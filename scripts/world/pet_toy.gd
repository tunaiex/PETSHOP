class_name PetToy
extends Node3D
## Bölmedeki ve parktaki oyuncak: kediler için yün yumağı, köpekler için kauçuk top.
## Hayvan itince yuvarlanır, yavaşlar, alanın kenarından seker. Konumlar ebeveyne göre (yereldir).
## Modeller: assets/models/props/yun_yumagi.glb, kaucuk_top.glb (Blender, tools/blender/oyuncaklar.py)

const MODELS := {"kedi": "res://assets/models/props/yun_yumagi.glb", "kopek": "res://assets/models/props/kaucuk_top.glb"}

var cat: bool = false
var vel := Vector3.ZERO
var radius: float = 0.04
var center := Vector3.ZERO     ## alanın merkezi (yerel)
var bound: float = 0.4         ## alanın yarıçapı
var floor_y: float = 0.0
var _model: Node3D


func setup(is_cat: bool, c: Vector3, b: float, rng: RandomNumberGenerator) -> void:
	cat = is_cat
	center = c
	bound = b
	floor_y = c.y
	radius = 0.035 if cat else 0.04
	var path: String = MODELS["kedi" if cat else "kopek"]
	if ResourceLoader.exists(path):
		_model = (load(path) as PackedScene).instantiate()
		add_child(_model)
	var a: float = rng.randf() * TAU
	position = center + Vector3(cos(a), 0, sin(a)) * bound * 0.6
	position.y = floor_y + radius


func kick(dir: Vector3, power: float) -> void:
	dir.y = 0.0
	if dir.length() < 0.001:
		return
	vel = dir.normalized() * power


func moving() -> bool:
	return vel.length() > 0.05


func _process(delta: float) -> void:
	if vel.length() < 0.01:
		vel = Vector3.ZERO
		return
	position += vel * delta
	vel *= pow(0.3 if cat else 0.4, delta)    ## sürtünme: yumak çabuk durur, top daha uzun yuvarlanır
	# Kenardan sekme
	var off := Vector3(position.x - center.x, 0, position.z - center.z)
	var lim: float = bound - radius
	if off.length() > lim:
		var n: Vector3 = off.normalized()
		position = Vector3(center.x, position.y, center.z) + n * lim
		vel = vel.bounce(n) * 0.6
	position.y = floor_y + radius
	# Yuvarlanma
	if _model:
		var axis := Vector3.UP.cross(vel)
		if axis.length() > 0.0001:
			_model.rotate(axis.normalized(), vel.length() * delta / radius)
