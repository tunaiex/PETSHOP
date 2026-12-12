class_name Player
extends CharacterBody3D
## Birinci şahıs oyuncu. Masaüstünde WASD + fare, telefonda sanal joystick + sağ tarafı sürükleme.

const SPEED := 2.6
const MOUSE_SENS := 0.0025
const TOUCH_SENS := 0.005
const REACH := 2.6

var hud: Node
var camera: Camera3D
var hands: Hands
var ray: RayCast3D
var focus: Object = null

var _yaw: float = 0.0
var _pitch: float = 0.0
var _bob: float = 0.0
var _pushed_cart: FurnitureItem
var _cart_shape := BoxShape3D.new()
const CART_OFFSET := 0.98


func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0, 0.875, 0)
	add_child(cs)
	camera = Camera3D.new()
	camera.position = Vector3(0, 1.62, 0)
	camera.fov = 72.0
	camera.near = 0.03
	camera.current = true
	add_child(camera)
	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -REACH)
	ray.collide_with_areas = false
	ray.collision_mask = 1 | 2  # 2: kapı tabelası gibi yürümeyi engellemeyen etkileşim alanları
	camera.add_child(ray)
	hands = Hands.new()
	camera.add_child(hands)
	Game.carry_changed.connect(_on_carry)


func _on_carry() -> void:
	if is_instance_valid(_pushed_cart):
		stop_pushing_cart()
	if Game.carrying.is_empty():
		hands.clear()
	else:
		hands.hold_box(Game.carrying)
	_yaw = rotation.y
	rotation = Vector3.ZERO


func look(delta_px: Vector2, sens: float) -> void:
	sens *= GameSettings.sensitivity
	_yaw -= delta_px.x * sens
	_pitch = clamp(_pitch - delta_px.y * sens, deg_to_rad(-80), deg_to_rad(80))


func _building() -> bool:
	return hud != null and hud.builder != null and hud.builder.active


func _unhandled_input(event: InputEvent) -> void:
	if hud and hud.is_blocking():
		return
	if _building():
		stop_pushing_cart()
		var b: Builder = hud.builder
		if event is InputEventKey and event.pressed and not event.echo:
			match event.keycode:
				KEY_R:
					b.rotate_by(Builder.ROT_STEP * (-1.0 if event.shift_pressed else 1.0))
				KEY_ESCAPE:
					b.cancel()
				KEY_E, KEY_ENTER:
					b.confirm()
			if event.keycode in [KEY_R, KEY_ESCAPE, KEY_E, KEY_ENTER]:
				return
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				b.rotate_by(Builder.ROT_STEP)
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				b.rotate_by(-Builder.ROT_STEP)
				return
			if event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				b.confirm()
				return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(event.relative, MOUSE_SENS)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not DisplayServer.is_touchscreen_available():
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			else:
				try_interact()
	elif event.is_action_pressed("interact"):
		try_interact()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_G and not Game.carrying.is_empty():
		Game.carry_to_depot()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_B and not Game.carrying.is_empty():
		drop_carrying()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_B and hud:
		hud.open_build_mode()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if hud:
			hud.open_menu()


## Elindekini önüne, yere bırakır.
func drop_carrying() -> void:
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	var p: Vector3 = global_position + fwd.normalized() * 0.75
	Game.drop_carrying(p.x, p.z, rotation.y)
	Sfx.play("click")


func try_interact() -> void:
	if is_instance_valid(_pushed_cart):
		stop_pushing_cart()
		return
	if focus and is_instance_valid(focus) and focus.has_method("interact"):
		focus.interact(self)


func start_pushing_cart(cart: FurnitureItem) -> void:
	if not is_instance_valid(cart) or not cart.cart_available() or not Game.carrying.is_empty():
		return
	var handle := cart.to_global(Vector3(0, 0, -CART_OFFSET))
	var flat_distance := Vector2(handle.x - global_position.x, handle.z - global_position.z).length()
	if flat_distance > 0.35:
		Game.notify.emit("Arabayı itmek için sapın arkasına geç.", "info")
		return
	var forward := cart.global_basis.z
	_yaw = atan2(-forward.x, -forward.z)
	rotation.y = _yaw
	_pitch = -0.57
	_pushed_cart = cart
	cart.player_pushing = true
	_cart_shape.size = Vector3(0.60, 0.84, 0.98)
	hands.grip_cart(cart)


