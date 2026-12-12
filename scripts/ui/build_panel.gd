class_name BuildPanel
extends Control
## Kurulum modunun ekranı (Sims tarzı): altta araçlar, kategoriler, resimli eşya kartları,
## sağda seçili eşyanın bilgisi ve Yerleştir / Döndür / Sat düğmeleri.
## Doküman: https://docs.godotengine.org/en/stable/tutorials/ui/gui_containers.html

const C_PANEL := Color(0.06, 0.13, 0.22, 0.93)
const C_PANEL_HI := Color(0.12, 0.27, 0.44, 0.96)
const C_LINE := Color(0.36, 0.62, 0.9, 0.55)
const C_CARD := Color(0.93, 0.96, 1.0)
const C_INK := Color(0.1, 0.16, 0.25)
const C_TEXT := Color(0.9, 0.95, 1.0)
const C_MUTED := Color(0.62, 0.72, 0.84)
const C_GOOD := Color(0.4, 0.88, 0.5)
const C_BAD := Color(1.0, 0.42, 0.36)
const C_GOLD := Color(1.0, 0.8, 0.3)

var hud: Node
var mode: BuildMode
var builder: Builder
var touch := false

var _cat := "all"
var _cols: HBoxContainer
var _cat_btns := {}
var _bar: PanelContainer
var _top: PanelContainer
var _hints: PanelContainer
var _money: Label
var _info_name: Label
var _info_desc: Label
var _info_state: Label
var _info_price: Label
var _act_row: HBoxContainer
var _sell_btn: Button
var _place_btn: Button
var _hover := ""


func setup(h: Node, m: BuildMode, b: Builder, is_touch: bool) -> void:
	hud = h
	mode = m
	builder = b
	touch = is_touch
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top()
	_build_bar()
	if not touch:
		_build_hints()
	_fill()
	Game.money_changed.connect(_on_money)
	Game.furniture_changed.connect(_refill)
	builder.state_changed.connect(_refresh_info)
	_on_money(Game.money)
	_refresh_info()
	# Açılış: panel aşağıdan kayar
	_bar.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_bar, "modulate:a", 1.0, 0.2)


