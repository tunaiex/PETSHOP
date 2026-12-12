class_name Builder
extends Node3D
## Yerleştirme modu: satın alınan ya da taşınan eşya imlecin baktığı yere gelir.
## Döndürülebilir, çakışırsa kırmızı olur. Onaylanınca Game.furniture'a yazılır.

signal state_changed()

## Kapı önü boş kalmalı (müşteri girişi)
## Kapı önü boş kalmalı (müşteri girişi): kapının içerisinde 2,1 x 1,4 m (Shop.DOOR'dan hesaplanır)
static func door_zone() -> PackedVector2Array:
	var d: Vector3 = Shop.DOOR
	return PackedVector2Array([Vector2(d.x - 1.05, d.z - 1.4), Vector2(d.x + 1.05, d.z - 1.4), Vector2(d.x + 1.05, d.z + 1.25), Vector2(d.x - 1.05, d.z + 1.25)])


const SNAP := 0.05
const ROT_STEP := 15.0

var player: Player
var shop: Shop
var active: bool = false
var type: String = ""
var moving_uid: int = -1
var rot: float = 0.0
var pos := Vector2.ZERO
var height := 0.0
var support_uid := -1
var valid: bool = false
var reason: String = ""

var _ghost: Node3D
var _ghost_mat: StandardMaterial3D
var _foot_mat: StandardMaterial3D
var _orig: Dictionary = {}
var _wall_found := false
## Kurulum modunda (yukarıdan kamera) eşya, ekrandaki parmağın/farenin altına gelir.
var aim_cam: Camera3D = null
var aim_screen := Vector2(-1, -1)


func start_new(t: String) -> void:
	cancel()
	type = t
	moving_uid = -1
	rot = 0.0
	_begin()


func start_move(uid: int) -> void:
	cancel()
	var e: Dictionary = Game.furniture_by_uid(uid)
	if e.is_empty():
		return
	type = e.type
	moving_uid = uid
	rot = float(e.rot)
	_orig = e.duplicate()
	var n: Node3D = shop.node_for(uid)
	if n:
		n.visible = false
		_set_collision(n, false)
	_begin()


func _begin() -> void:
	active = true
	height = 0.0
	support_uid = -1
	var info: Dictionary = FurnitureDB.item(type)
	_ghost = Node3D.new()
	add_child(_ghost)
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.albedo_color = Color(0.3, 1.0, 0.5, 0.25)
	_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_foot_mat = _ghost_mat.duplicate()
	_foot_mat.albedo_color = Color(0.3, 1.0, 0.5, 0.55)
	var h: float = max(0.05, float(info.height))
	MeshKit.box(_ghost, Vector3(info.size.x, h, info.size.y), Vector3(0, h * 0.5, 0), _ghost_mat)
	MeshKit.box(_ghost, Vector3(info.size.x + 0.04, 0.01, info.size.y + 0.04), Vector3(0, 0.006, 0), _foot_mat)
	# Ön yüz oku (müşteri tarafı)
	var arrow := MeshKit.box(_ghost, Vector3(0.12, 0.02, 0.35), Vector3(0, 0.02, info.size.y * 0.5 + 0.22), _foot_mat)
	arrow.name = "Arrow"
	var lbl := Label3D.new()
	lbl.visible = false
	lbl.text = "%s\nön yüz ↓" % info.name
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 32
	lbl.pixel_size = 0.004
	lbl.position = Vector3(0, h + 0.25, 0)
	lbl.no_depth_test = true
	_ghost.add_child(lbl)
	state_changed.emit()


func rotate_by(deg: float) -> void:
	rot = fposmod(rot + deg, 360.0)


func _process(_delta: float) -> void:
	if not active or player == null:
		return
	var cam: Camera3D = player.camera
	var origin: Vector3 = cam.global_position
	var dir: Vector3 = -cam.global_transform.basis.z
	var reach := 6.0
	if aim_cam and is_instance_valid(aim_cam):
		origin = aim_cam.project_ray_origin(aim_screen)
		dir = aim_cam.project_ray_normal(aim_screen)
		reach = 80.0
	var hit := Vector3.ZERO
	if dir.y < -0.05:
		var t: float = -origin.y / dir.y
		t = clamp(t, 0.0 if reach > 6.0 else 1.0, reach)
		hit = origin + dir * t
	else:
		hit = origin + Vector3(dir.x, 0, dir.z).normalized() * 3.0
	height = 0.0
	support_uid = -1
	_wall_found = false
	if FurnitureDB.item(type).get("wall_sign", false):
		var mount := _wall_mount(origin, dir, reach)
		if not mount.is_empty():
			hit = mount.position
			height = hit.y
			rot = mount.rotation
			_wall_found = true
	elif dir.y < -.05 and (FurnitureDB.is_pen(type) or FurnitureDB.is_tank(type)):
		for e in Game.furniture:
			if not FurnitureDB.item(e.type).get("placement_surface", false) or int(e.uid) == moving_uid:
				continue
			var top := float(e.get("y",0))+float(FurnitureDB.item(e.type).height)
			var distance := (top-origin.y)/dir.y
			if distance < .18 or distance > reach or top < height:
				continue
			var surface_hit := origin + dir*distance
			if Geometry2D.is_point_in_polygon(Vector2(surface_hit.x,surface_hit.z),FurnitureDB.corners(e.type,Vector2(e.x,e.z),float(e.rot))):
				hit = surface_hit
				height = top
				support_uid = int(e.uid)
	pos = Vector2(snapped(hit.x, SNAP), snapped(hit.z, SNAP))
	_ghost.position = Vector3(pos.x, height, pos.y)
	_ghost.rotation = Vector3(0, deg_to_rad(rot), 0)
	_validate()
	var col := Color(0.3, 1.0, 0.5) if valid else Color(1.0, 0.3, 0.25)
	_ghost_mat.albedo_color = Color(col, 0.22)
	_foot_mat.albedo_color = Color(col, 0.6)