func stop_pushing_cart() -> void:
	if not is_instance_valid(_pushed_cart):
		return
	var cart := _pushed_cart
	_pushed_cart = null
	cart.player_pushing = false
	Game.move_furniture(cart.furniture_uid, cart.position.x, cart.position.z, fposmod(cart.rotation_degrees.y, 360.0))
	if hands.kind() == "cart":
		hands.clear()


func _try_cart_transform() -> bool:
	var cart := _pushed_cart
	var target := global_position - global_basis.z * CART_OFFSET
	target.y = cart.global_position.y
	var basis_to := Basis(Vector3.UP, _yaw + PI)
	if not Shop.ROOM.grow(0.08).has_point(Vector2(target.x, target.z)):
		return false
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = _cart_shape
	params.transform = Transform3D(basis_to, target + Vector3.UP * 0.51)
	params.collision_mask = 1
	var excluded: Array[RID] = [get_rid()]
	var body := cart.cart_body()
	if body:
		excluded.append(body.get_rid())
	params.exclude = excluded
	if not get_world_3d().direct_space_state.intersect_shape(params, 1).is_empty():
		return false
	cart.global_transform = Transform3D(basis_to, target)
	return true


var _repeat_t := 0.0


## Açık koliyle rafa bakarken ETKİLEŞ basılı tutulursa ürünler art arda dizilir.
func _process(delta: float) -> void:
	if Game.carrying.is_empty() or not bool(Game.carrying.get("open", false)) or not (focus is Shelf) or (hud and hud.is_blocking()):
		_repeat_t = 0.0
		return
	var held: bool = Input.is_action_pressed("interact") \
		or (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) \
		or (hud != null and hud.interact_held())
	if not held:
		_repeat_t = 0.0
		return
	_repeat_t += delta
	if _repeat_t >= 0.55:
		_repeat_t -= 0.17
		try_interact()


func _physics_process(delta: float) -> void:
	var previous_position := global_position
	var previous_yaw := rotation.y
	rotation.y = _yaw
	camera.rotation.x = _pitch
	var input := Vector2.ZERO
	if not (hud and hud.is_blocking()):
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if hud:
			input += hud.joystick_vector()
	if input.length() > 1.0:
		input = input.normalized()
	var dir := (transform.basis * Vector3(input.x, 0, input.y))
	var speed := 1.7 if is_instance_valid(_pushed_cart) else SPEED
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	if is_instance_valid(_pushed_cart) and not _try_cart_transform():
		global_position.x = previous_position.x
		global_position.z = previous_position.z
		rotation.y = previous_yaw
		_yaw = previous_yaw
		velocity.x = 0.0
		velocity.z = 0.0
	# Hafif yürüme sallantısı
	var spd := Vector2(velocity.x, velocity.z).length()
	if spd > 0.1:
		_bob += delta * spd * 3.2
	camera.position.y = 1.62 + sin(_bob * 2.0) * 0.025 * clamp(spd / SPEED, 0.0, 1.0)
	if is_instance_valid(_pushed_cart):
		hands.grip_cart(_pushed_cart)
	elif hands.kind() == "cart":
		hands.clear()
	_update_focus()


func _update_focus() -> void:
	focus = null
	if is_instance_valid(_pushed_cart):
		if hud:
			hud.set_prompt("Market arabasını bırak")
		return
	ray.force_raycast_update()
	if ray.is_colliding():
		var c: Object = ray.get_collider()
		if c and c.has_meta("interact"):
			focus = c.get_meta("interact")
	if hud:
		if _building():
			focus = null
			hud.set_prompt("")
		else:
			hud.set_prompt(focus.get_prompt() if focus else "")
