class_name BuildMode
extends Node3D
## Kurulum modu (Sims'teki "inşa" gibi): oyun durur, kamera dükkânın üstüne çıkar,
## tavan ve kameraya bakan duvarlar gizlenir. Eşyalar fareyle / parmakla seçilip yerleştirilir.
##  Masaüstü: sol tık yerleştir/seç • sağ tık sürükle döndür • orta tık ya da boşlukta sol tık sürükle kaydır
##            teker yakınlaştır • Q/E kamerayı 45° döndür • R eşyayı döndür • WASD kaydır • Del sat • Esc çık
##  Dokunmatik: tek parmak sürükle kaydır (eşya seçiliyken eşyayı taşır) • iki parmak yakınlaştır/döndür
## Doküman: https://docs.godotengine.org/en/stable/classes/class_camera3d.html#class-camera3d-method-project-ray-origin

signal changed()

const PITCH := deg_to_rad(-58.0)
const DIST_MIN := 4.5
const DIST_MAX := 24.0

var shop: Shop
var hud: Node
var builder: Builder
var player: Player
var touch := false
var cam: Camera3D

var _target := Vector3.ZERO
var _yaw := 0.0
var _yaw_goal := 0.0
var _dist := 13.0
var _dist_goal := 13.0
var _saved_scale := 1.0
var _prev_cam: Camera3D
var _cut: Array = []            ## [MeshInstance3D, eski cast_shadow, tavan mı]
var _cut_yaw := 999.0
var _pointer := Vector2(-1, -1)
var _press_pos := Vector2.ZERO
var _press := false
var _dragged := false
var _drag_btn := 0
var _touches := {}               ## index -> konum
var _pinch_d := 0.0
var _pinch_a := 0.0
var ui_rects: Array = []         ## panelin kapladığı ekran alanları (tıklama oraya düşerse yok say)


func enter(s: Shop, b: Builder, p: Player, is_touch: bool) -> void:
	shop = s
	builder = b
	player = p
	touch = is_touch
	_saved_scale = Game.time_scale
	Game.time_scale = 0.0
	_prev_cam = get_viewport().get_camera_3d()
	cam = Camera3D.new()
	cam.fov = 50.0
	cam.near = 0.1
	cam.far = 220.0
	add_child(cam)
	var r := Shop.ROOM
	_target = Vector3(r.get_center().x, 0, r.get_center().y + 0.4)
	_dist = clampf(maxf(r.size.x, r.size.y) * 1.15, 9.0, 18.0)
	_dist_goal = _dist
	_yaw = 0.0
	_yaw_goal = 0.0
	_place_camera()
	cam.current = true
	_collect_cut()
	_apply_cut(true)
	builder.aim_cam = cam
	builder.aim_screen = get_viewport().get_visible_rect().size * 0.5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func exit() -> void:
	builder.cancel()
	builder.aim_cam = null
	_apply_cut(false)
	Game.time_scale = _saved_scale if _saved_scale > 0.0 else 1.0
	if is_instance_valid(_prev_cam):
		_prev_cam.current = true
	_free_player()
	queue_free()


## Oyuncu yeni konan bir eşyanın içinde kaldıysa kapının içine alınır.
func _free_player() -> void:
	if player == null:
		return
	var pp := Vector2(player.global_position.x, player.global_position.z)
	var sq := PackedVector2Array([pp + Vector2(-0.3, -0.3), pp + Vector2(0.3, -0.3), pp + Vector2(0.3, 0.3), pp + Vector2(-0.3, 0.3)])
	for e in Game.furniture:
		if FurnitureDB.item(e.type).get("walkable", false) or float(e.get("y", 0)) > 0.5:
			continue
		if FurnitureDB.polys_overlap(sq, FurnitureDB.corners(e.type, Vector2(e.x, e.z), float(e.rot))):
			player.global_position = shop.entrance
			return


# ------------------------------------------------------------------ Kamera

func _place_camera() -> void:
	var back := Vector3(sin(_yaw), 0, cos(_yaw))
	var off := back * cos(PITCH) * _dist + Vector3.UP * -sin(PITCH) * _dist
	cam.global_position = _target + off
	cam.look_at(_target, Vector3.UP)


func rotate_cam(deg: float) -> void:
	_yaw_goal += deg_to_rad(deg)


func zoom(f: float) -> void:
	_dist_goal = clampf(_dist_goal * f, DIST_MIN, DIST_MAX)


func pan(screen_delta: Vector2) -> void:
	var k: float = _dist * 0.0016
	var right := Vector3(cos(_yaw), 0, -sin(_yaw))
	var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
	_target += (-right * screen_delta.x + fwd * screen_delta.y) * k
	_clamp_target()