func _box(col: Color, radius: int, border: Color = Color(0, 0, 0, 0), bw: int = 0, pad: float = 8.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	return sb


func _lbl(t: String, size: int, col: Color = C_TEXT, bold := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_constant_override("outline_size", 1)
		l.add_theme_color_override("font_outline_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _round_btn(icon: String, tip: String, cb: Callable, s: float = 46.0, col: Color = C_PANEL_HI) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(s, s)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	for st in ["normal", "hover", "pressed", "disabled"]:
		var c: Color = col
		if st == "hover":
			c = col.lightened(0.15)
		elif st == "pressed":
			c = col.lightened(0.3)
		elif st == "disabled":
			c = Color(col, 0.35)
		b.add_theme_stylebox_override(st, _box(c, int(s * 0.5), C_LINE, 1, 4))
	var ic := PhoneIcon.make(icon, Color(0.92, 0.97, 1.0), s * 0.5)
	b.add_child(ic)
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = s * 0.24
	ic.offset_right = -s * 0.24
	ic.offset_top = s * 0.24
	ic.offset_bottom = -s * 0.24
	b.pressed.connect(func():
		Sfx.play("click", -12.0)
		cb.call())
	return b


func _text_btn(t: String, col: Color, cb: Callable, w: float = 0.0, h: float = 44.0, fs: int = 17) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.4))
	for st in ["normal", "hover", "pressed", "disabled"]:
		var c: Color = col
		if st == "hover":
			c = col.lightened(0.12)
		elif st == "pressed":
			c = col.darkened(0.15)
		elif st == "disabled":
			c = Color(col, 0.35)
		b.add_theme_stylebox_override(st, _box(c, int(h * 0.5), Color(1, 1, 1, 0.18), 1, 6))
	b.pressed.connect(func():
		Sfx.play("click", -12.0)
		cb.call())
	return b


# ------------------------------------------------------------------ Üst şerit

func _build_top() -> void:
	_top = PanelContainer.new()
	_top.add_theme_stylebox_override("panel", _box(C_PANEL, 20, C_LINE, 1, 10))
	_top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_top.offset_top = 10
	add_child(_top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	_top.add_child(hb)
	hb.add_child(PhoneIcon.make("build", C_GOLD, 26))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.add_child(_lbl("KURULUM MODU", 19, C_TEXT, true))
	v.add_child(_lbl("Oyun duraklatıldı", 14, C_GOLD))
	hb.add_child(v)
	var sep := VSeparator.new()
	hb.add_child(sep)
	hb.add_child(PhoneIcon.make("wallet", C_GOOD, 24))
	_money = _lbl("", 22, C_GOOD, true)
	hb.add_child(_money)
	hb.add_child(_text_btn("Bitti", Color(0.16, 0.55, 0.3), func(): hud.close_build_mode(), 92, 40, 18))


func _on_money(v: int) -> void:
	_money.text = "%s ₺" % Aquarium._fmt(v)
	if is_instance_valid(_cols):
		_refill()


# ------------------------------------------------------------------ Kısayollar (masaüstü)

func _build_hints() -> void:
	_hints = PanelContainer.new()
	_hints.add_theme_stylebox_override("panel", _box(Color(C_PANEL, 0.8), 14, C_LINE, 1, 10))
	_hints.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_hints.offset_left = 12
	_hints.offset_top = -150
	_hints.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hints)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	_hints.add_child(v)
	for h in [["Sol tık", "Yerleştir / eşyayı seç"], ["Sol tık sürükle", "Kaydır"], ["Sağ tık sürükle", "Kamerayı çevir"], ["Teker", "Yakınlaştır"], ["Q / E", "Kamerayı 45° döndür"], ["R", "Eşyayı döndür (Shift: 15°)"], ["WASD", "Kaydır"], ["Del", "Seçili eşyayı sat"], ["Esc", "İptal / çık"]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var k := _lbl(h[0], 14, C_GOLD, true)
		k.custom_minimum_size.x = 118
		row.add_child(k)
		row.add_child(_lbl(h[1], 14, C_TEXT))
		v.add_child(row)


# ------------------------------------------------------------------ Alt panel

func _build_bar() -> void:
	_bar = PanelContainer.new()
	_bar.add_theme_stylebox_override("panel", _box(C_PANEL, 22, C_LINE, 2, 10))
	_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar.offset_left = 10
	_bar.offset_right = -10
	_bar.offset_bottom = -10
	_bar.offset_top = -232
	add_child(_bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	_bar.add_child(hb)
	# 1) Araçlar
	var tools := GridContainer.new()
	tools.columns = 2
	tools.add_theme_constant_override("h_separation", 6)
	tools.add_theme_constant_override("v_separation", 6)
	tools.add_child(_round_btn("back", "Kurulum modundan çık", func(): hud.close_build_mode()))
	tools.add_child(_round_btn("move", "Eşyaya dokun: taşı", func(): Game.notify.emit("Taşımak istediğin eşyaya dokun.", "info")))
	tools.add_child(_round_btn("rot_l", "Kamerayı sola çevir (Q)", func(): mode.rotate_cam(-45.0)))
	tools.add_child(_round_btn("rot_r", "Kamerayı sağa çevir (E)", func(): mode.rotate_cam(45.0)))
	tools.add_child(_round_btn("zoom_in", "Yakınlaş", func(): mode.zoom(0.8)))
	tools.add_child(_round_btn("zoom_out", "Uzaklaş", func(): mode.zoom(1.25)))
	var tw := VBoxContainer.new()
	tw.alignment = BoxContainer.ALIGNMENT_CENTER
	tw.add_child(tools)
	hb.add_child(tw)
	hb.add_child(VSeparator.new())
	# 2) Kategoriler
	var cats := VBoxContainer.new()
	cats.add_theme_constant_override("separation", 2)
	var list: Array = [["all", "Hepsi"]] + FurnitureDB.CATEGORIES
	for c in list:
		var b := Button.new()
		b.text = c[1]
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(124, 24)
		b.add_theme_font_size_override("font_size", 14)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for st in ["normal", "hover"]:
			b.add_theme_stylebox_override(st, _box(Color(1, 1, 1, 0.04 if st == "normal" else 0.1), 8, Color(0, 0, 0, 0), 0, 4))
		b.add_theme_stylebox_override("pressed", _box(C_PANEL_HI, 8, C_LINE, 1, 4))
		b.add_theme_color_override("font_color", C_MUTED)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_hover_pressed_color", Color.WHITE)
		var id: String = c[0]
		b.pressed.connect(func():
			Sfx.play("click", -12.0)
			_cat = id
			_refill())
		_cat_btns[id] = b
		cats.add_child(b)
	hb.add_child(cats)
	# 3) Eşya kartları (iki sıra, yatay kaydırma)
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(300, 0)
	var sb := _box(Color(0, 0, 0, 0.22), 14, Color(0, 0, 0, 0), 0, 6)
	scroll.add_theme_stylebox_override("panel", sb)
	hb.add_child(scroll)
	_cols = HBoxContainer.new()
	_cols.add_theme_constant_override("separation", 8)
	scroll.add_child(_cols)
	# 4) Seçili eşya
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.06), 14, C_LINE, 1, 10))
	info.custom_minimum_size = Vector2(300 if not touch else 330, 0)
	hb.add_child(info)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 4)
	info.add_child(iv)
	_info_name = _lbl("", 19, Color.WHITE, true)
	_info_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_name.custom_minimum_size.x = 270
	iv.add_child(_info_name)
	_info_price = _lbl("", 17, C_GOLD, true)
	iv.add_child(_info_price)
	_info_desc = _lbl("", 13, C_MUTED)
	_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_desc.max_lines_visible = 3
	_info_desc.custom_minimum_size.x = 270
	iv.add_child(_info_desc)
	_info_state = _lbl("", 15, C_GOOD, true)
	_info_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_state.custom_minimum_size.x = 270
	iv.add_child(_info_state)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	iv.add_child(spacer)
	_act_row = HBoxContainer.new()
	_act_row.add_theme_constant_override("separation", 6)
	iv.add_child(_act_row)
	_act_row.add_child(_round_btn("rot_l", "Eşyayı sola döndür", func(): builder.rotate_by(45.0), 44))
	_act_row.add_child(_round_btn("rot_r", "Eşyayı sağa döndür", func(): builder.rotate_by(-45.0), 44))
	_sell_btn = _round_btn("trash", "Sat (yarı parası)", func(): mode.sell_selected(), 44, Color(0.55, 0.16, 0.14))
	_act_row.add_child(_sell_btn)
	_place_btn = _text_btn("YERLEŞTİR", Color(0.16, 0.55, 0.3), func():
		if builder.confirm():
			_refresh_info(), 0, 44, 16)
	_place_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_act_row.add_child(_place_btn)
	_act_row.add_child(_round_btn("close", "Vazgeç", func(): builder.cancel(), 44, Color(0.3, 0.33, 0.4)))


