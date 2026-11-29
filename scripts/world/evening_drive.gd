extends Node3D

var running := false
var _car: Node3D
var _shop: Shop
var _player: Player
var _hud: HUD


func setup(shop: Shop, player: Player, hud: HUD) -> void:
	_shop = shop
	_player = player
	_hud = hud
	_car = shop._magaza.get_node_or_null("Bina/DisMekan/car_hatchback")
	var car_pos := _car.global_position if _car else Vector3(-3.4, 0, 11.2)
	var target := Interactable.create(self, Vector3(4.4, 1.6, 2.4), car_pos + Vector3(0, 0.8, 0),
		func(): return "Arabaya bin • Eve git" if Game.phase == "report" and not running else "",
		func(_actor): depart())
	if _car:
		for body in _car.find_children("*", "StaticBody3D", true, false):
			body.set_meta("interact", target)


func depart() -> void:
	if running or Game.phase != "report":
		return
	running = true
	_hud.close_panel()
	var old_mouse := Input.mouse_mode
	_hud.hide()
	_player.set_physics_process(false)
	_player.set_process_unhandled_input(false)
	_player.velocity = Vector3.ZERO
	var parked := _car.global_position if _car else Vector3(-3.4, 0, 11.2)
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = parked + Vector3(-3.2, 2.0, 3.0)
	camera.look_at(parked + Vector3(0, 0.9, 0))
	camera.make_current()

	var overlay := CanvasLayer.new()
	overlay.layer = 100
	add_child(overlay)
	var fade := ColorRect.new()
	overlay.add_child(fade)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.color = Color.BLACK
	fade.modulate.a = 0.0

	var shot := create_tween().set_parallel()
	shot.tween_method(func(t: float):
		camera.position = (parked + Vector3(-3.2, 2.0, 3.0)).lerp(Vector3(-8, 8, 21), t)
		camera.look_at((parked + Vector3(0, 0.9, 0)).lerp(Vector3(-1.2, 1.45, 6.5), t)),
		0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	shot.tween_callback(func(): _shop._on_power(false)).set_delay(1.35)
	if _car:
		shot.tween_property(_car, "global_position", parked + Vector3(13, 0, 0), 2.5).set_delay(1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	shot.tween_property(fade, "modulate:a", 1.0, 0.8).set_delay(3.0)
	await shot.finished

	var art := TextureRect.new()
	overlay.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture = load("res://assets/ui/gun_sonu.png")
	art.modulate.a = 0.0
	var card := create_tween()
	card.tween_property(art, "modulate:a", 1.0, 0.4)
	card.tween_interval(2.25)
	card.tween_property(art, "modulate:a", 0.0, 0.35)
	await card.finished

	if _car:
		_car.global_position = parked
	_player.global_position = Shop.PLAYER_START
	_player._yaw = 0.0
	_player._pitch = 0.0
	_player.rotation = Vector3.ZERO
	_player.camera.rotation = Vector3.ZERO
	_player.camera.make_current()
	Game.next_day()
	_shop._on_power(TankSim.power_on)
	var morning := create_tween()
	morning.tween_property(fade, "modulate:a", 0.0, 0.6)
	await morning.finished
	overlay.queue_free()
	camera.queue_free()
	_player.set_physics_process(true)
	_player.set_process_unhandled_input(true)
	_hud.show()
	Input.mouse_mode = old_mouse
	running = false