func _clamp_target() -> void:
	var r := Shop.ROOM.grow(2.5)
	_target.x = clampf(_target.x, r.position.x, r.end.x)
	_target.z = clampf(_target.z, r.position.y, r.end.y)


func _process(delta: float) -> void:
	if cam == null:
		return
	# Klavye ile kaydırma (oyun durmuş olsa da gerçek zamanla)
	var kv := Vector2.ZERO
	if not touch:
		kv = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if kv == Vector2.ZERO:
			kv = Vector2(float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT)), float(Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_UP)))
	if kv != Vector2.ZERO:
		var right := Vector3(cos(_yaw), 0, -sin(_yaw))
		var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw))
		_target += (right * kv.x - fwd * kv.y) * delta * (2.0 + _dist * 0.45)
		_clamp_target()
	var a: float = 1.0 - exp(-delta * 10.0)
	_yaw = lerp_angle(_yaw, _yaw_goal, a)
	_dist = lerpf(_dist, _dist_goal, a)
	_place_camera()
	if absf(angle_difference(_yaw, _cut_yaw)) > deg_to_rad(8.0):
		_apply_cut(true)
	if not touch and _pointer.x >= 0.0:
		builder.aim_screen = _pointer


# ------------------------------------------------------------------ Kesit (tavan ve öndeki duvarlar)

func _collect_cut() -> void:
	_cut.clear()
	var room := Shop.ROOM
	var near_box := room.grow(6.0)
	var skip: Array = []
	if shop.has_method("furniture_root"):
		skip.append(shop.furniture_root())
	for mi in shop.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if not m.is_visible_in_tree() or m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var bad := false
		for s in skip:
			if s and (s as Node).is_ancestor_of(m):
				bad = true
				break
		if bad:
			continue
		var box: AABB = m.global_transform * m.get_aabb()
		var c := box.get_center()
		if not near_box.has_point(Vector2(c.x, c.z)):
			continue
		if box.size.x > 30.0 or box.size.z > 30.0:
			continue  # zemin, asfalt gibi büyük düzlemler
		var ceiling: bool = box.position.y > 2.45 and room.grow(1.2).has_point(Vector2(c.x, c.z))
		var tall: bool = box.end.y > 1.25
		if ceiling or tall:
			_cut.append([m, m.cast_shadow, ceiling, box])


## Tavanı ve kameranın tarafındaki duvar/cephe parçalarını görünmez yapar (gölgeleri kalır).
func _apply_cut(on: bool) -> void:
	_cut_yaw = _yaw
	var room := Shop.ROOM
	var c := Vector2(room.get_center().x, room.get_center().y)
	var d := Vector2(sin(_yaw), cos(_yaw))
	var half: float = absf(d.x) * room.size.x * 0.5 + absf(d.y) * room.size.y * 0.5
	for item in _cut:
		var m: MeshInstance3D = item[0]
		if not is_instance_valid(m):
			continue
		var hide := false
		if on:
			var box: AABB = item[3]
			var bc := Vector2(box.get_center().x, box.get_center().z)
			var along: float = (bc - c).dot(d)
			hide = bool(item[2]) or along > half - 0.9
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if hide else item[1]


# ------------------------------------------------------------------ Giriş

func _over_ui(p: Vector2) -> bool:
	for r in ui_rects:
		if (r as Rect2).has_point(p):
			return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if cam == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if builder.active:
					builder.cancel()
				elif hud:
					hud.close_build_mode.call_deferred()
			KEY_Q:
				rotate_cam(-45.0)
			KEY_E:
				rotate_cam(45.0)
			KEY_R:
				if builder.active:
					builder.rotate_by(45.0 if not event.shift_pressed else Builder.ROT_STEP)
			KEY_DELETE, KEY_BACKSPACE:
				sell_selected()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if builder.active:
					builder.confirm()
			KEY_EQUAL, KEY_KP_ADD:
				zoom(0.85)
			KEY_MINUS, KEY_KP_SUBTRACT:
				zoom(1.18)
			_:
				return
		get_viewport().set_input_as_handled()
		return
	if touch:
		_touch_input(event)
	else:
		_mouse_input(event)


