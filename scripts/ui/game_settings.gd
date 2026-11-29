class_name GameSettings
extends RefCounted
## Oyuncu ayarları (kayıttan bağımsız): ses, grafik kalitesi, bakış hassasiyeti, FPS sınırı.
## user://ayarlar.cfg dosyasına ConfigFile ile yazılır.
## Doküman: https://docs.godotengine.org/en/stable/classes/class_configfile.html

const PATH := "user://ayarlar.cfg"
static var volume: float = 0.8          ## 0..1
static var quality: int = 1             ## 0 düşük, 1 orta, 2 yüksek
static var sensitivity: float = 1.0     ## 0.4..2.0 çarpan
static var fps_cap: int = 60
static var _loaded := false


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		volume = float(cf.get_value("ses", "genel", volume))
		quality = int(cf.get_value("grafik", "kalite", quality))
		sensitivity = float(cf.get_value("kontrol", "hassasiyet", sensitivity))
		fps_cap = int(cf.get_value("grafik", "fps", fps_cap))
	elif OS.has_feature("mobile"):
		quality = 0


static func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("ses", "genel", volume)
	cf.set_value("grafik", "kalite", quality)
	cf.set_value("kontrol", "hassasiyet", sensitivity)
	cf.set_value("grafik", "fps", fps_cap)
	cf.save(PATH)


## Sesi, FPS sınırını ve (varsa) sahnedeki gölge/kenar yumuşatma kalitesini uygular
static func apply(tree: SceneTree) -> void:
	load_settings()
	AudioServer.set_bus_volume_db(0, linear_to_db(max(volume, 0.0001)))
	Engine.max_fps = fps_cap
	var vp := tree.root.get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(quality, 0, 2)]
	vp.scaling_3d_scale = [0.75, 1.0, 1.0][clampi(quality, 0, 2)]
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][clampi(quality, 0, 2)], true)
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][clampi(quality, 0, 2)])
