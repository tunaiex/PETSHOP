extends Node3D
## Gün sonu: oyuncu arabaya biner, dükkândan ayrılır ve eve gider (scripts/world/home.gd).
## Evde serbestçe dolaşır; yatağa uzanınca gün biter. Sabah alarmla uyanır, arabayla dükkâna döner.
## Tween dokümanı: https://docs.godotengine.org/en/stable/classes/class_tween.html

var running := false
var at_home := false
var home: Home
var _car: Node3D
var _shop: Shop
var _player: Player
var _hud: HUD
var _parked := Vector3(-3.4, 0, 11.2)
var _park_rot := PI
var _overlay: CanvasLayer
var _fade: ColorRect
var _old_mouse := Input.MOUSE_MODE_VISIBLE


func setup(shop: Shop, player: Player, hud: HUD) -> void:
	_shop = shop
	_player = player
	_hud = hud
	_car = shop._magaza.get_node_or_null("Bina/DisMekan/car_hatchback")
	if _car:
		_parked = _car.global_position
		_park_rot = _car.rotation.y
		CarPaint.apply(_car, Color(0.08, 0.2, 0.42))   # oyuncunun arabası: gece mavisi
	var target := Interactable.create(self, Vector3(4.4, 1.6, 2.4), _parked + Vector3(0, 0.8, 0),
		func(): return "Arabaya bin • Eve git" if Game.phase == "report" and not running and not at_home else "",
		func(_actor): depart())
	if _car:
		for body in _car.find_children("*", "StaticBody3D", true, false):
			body.set_meta("interact", target)
	home = Home.new()
	add_child(home)
	home.on_sleep = sleep
	_overlay = CanvasLayer.new()
	_overlay.layer = 100
	add_child(_overlay)
	_fade = ColorRect.new()
	_overlay.add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.color = Color.BLACK
	_fade.modulate.a = 0.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _lock(on: bool) -> void:
	_player.set_physics_process(not on)
	_player.set_process_unhandled_input(not on)
	_player.velocity = Vector3.ZERO
	if on:
		_old_mouse = Input.mouse_mode
		_hud.close_panel()
		_hud.hide()
	else:
		_hud.show()
		Input.mouse_mode = _old_mouse


