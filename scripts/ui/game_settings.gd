class_name GameSettings
extends RefCounted
## Oyuncu ayarları (kayıttan bağımsız): ses, grafik kalitesi, bakış hassasiyeti, FPS sınırı.
## user://ayarlar.cfg dosyasına ConfigFile ile yazılır.
## Doküman: https://docs.godotengine.org/en/stable/classes/class_configfile.html

const PATH := "user://ayarlar.cfg"
static var volume: float = 0.8          ## 0..1
static var quality: int = 1             ## 0 düşük, 1 orta, 2 yüksek, 3 ultra (bilgisayar)
static var sensitivity: float = 1.0     ## 0.4..2.0 çarpan
static var fps_cap: int = 60
static var vol_sfx: float = 1.0         ## efektler (kasa, kapı, hayvan sesleri)
static var vol_amb: float = 0.8         ## ortam (sokak, akvaryum fokurtusu, yağmur, kalabalık)
static var vol_voice: float = 1.0       ## müşteri konuşmaları
static var show_goals: bool = true      ## sol üstteki görev listesi
static var _loaded := false
const BUSES := ["Efekt", "Ortam", "Konusma"]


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
		vol_sfx = float(cf.get_value("ses", "efekt", vol_sfx))
		vol_amb = float(cf.get_value("ses", "ortam", vol_amb))
		vol_voice = float(cf.get_value("ses", "konusma", vol_voice))
		show_goals = bool(cf.get_value("arayuz", "gorevler", show_goals))
	elif OS.has_feature("mobile"):
		quality = 0


static func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("ses", "genel", volume)
	cf.set_value("grafik", "kalite", quality)
	cf.set_value("kontrol", "hassasiyet", sensitivity)
	cf.set_value("grafik", "fps", fps_cap)
	cf.set_value("ses", "efekt", vol_sfx)
	cf.set_value("ses", "ortam", vol_amb)
	cf.set_value("ses", "konusma", vol_voice)
	cf.set_value("arayuz", "gorevler", show_goals)
	cf.save(PATH)


## Ses kanalları: Master altında Efekt, Ortam, Konusma (ayrı ayrı ayarlanır)
static func ensure_buses() -> void:
	for n in BUSES:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, n)
			AudioServer.set_bus_send(i, "Master")


static func _set_bus(n: String, v: float) -> void:
	var i := AudioServer.get_bus_index(n)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, linear_to_db(max(v, 0.0001)))
		AudioServer.set_bus_mute(i, v <= 0.001)


## Ayar ekranı (başlık ekranı ve oyun içi menü ortak kullanır).
## lbl: (metin, boyut, renk) -> Label; rebuild: ekranı yeniden çizer
static func build_ui(body: VBoxContainer, tree: SceneTree, lbl: Callable, rebuild: Callable) -> void:
	load_settings()
	var col := Color(0.85, 0.9, 0.93)
	var slider := func(label: String, mn: float, mx: float, val: float, step: float, cb: Callable):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var l: Label = lbl.call(label, 20, col)
		l.custom_minimum_size.x = 230
		row.add_child(l)
		var s := HSlider.new()
		s.min_value = mn
		s.max_value = mx
		s.step = step
		s.value = val
		s.custom_minimum_size = Vector2(360, 32)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var pct: Label = lbl.call("%d%%" % int(round(val * 100.0)) if mx <= 1.0 else "×%.2f" % val, 18, col)
		pct.custom_minimum_size.x = 70
		s.value_changed.connect(func(v):
			cb.call(v)
			pct.text = "%d%%" % int(round(v * 100.0)) if mx <= 1.0 else "×%.2f" % v
			save_settings()
			apply(tree))
		row.add_child(s)
		row.add_child(pct)
		body.add_child(row)
	body.add_child(lbl.call("SES", 16, Color(1.0, 0.75, 0.25)))
	slider.call("Genel ses", 0.0, 1.0, volume, 0.05, func(v): volume = v)
	slider.call("Efektler", 0.0, 1.0, vol_sfx, 0.05, func(v): vol_sfx = v)
	slider.call("Ortam sesleri", 0.0, 1.0, vol_amb, 0.05, func(v): vol_amb = v)
	slider.call("Müşteri konuşmaları", 0.0, 1.0, vol_voice, 0.05, func(v): vol_voice = v)
	body.add_child(lbl.call("KONTROL", 16, Color(1.0, 0.75, 0.25)))
	slider.call("Bakış hassasiyeti", 0.4, 2.0, sensitivity, 0.05, func(v): sensitivity = v)
	body.add_child(lbl.call("GRAFİK", 16, Color(1.0, 0.75, 0.25)))
	var choice := func(label: String, names: Array, values: Array, cur, cb: Callable):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var l: Label = lbl.call(label, 20, col)
		l.custom_minimum_size.x = 230
		row.add_child(l)
		for i in names.size():
			var b := Button.new()
			b.text = names[i]
			b.toggle_mode = true
			b.button_pressed = cur == values[i]
			b.custom_minimum_size = Vector2(0, 44)
			b.pressed.connect(func():
				cb.call(values[i])
				save_settings()
				apply(tree)
				rebuild.call())
			row.add_child(b)
		body.add_child(row)
	choice.call("Kalite", ["Düşük (pil dostu)", "Orta", "Yüksek", "Ultra (PC)"], [0, 1, 2, 3], quality, func(v): quality = v)
	choice.call("FPS sınırı", ["30", "60", "120"], [30, 60, 120], fps_cap, func(v): fps_cap = v)
	body.add_child(lbl.call("ARAYÜZ", 16, Color(1.0, 0.75, 0.25)))
	choice.call("Görev listesi", ["Göster", "Gizle"], [true, false], show_goals, func(v): show_goals = v)


