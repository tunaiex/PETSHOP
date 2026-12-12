extends SceneTree
## Eşya ikonları ve personel aday portreleri (oyun motoruyla çizilir).
## Çalıştırma (ekranlı ya da xvfb + lavapipe):
##   godot --rendering-method mobile --path . -s res://tools/ikon_portre.gd -- esya     (eksik furn_*.png ikonları)
##   godot --rendering-method mobile --path . -s res://tools/ikon_portre.gd -- esya_hepsi
##   godot --rendering-method mobile --path . -s res://tools/ikon_portre.gd -- portre   (assets/ui/portre/*.png)
## Çıktılar: assets/ui/icons/furn_<id>.png (256x256, saydam), assets/ui/portre/<model>.png (240x300)

const ICON_DIR := "res://assets/ui/icons/"
const PORTRE_DIR := "res://assets/ui/portre/"
const STUDIO := Vector3(300, 0, 300)

var _vp: SubViewport
var _cam: Camera3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if args.size() > 0 else "esya"
	var game = root.get_node("Game")
	game.new_game("orta")
	game.minute = 12 * 60
	var main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	for i in 8:
		await process_frame
	if main.hud:
		main.hud.visible = false
	_vp = SubViewport.new()
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(_vp)
	_cam = Camera3D.new()
	_vp.add_child(_cam)
	_cam.current = true
	var key := OmniLight3D.new()
	key.omni_range = 12.0
	key.light_energy = 1.4
	key.shadow_enabled = false
	root.add_child(key)
	var fill := OmniLight3D.new()
	fill.omni_range = 12.0
	fill.light_energy = 0.6
	fill.light_color = Color(0.85, 0.9, 1.0)
	root.add_child(fill)
	if mode.begins_with("esya"):
		await _icons(main, mode == "esya_hepsi", key, fill)
	else:
		await _portraits(key, fill)
	quit()


func _env(bg: Color, transparent: bool) -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = bg
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.82, 0.84, 0.86)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 6.0
	_vp.transparent_bg = transparent
	return e


func _icons(main, all: bool, key: OmniLight3D, fill: OmniLight3D) -> void:
	_vp.size = Vector2i(256, 256)
	_cam.environment = _env(Color(0, 0, 0, 0), true)
	_cam.fov = 28.0
	var game = root.get_node("Game")
	for id in FurnitureDB.ITEMS.keys():
		var info: Dictionary = FurnitureDB.item(id)
		if info.get("hidden", false):
			continue
		var out: String = ICON_DIR + "furn_%s.png" % id
		if not all and FileAccess.file_exists(out):
			continue
		var e: Dictionary = game.add_furniture(id, STUDIO.x, STUDIO.z, 0.0)
		game.furniture_changed.emit()
		for i in 4:
			await process_frame
		var n: Node3D = main.shop.node_for(int(e.uid))
		if n == null:
			print("ATLANDI ", id)
			continue
		n.position = STUDIO
		# Temas gölgelerini gizle (saydam ikonda leke bırakmasın)
		for m in n.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).material_override is ShaderMaterial and str(((m as MeshInstance3D).material_override as ShaderMaterial).shader.resource_path).contains("blob"):
				m.visible = false
		var size := Vector3(info.size.x, max(0.1, float(info.height)), info.size.y)
		var center := STUDIO + Vector3(0, size.y * 0.5, 0)
		if info.get("wall_sign", false):
			center.y = float(info.height) * 0.5
		var radius: float = size.length() * 0.5
		var dist: float = radius / sin(deg_to_rad(_cam.fov * 0.5)) * 1.02
		var dir := Vector3(sin(deg_to_rad(32.0)), 0.42, cos(deg_to_rad(32.0))).normalized()
		_cam.global_position = center + dir * dist
		_cam.look_at(center, Vector3.UP)
		key.global_position = center + Vector3(2.0, 3.0, 3.0) * max(1.0, radius)
		fill.global_position = center + Vector3(-3.0, 1.5, 2.0) * max(1.0, radius)
		for i in 6:
			await process_frame
		var img := _vp.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(out))
		print("IKON ", id)
		game.furniture.erase(game.furniture_by_uid(int(e.uid)))
		game.furniture_changed.emit()
		await process_frame


const MODELS := [
	"genc_kadin_01", "genc_kadin_02", "genc_erkek_01", "genc_erkek_02",
	"musteri_kadin_01", "musteri_kadin_02", "musteri_kadin_03", "musteri_kadin_04", "musteri_kadin_05",
	"musteri_kadin_06", "musteri_kadin_07", "musteri_kadin_08", "musteri_kadin_09", "musteri_kadin_10",
	"musteri_erkek_01", "musteri_erkek_02", "musteri_erkek_03", "musteri_erkek_04", "musteri_erkek_05",
	"musteri_erkek_06", "musteri_erkek_07", "musteri_erkek_08", "musteri_erkek_09", "musteri_erkek_10",
	"kasiyer_kadin", "bakimci_erkek", "yasli_erkek_02", "yasli_kadin_01",
]


func _portraits(key: OmniLight3D, fill: OmniLight3D) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PORTRE_DIR))
	_vp.size = Vector2i(240, 300)
	_cam.environment = _env(Color(0.74, 0.76, 0.78), false)
	_cam.fov = 24.0
	var only: String = OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
	for m in MODELS:
		if only != "" and m != only:
			continue
		var path := "res://assets/models/characters/%s.glb" % m
		if not ResourceLoader.exists(path):
			continue
		var holder := Node3D.new()
		root.add_child(holder)
		holder.global_position = STUDIO
		var inst: Node3D = (load(path) as PackedScene).instantiate()
		inst.rotation.y = PI
		holder.add_child(inst)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var ap: AnimationPlayer = RocketboxAnim.setup(inst, rng)
		if ap:
			ap.play("idle")
			ap.advance(0.4)
			ap.pause()
		await process_frame
		await process_frame
		var head := STUDIO + Vector3(0, 1.62, 0)
		var sks := inst.find_children("*", "Skeleton3D", true, false)
		if not sks.is_empty():
			var sk: Skeleton3D = sks[0]
			var b := sk.find_bone("Bip01 Head")
			if b >= 0:
				head = sk.global_transform * sk.get_bone_global_pose(b).origin
		# Model -Z'ye bakar (Basis.looking_at kuralı); kamera önünde, hafif yandan
		var aim := head + Vector3(0, -0.04, 0)
		var dir := Vector3(0.28, 0.06, -1.0).normalized()
		_cam.global_position = aim + dir * 1.68
		_cam.look_at(aim, Vector3.UP)
		key.global_position = aim + Vector3(0.9, 0.8, -1.4)
		fill.global_position = aim + Vector3(-1.2, 0.2, -1.0)
		for i in 6:
			await process_frame
		var img := _vp.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path(PORTRE_DIR + m + ".png"))
		print("PORTRE ", m)
		holder.queue_free()
		await process_frame
