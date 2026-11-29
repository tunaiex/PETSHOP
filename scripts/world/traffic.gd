class_name Traffic
extends Node3D
## Sokak trafiği: kullanıcının şehir araçları paketi (assets/models/araclar, 15 araç; ön yön -Z,
## tekerlekler yerel X ekseninde döner). İki şerit: dükkân tarafı doğuya (+X), karşı şerit batıya.
## Araçlar öndeki araca/kargo kamyonetine yaklaşınca yavaşlar, sokağın sonunda kaybolup baştan
## yeniden doğar. Gece farlar yanar. Karşı kaldırım boyunca da bu modellerle park etmiş araçlar.

const DIR := "res://assets/models/araclar/"
const INFO := "res://assets/models/araclar/araclar.json"
const LANES := [[13.9, 1.0], [15.95, -1.0]]     ## z, yön (+1 doğu, -1 batı)
const X_MIN := -50.0
const X_MAX := 50.0
const MAX_CARS := 7
## Seyrek görülenler (otobüs, kamyon, ambulans) daha az ağırlıklı
const WEIGHTS := {"01_sedan": 10, "02_taksi": 8, "03_hatchback": 10, "04_spor_coupe": 3, "05_suv": 7, "06_pickup": 4,
	"07_kargo_panelvan": 4, "08_minibus": 4, "09_sehir_otobusu": 2, "10_sehirlerarasi_otobus": 1, "11_kasa_kamyon": 2,
	"12_ambulans": 1, "13_scooter": 3, "14_motosiklet": 3, "15_arazi_araci": 3}
const PARKED := ["01_sedan", "03_hatchback", "05_suv", "02_taksi", "15_arazi_araci", "04_spor_coupe"]

var _info := {}
var _scenes := {}
var _cars: Array = []          ## {node, lane, speed, max, len, wheels, radius}
var _rng := RandomNumberGenerator.new()
var _spawn_t := 0.0
var _headlights: Array = []
var van: Node3D               ## kargo kamyoneti: önündeki araçlar durur


func build() -> void:
	_rng.seed = 4711
	if not FileAccess.file_exists(INFO):
		return
	for v in JSON.parse_string(FileAccess.get_file_as_string(INFO)):
		_info[str(v.id)] = v
	# Karşı kaldırımda park etmiş araçlar
	var px := -38.0
	while px < 40.0:
		if abs(px - 11.0) > 5.0 and abs(px - 3.0) > 6.0:   # yaya geçidi ve dükkânın karşısı boş
			var id: String = PARKED[_rng.randi_range(0, PARKED.size() - 1)]
			var n := _make(id)
			if n:
				n.position = Vector3(px, 0, 17.45)
				n.rotation.y = PI * 0.5 if _rng.randf() < 0.5 else -PI * 0.5
				add_child(n)
		px += _rng.randf_range(7.0, 12.0)
	# Başlangıçta yolda birkaç araç
	for i in 4:
		_spawn(_rng.randf_range(X_MIN + 10, X_MAX - 10))
	Game.time_changed.connect(func(_m): _update_lights())


func _make(id: String) -> Node3D:
	if not _scenes.has(id):
		var p := DIR + id + ".glb"
		if not ResourceLoader.exists(p):
			return null
		_scenes[id] = load(p)
	return (_scenes[id] as PackedScene).instantiate()


func _pick() -> String:
	var total := 0
	for k in WEIGHTS:
		total += int(WEIGHTS[k])
	var r := _rng.randi_range(0, total - 1)
	for k in WEIGHTS:
		r -= int(WEIGHTS[k])
		if r < 0:
			return k
	return "01_sedan"


func _spawn(at_x: float = INF) -> void:
	var id := _pick()
	var info: Dictionary = _info.get(id, {})
	var n := _make(id)
	if n == null:
		return
	var lane: int = _rng.randi_range(0, 1)
	var dir: float = LANES[lane][1]
	var x: float = at_x if at_x != INF else (X_MIN if dir > 0 else X_MAX)
	var ln: float = float(info.get("length", 4.5))
	# Giriş noktası dolu mu?
	for c in _cars:
		if int(c.lane) == lane and abs((c.node as Node3D).position.x - x) < ln + 6.0:
			n.free()
			return
	n.position = Vector3(x, 0, LANES[lane][0])
	n.rotation.y = -PI * 0.5 if dir > 0 else PI * 0.5      # ön -Z: +X'e dönmek için -90°
	add_child(n)
	var wheels: Array = []
	for w in info.get("wheels", []):
		var wn := n.find_child(str(w), true, false)
		if wn:
			wheels.append(wn)
	var maxv: float = _rng.randf_range(7.0, 11.0)
	if id.begins_with("09") or id.begins_with("10") or id.begins_with("11"):
		maxv = 6.5
	_cars.append({"node": n, "lane": lane, "speed": maxv, "max": maxv, "len": ln, "wheels": wheels, "radius": float(info.get("wheel_radius", 0.33))})
	_add_lights(n, ln)


## Gece farları: aracın önünde iki küçük ışık (Mobile'da ucuz olsun diye tek OmniLight)
func _add_lights(n: Node3D, ln: float) -> void:
	var l := SpotLight3D.new()
	l.light_color = Color(1.0, 0.95, 0.85)
	l.spot_range = 9.0
	l.spot_angle = 28.0
	l.light_energy = 0.0
	l.position = Vector3(0, 0.7, -ln * 0.5 - 0.1)
	l.rotation_degrees = Vector3(-8, 0, 0)
	n.add_child(l)
	_headlights.append(l)
	_update_lights()


func _update_lights() -> void:
	var night: float = smoothstep(17.5 * 60.0, 19.5 * 60.0, Game.minute)
	for l in _headlights:
		if is_instance_valid(l):
			(l as SpotLight3D).light_energy = 2.2 * night
			(l as SpotLight3D).visible = night > 0.05


func _process(delta: float) -> void:
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = _rng.randf_range(2.5, 6.0)
		if _cars.size() < MAX_CARS:
			_spawn()
	for c in _cars.duplicate():
		var n: Node3D = c.node
		var dir: float = LANES[int(c.lane)][1]
		# Öndeki engel: aynı şeritteki araç ya da duran kargo kamyoneti
		var gap := INF
		for o in _cars:
			if o == c or int(o.lane) != int(c.lane):
				continue
			var d: float = ((o.node as Node3D).position.x - n.position.x) * dir
			if d > 0.0:
				gap = min(gap, d - (float(o.len) + float(c.len)) * 0.5)
		if is_instance_valid(van) and van.visible and int(c.lane) == 0:
			var dv: float = (van.global_position.x - n.position.x) * dir
			if dv > 0.0:
				gap = min(gap, dv - 3.2 - float(c.len) * 0.5)
		var target: float = float(c.max)
		if gap < 14.0:
			target = float(c.max) * clamp((gap - 2.0) / 12.0, 0.0, 1.0)
		c.speed = move_toward(float(c.speed), target, delta * (9.0 if target < float(c.speed) else 3.0))
		var dx: float = float(c.speed) * delta * dir
		n.position.x += dx
		for w in c.wheels:
			(w as Node3D).rotate_object_local(Vector3.RIGHT, -abs(dx) / float(c.radius))
		if n.position.x > X_MAX + 5.0 or n.position.x < X_MIN - 5.0:
			_cars.erase(c)
			n.queue_free()