func _fade_to(a: float, t: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", a, t)
	await tw.finished


func _place_player(pos: Vector3, yaw: float) -> void:
	_player.global_position = pos
	_player._yaw = yaw
	_player._pitch = 0.0
	_player.rotation = Vector3(0, yaw, 0)
	_player.camera.rotation = Vector3.ZERO
	_player.camera.make_current()


## Dükkândan ayrıl: araba sahnesi, sonra ev
func depart() -> void:
	if Net.is_client():
		_hud.toast("Co-op'ta günü ev sahibi bitirir.", "info")
		return
	if running or Game.phase != "report":
		return
	running = true
	_lock(true)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = _parked + Vector3(-3.2, 2.0, 3.0)
	camera.look_at(_parked + Vector3(0, 0.9, 0))
	camera.make_current()
	Sfx.play("araba", -4.0)
	var shot := create_tween().set_parallel()
	shot.tween_method(func(t: float):
		camera.position = (_parked + Vector3(-3.2, 2.0, 3.0)).lerp(Vector3(-7, 6.2, 18.4), t)
		camera.look_at((_parked + Vector3(0, 0.9, 0)).lerp(Vector3(-1.2, 1.45, 6.5), t)),
		0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	shot.tween_callback(func(): _shop._on_power(false)).set_delay(1.35)
	if _car:
		shot.tween_method(_depart_pose, 0.0, 1.0, 3.2).set_delay(1.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	shot.tween_property(_fade, "modulate:a", 1.0, 0.8).set_delay(3.0)
	await shot.finished
	camera.queue_free()
	# Ev
	home.set_morning(false)
	_place_player(home.spawn_point(), 0.0)
	at_home = true
	await get_tree().create_timer(0.4).timeout
	await _fade_to(0.0, 0.7)
	_lock(false)
	running = false
	_hud.toast("Evdesin. Yatağa uzanıp uyuyabilirsin.", "info")


## Yatağa uzan: kamera yastığa iner, gün kapanır, sabah alarm, dükkâna dönüş
func sleep() -> void:
	if running or not at_home:
		return
	running = true
	_lock(true)
	var camera := Camera3D.new()
	add_child(camera)
	var from: Transform3D = _player.camera.global_transform
	camera.global_transform = from
	camera.make_current()
	var eye := home.bed_eye()
	var to := Transform3D(Basis.looking_at(Vector3(0, 1, -0.35), Vector3(0, 0, -1)), eye)
	Sfx.play("yatak", -4.0)
	var lie := create_tween()
	lie.tween_method(func(t: float): camera.global_transform = from.interpolate_with(to, t), 0.0, 1.0, 1.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	lie.tween_property(_fade, "modulate:a", 1.0, 1.2)
	await lie.finished
	# Gün sonu kartı
	var art := TextureRect.new()
	_overlay.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture = load("res://assets/ui/gun_sonu.png")
	art.modulate.a = 0.0
	var card := create_tween()
	card.tween_property(art, "modulate:a", 1.0, 0.4)
	card.tween_interval(2.0)
	card.tween_property(art, "modulate:a", 0.0, 0.35)
	await card.finished
	art.queue_free()
	Game.next_day()
	home.set_morning(true)
	# Uyanış: tavana bakarken alarm, sonra doğrulup pencereye bak
	camera.global_transform = to
	Sfx.play("alarm", -6.0)
	await _fade_to(0.0, 1.4)
	var sit := Transform3D(Basis.looking_at(Vector3(-1, -0.15, 0.6).normalized(), Vector3.UP), eye + Vector3(0, 0.25, 0.3))
	var up := create_tween()
	up.tween_interval(1.2)
	up.tween_method(func(t: float): camera.global_transform = to.interpolate_with(sit, t), 0.0, 1.0, 1.8) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	up.tween_interval(1.0)
	up.tween_property(_fade, "modulate:a", 1.0, 0.8)
	await up.finished
	at_home = false
	await _arrive(camera)
	camera.queue_free()
	running = false


## Sabah dükkâna varış: araba sokaktan gelip park eder
func _arrive(camera: Camera3D) -> void:
	_shop._on_power(TankSim.power_on)
	camera.global_position = _parked + Vector3(-6.5, 1.8, 5.5)
	camera.look_at(_parked + Vector3(0, 0.8, 0))
	camera.make_current()
	if _car:
		_arrive_pose(0.0)
	Sfx.play("araba", -6.0)
	var t := create_tween().set_parallel()
	t.tween_property(_fade, "modulate:a", 0.0, 0.7)
	if _car:
		t.tween_method(_arrive_pose, 0.0, 1.0, 3.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_method(func(k: float): camera.look_at(_parked + Vector3(-4.0 * (1.0 - k), 0.8, 0)), 0.0, 1.0, 3.0)
	await t.finished
	await get_tree().create_timer(0.6).timeout
	await _fade_to(1.0, 0.5)
	if _car:
		_car.global_position = _parked
		_car.rotation.y = _park_rot
	_place_player(Shop.PLAYER_START, 0.0)
	await _fade_to(0.0, 0.6)
	_lock(false)
	_hud.toast("Günaydın! Dükkânı hazırla.", "info")


# ------------------------------------------------------------------ Araba hareketi
## Akşam: park yerinden geri geri çıkar, kavisle yola döner, sokak boyunca uzaklaşır.
## Sabah: sokaktan gelir, kavisle dönüp burnu dükkâna bakacak şekilde park eder.
const LANE_Z_OFF := 3.5      ## park yerinden yolun şeridine uzaklık

func _bez(a: Vector3, c: Vector3, b: Vector3, t: float) -> Vector3:
	return a.lerp(c, t).lerp(c.lerp(b, t), t)


func _depart_pose(t: float) -> void:
	if _car == null:
		return
	var p0 := _parked
	var p1 := _parked + Vector3(1.6, 0, LANE_Z_OFF)
	if t < 0.4:
		var k := t / 0.4
		_car.global_position = _bez(p0, _parked + Vector3(0, 0, LANE_Z_OFF * 0.8), p1, k)
		_car.rotation.y = lerp_angle(_park_rot, _park_rot - PI * 0.5, smoothstep(0.0, 1.0, k))
	else:
		var k2 := (t - 0.4) / 0.6
		_car.global_position = p1 + Vector3(16.0 * k2 * k2, 0, 0)
		_car.rotation.y = _park_rot - PI * 0.5


func _arrive_pose(t: float) -> void:
	if _car == null:
		return
	var lane := _parked + Vector3(-3.4, 0, LANE_Z_OFF)
	if t < 0.55:
		var k := t / 0.55
		_car.global_position = lane + Vector3(-14.0 * (1.0 - k), 0, 0)
		_car.rotation.y = _park_rot - PI * 0.5
	else:
		var k2 := (t - 0.55) / 0.45
		_car.global_position = _bez(lane, _parked + Vector3(0, 0, LANE_Z_OFF), _parked, k2)
		_car.rotation.y = lerp_angle(_park_rot - PI * 0.5, _park_rot, smoothstep(0.0, 1.0, k2))
