extends Control

var tank: Aquarium
var hud: HUD
var camera: Camera3D
var options: OptionButton
var hint: Label
var overhead := false
var angle := 0.0


func setup(aq: Aquarium, interface: HUD) -> void:
	tank = aq
	hud = interface
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	camera = Camera3D.new()
	tank.add_child(camera)
	camera.near = .008
	_view()
	var bar := VBoxContainer.new()
	add_child(bar)
	bar.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	bar.offset_left = -274
	bar.offset_right = 274
	bar.offset_top = -98
	bar.offset_bottom = -12
	var tools := HBoxContainer.new()
	bar.add_child(tools)
	options = OptionButton.new()
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.custom_minimum_size.y = 50
	tools.add_child(options)
	options.item_selected.connect(func(_index): _selection_changed())
	hud._btn(tools, "Döndür", _rotate)
	hud._btn(tools, "Açı", func(): overhead = not overhead; _view())
	hud._btn(tools, "Bitir", func(): hud.open_tank(tank))
	hint = hud._lbl("Dekoru seç, sonra tank tabanına dokun.", 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(hint)
	_fill_options()


func _view() -> void:
	var bed := tank.decor_bed()
	var center := Vector3(bed.get_center().x, tank.decor_floor(), bed.get_center().y)
	var inside_height := tank.decor_view_height()
	if overhead:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.size = maxf(bed.size.x*1.13, bed.size.y*2.2)
		camera.position = center + Vector3.UP * inside_height
		camera.look_at(tank.to_global(center), tank.global_basis.z)
	else:
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 90
		camera.position = Vector3(center.x,center.y+inside_height,bed.end.y-.006)
		camera.look_at(tank.to_global(center + Vector3.UP*.045))
	camera.make_current()


func _fill_options(selection: int = 0) -> void:
	options.clear()
	var data := tank.data()
	for index in data.decor.size():
		var item: Dictionary = FurnitureDB.DECOR.get(data.decor[index], {})
		options.add_item("Taşı · %d. %s" % [index+1,item.get("name",data.decor[index])])
		options.set_item_metadata(options.item_count-1,index)
	for key in FurnitureDB.decor_for(bool(data.salt)):
		var item: Dictionary = FurnitureDB.DECOR[key]
		options.add_item("Ekle · %s (%d ₺)" % [item.name,item.price])
		options.set_item_metadata(options.item_count-1,key)
		options.set_item_disabled(options.item_count-1, data.decor.size() >= FurnitureDB.MAX_DECOR or not Game.can_afford(int(item.price)))
	options.select(clampi(selection,0,options.item_count-1))
	_selection_changed()


func _selection_changed() -> void:
	var value = options.get_selected_metadata()
	var entry: Dictionary = tank.data().get("decor_layout", {}).get(str(value), {})
	angle = float(entry.get("rot",0))


func _rotate() -> void:
	angle = fposmod(angle + PI/4, TAU)
	var value = options.get_selected_metadata()
	var layout: Dictionary = tank.data().get_or_add("decor_layout",{})
	if value is int and layout.has(str(value)):
		layout[str(value)].rot = angle
		Game.tank_changed.emit(tank.tank_id)
	hint.text = "Dönüş %d° · Tabanı seç" % roundi(rad_to_deg(angle))


func _unhandled_input(event: InputEvent) -> void:
	if not is_instance_valid(tank):
		hud.close_panel()
		return
	var tap: bool = event is InputEventScreenTouch and event.pressed
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not tap and not click:
		return
	var ray_start := tank.to_local(camera.project_ray_origin(event.position))
	var ray_end := tank.to_local(camera.project_ray_origin(event.position) + camera.project_ray_normal(event.position))
	var direction := ray_end - ray_start
	if absf(direction.y) < .0001:
		return
	var distance := (tank.decor_floor() - ray_start.y) / direction.y
	if distance <= 0:
		return
	var point := ray_start + direction*distance
	if not tank.decor_bed().has_point(Vector2(point.x,point.z)):
		return
	get_viewport().set_input_as_handled()
	_place(Vector2(point.x,point.z))


func _place(point: Vector2) -> void:
	var value = options.get_selected_metadata()
	var data := tank.data()
	var index: int
	if value is int:
		index = value
	else:
		if not FurnitureDB.DECOR.has(value) or data.decor.size() >= FurnitureDB.MAX_DECOR:
			return
		if not Game.spend(int(FurnitureDB.DECOR[value].price)):
			return
		index = data.decor.size()
		data.decor.append(value)
	var layout: Dictionary = data.get_or_add("decor_layout",{})
	layout[str(index)] = {"x": point.x, "z": point.y, "rot": angle}
	Game.tank_changed.emit(tank.tank_id)
	_fill_options(index)
	hint.text = "Yerleştirildi. Başka bir noktaya dokunarak taşıyabilirsin."


func _exit_tree() -> void:
	if is_instance_valid(camera):
		camera.queue_free()
	if is_instance_valid(hud) and is_instance_valid(hud.player):
		hud.player.camera.make_current()
