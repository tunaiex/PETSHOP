class_name ShopDog
extends Node3D
## Dükkânın maskotu: Labrador "Karamel". Mağazada dolaşır, koklar, oturur, yatar.
## Oyuncu severse kuyruk sallar (silkinir / oyun daveti), müşteriler onu sever (+itibar, günde bir).

const MODEL := "res://assets/models/animals/labrador.glb"
const SCALE := 0.5        ## model gerçeğin iki katı büyüklükte geliyor
const WALK_SPEED := 0.98 * SCALE   ## yürüme animasyonuna uyan hız (m/sn)
const NAME := "Karamel"

var shop: Shop
var _ap: AnimationPlayer
var _path: Array = []
var _state: String = "idle"   ## idle | walk | sit | lie | trick
var _timer: float = 2.0
var _rng := RandomNumberGenerator.new()
var _petted_day: int = -1


func setup(s: Shop) -> void:
	shop = s
	_rng.randomize()
	if not ResourceLoader.exists(MODEL):
		return
	var m: Node3D = (load(MODEL) as PackedScene).instantiate()
	AnimalLook.apply(m, MODEL)
	m.rotation.y = PI  # model +Z'ye bakar, bu düğüm -Z yönünde yürür
	m.scale = Vector3.ONE * SCALE
	add_child(m)
	for c in m.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for a in m.find_children("*", "AnimationPlayer", true, false):
		_ap = a
		break
	if _ap:
		for n in ["Idle", "Walk", "Sniff", "Sit_Idle", "Lie_Idle", "Bark"]:
			if _ap.has_animation(n):
				_ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_ap.animation_finished.connect(_on_anim_done)
		_play("Idle")
	Shop.add_blob_shadow(self, Vector2(0.4, 0.8), 0.45)
	# Bakınca etkileşim: yürümeyi engellemeyen 2. katman alanı
	Interactable.create(self, Vector3(0.4, 0.7, 0.9), Vector3(0, 0.35, 0), get_prompt, interact)


func get_prompt() -> String:
	return "%s'i sev" % NAME


func interact(_p: Node) -> void:
	_path.clear()
	_state = "trick"
	_play(["Shake", "Play_Bow"][_rng.randi_range(0, 1)])
	Sfx.play3d("kopek_nefes", global_position + Vector3(0, 0.4, 0), -14.0)
	if _petted_day != Game.day:
		_petted_day = Game.day
		Game.change_reputation(0.5)
		Game.notify.emit("%s kuyruk sallıyor! Müşteriler dükkân köpeğini çok seviyor (+itibar)." % NAME, "good")


func _play(n: String, blend: float = 0.3) -> void:
	if _ap and _ap.has_animation(n) and _ap.current_animation != n:
		_ap.play(n, blend)


func _on_anim_done(n: StringName) -> void:
	match str(n):
		"Sit":
			_play("Sit_Idle", 0.0)
		"Lie_Down":
			_play("Lie_Idle", 0.0)
			if _rng.randf() < 0.5:
				Sfx.play3d("kopek_esneme", global_position + Vector3(0, 0.3, 0), -12.0)
		"Shake", "Play_Bow":
			_state = "idle"
			_timer = _rng.randf_range(1.0, 3.0)
			_play("Idle")


## Satış alanında rastgele bir nokta
func _random_spot() -> Vector3:
	# Köpeğin gövdesi (baş-kuyruk ~0,8 m) eşyalara taşmasın: her yönde en az 0,5 m boşluk olan bir nokta
	var r: Rect2 = Shop.ROOM
	var p := position
	for i in 16:
		p = Vector3(_rng.randf_range(r.position.x + 0.6, r.end.x - 0.6), 0, _rng.randf_range(r.position.y + 0.6, r.end.y - 0.8))
		if _clear(p):
			return p
	return p


func _clear(p: Vector3, radius: float = 0.5) -> bool:
	var map: RID = get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) <= 0:
		return true
	var c: Vector3 = NavigationServer3D.map_get_closest_point(map, p)
	if Vector2(c.x - p.x, c.z - p.z).length() > 0.05:
		return false
	for k in 8:
		var a := TAU * k / 8.0
		var q := p + Vector3(cos(a), 0, sin(a)) * radius
		var cq: Vector3 = NavigationServer3D.map_get_closest_point(map, q)
		if Vector2(cq.x - q.x, cq.z - q.z).length() > 0.05:
			return false
	return true


func _process(delta: float) -> void:
	if shop == null:
		return
	var dt: float = delta * clamp(Game.time_scale, 1.0, 3.0)
	match _state:
		"walk":
			if _path.is_empty():
				_state = "idle"
				_timer = _rng.randf_range(2.0, 5.0)
				_play("Idle")
			else:
				var target: Vector3 = _path[0]
				var to: Vector3 = target - position
				to.y = 0.0
				var d: float = to.length()
				if d < 0.08:
					_path.pop_front()
				else:
					var sp: float = WALK_SPEED * (0.95 if _ap and _ap.current_animation == "Walk" else 0.9)
					# önünde müşteri varsa içinden geçme: bekle
					if _someone_ahead(to / d):
						sp = 0.0
					position += to / d * min(d, sp * dt)
					var want := Basis.looking_at(to / d, Vector3.UP)
					transform.basis = transform.basis.orthonormalized().slerp(want, clamp(dt * 5.0, 0.0, 1.0))
			if _ap:
				_ap.speed_scale = clamp(Game.time_scale, 1.0, 3.0)
		"trick":
			pass
		_:
			_timer -= dt
			if _timer <= 0.0:
				_next()


func _someone_ahead(dir: Vector3) -> bool:
	var m: Node = shop.main if shop else null
	if m == null:
		return false
	for c in m.customers:
		if not is_instance_valid(c):
			continue
		var v: Vector3 = c.global_position - global_position
		v.y = 0
		var dist := v.length()
		if dist < 0.65 and dist > 0.01 and v.dot(dir) / dist > 0.3:
			return true
	return false


func _next() -> void:
	var roll: float = _rng.randf()
	if _state == "sit" or _state == "lie" or roll < 0.55 or not _clear(position, 0.45):
		var p: Array = shop.path(position, _random_spot())
		if p.size() >= 2:
			_path = p   # path() zaten başlangıç noktasını içermez; tamamı gezilebilir alanda
			_state = "walk"
			_play("Sniff" if _rng.randf() < 0.35 else "Walk")
			return
	if roll < 0.75:
		_state = "sit"
		_timer = _rng.randf_range(6.0, 12.0)
		_play("Sit")
		var r: float = _rng.randf()
		if r < 0.25:
			Sfx.play3d("kopek_kasinma", global_position + Vector3(0, 0.3, 0), -14.0)
		elif r < 0.35:
			Sfx.play3d("kopek_hapsirma", global_position + Vector3(0, 0.3, 0), -14.0)
	elif roll < 0.9:
		_state = "lie"
		_timer = _rng.randf_range(10.0, 20.0)
		_play("Lie_Down")
	else:
		_state = "idle"
		_timer = _rng.randf_range(2.0, 4.0)
		# Dükkân köpeği seyrek ve kısık havlar (müşteri ve oyuncuyu bunaltmasın)
		var bark: bool = _rng.randf() < 0.08
		_play("Bark" if bark else "Idle")
		if bark:
			Sfx.play3d("kopek_havlama", global_position + Vector3(0, 0.4, 0), -16.0, 0.92)
