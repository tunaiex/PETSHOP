class_name Pedestrians
extends Node3D
## Kaldırımlarda yürüyen mahalle sakinleri (Rocketbox karakterleri): iki kaldırımda iki yöne,
## bazıları komşu dükkânların önünde durup içeri girer (kaybolur), bir süre sonra çıkıp yoluna
## devam eder. Gece azalır. Telefon performansı için en fazla MAX kişi, uzakta animasyon yavaşlar.

const CHAR_DIR := "res://assets/models/characters/"
const MAX := 8
## kaldırım şeritleri: z, x aralığı (dükkânın önü hariç: oradan müşteriler geçiyor)
const WALKS := [[6.3, -46.0, 46.0], [7.0, -46.0, 46.0], [19.6, -46.0, 46.0], [20.2, -46.0, 46.0]]
const SHOP_FRONT := Rect2(-8.0, 4.0, 16.0, 4.5)
const DOORS_FAR := 20.95          ## karşı sıranın vitrin çizgisi (z)
const DOORS_NEAR := 4.85

var _rng := RandomNumberGenerator.new()
var _people: Array = []       ## {node, ap, z, dir, speed, state, timer, door_x}
var _spawn_t := 1.0
var _pool: Array = []


func _ready() -> void:
	_rng.randomize()
	for i in range(1, 11):
		for g in ["kadin", "erkek"]:
			var p := CHAR_DIR + "musteri_%s_%02d.glb" % [g, i]
			if ResourceLoader.exists(p):
				_pool.append(p)
	for i in 4:
		_spawn(true)


func _spawn(anywhere: bool = false) -> void:
	if _pool.is_empty():
		return
	var lane: Array = WALKS[_rng.randi_range(0, WALKS.size() - 1)]
	var dir: float = 1.0 if _rng.randf() < 0.5 else -1.0
	var x: float = _rng.randf_range(lane[1], lane[2]) if anywhere else (lane[1] if dir > 0 else lane[2])
	var n := Node3D.new()
	var m: Node3D = (load(_pool[_rng.randi_range(0, _pool.size() - 1)]) as PackedScene).instantiate()
	m.rotation.y = PI
	n.add_child(m)
	add_child(n)
	var ap := RocketboxAnim.setup(m, _rng)
	n.position = Vector3(x, 0.07, float(lane[0]))
	n.rotation.y = -PI * 0.5 if dir > 0 else PI * 0.5
	if ap and ap.has_animation("walk"):
		ap.play("walk")
	Shop.add_blob_shadow(n, Vector2(0.6, 0.6), 0.35)
	_people.append({"node": n, "ap": ap, "z": float(lane[0]), "dir": dir, "speed": _rng.randf_range(1.05, 1.4),
		"state": "walk", "timer": _rng.randf_range(6.0, 25.0), "door_x": 0.0})


func _process(delta: float) -> void:
	var night: bool = Game.minute >= 20.5 * 60.0 or Game.minute < 7.5 * 60.0
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = _rng.randf_range(2.0, 5.0)
		if _people.size() < (3 if night else MAX):
			_spawn()
	var cam := get_viewport().get_camera_3d()
	for p in _people.duplicate():
		var n: Node3D = p.node
		var ap: AnimationPlayer = p.ap
		if ap and cam:
			ap.speed_scale = 1.0 if cam.global_position.distance_to(n.global_position) < 25.0 else 0.5
		match str(p.state):
			"walk":
				n.position.x += float(p.dir) * float(p.speed) * delta
				p.timer = float(p.timer) - delta
				# Ara sıra bir komşu dükkâna girer (dükkânımızın önünde değil)
				if float(p.timer) <= 0.0 and not night and abs(n.position.x) > 9.0:
					p.state = "to_door"
					p.door_x = n.position.x + float(p.dir) * 1.0
					var far: bool = float(p.z) > 12.0
					p.door_z = DOORS_FAR - 0.2 if far else DOORS_NEAR + 0.3
				if n.position.x > 48.0 or n.position.x < -48.0:
					_people.erase(p)
					n.queue_free()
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
					n.rotation.y = atan2(-to.x, -to.z)
			"inside":
				p.timer = float(p.timer) - delta
				if float(p.timer) <= 0.0:
					n.visible = true
					p.state = "out"
					# çıkınca bazen elinde poşet (ekmek, ilaç...)
					if _rng.randf() < 0.6:
						var bag := MeshKit.box(n, Vector3(0.22, 0.28, 0.1), Vector3(0.25, 0.75, 0), MeshKit.mat(Color(0.95, 0.95, 0.92), 0.7))
						bag.name = "Poset"
			"out":
				var target2 := Vector3(n.position.x, 0.07, float(p.z))
				var to2 := target2 - n.position
				if to2.length() < 0.1:
					p.state = "walk"
					p.timer = 999.0
					n.rotation.y = -PI * 0.5 if float(p.dir) > 0 else PI * 0.5
				else:
					n.position += to2.normalized() * min(to2.length(), float(p.speed) * delta)
					n.rotation.y = atan2(-to2.x, -to2.z)