## The back and side walls can accept signs; the shopfront is glass.
func _wall_mount(origin: Vector3, direction: Vector3, reach: float = 6.0) -> Dictionary:
	var room := Shop.ROOM
	var walls := [
		[Vector3(room.position.x, 0, 0), Vector3.RIGHT, 90.0],
		[Vector3(room.end.x, 0, 0), Vector3.LEFT, -90.0],
		[Vector3(0, 0, room.position.y), Vector3.BACK, 0.0],
	]
	var nearest := reach
	var result := {}
	for wall in walls:
		var normal: Vector3 = wall[1]
		var facing := normal.dot(direction)
		if facing >= -0.001:
			continue
		var anchor: Vector3 = wall[0]
		var distance := normal.dot(anchor - origin) / facing
		if distance <= 0.1 or distance >= nearest:
			continue
		var hit := origin + direction * distance
		if hit.y < 1.30 or hit.y > 2.95 or not room.grow(0.02).has_point(Vector2(hit.x, hit.z)):
			continue
		nearest = distance
		hit += normal * 0.075
		hit.y = snappedf(clampf(hit.y - 0.18, 1.35, 2.57), SNAP)
		result = {"position": hit, "rotation": wall[2]}
	return result


func _validate() -> void:
	valid = false
	var info: Dictionary = FurnitureDB.item(type)
	if info.get("wall_sign", false) and not _wall_found:
		reason = "Tabelayı asmak için iç duvara bak"
		return
	var mine: PackedVector2Array = FurnitureDB.corners(type, pos, rot)
	var r := Shop.ROOM
	if type == "sepet_standi":
		r.size.y += 2.25
	var support := Game.furniture_by_uid(support_uid)
	if not support.is_empty() and Game.shelf_total(support) > 0:
		reason = "Önce masadaki ürünleri kaldır"
		return
	for c in mine:
		if support_uid >= 0 and (support.is_empty() or not Geometry2D.is_point_in_polygon(c,FurnitureDB.corners(support.type,Vector2(support.x,support.z),float(support.rot)))):
			reason = "Eşya masaya tam oturmalı"
			return
		if c.x < r.position.x - 0.04 or c.y < r.position.y - 0.04 or c.x > r.end.x + 0.04 or c.y > r.end.y + 0.04:
			reason = "Dükkânın içine sığmıyor"
			return
	if not info.get("walkable", false) and FurnitureDB.polys_overlap(mine, door_zone()):
		reason = "Kapının önünü kapatma"
		return
	for e in Game.furniture:
		if int(e.uid) in [moving_uid,support_uid] or (moving_uid >= 0 and int(e.get("support",-1)) == moving_uid):
			continue
		var other: Dictionary = FurnitureDB.item(e.type)
		var both_signs: bool = info.get("wall_sign", false) and other.get("wall_sign", false)
		if not both_signs and (other.get("walkable", false) or info.get("walkable", false)):
			continue
		if height < float(e.get("y",0)) + float(other.height) - .015 and float(e.get("y",0)) < height + float(info.height) - .015 and FurnitureDB.polys_overlap(mine, FurnitureDB.corners(e.type, Vector2(e.x, e.z), e.rot)):
			reason = "Başka bir eşyaya çarpıyor"
			return
	# Oyuncunun içine koyma
	var pp := Vector2(player.global_position.x, player.global_position.z)
	if aim_cam == null and not info.get("walkable", false) and FurnitureDB.polys_overlap(mine, _player_square(pp)):
		reason = "Üstünde duruyorsun"
		return
	reason = ""
	valid = true


func _player_square(p: Vector2) -> PackedVector2Array:
	var r := 0.3
	return PackedVector2Array([p + Vector2(-r, -r), p + Vector2(r, -r), p + Vector2(r, r), p + Vector2(-r, r)])


## Onayla. Yeni eşyaysa parayı öder. Başarılıysa true.
func confirm() -> bool:
	if not active:
		return false
	if not valid:
		Game.notify.emit("Buraya konamaz: " + reason, "bad")
		return false
	if moving_uid < 0:
		var info: Dictionary = FurnitureDB.item(type)
		if info.has("max") and Game.count_furniture(type) >= int(info.max):
			Game.notify.emit("Bundan en fazla %d tane olabilir." % int(info.max), "bad")
			return false
		if not Game.spend(int(info.price)):
			return false
		Game.add_furniture(type, pos.x, pos.y, rot, height, support_uid)
		Game.notify.emit("%s yerleştirildi." % info.name, "good")
	else:
		var n: Node3D = shop.node_for(moving_uid)
		if n:
			n.visible = true
			_set_collision(n, true)
		Game.move_furniture(moving_uid, pos.x, pos.y, rot, height, support_uid)
	_end()
	return true


func cancel() -> void:
	if not active:
		return
	if moving_uid >= 0:
		var n: Node3D = shop.node_for(moving_uid)
		if n:
			n.visible = true
			_set_collision(n, true)
	_end()


func _end() -> void:
	active = false
	moving_uid = -1
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	state_changed.emit()


func _set_collision(n: Node, on: bool) -> void:
	for b in n.find_children("*", "CollisionObject3D", true, false):
		var co: CollisionObject3D = b
		if on:
			co.collision_layer = co.get_meta("_layer", co.collision_layer)
		else:
			co.set_meta("_layer", co.collision_layer)
			co.collision_layer = 0
