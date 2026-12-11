class_name Traffic
extends Node3D
## Sokak trafiği: kullanıcının şehir araçları paketi (assets/models/araclar, 15 araç; ön yön -Z,
## tekerlekler yerel X ekseninde döner). İki şerit: dükkân tarafı doğuya (+X), karşı şerit batıya.
## Araçlar öndeki araca/kargo kamyonetine yaklaşınca yavaşlar, sokağın sonunda kaybolup baştan
## yeniden doğar. Gece farlar yanar. Karşı kaldırım boyunca da bu modellerle park etmiş araçlar.

const DIR := "res://assets/models/araclar/"
const INFO := "res://assets/models/araclar/araclar.json"
## Şerit ortaları yolun orta çizgisine (z 15.9) göre: dükkân şeridi doğuya, karşı şerit batıya.
## (Eskiden karşı şerit park eden arabaların içinden geçiyordu, iki şerit de iç içeydi.)
const LANES := [[14.75, 1.0], [17.05, -1.0]]     ## z, yön (+1 doğu, -1 batı)
const PASS_Z := 16.85          ## duran kamyoneti sollarken girilen karşı şerit
const PARK_Z := 10.0           ## dükkân tarafı park şeridi (kaldırım dibi)
const CROSS_X := Vector2(9.0, 14.8)   ## yaya geçidi
var crossing := 0              ## yaya geçidinde karşıya geçen kişi sayısı (Pedestrians yazar)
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
	# Dükkân tarafındaki park şeridinde (kaldırım dibinde) park etmiş araçlar, hepsi trafik yönüne bakar.
	# Dükkânın önündeki otopark ve yaya geçidi boş kalır.
	var px := -44.0
	while px < 44.0:
		var id: String = PARKED[_rng.randi_range(0, PARKED.size() - 1)]
		var ln: float = float(_info.get(id, {}).get("length", 4.5))
		if abs(px) > 13.5 + ln * 0.5 and (px + ln * 0.5 < CROSS_X.x - 1.0 or px - ln * 0.5 > CROSS_X.y + 1.0) and _rng.randf() < 0.8:
			var n := _make(id)
			if n:
				n.position = Vector3(px, 0, PARK_Z + _rng.randf_range(-0.12, 0.12))
				n.rotation.y = -PI * 0.5 + _rng.randf_range(-0.03, 0.03)
				add_child(n)
		px += ln + _rng.randf_range(1.2, 3.5)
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
	_cars.append({"node": n, "lane": lane, "speed": maxv, "max": maxv, "len": ln, "wheels": wheels, "radius": float(info.get("wheel_radius", 0.33)),
		"z": float(LANES[lane][0]), "passing": false, "stuck": 0.0, "honked": false, "bus": id.begins_with("09") or id.begins_with("10") or id.begins_with("11")})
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


var _van_last_x := 0.0
var _van_still := 0.0


func _process(delta: float) -> void:
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = _rng.randf_range(2.5, 6.0)
		if _cars.size() < MAX_CARS:
			_spawn()
	var van_ok: bool = is_instance_valid(van) and van.visible
	if van_ok:
		_van_still = _van_still + delta if absf(van.global_position.x - _van_last_x) < 0.002 else 0.0
		_van_last_x = van.global_position.x
	for c in _cars.duplicate():
		var n: Node3D = c.node
		var lane: int = int(c.lane)
		var dir: float = LANES[lane][1]
		var half: float = float(c.len) * 0.5
		# Öndeki engel: aynı şeritteki araç (sollayan da sayılır)
		var gap := INF
		for o in _cars:
			if o == c:
				continue
			var same: bool = int(o.lane) == lane and not (bool(o.passing) and not bool(c.passing))
			if bool(c.passing) and bool(o.passing):
				same = true
			if not same:
				continue
			var d: float = ((o.node as Node3D).position.x - n.position.x) * dir
			if d > 0.0:
				gap = min(gap, d - (float(o.len) + float(c.len)) * 0.5)
		# Karşıdan sollayan araç gelirse batı şeridindekiler de yavaşlar
		if lane == 1:
			for o in _cars:
				if int(o.lane) == 0 and bool(o.passing):
					var d2: float = ((o.node as Node3D).position.x - n.position.x) * dir
					if d2 > 0.0:
						gap = min(gap, d2 - (float(o.len) + float(c.len)) * 0.5 - 4.0)
		# Duran kargo kamyoneti: arkasında bekler, karşı şerit boşsa sollar
		if van_ok and lane == 0:
			var dv: float = (van.global_position.x - n.position.x) * dir
			var van_half := 3.0
			if bool(c.passing):
				if dv < -(van_half + half + 1.5):
					c.passing = false
			elif dv > 0.0:
				var vg: float = dv - van_half - half
				if vg < 6.0 and _van_still > 1.0 and not bool(c.bus) and _oncoming_clear(n.position.x, van.global_position.x + van_half + 8.0):
					c.passing = true
					c.stuck = 0.0
				else:
					gap = min(gap, vg)
					if vg < 3.0 and c.speed < 0.5:
						c.stuck = float(c.stuck) + delta
						if float(c.stuck) > 3.5 and not bool(c.honked):
							c.honked = true
							Sfx.play3d("korna", n.global_position + Vector3.UP, -16.0)
		# Yaya geçidi: karşıya geçen varsa geçidin önünde durur
		if crossing > 0:
			var edge: float = (CROSS_X.x if dir > 0 else CROSS_X.y)
			var dc: float = (edge - n.position.x) * dir - half - 1.2
			if dc > -0.5:
				gap = min(gap, dc + 2.0)
		var target: float = float(c.max)
		if gap < 14.0:
			target = float(c.max) * clamp((gap - 2.0) / 12.0, 0.0, 1.0)
		if bool(c.passing):
			target = minf(target, 5.5)
		c.speed = move_toward(float(c.speed), target, delta * (9.0 if target < float(c.speed) else 3.0))
		var dx: float = float(c.speed) * delta * dir
		n.position.x += dx
		# Şerit değiştirme: yumuşak yanal kayma, araç burnu kayma yönüne döner
		var want_z: float = PASS_Z if bool(c.passing) else float(LANES[lane][0])
		var oz: float = n.position.z
		n.position.z = move_toward(oz, want_z, delta * clampf(float(c.speed) * 0.25, 0.4, 1.6))
		var dz: float = n.position.z - oz
		var base_yaw: float = -PI * 0.5 if dir > 0 else PI * 0.5
		var steer: float = atan2(dz, absf(dx)) if absf(dx) > 0.0001 else 0.0
		n.rotation.y = lerp_angle(n.rotation.y, base_yaw - steer * dir, 1.0 - exp(-delta * 6.0))
		for w in c.wheels:
			(w as Node3D).rotate_object_local(Vector3.RIGHT, -abs(dx) / float(c.radius))
		if n.position.x > X_MAX + 5.0 or n.position.x < X_MIN - 5.0:
			_cars.erase(c)
			n.queue_free()


## Sollama için karşı şerit, kamyonetin ötesine kadar boş mu (gelen araç 25 m'den yakın değil)
func _oncoming_clear(from_x: float, to_x: float) -> bool:
	for o in _cars:
		if int(o.lane) != 1:
			continue
		var ox: float = (o.node as Node3D).position.x
		if ox > from_x - 3.0 and ox < to_x + 25.0:
			return false
	return true