func _refill() -> void:
	for c in _cols.get_children():
		_cols.remove_child(c)
		c.queue_free()
	_fill()


func _fill() -> void:
	for k in _cat_btns:
		(_cat_btns[k] as Button).set_pressed_no_signal(k == _cat)
	var ids: Array = []
	for cat in FurnitureDB.CATEGORIES:
		if _cat != "all" and _cat != cat[0]:
			continue
		ids += FurnitureDB.in_category(cat[0])
	var col: VBoxContainer = null
	for i in ids.size():
		if i % 2 == 0:
			col = VBoxContainer.new()
			col.add_theme_constant_override("separation", 8)
			_cols.add_child(col)
		col.add_child(_card(ids[i]))


func _card(id: String) -> Control:
	var info: Dictionary = FurnitureDB.item(id)
	var locked: bool = not Game.is_unlocked("furn", id)
	var maxed: bool = info.has("max") and Game.count_furniture(id) >= int(info.max)
	var cost: int = int(info.price)
	var afford: bool = Game.can_afford(cost)
	var selected: bool = builder.active and builder.moving_uid < 0 and builder.type == id
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(112, 96)
	b.tooltip_text = "%s\n%s" % [info.name, info.get("desc", "")]
	var border: Color = C_GOLD if selected else Color(0.55, 0.7, 0.9, 0.6)
	b.add_theme_stylebox_override("normal", _box(C_CARD, 12, border, 3 if selected else 1, 4))
	b.add_theme_stylebox_override("hover", _box(Color.WHITE, 12, C_GOLD, 2, 4))
	b.add_theme_stylebox_override("pressed", _box(Color(0.85, 0.92, 1.0), 12, C_GOLD, 3, 4))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 4
	v.offset_right = -4
	v.offset_top = 3
	v.offset_bottom = -3
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var path := "res://assets/ui/icons/furn_%s.png" % id
	if ResourceLoader.exists(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(0, 58)
		tr.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(tr)
	else:
		var ph := PhoneIcon.make("box", Color(0.55, 0.65, 0.78), 44)
		ph.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ph)
	var n := _lbl(str(info.name), 12, C_INK)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	n.clip_text = true
	v.add_child(n)
	var price_txt: String = "Kilitli" if locked else ("Var" if maxed else ("Ücretsiz" if cost == 0 else "%s ₺" % Aquarium._fmt(cost)))
	var p := _lbl(price_txt, 13, (Color(0.15, 0.45, 0.22) if afford else Color(0.75, 0.2, 0.15)) if not locked and not maxed else Color(0.45, 0.5, 0.58), true)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(p)
	if locked:
		var lk := PhoneIcon.make("lock", Color(0.3, 0.35, 0.45), 20)
		b.add_child(lk)
		lk.position = Vector2(84, 4)
	var owned: int = Game.count_furniture(id)
	if owned > 0:
		var badge := _lbl("×%d" % owned, 12, Color.WHITE, true)
		var bp := PanelContainer.new()
		bp.add_theme_stylebox_override("panel", _box(Color(0.15, 0.4, 0.7), 8, Color(0, 0, 0, 0), 0, 2))
		bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bp.add_child(badge)
		b.add_child(bp)
		bp.position = Vector2(4, 4)
	if locked or maxed or not afford:
		b.modulate = Color(1, 1, 1, 0.6)
	b.mouse_entered.connect(func():
		_hover = id
		_refresh_info())
	b.mouse_exited.connect(func():
		if _hover == id:
			_hover = ""
			_refresh_info())
	b.pressed.connect(func(): _pick(id))
	return b