func _mouse_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pointer = event.position
		if _press:
			if event.position.distance_to(_press_pos) > 8.0:
				_dragged = true
			if _dragged:
				if _drag_btn == MOUSE_BUTTON_RIGHT:
					_yaw_goal -= event.relative.x * 0.008
					_yaw = _yaw_goal
				elif _drag_btn == MOUSE_BUTTON_MIDDLE or (_drag_btn == MOUSE_BUTTON_LEFT and not builder.active):
					pan(event.relative)
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(0.88)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(1.14)
		elif event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if event.pressed:
				_press = true
				_dragged = false
				_drag_btn = event.button_index
				_press_pos = event.position
			else:
				var was_click: bool = _press and not _dragged and _drag_btn == event.button_index
				_press = false
				if was_click and event.button_index == MOUSE_BUTTON_LEFT:
					_click(event.position)
				elif was_click and event.button_index == MOUSE_BUTTON_RIGHT and builder.active:
					builder.rotate_by(45.0)


func _touch_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _over_ui(event.position):
				return
			_touches[event.index] = event.position
			if _touches.size() == 1:
				_press_pos = event.position
				_dragged = false
				if builder.active:
					builder.aim_screen = event.position
			elif _touches.size() == 2:
				_pinch_start()
		else:
			if not _touches.has(event.index):
				return
			var single: bool = _touches.size() == 1
			_touches.erase(event.index)
			if single and not _dragged:
				_click(event.position)
			if _touches.size() == 1:
				_dragged = true  # ikinci parmak kalktı: kalan parmak dokunuş sayılmasın
	elif event is InputEventScreenDrag:
		if not _touches.has(event.index):
			return
		_touches[event.index] = event.position
		if _touches.size() >= 2:
			_dragged = true
			_pinch_update()
			return
		if event.position.distance_to(_press_pos) > 14.0:
			_dragged = true
		if _dragged:
			if builder.active:
				builder.aim_screen = event.position   # eşya parmağın altında gezer
			else:
				pan(event.relative)


func _pinch_points() -> Array:
	var v: Array = _touches.values()
	return [v[0], v[1]]


func _pinch_start() -> void:
	var p := _pinch_points()
	_pinch_d = (p[0] as Vector2).distance_to(p[1])
	_pinch_a = ((p[1] as Vector2) - (p[0] as Vector2)).angle()


func _pinch_update() -> void:
	var p := _pinch_points()
	var d: float = (p[0] as Vector2).distance_to(p[1])
	var a: float = ((p[1] as Vector2) - (p[0] as Vector2)).angle()
	if _pinch_d > 10.0 and d > 10.0:
		_dist_goal = clampf(_dist_goal * _pinch_d / d, DIST_MIN, DIST_MAX)
		_dist = _dist_goal
	_yaw_goal -= angle_difference(_pinch_a, a)
	_yaw = _yaw_goal
	_pinch_d = d
	_pinch_a = a


## Tık/dokunuş: eşya seçiliyse yerleştir (dokunmatikte önce oraya taşır), değilse tıklanan eşyayı al.
func _click(p: Vector2) -> void:
	if _over_ui(p):
		return
	if builder.active:
		if touch:
			builder.aim_screen = p
			return
		builder.aim_screen = p
		builder.confirm()
		changed.emit()
		return
	var uid := pick(p)
	if uid >= 0:
		builder.start_move(uid)
		Sfx.play("click", -8.0)
		changed.emit()


## Ekran noktasının altındaki eşya (en üstteki). Yoksa -1.
func pick(p: Vector2) -> int:
	var o := cam.project_ray_origin(p)
	var dir := cam.project_ray_normal(p)
	var best := -1
	var best_y := -1.0
	for e in Game.furniture:
		var info: Dictionary = FurnitureDB.item(e.type)
		var y: float = float(e.get("y", 0.0))
		# Eşyanın üst yüzü ve tabanı arasında birkaç yükseklikte dene (yüksek dolapların yüzüne tıklanınca da)
		var h: float = float(info.get("height", 0.5))
		var poly := FurnitureDB.corners(e.type, Vector2(e.x, e.z), float(e.rot), 0.12 if info.get("wall_sign", false) else 0.0)
		for k in [1.0, 0.6, 0.25, 0.0]:
			var plane_y: float = y + h * k
			if absf(dir.y) < 0.01:
				continue
			var t: float = (plane_y - o.y) / dir.y
			if t <= 0.0:
				continue
			var q := o + dir * t
			if Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), poly):
				if plane_y > best_y:
					best_y = plane_y
					best = int(e.uid)
				break
	return best


func sell_selected() -> void:
	if not builder.active or builder.moving_uid < 0:
		return
	var uid: int = builder.moving_uid
	builder.cancel()
	var err: String = Game.sell_furniture(uid)
	if err != "":
		Game.notify.emit(err, "bad")
	else:
		Game.notify.emit("Eşya satıldı, yarı parası iade edildi.", "info")
		Sfx.play("good", -10.0)
	changed.emit()
