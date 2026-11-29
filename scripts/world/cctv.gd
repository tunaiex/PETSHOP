class_name CCTV
extends Node3D
## Güvenlik kamera sistemi: dükkânın farklı yerlerinde 6 sabit kamera.
## Her kamera bir SubViewport'a çizer; HUD'daki izleme ekranı bu dokuları gösterir.
## Görüntü sadece ekran açıkken güncellenir (telefonda performans için).
## Doküman: https://docs.godotengine.org/en/stable/tutorials/rendering/viewports.html

const MODEL := "res://assets/models/store/bina/security_camera_a.glb"
## ad, kameranın asılı olduğu nokta, baktığı nokta
const CAMS := [
	["GİRİŞ", Vector3(-6.75, 2.6, 4.35), Vector3(1.5, 0.6, 0.5)],
	["KASA", Vector3(7.0, 2.7, 4.5), Vector3(2.5, 0.8, 2.0)],    # sahnede zaten bir kamera var
	["SATIŞ ALANI", Vector3(6.75, 2.6, -3.2), Vector3(-2.5, 0.5, 1.8)],
	["KEDİ & KÖPEK", Vector3(2.2, 2.6, -3.85), Vector3(-4.2, 0.35, -6.4)],
	["ARKA AVLU", Vector3(2.0, 2.9, -7.45), Vector3(-2.5, 0.0, -11.0)],
	["DÜKKÂN ÖNÜ", Vector3(8.25, 3.1, 7.55), Vector3(-1.0, 0.4, 5.2)],
]
const RES := Vector2i(400, 225)
const HIDE_LAYER := 1 << 19   ## kamera gövdeleri kendi görüntüsüne girmesin

var viewports: Array = []   ## SubViewport
var names: Array = []
var _active := false
var _tick := 0.0
var _env_done := false


func setup() -> void:
	for c in CAMS:
		names.append(c[0])
		var mount: Vector3 = c[1]
		var target: Vector3 = c[2]
		if ResourceLoader.exists(MODEL) and c[0] != "KASA":
			var m: Node3D = (load(MODEL) as PackedScene).instantiate()
			FurnitureDB.hide_collision_meshes(m)
			add_child(m)
			m.global_position = mount
			var flat := Vector3(target.x, mount.y, target.z)
			if flat.distance_to(mount) > 0.1:
				m.look_at(flat, Vector3.UP)
				m.rotate_y(PI)
			for v in m.find_children("*", "VisualInstance3D", true, false):
				(v as VisualInstance3D).layers = HIDE_LAYER
		var vp := SubViewport.new()
		vp.size = RES
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 1024
		add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 78.0
		cam.far = 60.0
		vp.add_child(cam)
		cam.cull_mask &= ~HIDE_LAYER
		cam.global_position = mount + (target - mount).normalized() * 0.3 + Vector3(0, -0.1, 0)
		cam.look_at(target, Vector3.UP)
		cam.current = true
		viewports.append(vp)


func texture(i: int) -> Texture2D:
	return (viewports[i] as SubViewport).get_texture()


## İzleme ekranı açıkken kameralar çalışır (saniyede ~8 kare, güvenlik kamerası hissi)
func set_active(on: bool) -> void:
	_active = on
	if on and not _env_done:
		_env_done = true
		# Ana ortamın kopyası, parlama (glow) kapalı: küçük LDR görüntüde lambalar her yeri beyaza boğmasın
		var we := get_world_3d().environment if get_world_3d() else null
		if we:
			var e := we.duplicate() as Environment
			e.glow_enabled = false
			e.tonemap_exposure = min(e.tonemap_exposure, 1.0)
			for vp in viewports:
				((vp as SubViewport).get_child(0) as Camera3D).environment = e
	for vp in viewports:
		(vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE if on else SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	if not _active:
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.125
	for vp in viewports:
		(vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
