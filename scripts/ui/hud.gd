class_name HUD
extends CanvasLayer
## Tüm arayüz kod ile kuruluyor: üst bilgi çubuğu, nişangâh, etkileşim yazısı,
## bildirimler, dokunmatik kontroller ve paneller.

const C_BG := Color(0.07, 0.1, 0.12, 0.93)
const C_ACCENT := Color(0.18, 0.62, 0.66)
const C_GOOD := Color(0.35, 0.8, 0.45)
const C_WARN := Color(1.0, 0.75, 0.25)
const C_BAD := Color(1.0, 0.38, 0.32)

var main: Node
var player: Player
var builder: Builder

var _root: Control
var _theme: Theme
var _money: Label
var _clock: Label
var _day: Label
var _rep: Label
var _phase: Label
var _prompt: Label
var _cross: Control
var _toasts: VBoxContainer
var _panel: Control
var _panel_refresh: Callable
var _refresh_timer: float = 0.0
var _touch := false
var _joy_base: Control
var _joy_knob: Control
var _joy_index: int = -1
var _joy_center := Vector2.ZERO
var _joy_vec := Vector2.ZERO
var _look_index: int = -1
var _look_last := Vector2.ZERO
var _interact_btn: Button
var _menu_btn: Button
var _speed_btn: Button
var _phone_btn: Button
var _build_bar: PanelContainer
var _build_lbl: Label
var _build_btns: Array = []
var _carry_btn: Button
var _drop_btn: Button
var _haggle_customer: Customer
var _ask_value: int = 0
## Telefon uygulaması: son açık sekme ve sepet (telefon kapansa da sepet kalır)
var phone_last_tab: String = "furniture"
var phone_cart: Array = []
var _phone: PhoneUI
var _counter_sale: Node3D
var _counter_button: Button
var _counter_line := ""
const COUNTER_SALE = preload("res://scripts/world/counter_sale.gd")


func _ready() -> void:
	layer = 10
	# Oyuna geçiş: siyahtan açılır
	var fade := ColorRect.new()
	fade.color = Color.BLACK
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	var ftw := fade.create_tween()
	ftw.tween_property(fade, "color:a", 0.0, 0.9)
	ftw.tween_callback(fade.queue_free)
	_touch = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_theme = _make_theme()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _theme
	add_child(_root)
	var vig := ColorRect.new()
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = load("res://shaders/vignette.gdshader")
	vig.material = vm
	_root.add_child(vig)
	_build_topbar()
	_build_goals()
	_build_center()
	_build_touch()
	_build_build_bar()
	_carry_btn = Button.new()
	_carry_btn.text = "DEPOYA KOY"
	_carry_btn.add_theme_font_size_override("font_size", 22)
	_carry_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_carry_btn.offset_left = -470
	_carry_btn.offset_top = -150
	_carry_btn.offset_right = -260
	_carry_btn.offset_bottom = -50
	_carry_btn.visible = false
	_carry_btn.pressed.connect(func(): Game.carry_to_depot(); Game.notify.emit("Koli depoya kondu.", "info"))
	_root.add_child(_carry_btn)
	_drop_btn = Button.new()
	_drop_btn.text = "YERE BIRAK"
	_drop_btn.add_theme_font_size_override("font_size", 22)
	_drop_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_drop_btn.offset_left = -690
	_drop_btn.offset_top = -150
	_drop_btn.offset_right = -480
	_drop_btn.offset_bottom = -50
	_drop_btn.visible = false
	_drop_btn.pressed.connect(func(): if player: player.drop_carrying())
	_root.add_child(_drop_btn)
	Game.carry_changed.connect(func():
		_carry_btn.visible = not Game.carrying.is_empty() and not Game.is_animal_box(Game.carrying)
		_carry_btn.text = "DEPOYA KOY" if _touch else "DEPOYA KOY [G]"
		_drop_btn.visible = not Game.carrying.is_empty()
		_drop_btn.text = "YERE BIRAK" if _touch else "YERE BIRAK [B]")
	Game.money_changed.connect(func(v):
		_on_money(v)
		_refresh_top()
		_refresh_goals.call_deferred())
	Game.time_changed.connect(func(_m): _refresh_top())
	Game.phase_changed.connect(func(_p): _refresh_top())
	Game.notify.connect(toast)
	Game.xp_changed.connect(func(_x): _refresh_level())
	Game.level_up.connect(_on_level_up)
	Game.achievement.connect(_on_achievement)
	_refresh_top()
	_refresh_level()


# ------------------------------------------------------------------ Görev listesi (sol üst)
## Rehber adımı ya da bugünün 3 hedefi; başlığa dokununca katlanır.
func _build_goals() -> void:
	_goals_box = PanelContainer.new()
	var sb := _chip_style(Color(C_ACCENT, 0.45), 14)
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_goals_box.add_theme_stylebox_override("panel", sb)
	_goals_box.position = Vector2(14, 82)
	_goals_box.custom_minimum_size = Vector2(330, 0)
	_goals_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_goals_box)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_goals_box.add_child(vb)
	var head := Button.new()
	head.flat = true
	head.focus_mode = Control.FOCUS_NONE
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.pressed.connect(func():
		_goals_open = not _goals_open
		_refresh_goals())
	vb.add_child(head)
	_goals_title = _lbl("", 16, C_WARN)
	_goals_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(_goals_title)
	head.custom_minimum_size = Vector2(300, 24)
	_goals_list = VBoxContainer.new()
	_goals_list.add_theme_constant_override("separation", 3)
	vb.add_child(_goals_list)
	Game.goals_changed.connect(_refresh_goals)
	_refresh_goals()


func _refresh_goals() -> void:
	if _goals_box == null:
		return
	for c in _goals_list.get_children():
		c.queue_free()
	var items: Array = []     ## [metin, bitti, ilerleme metni, ipucu]
	if Game.tutorial_step >= 0 and Game.tutorial_step < Goals.TUTORIAL.size():
		_goals_title.text = "İLK GÜN  %d/%d  %s" % [Game.tutorial_step, Goals.TUTORIAL.size(), "▾" if _goals_open else "▸"]
		var st: Dictionary = Goals.TUTORIAL[Game.tutorial_step]
		var prog := ""
		if st.check == "temiz":
			var rp: Array = Game.renovation_progress()
			prog = "%d/%d" % [rp[0], rp[1]]
		items.append([st.text, false, prog, st.hint])
		if Game.tutorial_step + 1 < Goals.TUTORIAL.size():
			items.append([Goals.TUTORIAL[Game.tutorial_step + 1].text, false, "", "", true])
	else:
		var done: int = Game.daily_goals.filter(func(g): return g.done).size()
		_goals_title.text = "GÜNLÜK HEDEFLER  %d/%d  %s" % [done, Game.daily_goals.size(), "▾" if _goals_open else "▸"]
		for gl in Game.daily_goals:
			var p: Array = Goals.progress(Game, gl)
			var prog := "" if gl.get("end", false) or gl.done else "%d/%d" % [mini(p[0], p[1]), p[1]]
			items.append([gl.text, gl.done, prog, "gün sonunda" if gl.get("end", false) and not gl.done else ""])
	_goals_box.visible = not items.is_empty() and GameSettings.show_goals
	if not _goals_open:
		return
	for it in items:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		var faded: bool = it.size() > 4 and it[4]
		var ic := PhoneIcon.make("check" if it[1] else "star", C_GOOD if it[1] else (Color(1, 1, 1, 0.3) if faded else C_WARN), 16)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(ic)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l := _lbl(str(it[0]), 16, Color(0.6, 0.7, 0.72) if it[1] or faded else Color(0.93, 0.96, 0.97))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 230
		tv.add_child(l)
		if str(it[3]) != "":
			tv.add_child(_lbl(str(it[3]), 13, Color(0.6, 0.72, 0.75)))
		hb.add_child(tv)
		if str(it[2]) != "":
			hb.add_child(_lbl(str(it[2]), 15, C_ACCENT.lightened(0.35)))
		_goals_list.add_child(hb)


func _refresh_level() -> void:
	if _lv_lbl == null:
		return
	var pr: Array = LicenseDB.progress(Game.store_xp)
	_lv_lbl.text = "Sv %d" % Game.store_level() + ("" if Game.mode == "orta" else " · " + str(Game.mode_cfg().name).to_upper())
	var target: float = 100.0 * float(pr[0]) / float(maxi(1, pr[1]))
	var tw := _xp_bar.create_tween()
	tw.tween_property(_xp_bar, "value", target, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Başarım açıldı: üstte kayarak gelen altın şerit
func _on_achievement(a: Dictionary) -> void:
	Sfx.play("good")
	var pc := PanelContainer.new()
	var sb := _chip_style(Color(1.0, 0.75, 0.25, 0.9), 18)
	sb.bg_color = Color(0.12, 0.09, 0.03, 0.94)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	pc.add_child(hb)
	hb.add_child(PhoneIcon.make("star", C_WARN, 34))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.add_child(_lbl("BAŞARIM AÇILDI: %s" % a.name, 22, C_WARN))
	tv.add_child(_lbl("%s · +%s ₺" % [a.desc, Aquarium._fmt(int(a.reward))], 16, Color(0.95, 0.9, 0.8)))
	hb.add_child(tv)
	_root.add_child(pc)
	var vp := get_viewport().get_visible_rect().size
	await get_tree().process_frame
	pc.position = Vector2((vp.x - pc.size.x) * 0.5, -pc.size.y - 10)
	var tw := pc.create_tween()
	tw.tween_property(pc, "position:y", 86.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.2)
	tw.tween_property(pc, "modulate:a", 0.0, 0.5)
	tw.tween_callback(pc.queue_free)


func _on_level_up(lv: int) -> void:
	_lv_queue.append(lv)
	if not _celebrating:
		_next_celebration()


func _next_celebration() -> void:
	if _lv_queue.is_empty():
		_celebrating = false
		return
	_celebrating = true
	_celebrate(int(_lv_queue.pop_front()))


## Seviye atlama kutlaması: ekran kararır, büyük "SEVİYE 3!" zıplayarak gelir, konfeti yağar,
## açılan ruhsatlar yazılır. Dokununca ya da 4 sn sonra kapanır. (Yayında klip anı.)
func _celebrate(lv: int) -> void:
	var ov := Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(ov)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.03, 0.05, 0.0)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(dim)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.grow_vertical = Control.GROW_DIRECTION_BOTH
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(vb)
	var top := _lbl("DÜKKÂN SEVİYE ATLADI", 26, Color(1, 1, 1, 0.85))
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(top)
	var big := _lbl("SEVİYE %d!" % lv, 96, C_WARN)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_theme_color_override("font_outline_color", Color(0.25, 0.12, 0.0))
	big.add_theme_constant_override("outline_size", 18)
	vb.add_child(big)
	var news: Array = LicenseDB.unlocked_at(lv)
	var sub_txt := "Yeni ruhsat alınabilir: " + ", ".join(news.map(func(l): return str(l.name))) if not news.is_empty() else "Müşteriler dükkânı daha çok tanıyor!"
	var sub := _lbl(sub_txt, 26, Color(0.85, 0.97, 0.98))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	if not news.is_empty():
		var hint := _lbl("AkvaPazar > Ruhsat", 20, Color(1, 1, 1, 0.6))
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(hint)
	# Konfeti: iki yandan fışkırır
	var vp := get_viewport().get_visible_rect().size
	for side in [0.0, 1.0]:
		var cf := CPUParticles2D.new()
		cf.position = Vector2(vp.x * side, vp.y * 0.85)
		cf.amount = 90
		cf.lifetime = 2.6
		cf.one_shot = true
		cf.explosiveness = 0.85
		cf.direction = Vector2(0.55 if side == 0.0 else -0.55, -1)
		cf.spread = 28.0
		cf.initial_velocity_min = 700.0
		cf.initial_velocity_max = 1150.0
		cf.gravity = Vector2(0, 900)
		cf.angular_velocity_min = -540.0
		cf.angular_velocity_max = 540.0
		cf.scale_amount_min = 6.0
		cf.scale_amount_max = 11.0
		var grad := Gradient.new()
		grad.colors = PackedColorArray([C_WARN, C_GOOD, C_ACCENT, Color(1, 0.4, 0.6), Color(1, 1, 1)])
		grad.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
		cf.color_initial_ramp = grad
		ov.add_child(cf)
		cf.emitting = true
	Sfx.play("good")
	Sfx.play("yazar_kasa", -4.0)
	vb.pivot_offset = vb.size * 0.5
	vb.scale = Vector2(0.3, 0.3)
	vb.modulate.a = 0.0
	var tw := ov.create_tween()
	tw.set_parallel(true)
	tw.tween_property(dim, "color:a", 0.55, 0.3)
	tw.tween_property(vb, "modulate:a", 1.0, 0.25)
	tw.tween_property(vb, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var closed := [false]
	var close := func():
		if closed[0]:
			return
		closed[0] = true
		var t2 := ov.create_tween()
		t2.tween_property(ov, "modulate:a", 0.0, 0.3)
		t2.tween_callback(ov.queue_free)
		t2.tween_callback(_next_celebration)
	ov.gui_input.connect(func(e):
		if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed:
			close.call())
	get_tree().create_timer(4.0).timeout.connect(close)
	# Ortalamayı boyut belli olunca düzelt
	await get_tree().process_frame
	if is_instance_valid(vb):
		vb.pivot_offset = vb.size * 0.5


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 22
	var panel := StyleBoxFlat.new()
	panel.bg_color = C_BG
	panel.set_corner_radius_all(16)
	panel.set_content_margin_all(18)
	panel.shadow_color = Color(0, 0, 0, 0.35)
	panel.shadow_size = 10
	t.set_stylebox("panel", "PanelContainer", panel)
	var btn := StyleBoxFlat.new()
	btn.bg_color = C_ACCENT
	btn.set_corner_radius_all(10)
	btn.content_margin_left = 16
	btn.content_margin_right = 16
	btn.content_margin_top = 10
	btn.content_margin_bottom = 10
	var hov := btn.duplicate()
	hov.bg_color = C_ACCENT.lightened(0.15)
	var prs := btn.duplicate()
	prs.bg_color = C_ACCENT.darkened(0.2)
	var dis := btn.duplicate()
	dis.bg_color = Color(0.3, 0.33, 0.35)
	t.set_stylebox("normal", "Button", btn)
	t.set_stylebox("hover", "Button", hov)
	t.set_stylebox("pressed", "Button", prs)
	t.set_stylebox("disabled", "Button", dis)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.7, 0.7, 0.7))
	t.set_color("font_color", "Label", Color(0.93, 0.95, 0.96))
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.2, 0.22, 0.25)
	bar_bg.set_corner_radius_all(6)
	var bar_fg := StyleBoxFlat.new()
	bar_fg.bg_color = C_GOOD
	bar_fg.set_corner_radius_all(6)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fg)
	return t


## Üst bilgi: ayrı cam kartlar (dükkân, para, saat/hava, itibar, durum) ve sağda yuvarlak ikon düğmeleri.
var _money_shown: float = 0.0
var _money_tw: Tween
var _money_chip: PanelContainer
var _weather_icon: PhoneIcon
var _day_bar: ProgressBar
var _stars: Array = []
var _phase_chip: PanelContainer
var _brand: Label
var _goals_box: PanelContainer
var _goals_list: VBoxContainer
var _goals_title: Label
var _goals_open := true
var _goals_t: float = 0.0
var _lv_lbl: Label
var _xp_bar: ProgressBar
var _lv_queue: Array = []        ## sırada bekleyen seviye kutlamaları
var _celebrating := false


func _chip_style(accent: Color = Color(1, 1, 1, 0.08), radius: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.07, 0.085, 0.86)
	sb.set_corner_radius_all(radius)
	sb.border_color = accent
	sb.set_border_width_all(1)
	sb.border_width_bottom = 3
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _chip(parent: Control, accent: Color = Color(1, 1, 1, 0.08)) -> HBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _chip_style(accent))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(pc)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	pc.add_child(hb)
	return hb