## Sesi, FPS sınırını ve (varsa) sahnedeki gölge/kenar yumuşatma kalitesini uygular
static func apply(tree: SceneTree) -> void:
	load_settings()
	AudioServer.set_bus_volume_db(0, linear_to_db(max(volume, 0.0001)))
	ensure_buses()
	_set_bus("Efekt", vol_sfx)
	_set_bus("Ortam", vol_amb)
	_set_bus("Konusma", vol_voice)
	Engine.max_fps = fps_cap
	var vp := tree.root.get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][clampi(quality, 0, 3)]
	vp.scaling_3d_scale = [0.75, 1.0, 1.0, 1.0][clampi(quality, 0, 3)]
	# Sinema son işlemesi düşük kalitede kapalı (pil)
	for n in tree.get_nodes_in_group("sinema"):
		(n as CanvasLayer).visible = quality >= 1
		# Normal: keskinleştirme + renk; Yüksek/Ultra: ışık taşması (halasyon) ve lens renk sapması da
		for cr in (n as CanvasLayer).get_children():
			if cr is CanvasItem and (cr as CanvasItem).material is ShaderMaterial:
				var sm: ShaderMaterial = (cr as CanvasItem).material
				sm.set_shader_parameter("halation", 0.14 if quality >= 2 else 0.0)
				sm.set_shader_parameter("aberration", 0.0012 if quality >= 2 else 0.0)
				sm.set_shader_parameter("sharpen", 0.38 if quality >= 2 else 0.3)
	# Ultra (yalnız bilgisayar, Forward+): canlı dolaylı ışık, hacimsel sis, daha iyi gölge ve yansıma
	var ultra := quality >= 3
	for we in tree.root.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = (we as WorldEnvironment).environment
		if env == null:
			continue
		env.sdfgi_enabled = ultra
		env.sdfgi_use_occlusion = true
		env.sdfgi_energy = 0.9
		env.volumetric_fog_enabled = ultra
		env.volumetric_fog_density = 0.012
		env.volumetric_fog_albedo = Color(0.95, 0.9, 0.82)
		env.volumetric_fog_anisotropy = 0.55
		env.ssr_max_steps = 96 if ultra else 48
		env.ssao_intensity = 2.0 if ultra else 1.6
		env.ssil_intensity = 1.2 if ultra else 1.0
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if quality >= 2 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = ultra
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 4096][clampi(quality, 0, 3)], true)
	RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_HIGH, RenderingServer.SHADOW_QUALITY_SOFT_ULTRA][clampi(quality, 0, 3)])