func _pick(id: String) -> void:
	var info: Dictionary = FurnitureDB.item(id)
	if not Game.is_unlocked("furn", id):
		var l: Dictionary = LicenseDB.license_for("furn", id)
		Game.notify.emit("Bu eşya için \"%s\" ruhsatı gerekiyor (Telefon › Ruhsatlar)." % str(l.get("name", "ruhsat")), "warn")
		return
	if info.has("max") and Game.count_furniture(id) >= int(info.max):
		Game.notify.emit("Bundan en fazla %d tane olabilir." % int(info.max), "bad")
		return
	if not Game.can_afford(int(info.price)):
		Game.notify.emit("Yeterli paran yok.", "bad")
		return
	Sfx.play("click", -8.0)
	builder.start_new(id)
	builder.aim_screen = get_viewport_rect().size * Vector2(0.5, 0.42)
	_refill()


## Sağdaki bilgi kutusu: seçili (ya da üzerine gelinen) eşya
func _refresh_info() -> void:
	if not is_instance_valid(_info_name):
		return
	var id: String = builder.type if builder.active else _hover
	_act_row.visible = builder.active
	_sell_btn.visible = builder.active and builder.moving_uid >= 0
	if id == "":
		_info_name.text = "Bir eşya seç"
		_info_price.text = ""
		_info_desc.text = "Soldan kategoriyi, ortadan eşyayı seç. Dükkândaki bir eşyaya dokunursan onu taşırsın ya da satarsın." if touch \
			else "Ortadan bir eşya seç ya da dükkândaki bir eşyaya tıklayıp taşı."
		_info_state.text = ""
		return
	var info: Dictionary = FurnitureDB.item(id)
	_info_name.text = str(info.name)
	if builder.active and builder.moving_uid >= 0:
		_info_price.text = "Taşınıyor • satarsan +%s ₺" % Aquarium._fmt(int(info.price) / 2)
	else:
		_info_price.text = "Ücretsiz" if int(info.price) == 0 else "%s ₺" % Aquarium._fmt(int(info.price))
	_info_desc.text = str(info.get("desc", ""))
	_info_state.text = ""


func _process(_delta: float) -> void:
	if mode == null:
		return
	# Panelin kapladığı alanlar: buralara dokunuş sahneye gitmesin
	var rects: Array = [_bar.get_global_rect(), _top.get_global_rect()]
	mode.ui_rects = rects
	if builder.active:
		_info_state.text = ("✓ Buraya konabilir" if builder.valid else "✗ " + builder.reason) + ("" if not touch else "\nSürükleyerek taşı, sonra YERLEŞTİR")
		_info_state.add_theme_color_override("font_color", C_GOOD if builder.valid else C_BAD)
		_place_btn.disabled = not builder.valid
		_place_btn.text = "TAŞI" if builder.moving_uid >= 0 else "YERLEŞTİR"