func _icon_button(parent: Control, icon: String, cb: Callable, extra: String = "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(54, 54)
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed"]:
		var sb := _chip_style(Color(C_ACCENT, 0.6) if st != "pressed" else C_ACCENT, 27)
		sb.bg_color = Color(0.06, 0.2, 0.22, 0.9) if st == "normal" else (Color(0.09, 0.3, 0.32, 0.95) if st == "hover" else Color(0.12, 0.42, 0.44, 1))
		sb.set_content_margin_all(6)
		b.add_theme_stylebox_override(st, sb)
	var ic := PhoneIcon.make(icon, Color(0.9, 0.98, 1.0), 24)
	b.add_child(ic)
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 14
	ic.offset_right = -14
	ic.offset_top = 10 if extra == "" else 7
	ic.offset_bottom = -10 if extra == "" else -19
	if extra != "":
		var tl := _lbl(extra, 13, Color(0.85, 0.97, 1.0))
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		tl.offset_top = -20
		tl.offset_bottom = -3
		b.add_child(tl)
		b.set_meta("label", tl)
	b.pressed.connect(func():
		Sfx.play("click", -10.0)
		var tw := b.create_tween()
		b.pivot_offset = b.size * 0.5
		tw.tween_property(b, "scale", Vector2(0.9, 0.9), 0.06)
		tw.tween_property(b, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		cb.call())
	parent.add_child(b)
	return b


func _build_topbar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 14
	bar.offset_right = -14
	bar.offset_top = 10
	bar.add_theme_constant_override("separation", 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bar)
	# Dükkân adı
	var brand := _chip(bar, Color(C_ACCENT, 0.5))
	brand.add_child(PhoneIcon.make("paw", C_ACCENT.lightened(0.25), 24))
	_brand = _lbl("", 20, Color(0.85, 0.97, 0.98))
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 1)
	bv.add_child(_brand)
	# Dükkân seviyesi: "Sv 3" + XP çubuğu (yayında hep görünür ilerleme)
	var lvr := HBoxContainer.new()
	lvr.add_theme_constant_override("separation", 6)
	_lv_lbl = _lbl("", 14, C_WARN)
	lvr.add_child(_lv_lbl)
	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.custom_minimum_size = Vector2(110, 6)
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var xbg := StyleBoxFlat.new()
	xbg.bg_color = Color(1, 1, 1, 0.12)
	xbg.set_corner_radius_all(3)
	var xfg := StyleBoxFlat.new()
	xfg.bg_color = C_WARN
	xfg.set_corner_radius_all(3)
	_xp_bar.add_theme_stylebox_override("background", xbg)
	_xp_bar.add_theme_stylebox_override("fill", xfg)
	lvr.add_child(_xp_bar)
	bv.add_child(lvr)
	brand.add_child(bv)
	# Para
	var money := _chip(bar, Color(C_GOOD, 0.55))
	_money_chip = money.get_parent()
	money.add_child(PhoneIcon.make("wallet", C_GOOD, 24))
	_money = _lbl("", 26, C_GOOD)
	money.add_child(_money)
	# Saat, gün ve hava (altta günün ilerleyişi)
	var timev := VBoxContainer.new()
	timev.add_theme_constant_override("separation", 2)
	var tchip := _chip(bar)
	tchip.add_child(PhoneIcon.make("clock", Color(0.9, 0.95, 1.0), 22))
	tchip.add_child(timev)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	timev.add_child(trow)
	_clock = _lbl("", 24)
	trow.add_child(_clock)
	_day = _lbl("", 16, Color(0.72, 0.8, 0.85))
	_day.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trow.add_child(_day)
	_weather_icon = PhoneIcon.make("sun", C_WARN, 20)
	trow.add_child(_weather_icon)
	_day_bar = ProgressBar.new()
	_day_bar.show_percentage = false
	_day_bar.custom_minimum_size = Vector2(150, 4)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.1)
	bg.set_corner_radius_all(2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = C_ACCENT.lightened(0.2)
	fg.set_corner_radius_all(2)
	_day_bar.add_theme_stylebox_override("background", bg)
	_day_bar.add_theme_stylebox_override("fill", fg)
	_day_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timev.add_child(_day_bar)
	# İtibar: 5 yıldız
	var rep := _chip(bar, Color(C_WARN, 0.45))
	for i in 5:
		var st := PhoneIcon.make("star", C_WARN, 20)
		rep.add_child(st)
		_stars.append(st)
	_rep = _lbl("", 16, Color(1.0, 0.86, 0.55))
	rep.add_child(_rep)
	# Durum: AÇIK / KAPALI / HAZIRLIK
	var ph := _chip(bar)
	_phase_chip = ph.get_parent()
	_phase = _lbl("", 18)
	ph.add_child(_phase)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(sp)
	_icon_button(bar, "cctv", open_cctv)
	_phone_btn = _icon_button(bar, "phone", func(): open_phone("shop"))
	_speed_btn = _icon_button(bar, "fast", _cycle_speed, "×1")
	_menu_btn = _icon_button(bar, "menu", open_menu)
	# Açılışta kartlar sırayla belirir
	var i := 0
	for c in bar.get_children():
		if c is Control and c != sp:
			(c as Control).modulate.a = 0.0
			var tw := (c as Control).create_tween()
			tw.tween_interval(0.06 * i)
			tw.tween_property(c, "modulate:a", 1.0, 0.35)
			i += 1
	_money_shown = float(Game.money)


## Para değişince: sayaç akar, kart parlar, yanından "+180 ₺" yükselir
func _on_money(v: int) -> void:
	var diff: int = v - int(round(_money_shown))
	if _money_tw and _money_tw.is_valid():
		_money_tw.kill()
	_money_tw = create_tween()
	_money_tw.tween_method(func(x: float):
		_money_shown = x
		_money.text = "%s ₺" % Aquarium._fmt(int(round(x))), _money_shown, float(v), 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if diff == 0 or _money_chip == null:
		return
	_money_chip.pivot_offset = _money_chip.size * 0.5
	var pt := _money_chip.create_tween()
	pt.tween_property(_money_chip, "scale", Vector2(1.08, 1.08), 0.08)
	pt.tween_property(_money_chip, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var f := _lbl(("+%s ₺" if diff > 0 else "−%s ₺") % Aquarium._fmt(abs(diff)), 22, C_GOOD if diff > 0 else C_BAD)
	f.add_theme_constant_override("outline_size", 6)
	f.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_root.add_child(f)
	f.position = _money_chip.global_position + Vector2(_money_chip.size.x * 0.35, _money_chip.size.y + 2)
	var ft := f.create_tween()
	ft.set_parallel(true)
	ft.tween_property(f, "position:y", f.position.y + 34, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ft.tween_property(f, "modulate:a", 0.0, 1.1).set_delay(0.35)
	ft.chain().tween_callback(f.queue_free)


func _build_center() -> void:
	_cross = Control.new()
	_cross.set_anchors_preset(Control.PRESET_CENTER)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cross.draw.connect(func():
		_cross.draw_circle(Vector2.ZERO, 4.0, Color(1, 1, 1, 0.85))
		_cross.draw_arc(Vector2.ZERO, 7.0, 0, TAU, 24, Color(0, 0, 0, 0.35), 1.5))
	_root.add_child(_cross)
	_prompt = _lbl("", 24)
	_prompt.set_anchors_preset(Control.PRESET_CENTER)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.offset_left = 0
	_prompt.offset_right = 0
	_prompt.offset_top = 26
	_prompt.offset_bottom = 26
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var psb := _chip_style(Color(C_ACCENT, 0.5), 18)
	psb.content_margin_left = 16
	psb.content_margin_right = 16
	psb.content_margin_top = 4
	psb.content_margin_bottom = 6
	_prompt.add_theme_stylebox_override("normal", psb)
	_prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_prompt.add_theme_constant_override("outline_size", 0)
	_root.add_child(_prompt)
	_toasts = VBoxContainer.new()
	_toasts.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toasts.offset_left = -350
	_toasts.offset_right = -14
	_toasts.offset_top = 84
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.add_theme_constant_override("separation", 8)
	_root.add_child(_toasts)


func _build_touch() -> void:
	_joy_base = Control.new()
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.visible = false
	_joy_base.size = Vector2(1, 1)
	_joy_base.draw.connect(func():
		_joy_base.draw_circle(Vector2.ZERO, 90.0, Color(1, 1, 1, 0.12))
		_joy_base.draw_arc(Vector2.ZERO, 90.0, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0))
	_root.add_child(_joy_base)
	_joy_knob = Control.new()
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.draw.connect(func(): _joy_knob.draw_circle(Vector2.ZERO, 40.0, Color(1, 1, 1, 0.45)))
	_joy_base.add_child(_joy_knob)
	_interact_btn = Button.new()
	_interact_btn.text = "ETKİLEŞ"
	_interact_btn.add_theme_font_size_override("font_size", 26)
	_interact_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_interact_btn.offset_left = -230
	_interact_btn.offset_top = -150
	_interact_btn.offset_right = -40
	_interact_btn.offset_bottom = -50
	_interact_btn.pressed.connect(func(): if player: player.try_interact())
	_interact_btn.visible = _touch
	_root.add_child(_interact_btn)
	if _touch:
		var hint := _lbl("Sol: yürü  •  Sağ: bak", 18, Color(1, 1, 1, 0.6))
		hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		hint.offset_left = 30
		hint.offset_top = -40
		hint.offset_bottom = -10
		hint.offset_right = 400
		_root.add_child(hint)


func _build_build_bar() -> void:
	_build_bar = PanelContainer.new()
	_build_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_build_bar.offset_left = -440
	_build_bar.offset_right = 440
	_build_bar.offset_top = -150
	_build_bar.offset_bottom = -20
	_build_bar.visible = false
	_root.add_child(_build_bar)
	var vb := VBoxContainer.new()
	_build_bar.add_child(vb)
	_build_lbl = _lbl("", 20)
	_build_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_build_lbl)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 9)
	vb.add_child(hb)
	for spec in [["⟲ 15°", func(): builder.rotate_by(Builder.ROT_STEP)], ["⟳ 15°", func(): builder.rotate_by(-Builder.ROT_STEP)], ["⟲ 90°", func(): builder.rotate_by(90.0)], ["YERLEŞTİR", func(): builder.confirm()], ["İptal", func(): builder.cancel()]]:
		var b := Button.new()
		b.text = spec[0]
		b.custom_minimum_size = Vector2(120, 56)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(spec[1])
		hb.add_child(b)
		_build_btns.append(b)


## Builder durumu değişince çağrılır.
func on_build_state() -> void:
	var on: bool = builder != null and builder.active
	_build_bar.visible = on
	_interact_btn.visible = _touch and not on
	if on and not _touch:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _lbl(text: String, size: int = 22, color: Color = Color(0.93, 0.95, 0.96)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _refresh_top() -> void:
	if not (_money_tw and _money_tw.is_valid()):
		_money.text = "%s ₺" % Aquarium._fmt(Game.money)
	_money.add_theme_color_override("font_color", C_GOOD if Game.money >= 0 else C_BAD)
	_brand.text = str(Game.settings.get("name", "PETSHOP")).to_upper()
	_clock.text = Game.clock_text()
	_day.text = "Gün %d" % Game.day + (" · " + str(Game.event_today.name) if not Game.event_today.is_empty() else "")
	_day_bar.value = clamp(Game.day_progress(), 0.0, 1.0) * 100.0
	var w: String = Game.weather
	_weather_icon.kind = {"gunesli": "sun", "bulutlu": "cloud", "yagmurlu": "rain"}.get(w, "sun")
	_weather_icon.color = {"gunesli": C_WARN, "bulutlu": Color(0.8, 0.86, 0.9), "yagmurlu": Color(0.55, 0.75, 1.0)}.get(w, C_WARN)
	_weather_icon.queue_redraw()
	var rep: float = Game.reputation / 20.0
	for i in _stars.size():
		var st: PhoneIcon = _stars[i]
		st.color = C_WARN if rep >= i + 0.75 else (C_WARN.darkened(0.35) if rep >= i + 0.25 else Color(1, 1, 1, 0.16))
		st.queue_redraw()
	_rep.text = "%d" % int(Game.reputation)
	var txt := ""
	var col := Color(0.8, 0.85, 0.9)
	match Game.phase:
		"prep":
			txt = "HAZIRLIK · dükkânı kur, kapıdan aç"
			col = C_WARN
		"open":
			txt = "AÇIK"
			col = C_GOOD
		"closing":
			txt = "KAPANIYOR"
			col = C_BAD
	if Game.power_out:
		txt += "  ·  ELEKTRİK YOK"
		col = C_BAD
	_phase.text = txt
	_phase.add_theme_color_override("font_color", col.lightened(0.15))
	if _phase_chip:
		_phase_chip.add_theme_stylebox_override("panel", _chip_style(Color(col, 0.6)))
	_phase_chip.visible = txt != ""


func _cycle_speed() -> void:
	var speeds := [1.0, 2.0, 4.0]
	var i := speeds.find(Game.time_scale)
	Game.time_scale = speeds[(i + 1) % speeds.size()]
	(_speed_btn.get_meta("label") as Label).text = "×%d" % int(Game.time_scale)


# ------------------------------------------------------------------ Dokunmatik

func joystick_vector() -> Vector2:
	return _joy_vec


func _input(event: InputEvent) -> void:
	if is_instance_valid(_counter_sale):
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_counter_sale.look_motion(event.relative)
		elif event is InputEventScreenDrag and not _over_button(event.position):
			_counter_sale.look_motion(event.relative)
		elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_counter_sale.look_motion(event.relative)
		elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			close_panel()
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(_counter_sale) and not _counter_sale.busy:
		var tap: bool = event is InputEventScreenTouch and event.pressed
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if (tap or click) and not _counter_sale.camera.is_position_behind(_counter_sale.target()):
			var point: Vector2 = _counter_sale.camera.unproject_position(_counter_sale.target())
			if point.distance_to(event.position) < 58.0:
				get_viewport().set_input_as_handled()
				_counter_action(_counter_line)
				return
	if not _touch:
		return
	if event is InputEventScreenTouch:
		var vp := _root.get_viewport_rect().size
		if event.pressed:
			if is_blocking() or _over_button(event.position):
				return
			if event.position.x < vp.x * 0.42 and _joy_index == -1:
				_joy_index = event.index
				_joy_center = event.position
				_joy_base.position = event.position
				_joy_knob.position = Vector2.ZERO
				_joy_base.visible = true
				_joy_base.queue_redraw()
				_joy_knob.queue_redraw()
			elif _look_index == -1:
				_look_index = event.index
				_look_last = event.position
		else:
			if event.index == _joy_index:
				_joy_index = -1
				_joy_vec = Vector2.ZERO
				_joy_base.visible = false
			elif event.index == _look_index:
				_look_index = -1
	elif event is InputEventScreenDrag:
		if event.index == _joy_index:
			var d: Vector2 = event.position - _joy_center
			if d.length() > 90.0:
				d = d.normalized() * 90.0
			_joy_knob.position = d
			_joy_vec = d / 90.0
		elif event.index == _look_index and player and not is_blocking():
			player.look(event.position - _look_last, Player.TOUCH_SENS)
			_look_last = event.position


func _over_button(p: Vector2) -> bool:
	for b in [_interact_btn, _menu_btn, _speed_btn, _phone_btn, _carry_btn, _drop_btn] + _build_btns:
		if b.visible and b.is_visible_in_tree() and b.get_global_rect().has_point(p):
			return true
	return false


# ------------------------------------------------------------------ Genel

func set_prompt(text: String) -> void:
	if is_blocking():
		_prompt.text = ""
		_prompt.visible = false
		return
	if text == "":
		_prompt.text = ""
	else:
		_prompt.text = text if _touch else "[E] " + text
	_cross.modulate = C_ACCENT.lightened(0.3) if text != "" else Color.WHITE
	_prompt.visible = _prompt.text != ""


## Bildirim kartı: renkli ikon, metin, azalan süre çizgisi. Sağdan kayarak girer, kayarak çıkar; türüne göre ses.
func toast(text: String, kind: String = "info") -> void:
	var col: Color = {"good": C_GOOD, "warn": C_WARN, "bad": C_BAD}.get(kind, C_ACCENT)
	var icon: String = {"good": "check", "warn": "warn", "bad": "close"}.get(kind, "info")
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := PanelContainer.new()
	var sb := _chip_style(Color(col, 0.35), 14)
	sb.border_width_left = 4
	sb.border_color = Color(col, 0.9)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	card.add_theme_stylebox_override("panel", sb)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	vb.add_child(hb)
	# Renkli daire içinde ikon
	var circle := PanelContainer.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(col, 0.22)
	cs.set_corner_radius_all(18)
	cs.set_content_margin_all(6)
	circle.add_theme_stylebox_override("panel", cs)
	circle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	circle.add_child(PhoneIcon.make(icon, col.lightened(0.2), 16))
	hb.add_child(circle)
	var l := _lbl(text, 15, Color(0.93, 0.96, 0.97))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 250
	hb.add_child(l)
	# Süre çizgisi (gittikçe kısalır)
	var line := ColorRect.new()
	line.color = Color(col, 0.7)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	line.custom_minimum_size = Vector2(286, 2)
	vb.add_child(line)
	_toasts.add_child(holder)
	var sz: Vector2 = card.get_combined_minimum_size()
	holder.custom_minimum_size = sz
	card.size = sz
	while _toasts.get_child_count() > 3:
		var old: Node = _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	match kind:
		"good":
			Sfx.play("good", -18.0)
		"bad":
			Sfx.play("bad", -16.0)
		"warn":
			Sfx.play("click", -10.0)
		_:
			Sfx.play("click", -16.0)
	card.position.x = sz.x + 30
	card.modulate.a = 0.0
	var tw := card.create_tween()
	tw.set_parallel(true)
	tw.tween_property(card, "position:x", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "modulate:a", 1.0, 0.25)
	tw.tween_property(line, "custom_minimum_size:x", 0.0, 4.8).set_delay(0.35)
	tw.chain().tween_property(card, "position:x", sz.x + 30, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(card, "modulate:a", 0.0, 0.3)
	tw.chain().tween_callback(holder.queue_free)


func is_blocking() -> bool:
	return _panel != null and is_instance_valid(_panel)


func close_panel() -> void:
	_close_counter_sale()
	if main and main.shop and main.shop.cctv:
		main.shop.cctv.set_active(false)
	if _panel and is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null
	_panel_refresh = Callable()
	_haggle_customer = null
	if player and player.hands and player.hands.kind() == "net":
		player.hands.clear()
		if not Game.carrying.is_empty():
			player.hands.hold_box(Game.carrying)
	if not _touch:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _open(title: String, width: float = 760) -> VBoxContainer:
	_close_counter_sale()
	if is_blocking():
		_root.remove_child(_panel)
		_panel.queue_free()
	_panel_refresh = Callable()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_joy_vec = Vector2.ZERO
	_joy_index = -1
	_look_index = -1
	if _joy_base:
		_joy_base.visible = false
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(width, 0)
	_root.add_child(_panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	_panel.add_child(outer)
	var head := HBoxContainer.new()
	outer.add_child(head)
	var t := _lbl(title, 30)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var x := Button.new()
	x.text = " ✕ "
	x.pressed.connect(close_panel)
	head.add_child(x)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vp := _root.get_viewport_rect().size
	scroll.custom_minimum_size = Vector2(width - 36, min(520.0, vp.y - 170.0))
	outer.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	_center_panel.call_deferred()
	# Açılış geçişi: hafif büyüyerek belirir
	_panel.modulate.a = 0.0
	_panel.scale = Vector2(0.94, 0.94)
	var ptw := _panel.create_tween()
	ptw.set_parallel(true)
	ptw.tween_property(_panel, "modulate:a", 1.0, 0.16)
	ptw.tween_property(_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play("click", -12.0)
	return body


func _center_panel() -> void:
	if not is_blocking() or not (_panel is PanelContainer):
		return
	var vp := _root.get_viewport_rect().size
	var s := _panel.get_combined_minimum_size()
	_panel.position = (vp - s) * 0.5
	_panel.size = s
	_panel.pivot_offset = s * 0.5


## Paneli temizler. Tıklanan butonun kendi sinyali sürerken silinmemesi için
## önce ağaçtan çıkarılır, sonra kare sonunda silinir (queue_free).
func _clear(body: VBoxContainer) -> void:
	for c in body.get_children():
		c.get_parent().remove_child(c)
		c.queue_free()


func _row(parent: Control) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	parent.add_child(hb)
	return hb


func _btn(parent: Control, text: String, cb: Callable, enabled: bool = true) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _bar(parent: Control, label: String, value: float, good_high: bool = true) -> void:
	var hb := _row(parent)
	var l := _lbl(label, 20)
	l.custom_minimum_size.x = 170
	hb.add_child(l)
	var pb := ProgressBar.new()
	pb.min_value = 0
	pb.max_value = 100
	pb.value = value
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(300, 22)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var q: float = value if good_high else 100.0 - value
	var fill := StyleBoxFlat.new()
	fill.set_corner_radius_all(6)
	fill.bg_color = C_GOOD if q > 60 else (C_WARN if q > 30 else C_BAD)
	pb.add_theme_stylebox_override("fill", fill)
	hb.add_child(pb)
	var v := _lbl("%d%%" % int(value), 20)
	v.custom_minimum_size.x = 60
	hb.add_child(v)


func _process(delta: float) -> void:
	if is_instance_valid(_counter_sale) and is_instance_valid(_counter_button):
		_refresh_counter_action(_counter_button)
	if builder and builder.active:
		var info: Dictionary = FurnitureDB.item(builder.type)
		var price: String = "" if builder.moving_uid >= 0 else " • %s ₺" % Aquarium._fmt(int(info.price))
		var hint: String = "" if _touch else "   [R/teker: döndür • E/tık: yerleştir • ESC: iptal]"
		_build_lbl.text = "%s%s • %d°  %s%s" % [info.name, price, int(builder.rot), "✓ Uygun" if builder.valid else "✗ " + builder.reason, hint]
		_build_lbl.add_theme_color_override("font_color", C_GOOD if builder.valid else C_BAD)
	if _panel_refresh.is_valid():
		_refresh_timer -= delta
		if _refresh_timer <= 0.0:
			_refresh_timer = 1.0
			_panel_refresh.call()


# ------------------------------------------------------------------ Akvaryum paneli

var _tank_tab := 0
const TANK_INK := Color("382d25")
const TANK_CREAM := Color("fff8eb")


func _tank_surface(fill: Color, border: Color, radius: int, padding: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		style.set_content_margin(side,padding)
	return style


func _tank_theme() -> Theme:
	var theme := Theme.new()
	var frame := _tank_surface(TANK_CREAM,Color("51b7b4"),22,14)
	frame.set_border_width_all(4)
	frame.shadow_color = Color(0.04,0.24,0.26,.50)
	frame.shadow_size = 5
	frame.shadow_offset = Vector2(0,5)
	theme.set_stylebox("panel","PanelContainer",frame)
	theme.set_stylebox("normal","Button",_tank_surface(Color("f5e8d4"),Color("cfb89b"),10,9))
	theme.set_stylebox("hover","Button",_tank_surface(Color("e9efdd"),Color("749588"),10,9))
	theme.set_stylebox("pressed","Button",_tank_surface(Color("266a63"),Color("1b504c"),10,9))
	theme.set_stylebox("disabled","Button",_tank_surface(Color("eee5d9"),Color("dacbbb"),10,9))
	theme.set_color("font_color","Button",TANK_INK)
	theme.set_color("font_hover_color","Button",TANK_INK)
	theme.set_color("font_pressed_color","Button",Color.WHITE)
	theme.set_color("font_disabled_color","Button",Color("73685d"))
	return theme


func _tank_button_palette(button: Button, fill: Color, edge: Color) -> void:
	for state in ["normal","hover"]:
		var skin := _tank_surface(fill.lightened(.13) if state == "hover" else fill,edge,12,8)
		skin.border_width_bottom = 4
		skin.shadow_color = Color(edge,.40)
		skin.shadow_offset = Vector2(0,2)
		skin.shadow_size = 1
		button.add_theme_stylebox_override(state,skin)


func _tank_header_art(header: Control) -> void:
	header.draw.connect(func():
		var bounds := Rect2(Vector2(-7,-5),header.size+Vector2(14,10))
		header.draw_style_box(_tank_surface(Color("bceee4"),Color("80cfc8"),12,0),bounds)
		for bubble in [Vector3(86,12,7),Vector3(68,23,4),Vector3(96,27,3)]:
			var center := Vector2(header.size.x-bubble.x,bubble.y)
			header.draw_circle(center,bubble.z,Color("63c2d2"))
			header.draw_circle(center,bubble.z-1,Color("a6e4ef"))
			header.draw_circle(center-Vector2(1.5,1.5),bubble.z*.30,Color("eefcff"))
	)
	header.resized.connect(header.queue_redraw)


func _style_tank_content(body: VBoxContainer) -> void:
	for node in body.find_children("*", "Label", true, false):
		var label := node as Label
		var color := label.get_theme_color("font_color")
		label.add_theme_color_override("font_color", Color("8c332b") if color.r > color.g * 1.23 else TANK_INK)
		if label.custom_minimum_size.x >= 260:
			label.custom_minimum_size.x = 0
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for node in body.find_children("*", "ProgressBar", true, false):
		var bar := node as ProgressBar
		bar.custom_minimum_size = Vector2(86,18)
		var fill := _tank_surface(Color("46c9ae") if bar.value >= 60 else (Color("efbd65") if bar.value >= 30 else Color("ec8579")),Color("ffffff"),9,0)
		fill.border_width_left = 0
		fill.border_width_right = 0
		fill.border_width_bottom = 0
		bar.add_theme_stylebox_override("fill",fill)
		bar.add_theme_stylebox_override("background",_tank_surface(Color("e9dbc5"),Color("d5c3a8"),8,0))
	for node in body.find_children("*", "Button", true, false):
		(node as Button).custom_minimum_size.y = 44


func open_tank(aq: Aquarium) -> void:
	var t0: Dictionary = Game.tanks[aq.tank_id]
	var title: String = "Tank %d" % (aq.tank_id + 1)
	if TankSim.is_dry(t0):
		title = "%s %d" % [FishDB.habitat_name(TankSim.habitat_of(t0)).capitalize(), aq.tank_id + 1]
	_tank_tab = 0
	var body := _open(title, clampf(_root.get_viewport_rect().size.x - 36, 320, 880))
	_panel.theme = _tank_theme()
	var heading := body.get_parent().get_parent().get_child(0) as HBoxContainer
	_tank_header_art(heading)
	var title_label := heading.get_child(0) as Label
	title_label.add_theme_color_override("font_color",Color("fff8de"))
	title_label.add_theme_color_override("font_outline_color",Color("805138"))
	title_label.add_theme_constant_override("outline_size",7)
	var close := heading.get_child(1) as Button
	close.custom_minimum_size = Vector2(48,46)
	close.add_theme_color_override("font_color",Color("702b2d"))
	_tank_button_palette(close,Color("ffadaa"),Color("cf6c71"))
	_fill_tank(body, aq)


func _buy_equipment(body: VBoxContainer, aq: Aquarium, key: String) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	var info: Dictionary = FurnitureDB.EQUIPMENT[key]
	if Game.spend(int(info.price)):
		match key:
			"gravel_natural":
				t.gravel = "natural"
			"gravel_white":
				t.gravel = "white"
			"heater":
				t.heater_on = true
			"light":
				t.light = true
			"air":
				t.air = true
		Game.tank_changed.emit(aq.tank_id)
		Game.notify.emit("%s takıldı." % info.name, "good")
	_fill_tank(body, aq)


func open_decor_editor(aq: Aquarium) -> void:
	close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var editor := preload("res://scripts/ui/tank_decor_editor.gd").new()
	_panel = editor
	_root.add_child(editor)
	editor.setup(aq, self)


func _buy_decor(body: VBoxContainer, aq: Aquarium, key: String) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	if t.decor.size() >= FurnitureDB.MAX_DECOR:
		Game.notify.emit("Tankta dekor için yer kalmadı.", "bad")
		return
	if Game.spend(int(FurnitureDB.DECOR[key].price)):
		t.decor.append(key)
		Game.tank_changed.emit(aq.tank_id)
	_fill_tank(body, aq)


func _remove_decor(body: VBoxContainer, aq: Aquarium) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	if not t.decor.is_empty():
		t.get("decor_layout", {}).erase(str(t.decor.size()-1))
		t.decor.pop_back()
		Game.tank_changed.emit(aq.tank_id)
	_fill_tank(body, aq)


func _upgrade_filter(body: VBoxContainer, aq: Aquarium) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	var fl: int = int(t.filter)
	if fl < 3 and Game.spend(TankSim.FILTER_COST[fl + 1]):
		t.filter = fl + 1
		Game.tank_changed.emit(aq.tank_id)
		Game.notify.emit("Filtre seviye %d." % (fl + 1), "good")
	_fill_tank(body, aq)


func _remove_shelf_tank(aq: Aquarium) -> void:
	var err: String = Game.remove_shelf_tank(aq.furniture_uid, aq.shelf_level)
	if err != "":
		toast(err, "bad")
		return
	close_panel()


func _place_shelf_tank(body: VBoxContainer, sh: Shelf, lvl: int) -> void:
	var err: String = Game.place_shelf_tank(sh.furniture_uid, lvl)
	if err != "":
		toast(err, "bad")
	else:
		Sfx.play("kaching")
		toast("Rafa küçük akvaryum kondu. Kum, filtre ekleyip balık koyabilirsin.", "good")
	_fill_shelf(body, sh)


func _remove_rack_tank(aq: Aquarium) -> void:
	var err: String = Game.remove_rack_tank(aq.furniture_uid, aq.rack_level)
	if err != "":
		toast(err, "bad")
		return
	close_panel()


func _feed(body: VBoxContainer, aq: Aquarium, pid: String) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	if Game.use_stock(pid):
		var food: String = ProductDB.get_product(pid).food
		var fit: float = TankSim.food_match(t, food)
		var extra := TankSim.feed(t, food)
		aq.play_feed()
		Sfx.play("bubble")
		if player:
			player.hands.hold_food(pid)
		if extra > 0.0:
			Game.notify.emit("Fazla yem verdin, su kirlendi!", "warn")
		elif fit < 0.99:
			Game.notify.emit("Bu yem tanktaki bazı balıklara uygun değil, az doydular.", "warn")
		Game.tank_changed.emit(aq.tank_id)
	_fill_tank(body, aq)


func _water_change(body: VBoxContainer, aq: Aquarium) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	if Game.use_stock("su_duzenleyici"):
		TankSim.water_change(t)
		Game.tank_changed.emit(aq.tank_id)
		Game.notify.emit("Suyun yarısı değiştirildi.", "good")
	_fill_tank(body, aq)


func _medicate(body: VBoxContainer, aq: Aquarium) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	if Game.use_stock("ilac"):
		TankSim.medicate(t)
		Game.tank_changed.emit(aq.tank_id)
		Game.notify.emit("İlaç verildi.", "good")
	_fill_tank(body, aq)


func _remove_dead(body: VBoxContainer, aq: Aquarium) -> void:
	var n := TankSim.remove_dead(Game.tanks[aq.tank_id])
	Game.tank_changed.emit(aq.tank_id)
	Game.notify.emit("%d ölü balık çıkarıldı." % n, "info")
	_fill_tank(body, aq)


func _toggle_salt(body: VBoxContainer, aq: Aquarium) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	var salt: bool = bool(t.salt)
	if not TankSim.living(t).is_empty():
		Game.notify.emit("Önce tanktaki balıkları sat.", "bad")
		return
	if Game.spend(TankSim.SALT_COST):
		TankSim.set_salt(t, not salt)
		t.decor = []
		t.decor_layout = {}
		Game.tank_changed.emit(aq.tank_id)
		Game.notify.emit("Tank %d artık %s." % [aq.tank_id + 1, "tatlı su" if salt else "tuzlu su (deniz) tankı"], "good")
	_fill_tank(body, aq)


func _heater(body: VBoxContainer, aq: Aquarium, d: float) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	t.heater = clamp(t.heater + d, TankSim.ROOM_TEMP, 32.0)
	_fill_tank(body, aq)


func _section(body: VBoxContainer, text: String) -> void:
	body.add_child(HSeparator.new())
	body.add_child(_lbl(text, 23, C_ACCENT.lightened(0.45)))


func _warn(body: VBoxContainer, text: String, col: Color = C_WARN) -> void:
	var l := _lbl(text, 20, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 780
	body.add_child(l)


func _flow(body: VBoxContainer) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	body.add_child(f)
	return f


func _fill_tank(body: VBoxContainer, aq: Aquarium) -> void:
	_panel_refresh = func():
		if is_instance_valid(aq):
			_fill_tank(body, aq)
		else:
			close_panel()
	_clear(body)
	var t: Dictionary = Game.tanks[aq.tank_id]
	var salt: bool = bool(t.salt)
	if TankSim.is_dry(t):
		_fill_dry(body, aq, t)
		_style_tank_content(body)
		return
	var header := _flow(body)
	header.add_child(_lbl("%s  ·  %d/%d yer" % ["Tuzlu su" if salt else "Tatlı su",TankSim.space_used(t),TankSim.capacity(t)],18,TANK_INK))
	_btn(header, "Karantina " + ("açık" if t.get("quarantine",false) else "kapalı"), _toggle_quarantine.bind(body,aq))
	var tabs := _flow(body)
	var names := ["Bakım ve su","Balıklar","Ekipman ve dekor","Tank yönetimi"]
	for index in names.size():
		var tab_button := _btn(tabs,names[index],_select_tank_tab.bind(index,body,aq))
		var fills := [Color("b2ebd9"),Color("d1eaff"),Color("ffedaa"),Color("f8d8e8")]
		var edges := [Color("5fa98f"),Color("78a8c5"),Color("c59a49"),Color("bf88a5")]
		_tank_button_palette(tab_button,fills[index],edges[index])
		tab_button.toggle_mode = true
		tab_button.set_pressed_no_signal(index == _tank_tab)
	var dead := TankSim.dead_count(t)
	var alert_names := PackedStringArray()
	if t.sick: alert_names.append("Beyaz benek")
	if dead > 0: alert_names.append("%d ölü balık" % dead)
	if t.cycle < 60.0: alert_names.append("Su henüz olgunlaşmadı")
	if not alert_names.is_empty():
		_warn(body,"  ·  ".join(alert_names))
	if _tank_tab == 0:
		var info := _row(body)
		info.add_child(_lbl("%s • Su %.1f°C" % ["Tuzlu su" if salt else "Tatlı su", t.temp], 21))
		if t.heater_on:
			info.add_child(_lbl("  Isıtıcı %.0f°C" % t.heater, 21))
			_btn(info, " − ", _heater.bind(body, aq, -1.0))
			_btn(info, " + ", _heater.bind(body, aq, 1.0))
		_bar(body, "Su temizliği", 100.0 - t.dirt)
		_bar(body, "Tokluk", t.food)
		_bar(body, "Su olgunluğu", t.cycle)
		_bar(body, "Çekicilik", TankSim.appeal(t))
		if t.cycle < 60.0:
			_warn(body, "Dikkat: Yeni kurulan su henüz olgunlaşmadı (yararlı bakteri yok). Balık koyarsan zorlanırlar. Filtre olgunlaşmayı hızlandırır.")
		if t.sick:
			_warn(body, "⚠ Beyaz benek hastalığı! (%d%%) İlaç ver ve suyu değiştir." % int(t.sick_level * 100), C_BAD)
		if dead > 0:
			_warn(body, "⚠ Tankta %d ölü balık var, suyu hızla kirletiyor!" % dead, C_BAD)
		var sps: Array = TankSim.species_in(t)
		for i in sps.size():
			for j in range(i + 1, sps.size()):
				var r: String = FishDB.conflict_reason(sps[i], sps[j])
				if r != "":
					_warn(body, "⚠ " + r)
		for sp in sps:
			var s: Dictionary = FishDB.get_species(sp)
			if t.temp < s.temp_min - 0.5 or t.temp > s.temp_max + 0.5:
				_warn(body, "⚠ %s için su %s (ideal %d-%d°C)%s" % [s.name, "soğuk" if t.temp < s.temp_min else "sıcak", int(s.temp_min), int(s.temp_max), "" if t.heater_on else " — ısıtıcı yok!"])

		var acts := _flow(body)
		for pid in ProductDB.food_ids():
			var fp: Dictionary = ProductDB.get_product(pid)
			var ideal: bool = TankSim.food_match(t, fp.food) > 0.99 and not TankSim.living(t).is_empty()
			_btn(acts, "%s%s (%d)" % ["★ " if ideal else "", fp.name, Game.stock.get(pid, 0)], _feed.bind(body, aq, pid))
		var water_button := _btn(acts, "Su değiştir (%d)" % Game.stock.get("su_duzenleyici", 0), _water_change.bind(body, aq))
		_tank_button_palette(water_button,Color("c4eafa"),Color("73adca"))
		_btn(acts, "İlaç ver (%d)" % Game.stock.get("ilac", 0), _medicate.bind(body, aq), t.sick and int(Game.stock.get("ilac",0)) > 0)
		_btn(acts, "Ölüleri çıkar", _remove_dead.bind(body, aq), dead > 0)

	if _tank_tab == 2:
		_section(body, "Ekipman")
		var eq := _flow(body)
		var gravel_key := "gravel_white" if salt else "gravel_natural"
		var have := {"gravel_natural": str(t.gravel) != "", "gravel_white": str(t.gravel) != "", "heater": t.heater_on, "light": t.light, "air": t.air}
		for key in [gravel_key, "heater", "light", "air"]:
			var e: Dictionary = FurnitureDB.EQUIPMENT[key]
			if have[key]:
				eq.add_child(_lbl("✓ %s" % e.name, 19, C_GOOD))
			else:
				var b := _btn(eq, "%s (%d ₺)" % [e.name, e.price], _buy_equipment.bind(body, aq, key), Game.money >= int(e.price))
				b.tooltip_text = e.desc
		var fl: int = int(t.filter)
		if fl < 3:
			_btn(eq, ("Filtre al" if fl == 0 else "Filtre Sv.%d→%d" % [fl, fl + 1]) + " (%d ₺)" % TankSim.FILTER_COST[fl + 1], _upgrade_filter.bind(body, aq), Game.money >= TankSim.FILTER_COST[fl + 1])
		else:
			eq.add_child(_lbl("✓ Filtre Sv.3", 19, C_GOOD))

		_section(body, "Dekor (%d/%d)" % [t.decor.size(), FurnitureDB.MAX_DECOR])
		_btn(body, "Yakından düzenle", open_decor_editor.bind(aq))
		var dec := _flow(body)
		for key in FurnitureDB.decor_for(salt):
			var d: Dictionary = FurnitureDB.DECOR[key]
			_btn(dec, "%s (%d ₺)" % [d.name, d.price], _buy_decor.bind(body, aq, key), Game.money >= int(d.price) and t.decor.size() < FurnitureDB.MAX_DECOR)
		if not t.decor.is_empty():
			_btn(dec, "Son dekoru kaldır", _remove_decor.bind(body, aq))

	if _tank_tab == 1:
		_section(body, "Balıklar (yer: %d/%d)" % [TankSim.space_used(t), TankSim.capacity(t)])
		var alive: Array = TankSim.living(t)
		if alive.is_empty():
			body.add_child(_lbl("Tank boş. AkvaPazar laptopundan balık sipariş et.", 20))
		var groups := {}
		for f in alive:
			if not groups.has(f.species):
				groups[f.species] = []
			groups[f.species].append(f)
		for f in alive:
			if f.get("rare", false):
				var rr := _row(body)
				rr.add_child(_lbl("★ NADİR: %s %s — değer %d ₺" % [f.get("rare_name", ""), FishDB.display_name(f.species), FishDB.fish_value(f)], 20, Color(1.0, 0.85, 0.35)))
		if t.get("quarantine", false):
			var newc: int = alive.filter(func(f): return f.get("new", false)).size()
			_warn(body, "KARANTİNA TANKI: Müşteriler bu tanka bakmaz. %d balık gözlemde (her biri %d dk). Gözlemi biten balıkları satış tankına taşı." % [newc, int(TankSim.QUARANTINE_MIN)], Color(0.6, 0.85, 1.0))
		for sp in groups:
			var arr: Array = groups[sp]
			var h := 0.0
			var v := 0
			for f in arr:
				h += f.health
				v += FishDB.fish_value(f)
			h /= arr.size()
			var row := _row(body)
			var nm := _lbl("%s ×%d" % [FishDB.display_name(sp), arr.size()], 21)
			nm.custom_minimum_size.x = 260
			row.add_child(nm)
			var hl := _lbl("Sağlık %d%%" % int(h), 20)
			hl.add_theme_color_override("font_color", C_GOOD if h > 70 else (C_WARN if h > 40 else C_BAD))
			hl.custom_minimum_size.x = 150
			row.add_child(hl)
			row.add_child(_lbl("Değer ~%d ₺/adet" % int(v / arr.size()), 20))
			var obs: int = arr.filter(func(f): return f.get("new", false)).size()
			if t.get("quarantine", false) and obs > 0:
				row.add_child(_lbl(" gözlemde %d" % obs, 18, Color(0.6, 0.85, 1.0)))
			_btn(row, "Taşı →", _fill_move.bind(body, aq, sp))

	if _tank_tab == 3:
		var alive: Array = TankSim.living(t)
		_section(body, "Tank")
		var mv := _flow(body)
		if not aq.terrarium:
			_btn(mv, "Tuzlu suya çevir" if not salt else "Tatlı suya çevir", _toggle_salt.bind(body, aq), alive.is_empty() and Game.money >= TankSim.SALT_COST).tooltip_text = "%d ₺ (tuz, test kiti). Sadece boş tankta." % TankSim.SALT_COST
			_btn(mv, "Kuru teraryuma çevir (örümcek) %d ₺" % DRY_COST, _toggle_dry.bind(body, aq), alive.is_empty() and Game.money >= DRY_COST)
		_btn(mv, "Fotoğraf çek ve paylaş", _photo.bind(body, aq), not Game.photos_today.has(aq.tank_id))
		if aq.shelf_level >= 0:
			_btn(mv, "Akvaryumu raftan kaldır (%d ₺)" % (Game.SHELF_TANK_PRICE / 2), _remove_shelf_tank.bind(aq), t.fish.is_empty())
		elif aq.rack_level >= 0:
			_btn(mv, "Rafı taşı", _move_furniture.bind(aq.furniture_uid))
			_btn(mv, "Akvaryumu raftan kaldır (%d ₺)" % (Game.rack_price(Game.furniture_by_uid(aq.furniture_uid).get("type", "tank_rafi")) / 2), _remove_rack_tank.bind(aq), t.fish.is_empty())
		else:
			_btn(mv, "Taşı", _move_furniture.bind(aq.furniture_uid))
			_btn(mv, "Sat (%d ₺)" % (int(FurnitureDB.item(Game.furniture_by_uid(aq.furniture_uid).get("type", "akvaryum_beyaz")).price) / 2), _sell_furniture.bind(aq.furniture_uid), t.fish.is_empty())
	_style_tank_content(body)


func _select_tank_tab(tab: int, body: VBoxContainer, aq: Aquarium) -> void:
	_tank_tab = tab
	_fill_tank(body, aq)


const DRY_COST := 150


## Boş akvaryumu kuru teraryuma (örümcek için) çevirir ya da geri akvaryum yapar.
func _toggle_dry(body: VBoxContainer, aq: Aquarium) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	if not TankSim.living(t).is_empty():
		toast("Önce içindeki hayvanları taşı ya da sat.", "bad")
		return
	if not Game.spend(DRY_COST):
		return
	if TankSim.is_dry(t):
		t.kind = ""
		t.gravel = ""
		t.cycle = 0.0
		toast("Tank %d yeniden akvaryum oldu. Kum ve filtre kur, su olgunlaşsın." % (aq.tank_id + 1), "info")
	else:
		t.kind = "kuru"
		t.salt = false
		t.gravel = "toprak"
		t.decor = t.decor.filter(func(k): return FurnitureDB.DECOR[k].salt != true)
		t.decor_layout = {}
		toast("Tank %d kuru teraryum oldu: toprak serildi. Artık örümcek konabilir." % (aq.tank_id + 1), "good")
	Game.tank_changed.emit(aq.tank_id)
	_fill_tank(body, aq)


## Suyu olmayan bölmeler (hamster/civciv kafesi, kuru teraryum) için sade panel.
func _fill_dry(body: VBoxContainer, aq: Aquarium, t: Dictionary) -> void:
	var hab: String = TankSim.habitat_of(t)
	body.add_child(_lbl("%s • Oda %.1f°C" % [FishDB.habitat_name(hab).capitalize(), t.temp], 21))
	_bar(body, "Temizlik", 100.0 - t.dirt)
	_bar(body, "Tokluk", t.food)
	_bar(body, "Çekicilik", TankSim.appeal(t))
	var dead := TankSim.dead_count(t)
	if dead > 0:
		_warn(body, "⚠ %d ölü hayvan var! Hemen çıkar." % dead, C_BAD)
	if t.dirt > 60.0:
		_warn(body, "⚠ Çok kirli: hayvanlar hastalanıyor. Temizle!", C_BAD)
	var acts := _flow(body)
	for pid in ProductDB.food_ids():
		var fp: Dictionary = ProductDB.get_product(pid)
		var ideal: bool = TankSim.food_match(t, fp.food) > 0.99 and not TankSim.living(t).is_empty()
		_btn(acts, "%s%s (%d)" % ["★ " if ideal else "", fp.name, Game.stock.get(pid, 0)], _feed.bind(body, aq, pid))
	_btn(acts, "%s (%d ₺)" % ["Talaşı değiştir" if hab != "kuru" else "Toprağı temizle", CLEAN_COST], _clean_pen.bind(body, aq), Game.money >= CLEAN_COST)
	_btn(acts, "Ölüleri çıkar", _remove_dead.bind(body, aq), dead > 0)
	if hab == "kuru":
		_section(body, "Dekor (%d/%d)" % [t.decor.size(), FurnitureDB.MAX_DECOR])
		var dec := _flow(body)
		for key in ["kaya", "kirik_kaya", "kok", "amfora"]:
			var d: Dictionary = FurnitureDB.DECOR[key]
			_btn(dec, "%s (%d ₺)" % [d.name, d.price], _buy_decor.bind(body, aq, key), Game.money >= int(d.price) and t.decor.size() < FurnitureDB.MAX_DECOR)
		if not t.decor.is_empty():
			_btn(dec, "Son dekoru kaldır", _remove_decor.bind(body, aq))
	_section(body, "Hayvanlar (yer: %d/%d)" % [TankSim.space_used(t), TankSim.capacity(t)])
	var alive: Array = TankSim.living(t)
	if alive.is_empty():
		body.add_child(_lbl("Boş. Telefondan sipariş et, kargo gelince alıp buraya bırak.", 20))
	var groups := {}
	for f in alive:
		if not groups.has(f.species):
			groups[f.species] = []
		groups[f.species].append(f)
	for sp in groups:
		var arr: Array = groups[sp]
		var h := 0.0
		for f in arr:
			h += f.health
		h /= arr.size()
		var row := _row(body)
		var nm := _lbl("%s ×%d" % [FishDB.display_name(sp), arr.size()], 21)
		nm.custom_minimum_size.x = 260
		row.add_child(nm)
		var hl := _lbl("Sağlık %d%%" % int(h), 20)
		hl.add_theme_color_override("font_color", C_GOOD if h > 70 else (C_WARN if h > 40 else C_BAD))
		row.add_child(hl)
		row.add_child(_lbl("  Satış ~%d ₺/adet" % int(FishDB.market_value(sp, h) * Game.get_markup(sp)), 20))
		_btn(row, "Fiyat", open_prices.bind("hayvan"))
		_btn(row, "Taşı →", _fill_move.bind(body, aq, sp))
	_section(body, "Kafes" if hab != "kuru" else "Teraryum")
	var mv := _flow(body)
	if hab == "kuru":
		_btn(mv, "Tekrar akvaryum yap (%d ₺)" % DRY_COST, _toggle_dry.bind(body, aq), alive.is_empty() and Game.money >= DRY_COST)
	_btn(mv, "Fotoğraf çek ve paylaş", _photo.bind(body, aq), not Game.photos_today.has(aq.tank_id))
	if aq.shelf_level >= 0:
		_btn(mv, "Akvaryumu raftan kaldır (%d ₺)" % (Game.SHELF_TANK_PRICE / 2), _remove_shelf_tank.bind(aq), t.fish.is_empty())
	elif aq.rack_level >= 0:
		_btn(mv, "Rafı taşı", _move_furniture.bind(aq.furniture_uid))
		_btn(mv, "Akvaryumu raftan kaldır (%d ₺)" % (Game.rack_price(Game.furniture_by_uid(aq.furniture_uid).get("type", "tank_rafi")) / 2), _remove_rack_tank.bind(aq), t.fish.is_empty())
	else:
		_btn(mv, "Taşı", _move_furniture.bind(aq.furniture_uid))
		_btn(mv, "Sat (%d ₺)" % (int(FurnitureDB.item(Game.furniture_by_uid(aq.furniture_uid).get("type", "akvaryum_beyaz")).price) / 2), _sell_furniture.bind(aq.furniture_uid), t.fish.is_empty())


const CLEAN_COST := 15


func _clean_pen(body: VBoxContainer, aq: Aquarium) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	if Game.spend(CLEAN_COST):
		t.dirt = max(0.0, t.dirt - 70.0)
		Sfx.play("click")
		Game.tank_changed.emit(aq.tank_id)
	_fill_tank(body, aq)


func _toggle_quarantine(body: VBoxContainer, aq: Aquarium) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	t["quarantine"] = not t.get("quarantine", false)
	toast("Tank %d karantina %s." % [aq.tank_id + 1, "tankı oldu" if t.quarantine else "olmaktan çıktı"], "info")
	_fill_tank(body, aq)


## Bir türün balıklarını başka tanka taşıma ekranı
func _fill_move(body: VBoxContainer, aq: Aquarium, sp: String) -> void:
	_panel_refresh = Callable()
	_clear(body)
	var src: Dictionary = Game.tanks[aq.tank_id]
	var n: int = TankSim.living(src).filter(func(f): return f.species == sp).size()
	body.add_child(_lbl("%d %s nereye taşınsın? (kepçeyle)" % [n, FishDB.display_name(sp)], 22))
	var any := false
	for t in Game.tanks:
		if not t.unlocked or t.id == aq.tank_id or not TankSim.accepts_habitat(t, sp):
			continue
		any = true
		var row := _row(body)
		var warn: String = TankSim.check_add(t, sp)
		var l := _lbl("Tank %d%s (%d/%d yer)%s" % [t.id + 1, " • karantina" if t.get("quarantine", false) else "", TankSim.space_used(t), TankSim.capacity(t), ("  ⚠ " + warn) if warn != "" else ""], 19, C_WARN if warn != "" else Color(0.93, 0.95, 0.96))
		l.custom_minimum_size.x = 560
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(l)
		_btn(row, "1 tane", _do_move.bind(body, aq, t.id, sp, 1))
		_btn(row, "Hepsi", _do_move.bind(body, aq, t.id, sp, n))
	if not any:
		body.add_child(_lbl("Bu türe uygun başka tank/kafes yok.", 20))
	_btn(body, "Geri", _fill_tank.bind(body, aq))
	_style_tank_content(body)


func _do_move(body: VBoxContainer, aq: Aquarium, dst_id: int, sp: String, n: int) -> void:
	var moved: int = TankSim.move_fish(Game.tanks[aq.tank_id], Game.tanks[dst_id], sp, n)
	Game.tank_changed.emit(aq.tank_id)
	Game.tank_changed.emit(dst_id)
	Sfx.play("splash", -10.0)
	toast("%d %s Tank %d'e taşındı." % [moved, FishDB.display_name(sp), dst_id + 1] if moved > 0 else "Hedef tankta yer yok.", "good" if moved > 0 else "bad")
	_fill_tank(body, aq)


# ------------------------------------------------------------------ Eşya genel

func _move_furniture(uid: int) -> void:
	close_panel()
	if builder:
		builder.start_move(uid)


func _sell_furniture(uid: int) -> void:
	var err: String = Game.sell_furniture(uid)
	if err != "":
		toast(err, "bad")
		return
	toast("Eşya satıldı, yarı parası iade edildi.", "info")
	close_panel()


func open_furniture(item: FurnitureItem) -> void:
	var info: Dictionary = FurnitureDB.item(item.type)
	var body := _open(info.name, 620)
	var d := _lbl(info.desc, 20)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size.x = 560
	body.add_child(d)
	if item.type == "market_arabasi":
		_btn(body, "Arabayı it", func():
			close_panel()
			player.start_pushing_cart(item))
	var row := _row(body)
	_btn(row, "Taşı", _move_furniture.bind(item.furniture_uid))
	_btn(row, "Sat (%d ₺)" % (int(info.price) / 2), _sell_furniture.bind(item.furniture_uid))


# ------------------------------------------------------------------ Raf

func open_shelf(sh: Shelf) -> void:
	var body := _open(FurnitureDB.item(sh.kind).name, 820)
	_fill_shelf(body, sh)


func _shelf_move(body: VBoxContainer, sh: Shelf, pid: String, n: int) -> void:
	var moved: int
	if n > 0:
		moved = Game.stock_shelf(sh.furniture_uid, pid, n)
		if moved == 0:
			toast("Depoda yok ya da raf dolu.", "bad")
	else:
		Game.unstock_shelf(sh.furniture_uid, pid, -n)
	_fill_shelf(body, sh)


func _fill_shelf(body: VBoxContainer, sh: Shelf) -> void:
	_clear(body)
	var e: Dictionary = sh.entry()
	var cap: int = Game.shelf_capacity(e)
	body.add_child(_lbl("Rafta %d / %d ürün. Ürünler depodan gelir, müşteriler sadece raftakini alır." % [Game.shelf_total(e), cap], 19, Color(0.8, 0.85, 0.87)))
	for pid in ProductDB.ids():
		if not FurnitureDB.shelf_accepts(sh.kind, pid) and int(e.shelf.get(pid, 0)) == 0:
			continue
		var p: Dictionary = ProductDB.get_product(pid)
		var row := _row(body)
		var n := _lbl(p.name, 20)
		n.custom_minimum_size.x = 230
		row.add_child(n)
		var c := _lbl("Rafta %d • Depoda %d" % [int(e.shelf.get(pid, 0)), int(Game.stock.get(pid, 0))], 19)
		c.custom_minimum_size.x = 220
		row.add_child(c)
		_btn(row, "+1", _shelf_move.bind(body, sh, pid, 1), Game.stock.get(pid, 0) > 0)
		_btn(row, "+5", _shelf_move.bind(body, sh, pid, 5), Game.stock.get(pid, 0) > 0)
		_btn(row, "−1", _shelf_move.bind(body, sh, pid, -1), int(e.shelf.get(pid, 0)) > 0)
	_btn(body, "Satış fiyatlarını ayarla", open_prices.bind("urun"))
	var cfg: Dictionary = FurnitureDB.item(sh.kind).get("shelf", {})
	if cfg.get("tanks", false):
		_section(body, "Raf katlarına akvaryum")
		body.add_child(_lbl("Bir kata küçük ışıklı akvaryum (%d ₺) koyabilirsin; o kat ürün almaz." % Game.SHELF_TANK_PRICE, 17, Color(0.8, 0.85, 0.87)))
		var st: Dictionary = e.get("shelf_tanks", {})
		var levels: Array = cfg.get("levels", [])
		for li in range(levels.size() - 1, -1, -1):
			var trow := _row(body)
			var nm := _lbl("Kat %d" % (li + 1), 20)
			nm.custom_minimum_size.x = 90
			trow.add_child(nm)
			if st.has(str(li)):
				var aq: Aquarium = sh.tank_on_level(li)
				var t: Dictionary = Game.tanks[int(st[str(li)])]
				trow.add_child(_lbl("Tank %d • %d hayvan" % [int(t.id) + 1, TankSim.living(t).size()], 19))
				if aq:
					_btn(trow, "Akvaryumu aç", func(): close_panel(); open_tank(aq))
			else:
				_btn(trow, "Bu kata akvaryum koy (%d ₺)" % Game.SHELF_TANK_PRICE, _place_shelf_tank.bind(body, sh, li), Game.money >= Game.SHELF_TANK_PRICE)
	var mv := _row(body)
	_btn(mv, "Taşı", _move_furniture.bind(sh.furniture_uid))
	_btn(mv, "Sat (%d ₺, ürünler depoya döner)" % (int(FurnitureDB.item(sh.kind).price) / 2), _sell_furniture.bind(sh.furniture_uid))


# ------------------------------------------------------------------ Telefon: mobilya, balık, ürün

func open_supplier() -> void:
	toast("Balık siparişi için AkvaPazar laptopunu kullan.", "info")


func open_laptop_market() -> void:
	open_phone("furniture", true)


func open_phone(tab: String = "shop", laptop: bool = false) -> void:
	_close_counter_sale()
	if not laptop and tab in ["fish","products","furniture",""]:
		tab = "shop"
	if is_blocking():
		_root.remove_child(_panel)
		_panel.queue_free()
	_panel_refresh = Callable()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_joy_vec = Vector2.ZERO
	_joy_index = -1
	_look_index = -1
	if _joy_base:
		_joy_base.visible = false
	_phone = PhoneUI.new(self, tab, laptop)
	_panel = _phone
	_root.add_child(_phone)


## Eski panellerin "yenile" çağrıları artık telefondaki sekmeyi yeniden çizer.
func _fill_phone(_body: VBoxContainer, tab: String, _target_tank: int) -> void:
	if _phone and is_instance_valid(_phone) and _phone == _panel:
		_phone.show_tab(tab)
	else:
		open_phone(tab)


func _buy_furniture(type: String) -> void:
	var info: Dictionary = FurnitureDB.item(type)
	if info.has("max") and Game.count_furniture(type) >= int(info.max):
		toast("Bundan zaten var.", "bad")
		return
	if Game.money < int(info.price):
		toast("Yeterli paran yok.", "bad")
		return
	close_panel()
	builder.start_new(type)
	toast("Yerleştir: bak, R/⟲⟳ ile döndür, E/tık ya da YERLEŞTİR.", "info")


func _fill_catalog(body: VBoxContainer) -> void:
	body.add_child(_lbl("Ödeme yerleştirince alınır. Eşyaları sonra taşıyabilir ya da yarı fiyatına satabilirsin.", 18, Color(0.8, 0.85, 0.87)))
	for cat in FurnitureDB.CATEGORIES:
		_section(body, cat[1])
		for id in FurnitureDB.in_category(cat[0]):
			if not Game.is_unlocked("furn", id):
				continue
			var info: Dictionary = FurnitureDB.item(id)
			var row := _row(body)
			var n := _lbl(info.name, 21)
			n.custom_minimum_size.x = 290
			row.add_child(n)
			var d := _lbl(info.desc, 17, Color(0.78, 0.82, 0.84))
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.custom_minimum_size.x = 340
			d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(d)
			var maxed: bool = info.has("max") and Game.count_furniture(id) >= int(info.max)
			_btn(row, "Var" if maxed else ("Ücretsiz" if int(info.price) == 0 else "%s ₺" % Aquarium._fmt(int(info.price))), _buy_furniture.bind(id), not maxed and Game.can_afford(int(info.price)))


## Fiyat eğilimi işareti
func _trend(id: String) -> String:
	var m: float = float(Game.price_mult.get(id, 1.0))
	if m <= 0.9:
		return "(ucuz ▼)"
	if m >= 1.15:
		return "(pahalı ▲)"
	return ""


func _set_setting(body: VBoxContainer, key: String, value) -> void:
	Game.settings[key] = value
	Game.settings_changed.emit()
	_fill_phone(body, "shop", -1)


func _expand_shop(body: VBoxContainer) -> void:
	if Game.phase != "prep":
		toast("Dükkân sadece sabah (kapalıyken) genişletilebilir.", "bad")
		return
	var cost: int = Game.EXPAND_COST[Game.shop_level]
	if Game.spend(cost):
		Game.shop_level += 1
		Game.save_game()
		toast("Dükkân genişledi! Usta duvarı yıktı.", "good")
		close_panel()
		get_tree().reload_current_scene.call_deferred()


func _fill_shop_settings(body: VBoxContainer) -> void:
	_section(body, "Tabela")
	var row := _row(body)
	var le := LineEdit.new()
	le.text = str(Game.settings.name)
	le.max_length = 24
	le.custom_minimum_size = Vector2(420, 44)
	row.add_child(le)
	_btn(row, "Tabelayı yaz", func(): _set_setting(body, "name", le.text.strip_edges().to_upper() if le.text.strip_edges() != "" else "PETSHOP"))
	_section(body, "Ayarlar")
	_btn(body, "Kepçe mini oyunu: %s" % ("AÇIK" if Game.settings.get("catch_game", true) else "KAPALI"), _set_setting.bind(body, "catch_game", not Game.settings.get("catch_game", true)))
	_section(body, "Bakım istasyonu (deneme)")
	var gr := _row(body)
	for k in TirnakOyunu.DOGS:
		_btn(gr, "Tırnak kes: %s" % String(TirnakOyunu.DOGS[k].ad).get_slice(" (", 0), open_grooming.bind(k))


func _toggle_staff(body: VBoxContainer, role: String) -> void:
	Game.employees[role] = not Game.employees.get(role, false)
	if main:
		main.sync_employees()
	toast(("%s işe alındı." if Game.employees[role] else "%s işten çıkarıldı.") % ("Kasiyer" if role == "kasiyer" else "Görevli"), "info")
	_fill_phone(body, "staff", -1)


func _fill_staff(body: VBoxContainer) -> void:
	var roles := [
		["kasiyer", "Kasiyer", "Kasada bekleyen müşterinin ürünlerini sen 6 saniye içinde okutmazsan kendisi okutur, parayı alır, para üstünü verir. Kasa tezgâhı gerekir."],
		["bakimci", "Dükkân Görevlisi", "Tanklara bakar (yem, ölü balık, su değişimi), bölmedeki kedi-köpekleri besleyip sever, kapıdaki kolileri depoya taşır, rafları depodan doldurur, biten ürünleri günlük bütçe içinde sipariş eder."],
	]
	for r in roles:
		_section(body, "%s — günlük maaş %d ₺" % [r[1], Game.SALARY[r[0]]])
		var d := _lbl(r[2], 18, Color(0.8, 0.85, 0.87))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size.x = 840
		body.add_child(d)
		var hired: bool = Game.employees.get(r[0], false)
		_btn(body, "İşten çıkar" if hired else "İşe al", _toggle_staff.bind(body, r[0]))
		if r[0] == "bakimci":
			var auto: bool = bool(Game.settings.get("auto_order", true))
			var bud: int = int(Game.settings.get("staff_budget", 600))
			body.add_child(_lbl("Otomatik sipariş: %s • Günlük bütçe: %d ₺ (bugün harcanan %d ₺)" % ["AÇIK" if auto else "KAPALI", bud, int(Game.staff_spent.get(str(Game.day), 0))], 18))
			var rowb := _row(body)
			_btn(rowb, "Otomatik siparişi %s" % ("kapat" if auto else "aç"), func():
				Game.settings["auto_order"] = not auto
				_clear(body)
				_fill_staff(body))
			for step_b in [-200, 200]:
				_btn(rowb, "Bütçe %+d" % step_b, func():
					Game.settings["staff_budget"] = clampi(bud + step_b, 0, 5000)
					_clear(body)
					_fill_staff(body))


func _buy_products(body: VBoxContainer, pid: String, n: int, target_tank: int) -> void:
	var p: Dictionary = ProductDB.get_product(pid)
	if Game.spend(Game.buy_price(pid) * n):
		Game.add_delivery(pid, n)
		Game.notify.emit("%d %s koli halinde kapıya geldi." % [n, p.name], "good")
		Sfx.play("chime")
	_fill_phone(body, "products", target_tank)


func _fill_products(body: VBoxContainer, target_tank: int) -> void:
	var info0 := _lbl("Siparişler kapının yanına KOLİ olarak gelir. Koliyi alıp bir rafa bakarak diz, ya da DEPOYA KOY (bakım ürünleri depodan kullanılır). Fiyatlar her gün değişir.", 18, Color(0.8, 0.85, 0.87))
	info0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info0.custom_minimum_size.x = 840
	body.add_child(info0)
	for pid in ProductDB.ids():
		if not Game.is_unlocked("prod", pid):
			continue
		var p: Dictionary = ProductDB.get_product(pid)
		var row := _row(body)
		var n := _lbl(p.name, 21)
		n.custom_minimum_size.x = 250
		row.add_child(n)
		var bp: int = Game.buy_price(pid)
		var info := _lbl("Alış %d ₺ %s • Satış %d ₺ • Depo %d" % [bp, _trend(pid), p.price, Game.stock.get(pid, 0)], 19)
		info.custom_minimum_size.x = 400
		row.add_child(info)
		_btn(row, "×5 (%d ₺)" % (bp * 5), _buy_products.bind(body, pid, 5, target_tank), Game.money >= bp * 5)
		_btn(row, "×20 (%d ₺)" % (bp * 20), _buy_products.bind(body, pid, 20, target_tank), Game.money >= bp * 20)


func _buy_fish(body: VBoxContainer, sp: String, qty: int, target_tank: int) -> void:
	var s: Dictionary = FishDB.get_species(sp)
	if Game.spend(Game.buy_price(sp) * qty):
		var rare_n: int = Game.order_animals(sp, qty)
		Sfx.play("chime")
		var what: String = "taşıma kutusunda" if FishDB.is_land(sp) else "poşette"
		Game.notify.emit("%d %s %s kapıya geldi. Al ve uygun %s bakıp bırak." % [qty, s.name, what, FishDB.habitat_name(FishDB.habitat(sp))], "good")
		if rare_n > 0:
			Game.notify.emit("Şanslı günün! Gelenlerden %d tanesi NADİR %s!" % [rare_n, s.name], "good")
			Sfx.play("good")
	_fill_phone(body, "fish", target_tank)


## Tanka konabilecek uygun yerlerin kısa listesi ("T2, T5" ya da "")
func _homes_for(sp: String) -> String:
	var out: Array = []
	for t in Game.tanks:
		if t.unlocked and TankSim.accepts_habitat(t, sp) and bool(t.get("salt", false)) == FishDB.is_salt(sp):
			out.append("T%d" % (int(t.id) + 1))
	return ", ".join(out)


func _fill_fish(body: VBoxContainer, target_tank: int) -> void:
	var info0 := _lbl("Siparişler kapının yanına KARGO olarak gelir: balıklar su dolu poşette, kara hayvanları taşıma kutusunda. Alıp istediğin tanka/kafese bakarak bırakırsın.", 18, Color(0.8, 0.85, 0.87))
	info0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info0.custom_minimum_size.x = 840
	body.add_child(info0)
	var groups := [
		["Tatlı su balıkları", FishDB.salt_ids(false)],
		["Tuzlu su balıkları", FishDB.salt_ids(true)],
		["Kaplumbağa (teraryum)", FishDB.ids_in_habitat("turtle")],
		["Kuru teraryum (örümcek, yılan)", FishDB.ids_in_habitat("kuru")],
		["Kuş (kuş kafesi)", FishDB.ids_in_habitat("kus")],
		["Hamster (hamster kafesi)", FishDB.ids_in_habitat("hamster")],
		["Civciv (civciv kafesi)", FishDB.ids_in_habitat("civciv")],
	]
	for g in groups:
		_section(body, g[0])
		for sp in g[1]:
			var s: Dictionary = FishDB.get_species(sp)
			var row := _row(body)
			var n := _lbl(s.name, 21)
			n.custom_minimum_size.x = 210
			row.add_child(n)
			var homes: String = _homes_for(sp)
			var info := _lbl("Alış %d ₺ %s • Değer ~%d ₺ • %d-%d°C • %d yer" % [Game.buy_price(sp), _trend(sp), s.value, int(s.temp_min), int(s.temp_max), TankSim.space_of(sp)], 18)
			info.custom_minimum_size.x = 420
			row.add_child(info)
			for qty in [1, 5]:
				var cost: int = Game.buy_price(sp) * qty
				_btn(row, "×%d (%d ₺)" % [qty, cost], _buy_fish.bind(body, sp, qty, target_tank), Game.money >= cost)
			if homes == "":
				body.add_child(_lbl("   ⚠ Koyacak yer yok: önce bir %s kur." % FishDB.habitat_name(FishDB.habitat(sp)), 17, C_WARN))


# ------------------------------------------------------------------ Kasa / Pazarlık

func open_register() -> void:
	var c: Customer = main.customer_at_register()
	if c == null:
		toast("Kasada bekleyen müşteri yok.", "info")
		return
	if c.kind == "complainer":
		_open_complaint(c)
		return
	# Pazarlık kaldırıldı: satış tezgâhta, ürünlere dokunarak (scripts/world/checkout.gd)
	if is_instance_valid(main.checkout):
		toast("Tezgâhtaki ürünlere dokunarak okut.", "info")
		return
	var h: Haggle = c.haggle if c.haggle else c.start_haggle()
	if h == null:
		c.say("Aldıklarım kalmamış...")
		c.walk_out_angry()
		toast("Müşterinin seçtiği ürünler artık yok.", "bad")
		return
	_haggle_customer = c
	_ask_value = int(round(h.value * 1.2))
	var body := _open("Kasa: %s" % c.profile.title, 820)
	_fill_register(body, c, "")


func _fill_register(body: VBoxContainer, c: Customer, result_line: String) -> void:
	_clear(body)
	var h: Haggle = c.haggle
	if h == null:
		return
	for item in c.basket:
		var row := _row(body)
		var nm: String
		if item.type == "fish":
			nm = "Balık: %s (Tank %d)" % [FishDB.display_name(item.species), item.tank + 1]
		else:
			nm = "Ürün: %s" % ProductDB.get_product(item.id).name
		var l := _lbl(nm, 20)
		l.custom_minimum_size.x = 420
		row.add_child(l)
		row.add_child(_lbl("%d ₺" % c.item_value(item), 20))
	body.add_child(HSeparator.new())
	body.add_child(_lbl("Toplam piyasa değeri: %d ₺" % h.value, 22))
	var say_l := _lbl("“%s”" % (result_line if result_line != "" else h.last_line), 24, Color(0.95, 0.9, 0.7))
	say_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	say_l.custom_minimum_size.x = 760
	body.add_child(say_l)
	_bar(body, "Sabır: " + h.mood_text(), h.patience * 100.0)
	var price_row := _row(body)
	price_row.add_child(_lbl("Senin fiyatın:", 22))
	var ask_l := _lbl("%d ₺" % _ask_value, 28, C_GOOD)
	ask_l.custom_minimum_size.x = 120
	var slider := HSlider.new()
	slider.min_value = max(1, int(h.value * 0.5))
	slider.max_value = int(h.value * 2.2)
	slider.step = 1
	slider.value = _ask_value
	slider.custom_minimum_size = Vector2(380, 40)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(v): _ask_value = int(v); ask_l.text = "%d ₺" % _ask_value)
	price_row.add_child(slider)
	price_row.add_child(ask_l)
	var fine := _row(body)
	for d in [-50, -10, -1, 1, 10, 50]:
		_btn(fine, ("%+d" % d), func(): slider.value = clamp(_ask_value + d, slider.min_value, slider.max_value))
	var acts := _row(body)
	_btn(body, "Sepeti kasadan geçir (%d ₺)" % h.value, _complete.bind(c,h.value,"Teşekkürler!"))
	_btn(acts, "Fiyatı söyle", _say_price.bind(body, c, h))
	_btn(acts, "Teklifini kabul et (%d ₺)" % h.offer, func(): _complete(c, h.accept_offer(), "Anlaştık!"))
	_btn(acts, "Satmaktan vazgeç", func():
		c.say("Peki, başka yere bakarım.")
		c.walk_out_angry()
		close_panel())


func _say_price(body: VBoxContainer, c: Customer, h: Haggle) -> void:
	var r: Dictionary = h.respond(_ask_value)
	match r.result:
		Haggle.Result.ACCEPT:
			_complete(c, r.price, r.line)
		Haggle.Result.LEAVE:
			c.say(r.line)
			c.walk_out_angry()
			close_panel()
			toast("Müşteri sinirlenip gitti: “%s”" % r.line, "bad")
		_:
			c.say(r.line)
			_fill_register(body, c, r.line)


func _complete(c: Customer, price: int, line: String) -> void:
	if not is_instance_valid(c) or not c.is_waiting_at_register() or not is_instance_valid(main.shop.counter):
		return
	close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_haggle_customer = c
	_counter_sale = COUNTER_SALE.new()
	main.shop.counter.add_child(_counter_sale)
	_counter_sale.setup(main.shop.counter,c,price)
	var overlay := Control.new()
	_panel = overlay
	_root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.tree_exiting.connect(_close_counter_sale)
	var controls := HBoxContainer.new()
	overlay.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	controls.offset_left = -250
	controls.offset_right = 250
	controls.offset_top = -90
	controls.offset_bottom = -24
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	var action := Button.new()
	_counter_button = action
	_counter_line = line
	controls.add_child(action)
	action.custom_minimum_size = Vector2(360,60)
	var back := Button.new()
	back.text = "Çık"
	back.custom_minimum_size = Vector2(80,60)
	controls.add_child(back)
	back.pressed.connect(close_panel)
	action.pressed.connect(_counter_action.bind(line))
	_panel_refresh = func():
		if not is_instance_valid(_counter_sale) or not is_instance_valid(c) or not c.is_waiting_at_register():
			close_panel()
			return
		_refresh_counter_action(action)
	_refresh_counter_action(action)


func _refresh_counter_action(action: Button) -> void:
	var session := _counter_sale
	action.disabled = session.busy
	match session.step:
		COUNTER_SALE.Step.PICK: action.text = "Sepetten al · %s" % session.item_name(session.index)
		COUNTER_SALE.Step.SCAN: action.text = "Barkodu okut"
		COUNTER_SALE.Step.BAG: action.text = "Soldaki poşete koy"
		COUNTER_SALE.Step.PAY: action.text = "Jetonu al · %d ₺" % session.price


func _counter_action(line: String) -> void:
	if not is_instance_valid(_counter_sale):
		return
	var session := _counter_sale
	var c: Customer = session.customer
	if session.busy or not is_instance_valid(c) or not c.is_waiting_at_register():
		return
	if session.step != COUNTER_SALE.Step.PAY:
		session.advance()
		return
	c.validate_basket()
	if c.basket != session.items:
		close_panel()
		c.haggle = null
		open_register()
		return
	var sale_price: int = session.price
	session.hand_off()
	_finish_sale(c,sale_price,line)


func _close_counter_sale() -> void:
	if is_instance_valid(_counter_sale):
		_counter_sale.restore()
		_counter_sale.queue_free()
		if is_instance_valid(player) and is_instance_valid(player.camera):
			player.camera.make_current()
	_counter_sale = null


func _finish_sale(c: Customer, price: int, line: String) -> void:
	if not is_instance_valid(c) or not c.is_waiting_at_register() or c.carry.paid:
		close_panel()
		return
	var previous := c.basket.size()
	c.validate_basket()
	if c.basket.size() != previous:
		c.haggle = null
		close_panel()
		open_register()
		return
	main.complete_sale(c, price)
	close_panel()
	toast("Satış: +%d ₺  “%s”" % [price, line], "good")


func _open_catch(c: Customer, price: int, line: String, tank_id: int, want: Dictionary) -> void:
	var body := _open("Kepçeyle yakala — Tank %d" % (tank_id + 1), 860)
	var cg := CatchGame.new()
	cg.setup(Game.tanks[tank_id], want)
	var info := _lbl("Yakala: " + cg.wanted_text() + "   (yanlış balık süreni yer!)", 21, C_WARN)
	body.add_child(info)
	body.add_child(cg)
	if player:
		player.hands.hold_net()
	cg.finished.connect(func(ok: bool):
		if player:
			player.hands.clear()
		if ok:
			_finish_sale(c, price, line)
		else:
			var reduced: int = int(price * 0.9)
			Game.change_reputation(-1.0)
			_finish_sale(c, reduced, "Ne kadar bekledim ama...")
			toast("Balıkları zor yakaladın, müşteri bekledi: %d ₺ yerine %d ₺" % [price, reduced], "warn"))


func _open_complaint(c: Customer) -> void:
	var body := _open("Şikâyet: %s" % c.profile.title, 720)
	var amt: int = int(c.complaint.get("amount", 0))
	var l := _lbl("“Dün sizden aldığım %s eve varmadan öldü! Paramı geri istiyorum: %d ₺”" % [FishDB.display_name(c.complaint.get("species", "")), amt], 22, Color(0.95, 0.9, 0.7))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 660
	body.add_child(l)
	body.add_child(_lbl("İade edersen para gider ama itibarın korunur. Reddedersen itibarın ciddi düşer.", 18, Color(0.8, 0.85, 0.87)))
	var row := _row(body)
	_btn(row, "Parasını iade et (-%d ₺)" % amt, func(): main.resolve_complaint(c, true); close_panel())
	_btn(row, "Reddet", func(): main.resolve_complaint(c, false); close_panel())


func open_question(c: Customer) -> void:
	var q: Dictionary = c.question
	var body := _open("%s soruyor" % c.profile.title, 720)
	var l := _lbl("“%s”" % q.text, 23, Color(0.95, 0.9, 0.7))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 660
	body.add_child(l)
	for i in q.options.size():
		_btn(body, q.options[i], _answer.bind(c, i, q))


func _answer(c: Customer, idx: int, q: Dictionary) -> void:
	var ok: bool = c.answer_question(idx)
	close_panel()
	toast(("Doğru! " if ok else "Yanlış. ") + str(q.get("explain", "")), "good" if ok else "bad")
	Sfx.play("good" if ok else "bad")


func _set_campaign(body: VBoxContainer, target: String, pct: int) -> void:
	Game.campaign = {"target": target, "pct": pct}
	toast("Kampanya başladı: %s %%%d indirimli! Bugün daha çok müşteri gelir." % ["Balıklar" if target == "fish" else "Ürünler", pct], "good")
	_fill_phone(body, "finance", -1)


func _take_loan(body: VBoxContainer, i: int) -> void:
	var l: Array = Game.LOANS[i]
	Game.loan = {"days_left": l[1], "daily": l[2]}
	Game.add_money(l[0])
	toast("%s ₺ kredi hesabına geçti. %d gün boyunca günde %d ₺ ödenecek." % [Aquarium._fmt(l[0]), l[1], l[2]], "good")
	_fill_phone(body, "finance", -1)


func _payoff_loan(body: VBoxContainer) -> void:
	var total: int = int(Game.loan.days_left) * int(Game.loan.daily)
	var payoff: int = int(total * 0.9)
	if Game.spend(payoff):
		Game.loan = {}
		toast("Kredi erken kapatıldı (%%10 indirimle %d ₺)." % payoff, "good")
	_fill_phone(body, "finance", -1)


func _open_branch(body: VBoxContainer) -> void:
	if Game.spend(Game.BRANCH_COST):
		Game.branches += 1
		toast("Yeni şube açıldı! Her akşam şubeden gelir gelecek.", "good")
		Sfx.play("good")
	_fill_phone(body, "finance", -1)


func _fill_finance(body: VBoxContainer) -> void:
	_section(body, "Kampanya (bugün için)")
	if Game.campaign.is_empty():
		body.add_child(_lbl("İndirim yaparsan bugün daha çok müşteri gelir ama kâr marjın düşer.", 18, Color(0.8, 0.85, 0.87)))
		var f := _flow(body)
		for target in ["fish", "products"]:
			for pct in [10, 20, 30]:
				_btn(f, "%s %%%d" % ["Balıklar" if target == "fish" else "Ürünler", pct], _set_campaign.bind(body, target, pct))
	else:
		body.add_child(_lbl("Aktif: %s %%%d indirim" % ["Balıklar" if Game.campaign.target == "fish" else "Ürünler", Game.campaign.pct], 20, C_GOOD))
	_section(body, "Sosyal medya")
	body.add_child(_lbl("Takipçi: %s. Tanklara bakıp fotoğraf paylaş; güzel tanklar çok takipçi getirir, takipçiler müşteri getirir." % Aquarium._fmt(Game.followers), 19))
	_section(body, "Banka")
	if Game.loan.is_empty():
		for i in Game.LOANS.size():
			var l: Array = Game.LOANS[i]
			_btn(body, "%s ₺ kredi çek (%d gün × %d ₺ = %s ₺ geri öde)" % [Aquarium._fmt(l[0]), l[1], l[2], Aquarium._fmt(l[1] * l[2])], _take_loan.bind(body, i))
	else:
		body.add_child(_lbl("Kredi: %d gün kaldı, günlük %d ₺ taksit." % [Game.loan.days_left, Game.loan.daily], 20, C_WARN))
		var payoff: int = int(int(Game.loan.days_left) * int(Game.loan.daily) * 0.9)
		_btn(body, "Erken kapat (%s ₺)" % Aquarium._fmt(payoff), _payoff_loan.bind(body), Game.money >= payoff)
	_section(body, "Şubeler (%d/2)" % Game.branches)
	body.add_child(_lbl("Şube her akşam itibarına göre gelir getirir (müdür maaşı düşülür). İtibar en az 60 olmalı.", 18, Color(0.8, 0.85, 0.87)))
	if Game.branches < 2:
		_btn(body, "Yeni şube aç (%s ₺)" % Aquarium._fmt(Game.BRANCH_COST), _open_branch.bind(body), Game.money >= Game.BRANCH_COST and Game.reputation >= 60.0)
	if Game.events_today.get("contest", false):
		_section(body, "Yarışma")
		body.add_child(_lbl("Bugün akvaryum yarışması var! Kapanışta en güzel tankın puanlanacak: çekicilik, tür çeşitliliği, sağlık ve nadir balıklar.", 19, C_WARN))


func _photo(body: VBoxContainer, aq: Aquarium) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	if Game.photos_today.has(aq.tank_id):
		toast("Bu tankın bugünkü fotoğrafını zaten paylaştın.", "bad")
		return
	Game.photos_today.append(aq.tank_id)
	var appeal: float = TankSim.appeal(t)
	var gain: int = int(appeal * Game.rng.randf_range(0.6, 1.4) * (1.0 + TankSim.species_in(t).size() * 0.15))
	for f in TankSim.living(t):
		if f.get("rare", false):
			gain += 40
	if TankSim.living(t).is_empty():
		gain = int(gain * 0.2)
	Game.followers += gain
	Game.change_reputation(appeal / 80.0)
	Sfx.play("shutter")
	_share_photo(aq, gain)
	if player:
		player.hands.hold_phone()
	toast("Fotoğraf paylaşıldı: +%d takipçi (toplam %s)" % [gain, Aquarium._fmt(Game.followers)], "good" if gain > 30 else "info")
	_fill_tank(body, aq)


func _fill_customers(body: VBoxContainer) -> void:
	_section(body, "Müdavimler")
	for r in Game.regulars:
		var row := _row(body)
		var n := _lbl(r.name, 21)
		n.custom_minimum_size.x = 200
		row.add_child(n)
		var lv: float = float(r.loyalty)
		var tag: String = "Sadık" if lv > 70 else ("Memnun" if lv > 40 else ("Kararsız" if lv > 15 else "Küskün"))
		row.add_child(_lbl("Sadakat %d (%s) • %d ziyaret" % [int(lv), tag, int(r.get("visits", 0))], 19, C_GOOD if lv > 40 else (C_WARN if lv > 15 else C_BAD)))
	body.add_child(_lbl("Sadık müdavimler daha çok alır ama indirim bekler. Bekletirsen ya da şikâyetini reddedersen küser.", 17, Color(0.78, 0.82, 0.84)))
	_section(body, "Özel siparişler")
	if Game.special_orders.is_empty():
		body.add_child(_lbl("Bekleyen sipariş yok. Aradığını bulamayan müşteriler bazen sipariş verir.", 19))
	for o in Game.special_orders:
		var have := 0
		for t in Game.tanks:
			if t.unlocked and not t.get("quarantine", false):
				have += TankSim.living(t).filter(func(f): return f.species == o.species).size()
		body.add_child(_lbl("%s: %d %s — Gün %d'e kadar (dükkânda %d var) • %%50 fazla öder" % [o.name, o.qty, FishDB.display_name(o.species), o.due, have], 19, C_GOOD if have >= int(o.qty) else C_WARN))


# ------------------------------------------------------------------ Gün sonu / menü

func show_report(r: Dictionary) -> void:
	var body := _open("Gün %d Raporu" % r.day, 640)
	var lines := [
		["Satış adedi", str(r.sales)],
		["Ciro", "+%s ₺" % Aquarium._fmt(r.revenue)],
		["Alımlar (tedarik)", "-%s ₺" % Aquarium._fmt(r.purchases)],
		["Kira", "-%s ₺" % Aquarium._fmt(r.rent)],
		["Elektrik (ısıtıcı/filtre/lamba)", "-%s ₺" % Aquarium._fmt(r.electric)],
		["Maaşlar", "-%s ₺" % Aquarium._fmt(r.get("salary", 0))],
		["Kredi taksiti", "-%s ₺" % Aquarium._fmt(r.get("loan", 0))],
		["Cezalar / iadeler", "-%s ₺" % Aquarium._fmt(int(r.get("fines", 0)) + int(r.get("refunds", 0)))],
		["Bahşişler", "+%s ₺" % Aquarium._fmt(r.get("tips", 0))],
		["Şubelerden", "%+d ₺" % int(r.get("branch", 0))],
		["Çalınan ürün", str(r.get("stolen", 0))],
		["Takipçi", str(r.get("followers", 0))],
		["Ölen balık", str(r.deaths)],
		["Kaçan müşteri", str(r.lost_customers)],
		["İtibar", "%d / 100" % int(r.reputation)],
		["Kasa", "%s ₺" % Aquarium._fmt(r.money)],
	]
	for l in lines:
		var row := _row(body)
		var a := _lbl(l[0], 22)
		a.custom_minimum_size.x = 360
		row.add_child(a)
		row.add_child(_lbl(l[1], 22))
	var gd: Array = r.get("goals_done", [])
	if int(r.get("goals_total", 0)) > 0:
		var gl := _lbl("Günlük hedefler: %d/%d tamam%s" % [gd.size(), int(r.goals_total), (" — " + ", ".join(gd)) if not gd.is_empty() else ""], 20, C_GOOD if gd.size() == int(r.goals_total) else C_WARN)
		gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gl.custom_minimum_size.x = 580
		body.add_child(gl)
	var ct: Dictionary = r.get("contest", {})
	if not ct.is_empty():
		var txt: String = "Akvaryum yarışması: %d. oldun (puan %d)" % [ct.place, ct.score]
		if int(ct.prize) > 0:
			txt += " — ödül %s ₺!" % Aquarium._fmt(ct.prize)
		body.add_child(_lbl(txt, 22, C_GOOD if int(ct.prize) > 0 else C_WARN))
	if Net.is_client():
		# co-op: günü ve dükkânı ev sahibi yönetir; arkadaş raporu sadece görür
		_btn(body, "Kapat", close_panel)
		return
	if r.over:
		var o := _lbl("Üç gün üst üste borçta kaldın. Dükkân kapandı!", 24, C_BAD)
		body.add_child(o)
		_btn(body, "Yeni oyun", func():
			Game.delete_save()
			get_tree().reload_current_scene.call_deferred()
			Game.new_game())
	else:
		if r.debt_days > 0:
			body.add_child(_lbl("⚠ Borçtasın! %d gün daha borçta kalırsan dükkân kapanır." % (3 - r.debt_days), 21, C_BAD))
		_btn(body, "Dükkândan çık", func():
			close_panel()
			toast("Günü bitirmek için dışarıdaki arabaya bin.", "info"))


func open_menu() -> void:
	var body := _open("Menü", 560)
	_btn(body, "Devam et", close_panel)
	_btn(body, "Fiyat listesi (satış fiyatları)", open_prices)
	_btn(body, "Nasıl oynanır?", show_help)
	if not Net.is_online():
		_btn(body, "Arkadaşla oyna (dükkânı aç)", func():
			var err := Net.host()
			if err != "":
				toast(err, "bad")
			else:
				toast("Dükkân arkadaşlara açık. Arkadaşın başlık ekranında 'Arkadaşa Katıl' deyip şu adresi yazsın: %s" % ", ".join(Net.local_addresses()), "good")
			close_panel())
	elif Net.is_host():
		body.add_child(_lbl("Co-op açık · Adres: %s · %d kişi" % [", ".join(Net.local_addresses()), Net.names.size()], 18, C_GOOD))
	_btn(body, "Ayarlar (ses, grafik, kontrol)", open_settings)
	_btn(body, "Yayıncı modu (Twitch)", open_streamer)
	_btn(body, "Kaydet", func(): Game.save_game(); toast("Kaydedildi.", "good"))
	_btn(body, "Ana menü", func():
		Game.save_game()
		get_tree().change_scene_to_file.call_deferred("res://scenes/baslangic.tscn"))
	_btn(body, "Yeni oyun (kayıt silinir)", func():
		Game.delete_save()
		Game.new_game(Game.mode, true)
		get_tree().reload_current_scene.call_deferred())


## Yayıncı modu: Twitch kanal adını gir, sohbet okunur; izleyiciler !gel yazınca adlarıyla
## müşteri olarak gelir, yazdıkları kafalarının üstünde balon olur, !isim ile yavrulara ad verir.
func open_settings() -> void:
	var body := _open("Ayarlar", 820)
	GameSettings.build_ui(body, get_tree(), _lbl, open_settings)
	_btn(body, "Tamam", func():
		_refresh_goals()
		close_panel())


func open_streamer() -> void:
	var body := _open("Yayıncı Modu (Twitch)", 760)
	var tw: TwitchChat = main.twitch if main else null
	var st := _lbl("", 20, C_WARN)
	var refresh := func():
		if tw == null:
			return
		var c: Color = C_GOOD if tw.state == "bağlı" else (C_WARN if tw.state == "bağlanıyor" else Color(0.7, 0.75, 0.8))
		st.add_theme_color_override("font_color", c)
		st.text = "Durum: %s%s · sırada %d izleyici" % [tw.state, (" (#" + tw.channel + ")") if tw.channel != "" else "", tw.queue.size()]
	refresh.call()
	body.add_child(st)
	var row := _row(body)
	var le := LineEdit.new()
	le.placeholder_text = "kanal adın (ör. aegeanpet)"
	le.text = str(Game.settings.get("twitch_channel", ""))
	le.max_length = 25
	le.custom_minimum_size = Vector2(360, 46)
	row.add_child(le)
	_btn(row, "Bağlan", func():
		var ch := le.text.strip_edges().to_lower()
		if ch == "" or tw == null:
			return
		Game.settings["twitch_channel"] = ch
		tw.start(ch)
		refresh.call())
	_btn(row, "Kapat", func():
		Game.settings["twitch_channel"] = ""
		if tw:
			tw.stop()
		refresh.call())
	if tw:
		tw.status_changed.connect(func(_s): if is_instance_valid(st): refresh.call())
	var help := _lbl("""Twitch hesabı ya da şifre gerekmez; oyun sohbeti sadece okur.

İzleyici komutları:
• !gel  →  izleyici sıraya girer, dükkân açıkken adıyla müşteri olarak gelir
• !isim Pamuk  →  getireceğin sıradaki köpek/kedi yavrusunun adı olur
• Dükkândaki izleyicinin sohbete yazdıkları kafasının üstünde balon olarak çıkar

Küfürlü kelimeler *** olarak gizlenir. Aynı izleyici 5 dakikada bir müşteri olabilir.""", 18, Color(0.82, 0.88, 0.9))
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.x = 700
	body.add_child(help)


func show_help() -> void:
	var body := _open("Nasıl Oynanır?", 820)
	var text := """Dükkânını sıfırdan kur ve ayakta tut!

KURULUM
• Depodaki laptop > AkvaPazar > Mobilya: akvaryum, kasa tezgâhı, raf ve dekor al. Eşya baktığın yere gelir; döndürüp yerleştir.
• Akvaryuma bakıp ETKİLEŞ: kum, filtre, ısıtıcı, lamba, hava motoru ve dekor ekle. Lambasız, kumsuz tank müşteriyi kaçırır.
• Yeni kurulan su olgunlaşmalıdır. Hemen balık koyarsan zorlanırlar; filtre olgunlaşmayı hızlandırır.
• AkvaPazar > Balık: tanka balık sipariş et. Büyük balıklar daha çok yer kaplar.
• AkvaPazar > Ürün: ürünler depoya gelir. Rafa bakıp depodan rafa diz; müşteri sadece raftakini alır.
• Eşyaları istediğin zaman taşıyabilir, yarı fiyatına satabilirsin.

• Ürün siparişleri kapıya KOLİ olarak gelir: koliyi al, rafa bakıp diz ya da depoya koy (G).
• Yeni balıkları önce karantina tankına koy; bazıları hastalık taşır.

GÜN
• Hazır olunca ön kapıdan dükkânı aç (09:00-19:00). Kasa tezgâhı olmadan satış yapılamaz!
• Müşteri kasaya gelince pazarlık yap. Fazla bekletir ya da kazık atarsan çekip gider.
• Tür uyumu: japon/koi/alabalık soğuk su ister; beta, pirana, aslan balığı diğerlerine saldırır.
• Tuzlu su tankında Nemo, Dory, mandarin, deniz atı, fener balığı satılır.
• Her akşam artan kira ve elektrik ödenir. 3 gün üst üste borçta kalırsan dükkân kapanır.

DÜKKÂN HAYATI
• Fiyat listesi (Menü ya da raf/kafes paneli): her balık, hayvan ve ürünün satış fiyatını sen belirle. Pahalıysa müşteri almaz.
• Kedi & köpek bölmeleri: hayvan getir, besle, tasma takıp gezdir. Veterineri çağırırsan aşılar, değerleri artar.
• Bakım masası (AkvaPazar > Mobilya): müşteriler köpeklerini tırnak kesimine getirir. Masaya bakıp ETKİLEŞ: tırnağa tıkla, damarın birkaç milim önünden kes. Siyah tırnakta kesitte koyu nokta görünce dur; kanatırsan pudra bas (P). Acele edersen köpek ayağını çeker, ödül maması (T) sakinleştirir.
• Üstteki kamera düğmesi: 6 güvenlik kamerasını izle, birine dokunup tam ekran bak.
• Telefon > PatiGram: tank fotoğrafların, müşteri yorumları ve sahiplendirilen dostlar. Kalbe dokunup beğen.
• Gün bitince arabaya bin, eve git. Yatağa uzanınca uyursun; sabah alarmla uyanıp dükkâna dönersin.

İLERLEME
• Yeni oyunda dükkân yıllardır kapalı ve harap: önce çöpleri, kolileri, tozu, örümcek ağlarını ve lekeleri temizle, sonra boya setiyle duvarları boya, sigorta kutusundan ışıkları onar. Dükkân ancak böyle açılır.
• Sol üstte görevler: ilk gün rehberi adım adım, sonra her sabah 3 günlük hedef. Hepsi para ve XP verir.
• Satış ve mutlu müşteri XP kazandırır; seviye atlayınca AkvaPazar > Ruhsat'tan yeni türlerin ruhsatını alırsın.
• Telefon > Albüm: sattığın her tür albüme girer; başarımlar ödül verir.

SAHİPLENDİRME
• Yavru almak isteyen aile başvuru formuyla gelir (başının üstünde "!"). Ona bakıp ETKİLEŞ.
• Ev, çocuk, iş, alerji ve bütçeye en uygun yavruyu öner. İyi eşleşme bahşiş ve itibar getirir; kötüsü iade olur.

DÜKKÂN OLAYLARI
• Kaçan hamsteri yakala, yağmurlu günde çamurlu izleri paspasla, dökülen mamayı süpür. Pislik itibarı düşürür.
• Gerçek takvimdeki özel günlerde (23 Nisan, 4 Ekim, bayramlar, Efsane Cuma...) dükkân daha kalabalık olur.

YAYINCI MODU
• Menü > Yayıncı modu: Twitch kanal adını yaz. İzleyiciler !gel yazınca adlarıyla müşteri olur, !isim ile yavrulara ad koyar, !tirnak ile köpeklerini bakım masasına getirir (!tirnak kara: siyah tırnaklı köpek).

Kontroller: WASD + fare, E etkileşim, ESC menü. Yerleştirirken R / fare tekeri döndürür.
Telefonda: sol taraf yürü, sağ taraf bak.

Emeği geçenler: Karakterler Microsoft Rocketbox (MIT). Balıklar polyy.ai, mobilyalar Innerscene ve tevy.dev, şehir Quaternius, dokular ambientCG ve Poly Haven (CC0)."""
	var l := _lbl(text, 20)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 780
	body.add_child(l)
	_btn(body, "Başla", close_panel)


# ------------------------------------------------------------------ Kedi & köpek bölmesi

## Bölme menüsü: boşsa hayvan getir; doluysa bilgi, besle, satış fiyatı, tasma.
# ------------------------------------------------------------------ Eşleştirmeli satış
## Başvuru kartı (solda) + bölmelerdeki yavruların kartları (sağda). Oyuncu en uygun yavruyu
## önerir; uyum puanı, gerekçeler ve sonuç gösterilir.
const C_PAPER := Color(0.96, 0.91, 0.8)
const C_INK := Color(0.2, 0.16, 0.12)


func open_adoption(room: PetKennels, buyer) -> void:
	var body := _open("Sahiplendirme Başvurusu", 1180)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	row.add_child(_applicant_card(buyer.applicant))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	row.add_child(right)
	right.add_child(_lbl("Bu aileye en uygun dostu öner. Kartlardaki özelliklere bak: ev, çocuk, enerji, alerji, bütçe.", 17, Color(0.8, 0.86, 0.9)))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 470)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	sc.add_child(grid)
	var any := false
	for i in Game.KENNEL_COUNT:
		var k: Dictionary = Game.kennels[i]
		if k.is_empty() or room.leash_slot == i:
			continue
		any = true
		grid.add_child(_pet_card(k, func():
			var res: Dictionary = buyer.propose(i)
			if not res.is_empty():
				_show_match_result(res, buyer.applicant)))
	if not any:
		right.add_child(_lbl("Bölmelerde yavru yok. Önce toptancıdan getir.", 20, C_WARN))


func _paper_box(col: Color = C_PAPER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(16)
	sb.set_content_margin_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	return sb


func _applicant_card(a: Dictionary) -> Control:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(330, 0)
	pc.add_theme_stylebox_override("panel", _paper_box())
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	pc.add_child(vb)
	var clip := ColorRect.new()
	clip.color = Color(0.45, 0.47, 0.5)
	clip.custom_minimum_size = Vector2(90, 10)
	clip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(clip)
	vb.add_child(_lbl("BAŞVURU FORMU", 15, Color(0.55, 0.42, 0.3)))
	vb.add_child(_lbl(str(a.name), 28, C_INK))
	var want: String = {"kopek": "Bir köpek arıyor", "kedi": "Bir kedi arıyor"}.get(str(a.want), "Kedi ya da köpek, fark etmez")
	var lines: Array = [want] + Array(a.lines)
	var icons := ["paw", "home", "clock", "users", "star", "wallet"]
	for j in lines.size():
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		var ic := PhoneIcon.make(icons[min(j, icons.size() - 1)] if j < lines.size() - 1 else "wallet", Color(0.5, 0.36, 0.22), 20)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(ic)
		var l := _lbl(str(lines[j]), 18, C_INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 260
		hb.add_child(l)
		vb.add_child(hb)
		var line := ColorRect.new()
		line.color = Color(0.55, 0.45, 0.35, 0.25)
		line.custom_minimum_size = Vector2(0, 1)
		vb.add_child(line)
	return pc


func _pet_card(k: Dictionary, on_pick: Callable) -> Control:
	var info: Dictionary = Game.KENNEL_KINDS[k.kind]
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(240, 0)
	var sb := _paper_box(Color(0.99, 0.97, 0.93))
	sb.border_color = Color(0.12, 0.62, 0.62)
	sb.border_width_top = 6
	pc.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	var path: String = Game.portrait(str(k.kind))
	if path != "":
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.custom_minimum_size = Vector2(0, 150)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		vb.add_child(tr)
	vb.add_child(_lbl(str(k.name), 24, C_INK))
	vb.add_child(_lbl("%s · %s" % [info.title, k.age], 15, Color(0.4, 0.36, 0.32)))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 5)
	flow.add_theme_constant_override("v_separation", 5)
	for tag in PetMatch.pet_tags(k):
		var t := PanelContainer.new()
		var ts := StyleBoxFlat.new()
		ts.bg_color = Color(0.12, 0.62, 0.62, 0.14)
		ts.set_corner_radius_all(10)
		ts.content_margin_left = 8
		ts.content_margin_right = 8
		ts.content_margin_top = 2
		ts.content_margin_bottom = 2
		t.add_theme_stylebox_override("panel", ts)
		t.add_child(_lbl(str(tag), 14, Color(0.08, 0.4, 0.42)))
		flow.add_child(t)
	vb.add_child(flow)
	var pr := HBoxContainer.new()
	var price := _lbl("%s ₺" % Aquarium._fmt(int(k.price)), 22, Color(0.1, 0.45, 0.3))
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pr.add_child(price)
	var b := Button.new()
	b.text = "Öner"
	b.custom_minimum_size = Vector2(96, 44)
	b.pressed.connect(on_pick)
	pr.add_child(b)
	vb.add_child(pr)
	return pc


func _show_match_result(res: Dictionary, a: Dictionary) -> void:
	var pet: Dictionary = res.get("pet", {})
	var body := _open("Sonuç", 760)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	body.add_child(top)
	var path: String = Game.portrait(str(pet.get("kind", "")))
	if path != "":
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.custom_minimum_size = Vector2(200, 200)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		top.add_child(tr)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	top.add_child(vb)
	var sc: int = int(res.score)
	var hearts: int = PetMatch.hearts(sc)
	var hrow := HBoxContainer.new()
	for i in 3:
		hrow.add_child(_lbl("♥", 40, Color(0.95, 0.3, 0.4) if i < hearts else Color(1, 1, 1, 0.18)))
	hrow.add_child(_lbl("  Uyum %%%d" % sc, 28, C_WARN))
	vb.add_child(hrow)
	var r: Dictionary = res.get("result", {})
	for g in r.get("good", []):
		vb.add_child(_lbl("✓ " + str(g), 18, C_GOOD))
	for bd in r.get("bad", []):
		vb.add_child(_lbl("✗ " + str(bd), 18, C_BAD))
	var msg: String
	if res.get("sold", false):
		msg = "%s, %s'i sahiplendi! +%s ₺" % [a.name, pet.get("name", ""), Aquarium._fmt(int(res.price))]
		if int(res.tip) > 0:
			msg += " · bahşiş +%s ₺" % Aquarium._fmt(int(res.tip))
		if sc < 60:
			msg += "\nUyum düşük: birkaç gün içinde iade edebilirler."
		Sfx.play("good")
	else:
		msg = "%s vazgeçti: \"Bu bize göre değil.\"" % a.name
		Sfx.play("bad")
	var m := _lbl(msg, 20, Color(0.92, 0.95, 0.97))
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.custom_minimum_size.x = 680
	body.add_child(m)
	_btn(body, "Tamam", close_panel)
	if res.get("sold", false) and sc >= 80:
		_home_moment(pet, a)


## "Yeni yuvasına gidiyor" anı: fotoğraf, kalpler ve kalp konfeti (yayında klip anı)
func _home_moment(pet: Dictionary, a: Dictionary) -> void:
	var ov := Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(ov)
	var vp := get_viewport().get_visible_rect().size
	var cf := CPUParticles2D.new()
	cf.position = Vector2(vp.x * 0.5, -20)
	cf.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	cf.emission_rect_extents = Vector2(vp.x * 0.5, 10)
	cf.amount = 70
	cf.lifetime = 3.5
	cf.one_shot = true
	cf.explosiveness = 0.6
	cf.direction = Vector2(0, 1)
	cf.initial_velocity_min = 120.0
	cf.initial_velocity_max = 260.0
	cf.gravity = Vector2(0, 160)
	cf.scale_amount_min = 7.0
	cf.scale_amount_max = 13.0
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(0.95, 0.3, 0.45), Color(1, 0.6, 0.7), Color(1, 0.85, 0.4)])
	cf.color_initial_ramp = grad
	ov.add_child(cf)
	cf.emitting = true
	var banner := _lbl("YENİ YUVASINA GİDİYOR!  %s ♥ %s" % [pet.get("name", ""), a.get("name", "")], 34, Color(1, 0.88, 0.55))
	banner.add_theme_color_override("font_outline_color", Color(0.3, 0.1, 0.1))
	banner.add_theme_constant_override("outline_size", 12)
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.position = Vector2(vp.x * 0.5 - 420, 90)
	banner.custom_minimum_size = Vector2(840, 0)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov.add_child(banner)
	var tw := ov.create_tween()
	tw.tween_interval(4.0)
	tw.tween_property(ov, "modulate:a", 0.0, 0.6)
	tw.tween_callback(ov.queue_free)


func open_kennel(room: PetKennels, slot: int) -> void:
	var body := _open("Kedi & Köpek Bölmesi %d" % (slot + 1), 700)
	_fill_kennel(body, room, slot)


func _fill_kennel(body: VBoxContainer, room: PetKennels, slot: int) -> void:
	_clear(body)
	var k: Dictionary = Game.kennels[slot]
	if k.is_empty():
		body.add_child(_lbl("Bu bölme boş. Toptancıdan bir yavru getir (bugün gelir).", 22))
		for kind in Game.KENNEL_KINDS:
			var info: Dictionary = Game.KENNEL_KINDS[kind]
			if not Game.is_unlocked("kennel", kind):
				var lic: Dictionary = LicenseDB.license_for("kennel", kind)
				body.add_child(_lbl("%s · %s gerekli (seviye %d, AkvaPazar > Ruhsat)" % [info.title, lic.name, int(lic.lv)], 18, Color(0.6, 0.65, 0.7)))
				continue
			var row := _row(body)
			var l := _lbl("%s\nalış %d ₺ · piyasa değeri %d ₺" % [info.title, int(info.buy), int(info.value)], 20)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			_btn(row, "Getir", func():
				if Game.order_kennel_pet(slot, kind):
					_fill_kennel(body, room, slot), Game.can_afford(int(info.buy)))
		return
	var info2: Dictionary = Game.KENNEL_KINDS[k.kind]
	body.add_child(_lbl("%s · %s · %s" % [k.name, info2.title, k.age], 24))
	var tg := _lbl("Özellikler: " + ", ".join(PetMatch.pet_tags(k)), 17, Color(0.6, 0.85, 0.85))
	tg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tg.custom_minimum_size.x = 640
	body.add_child(tg)
	_bar(body, "Bakım / mutluluk", float(k.care))
	var value: int = Game.kennel_value(k)
	body.add_child(_lbl("Satış fiyatı: %d ₺   (müşterinin gözündeki değeri ~%d ₺)" % [int(k.price), value], 22))
	body.add_child(_lbl("Değerine yakın fiyat hemen satar. Çok pahalı koyarsan müşteriler pazarlık eder ya da vazgeçer.", 17, Color(0.7, 0.75, 0.8)))
	var row := _row(body)
	for d in [-1000, -100, -10, 10, 100, 1000]:
		_btn(row, ("%+d" % d), func():
			Game.set_kennel_price(slot, int(Game.kennels[slot].price) + d)
			_fill_kennel(body, room, slot))
	_btn(row, "Değerinden sat", func():
		Game.set_kennel_price(slot, Game.kennel_value(Game.kennels[slot]))
		_fill_kennel(body, room, slot))
	var row2 := _row(body)
	_btn(row2, "Besle ve sev (%d ₺)" % (Game.ADOPT_CARE_COST * 2), func():
		if Game.care_kennel(slot):
			Sfx.play3d("kopek_mama" if info2.dog else "kedi_mirlama", room.slot_center(slot), -6.0)
		_fill_kennel(body, room, slot), int(k.cared_day) != Game.day)
	_btn(row2, "Tasma tak, gezdir", func():
		room.leash(slot, main.player)
		close_panel(), not room.is_leashed())
	_vet_row(body, func(): _fill_kennel(body, room, slot))


## Veteriner çağır: muayene, aşı karnesi, tank ilaçlama (günde bir)
func _vet_row(body: VBoxContainer, refresh: Callable) -> void:
	_section(body, "Veteriner")
	var p: Dictionary = Game.vet_patients()
	var txt := "Bugün geldi, herkes muayene edildi." if Game.vet_day == Game.day else \
		"%d hayvan muayene/aşı, %d hasta tank, %d halsiz balık." % [int(p.pets), int(p.tanks), int(p.fish)]
	body.add_child(_lbl(txt, 18, Color(0.8, 0.85, 0.87)))
	_btn(body, "Veterineri çağır (%d ₺)" % Game.vet_cost(), func():
		if Game.call_vet():
			Sfx.play("kapi_zili")
			if main and main.shop and main.shop.kennels:
				main.shop.kennels.spawn_vet()
		refresh.call(), Game.vet_day != Game.day and Game.money >= Game.vet_cost())


# ------------------------------------------------------------------ Güvenlik kameraları

const CCTV_SHADER := """
shader_type canvas_item;
// Güvenlik kamerası görüntüsü: hafif yeşil-gri renk, tarama çizgileri, kenar kararması, kumlanma
uniform float t = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float g = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	vec3 col = mix(c.rgb, vec3(g) * vec3(0.92, 1.0, 0.95), 0.55);
	col *= 0.92 + 0.08 * sin(UV.y * 700.0);
	col += (hash(UV * 512.0 + t) - 0.5) * 0.06;
	vec2 d = UV - 0.5;
	col *= 1.0 - dot(d, d) * 1.1;
	COLOR = vec4(col, 1.0);
}
"""
var _cctv_mat: ShaderMaterial
var _cctv_clock: Array = []


func _cctv_tile(parent: Control, i: int, big: bool) -> Control:
	var cctv: CCTV = main.shop.cctv
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(880, 495) if big else Vector2(288, 162)
	parent.add_child(holder)
	var tr := TextureRect.new()
	tr.texture = cctv.texture(i)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.material = _cctv_mat
	holder.add_child(tr)
	var lbl := _lbl("CAM %d · %s" % [i + 1, cctv.names[i]], 15 if not big else 22, Color(0.9, 1.0, 0.92))
	lbl.position = Vector2(10, 6)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	holder.add_child(lbl)
	var rec := _lbl("● REC", 15 if not big else 22, Color(1, 0.25, 0.25))
	rec.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	rec.position = Vector2(holder.custom_minimum_size.x - (70 if not big else 100), 6)
	holder.add_child(rec)
	var tw := rec.create_tween().set_loops()
	tw.tween_property(rec, "modulate:a", 0.15, 0.5)
	tw.tween_property(rec, "modulate:a", 1.0, 0.5)
	var clk := _lbl("", 14 if not big else 20, Color(0.9, 1.0, 0.92))
	clk.position = Vector2(10, holder.custom_minimum_size.y - (24 if not big else 34))
	clk.add_theme_constant_override("outline_size", 4)
	clk.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	holder.add_child(clk)
	_cctv_clock.append(clk)
	if not big:
		var b := Button.new()
		b.flat = true
		b.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): open_cctv(i))
		holder.add_child(b)
	return holder


## İzleme ekranı: -1 ise 6'lı ızgara, değilse tek kamera tam görünüm
func open_cctv(single: int = -1) -> void:
	if not (main and main.shop and main.shop.cctv):
		return
	var cctv: CCTV = main.shop.cctv
	if _cctv_mat == null:
		var sh := Shader.new()
		sh.code = CCTV_SHADER
		_cctv_mat = ShaderMaterial.new()
		_cctv_mat.shader = sh
	_cctv_clock.clear()
	var body := _open("Güvenlik Kameraları" if single < 0 else "CAM %d · %s" % [single + 1, cctv.names[single]], 940)
	cctv.set_active(true)
	if single < 0:
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		body.add_child(grid)
		for i in cctv.viewports.size():
			_cctv_tile(grid, i, false)
		body.add_child(_lbl("Bir kameraya dokun: tam ekran izle.", 16, Color(0.7, 0.76, 0.8)))
	else:
		_cctv_tile(body, single, true)
		var row := _row(body)
		_btn(row, "◀ Önceki", func(): open_cctv((single - 1 + cctv.viewports.size()) % cctv.viewports.size()))
		_btn(row, "Tüm kameralar", func(): open_cctv(-1))
		_btn(row, "Sonraki ▶", func(): open_cctv((single + 1) % cctv.viewports.size()))
	_panel_refresh = func():
		if _cctv_mat:
			_cctv_mat.set_shader_parameter("t", float(Time.get_ticks_msec() % 100000) / 1000.0)
		var stamp := "%02d.%02d.2026  %s" % [Game.day, 11, Game.clock_text()]
		for c in _cctv_clock:
			if is_instance_valid(c):
				c.text = stamp


# ------------------------------------------------------------------ Fiyat listesi

## Satış fiyatlarını ayarla: her tür/ürün için piyasa fiyatına göre -%50 .. +%200.
## Pahalı fiyatta müşteriler vazgeçebilir; ucuzda daha kolay alır.
func open_prices(tab: String = "hayvan") -> void:
	var body := _open("Fiyat Listesi", 900)
	var tabs := _row(body)
	_btn(tabs, ("● " if tab == "hayvan" else "") + "Balık & hayvan", open_prices.bind("hayvan"))
	_btn(tabs, ("● " if tab == "urun" else "") + "Ürünler", open_prices.bind("urun"))
	var info := _lbl("Fiyatı artırırsan kâr artar ama pahalı bulan müşteri almaz. İndirim satışları hızlandırır.", 17, Color(0.75, 0.8, 0.84))
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.x = 860
	body.add_child(info)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(860, 430)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var ids: Array = []
	if tab == "hayvan":
		# Dükkânda bulunan türler önce, sonra hepsi
		var have := {}
		for t in Game.tanks:
			for f in t.get("fish", []):
				have[str(f.species)] = true
		ids = FishDB.ids().duplicate()
		ids.sort_custom(func(a, b): return int(have.has(a)) > int(have.has(b)))
	else:
		ids = ProductDB.ids()
	for id in ids:
		_price_row(list, str(id), tab == "hayvan")


func _price_row(list: VBoxContainer, id: String, fish: bool) -> void:
	var title: String = FishDB.display_name(id) if fish else str(ProductDB.get_product(id).name)
	var base: int = int(FishDB.get_species(id).value) if fish else int(ProductDB.get_product(id).price)
	var row := _row(list)
	var n := _lbl(title, 19)
	n.custom_minimum_size.x = 250
	row.add_child(n)
	var b := _lbl("Piyasa %d ₺" % base, 17, Color(0.7, 0.75, 0.78))
	b.custom_minimum_size.x = 140
	row.add_child(b)
	var m := Game.get_markup(id)
	var pct := int(round((m - 1.0) * 100.0))
	var col := C_GOOD if pct < 0 else (C_WARN if pct > 30 else Color(0.93, 0.95, 0.96))
	var lbl := _lbl("%s%d%%  →  %d ₺" % ["+" if pct >= 0 else "", pct, int(round(base * m))], 19, col)
	lbl.custom_minimum_size.x = 200
	var change := func(d: float):
		Game.set_markup(id, Game.get_markup(id) + d)
		var m2 := Game.get_markup(id)
		var p2 := int(round((m2 - 1.0) * 100.0))
		lbl.text = "%s%d%%  →  %d ₺" % ["+" if p2 >= 0 else "", p2, int(round(base * m2))]
		lbl.add_theme_color_override("font_color", C_GOOD if p2 < 0 else (C_WARN if p2 > 30 else Color(0.93, 0.95, 0.96)))
	_btn(row, "−10%", change.bind(-0.1))
	_btn(row, "−5%", change.bind(-0.05))
	row.add_child(lbl)
	_btn(row, "+5%", change.bind(0.05))
	_btn(row, "+10%", change.bind(0.1))


## Tankın fotoğrafını çeker (arayüz bir kareliğine gizlenir), kare kırpar ve PatiGram'a koyar.
func _share_photo(aq: Aquarium, gain: int) -> void:
	var was := visible
	visible = false
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	visible = was
	if img == null:
		return
	var s: int = mini(img.get_width(), img.get_height())
	img = img.get_region(Rect2i((img.get_width() - s) / 2, (img.get_height() - s) / 2, s, s))
	img.resize(480, 480, Image.INTERPOLATE_BILINEAR)
	DirAccess.make_dir_recursive_absolute("user://patigram")
	var path := "user://patigram/g%d_t%d_%d.jpg" % [Game.day, aq.tank_id, Time.get_ticks_msec() % 100000]
	img.save_jpg(path, 0.85)
	var t: Dictionary = Game.tanks[aq.tank_id]
	var names: Array = []
	for sp in TankSim.species_in(t):
		names.append(FishDB.display_name(sp))
	var text := "Bugün vitrinimiz böyle! %s. Bekleriz." % ", ".join(names.slice(0, 3)) if not names.is_empty() else "Yeni tankımız hazırlanıyor, yakında!"
	Game.social_post("", text, path, gain * 3 + Game.rng.randi_range(5, 30), true,
		[["ayse.kaya", "Çok güzel olmuş!"], ["emre.balikci", "Hangi kumu kullanıyorsunuz?"]].slice(0, 1 + Game.rng.randi_range(0, 1)))


## Tırnak kesme mini oyununu tam ekran açar. Sonunda puana göre bahşiş verilir.
func open_grooming(dog_key: String, on_done: Callable = Callable()) -> void:
	_close_counter_sale()
	if is_blocking():
		_root.remove_child(_panel)
		_panel.queue_free()
	_panel_refresh = Callable()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var g := TirnakOyunu.new()
	g.setup(dog_key)
	_panel = g
	_root.add_child(g)
	g.finished.connect(func(r: Dictionary):
		var puan: int = int(r.puan)
		if on_done.is_valid():
			on_done.call(r)   # gerçek müşteri: ücreti ve bahşişi müşteri öder
		else:
			var tip: int = int(round(puan * 1.5))
			if tip > 0:
				Game.add_money(tip)
			var kind := "good" if puan >= 70 else ("warn" if puan >= 40 else "bad")
			toast("Tırnak kesimi bitti: %d puan, bahşiş +%d ₺" % [puan, tip], kind)
		get_tree().create_timer(1.6).timeout.connect(func():
			if _panel == g:
				close_panel()))


# ------------------------------------------------------------------ Co-op: arkadaşın konuşma ekranları
## Müşteriler ev sahibinde yaşar; arkadaş aynı soruları ve başvuruları burada görür, kararı ev sahibine gider.
func open_remote_question(key: String, t: Dictionary) -> void:
	var body := _open("%s soruyor" % str(t.title), 720)
	var l := _lbl("“%s”" % str(t.text), 23, Color(0.95, 0.9, 0.7))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 660
	body.add_child(l)
	for i in (t.options as Array).size():
		_btn(body, str(t.options[i]), func():
			Net.request("answer", {"key": key, "idx": i})
			close_panel())


func open_remote_adoption(key: String, t: Dictionary) -> void:
	var body := _open("Sahiplendirme Başvurusu", 1180)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	row.add_child(_applicant_card(t.applicant))
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	right.add_child(_lbl("Bu aileye en uygun dostu öner.", 17, Color(0.8, 0.86, 0.9)))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, 470)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	sc.add_child(grid)
	for i in Game.KENNEL_COUNT:
		var k: Dictionary = Game.kennels[i]
		if k.is_empty():
			continue
		grid.add_child(_pet_card(k, func():
			Net.request("adopt", {"key": key, "slot": i})
			close_panel()))


func open_remote_complaint(c: Dictionary) -> void:
	var body := _open("Şikâyet: %s" % str(c.title), 720)
	var l := _lbl("“Dün sizden aldığım %s eve varmadan öldü! Paramı geri istiyorum: %d ₺”" % [FishDB.display_name(str(c.species)), int(c.amount)], 22, Color(0.95, 0.9, 0.7))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 660
	body.add_child(l)
	var row := _row(body)
	_btn(row, "Parasını iade et (-%d ₺)" % int(c.amount), func(): Net.request("complaint", {"refund": true}); close_panel())
	_btn(row, "Reddet", func(): Net.request("complaint", {"refund": false}); close_panel())
