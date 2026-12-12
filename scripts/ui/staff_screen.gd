class_name StaffScreen
extends Control
## İş başvuruları ekranı: aday kartları (portre, isim, yaş, günlük ücret, uygunluk yıldızları).
## Kartın köşesindeki "i" yetenekleri gösterir. Kasiyer ya da Görevli olarak işe alınır.
## Adaylar her sabah yenilenir (Game.refresh_applicants).

const C_BG := Color(0.33, 0.36, 0.4, 1.0)
const C_CARD := Color(0.78, 0.8, 0.83)
const C_CARD_HI := Color(0.86, 0.88, 0.9)
const C_INK := Color(0.12, 0.14, 0.18)
const C_MUTED := Color(0.32, 0.36, 0.42)
const C_DARK := Color(0.1, 0.12, 0.15, 0.95)
const C_GREEN := Color(0.2, 0.62, 0.32)
const C_BLUE := Color(0.18, 0.42, 0.72)
const C_GOLD := Color(1.0, 0.78, 0.25)

var hud: Node
var _grid: GridContainer
var _staff_row: HBoxContainer
var _flipped := {}     ## aday id -> yetenek yüzü açık mı


func setup(h: Node) -> void:
	hud = h
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := PanelContainer.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("panel", _box(C_BG, 0, Color(0, 0, 0, 0), 0, 14))
	add_child(bg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	bg.add_child(v)
	# Başlık
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	var back := Button.new()
	back.focus_mode = Control.FOCUS_NONE
	back.custom_minimum_size = Vector2(52, 46)
	back.add_theme_stylebox_override("normal", _box(Color(1, 1, 1, 0.12), 10))
	back.add_theme_stylebox_override("hover", _box(Color(1, 1, 1, 0.22), 10))
	back.add_theme_stylebox_override("pressed", _box(Color(1, 1, 1, 0.3), 10))
	var bi := PhoneIcon.make("back", Color.WHITE, 26)
	back.add_child(bi)
	bi.set_anchors_preset(Control.PRESET_FULL_RECT)
	bi.offset_left = 12
	bi.offset_right = -12
	bi.offset_top = 9
	bi.offset_bottom = -9
	back.pressed.connect(func():
		Sfx.play("click", -10.0)
		hud.close_panel())
	head.add_child(back)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -2)
	tv.add_child(_lbl("İş Başvuruları", 28, Color.WHITE, true))
	tv.add_child(_lbl("Gün %d • Her sabah yeni adaylar gelir. Karttaki i ile yeteneklere bak, sonra görev ver." % Game.day, 15, Color(0.85, 0.88, 0.92)))
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tv)
	_staff_row = HBoxContainer.new()
	_staff_row.add_theme_constant_override("separation", 10)
	head.add_child(_staff_row)
	# Kartlar
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	center.add_child(_grid)
	Game.staff_changed.connect(_refresh)
	_refresh()


func _box(col: Color, radius: int, border: Color = Color(0, 0, 0, 0), bw: int = 0, pad: float = 6.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	return sb


func _lbl(t: String, size: int, col: Color = C_INK, bold := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_constant_override("outline_size", 1)
		l.add_theme_color_override("font_outline_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _btn(t: String, col: Color, cb: Callable, h: float = 34.0, fs: int = 15) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", fs)
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.45))
	b.add_theme_stylebox_override("normal", _box(col, 8, Color(0, 0, 0, 0), 0, 4))
	b.add_theme_stylebox_override("hover", _box(col.lightened(0.12), 8, Color(0, 0, 0, 0), 0, 4))
	b.add_theme_stylebox_override("pressed", _box(col.darkened(0.15), 8, Color(0, 0, 0, 0), 0, 4))
	b.add_theme_stylebox_override("disabled", _box(Color(col, 0.35), 8, Color(0, 0, 0, 0), 0, 4))
	b.pressed.connect(func():
		Sfx.play("click", -10.0)
		cb.call())
	return b


func _portrait(model: String, size: Vector2) -> Control:
	var path := StaffDB.portrait(model)
	if ResourceLoader.exists(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = size
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return tr
	var ph := PhoneIcon.make("staff", C_MUTED, size.y * 0.6)
	ph.custom_minimum_size = size
	return ph


func _refresh() -> void:
	if not is_instance_valid(_grid):
		return
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	for c in _staff_row.get_children():
		_staff_row.remove_child(c)
		c.queue_free()
	for role in StaffDB.ROLES:
		_staff_row.add_child(_current(role))
	for a in Game.applicants:
		_grid.add_child(_card(a))
	if Game.applicants.is_empty():
		_grid.add_child(_lbl("Bugün başka başvuru yok. Yarın sabah yeni adaylar gelir.", 18, Color.WHITE))


## Sağ üstte şu anki çalışan: küçük portre, isim, ücret, "Çıkar"
func _current(role: String) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(C_DARK, 12, Color(1, 1, 1, 0.15), 1, 6))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	pc.add_child(hb)
	var p: Dictionary = Game.staff_profile(role)
	if p.is_empty():
		var e := PhoneIcon.make("staff", Color(1, 1, 1, 0.35), 34)
		e.custom_minimum_size = Vector2(40, 50)
		hb.add_child(e)
	else:
		hb.add_child(_portrait(str(p.model), Vector2(40, 50)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -1)
	v.add_child(_lbl(StaffDB.ROLES[role], 13, C_GOLD, true))
	v.add_child(_lbl(str(p.name) if not p.is_empty() else "Boş", 15, Color.WHITE, true))
	v.add_child(_lbl(("%d ₺/gün" % int(p.wage)) if not p.is_empty() else "Aşağıdan seç", 12, Color(0.8, 0.84, 0.9)))
	hb.add_child(v)
	if not p.is_empty():
		var f := _btn("Çıkar", Color(0.6, 0.2, 0.18), func(): Game.fire(role), 30, 13)
		f.custom_minimum_size.x = 60
		f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(f)
	return pc


func _stars(v: float) -> String:
	var n: int = clampi(int(round(v / 2.0)), 0, 5)
	return "★".repeat(n) + "☆".repeat(5 - n)


func _card(a: Dictionary) -> Control:
	var id: int = int(a.id)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(228, 0)
	card.add_theme_stylebox_override("panel", _box(C_CARD, 10, Color(1, 1, 1, 0.5), 1, 7))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	card.add_child(v)
	var top := Control.new()
	top.custom_minimum_size = Vector2(214, 140)
	top.clip_contents = true
	v.add_child(top)
	var por := _portrait(str(a.model), Vector2(214, 140))
	top.add_child(por)
	por.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.add_child(_info_btn(id, "i"))
	# İsim, yaş
	var nr := HBoxContainer.new()
	var nm := _lbl(str(a.name), 17, C_INK, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.clip_text = true
	nr.add_child(nm)
	nr.add_child(_lbl("Yaş: %d" % int(a.age), 13, C_MUTED))
	v.add_child(nr)
	var wr := HBoxContainer.new()
	wr.add_child(_lbl("Günlük ücret:", 14, C_MUTED))
	wr.add_child(_lbl(" %d ₺" % int(a.wage), 15, C_INK, true))
	v.add_child(wr)
	# Uygunluk yıldızları
	var best: String = StaffDB.best_role(a)
	for role in ["kasiyer", "bakimci"]:
		var fr := HBoxContainer.new()
		var rn := _lbl("Kasa" if role == "kasiyer" else "Bakım/Raf", 13, C_INK if role == best else C_MUTED, role == best)
		rn.custom_minimum_size.x = 78
		fr.add_child(rn)
		fr.add_child(_lbl(_stars(StaffDB.fit(a, role)), 15, Color(0.85, 0.55, 0.05) if role == best else Color(0.45, 0.48, 0.52)))
		v.add_child(fr)
	v.add_child(_hire_row(id))
	# "i": yetenekler kartın tamamını kaplar
	if _flipped.get(id, false):
		card.add_child(_skills_face(a))
	return card


func _info_btn(id: int, t: String) -> Button:
	var ib := Button.new()
	ib.text = t
	ib.focus_mode = Control.FOCUS_NONE
	ib.add_theme_font_size_override("font_size", 17)
	ib.add_theme_color_override("font_color", Color.WHITE)
	ib.add_theme_stylebox_override("normal", _box(Color(0.1, 0.12, 0.16, 0.75), 14, Color(1, 1, 1, 0.5), 1, 2))
	ib.add_theme_stylebox_override("hover", _box(Color(0.2, 0.3, 0.45, 0.9), 14, Color(1, 1, 1, 0.7), 1, 2))
	ib.add_theme_stylebox_override("pressed", _box(Color(0.2, 0.3, 0.45, 1), 14, Color(1, 1, 1, 0.7), 1, 2))
	ib.custom_minimum_size = Vector2(30, 30)
	ib.position = Vector2(180, 4)
	ib.pressed.connect(func():
		Sfx.play("click", -10.0)
		_flipped[id] = not _flipped.get(id, false)
		_refresh())
	return ib


func _hire_row(id: int) -> HBoxContainer:
	var br := HBoxContainer.new()
	br.add_theme_constant_override("separation", 6)
	br.add_child(_btn("Kasiyer", C_BLUE, _hire.bind(id, "kasiyer")))
	br.add_child(_btn("Görevli", C_GREEN, _hire.bind(id, "bakimci")))
	return br


## Kartın arka yüzü: yetenek çemberleri (1-10), deneyim ve kısa özgeçmiş
func _skills_face(a: Dictionary) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(Color(C_DARK, 1.0), 8, Color(0, 0, 0, 0), 0, 8))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	pc.add_child(v)
	var hr := HBoxContainer.new()
	var t := _lbl("Çalışan Bilgileri", 15, C_GOLD, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hr.add_child(t)
	var x := _info_btn(int(a.id), "✕")
	hr.add_child(x)
	v.add_child(hr)
	v.add_child(_lbl("%s • %d yaş" % [a.name, int(a.age)], 13, Color.WHITE))
	for s in StaffDB.SKILLS:
		var val: int = int(a.skills.get(s[0], 5))
		var row := HBoxContainer.new()
		row.tooltip_text = str(s[2])
		var n := _lbl(str(s[1]) + ":", 14, Color(0.9, 0.93, 0.97))
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(n)
		row.add_child(_ring(val))
		v.add_child(row)
	var bio := _lbl(("%d yıl deneyim. " % int(a.years) if int(a.years) > 0 else "Deneyimsiz. ") + str(a.get("bio", "")), 12, Color(0.75, 0.8, 0.86))
	bio.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bio.custom_minimum_size.x = 196
	v.add_child(bio)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sp)
	v.add_child(_hire_row(int(a.id)))
	return pc


## Yetenek seviyesi çemberi: yeşil (iyi) → sarı → kırmızı (zayıf)
func _ring(val: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(22, 19)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col: Color = Color(0.35, 0.85, 0.45) if val >= 7 else (Color(1.0, 0.78, 0.25) if val >= 4 else Color(1.0, 0.4, 0.35))
	c.draw.connect(func():
		var ctr := Vector2(11, 9.5)
		c.draw_arc(ctr, 8.5, 0, TAU, 24, Color(1, 1, 1, 0.15), 2.5, true)
		c.draw_arc(ctr, 8.5, -PI / 2, -PI / 2 + TAU * val / 10.0, 24, col, 2.5, true)
		var f := ThemeDB.fallback_font
		var t := str(val)
		var ts := f.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, 11)
		c.draw_string(f, ctr + Vector2(-ts.x * 0.5, 4), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE))
	return c


func _hire(id: int, role: String) -> void:
	var err: String = Game.hire(id, role)
	if err != "":
		Game.notify.emit(err, "bad")
		return
	Sfx.play("good", -8.0)
	if role == "kasiyer" and hud.main and hud.main.shop and hud.main.shop.counter == null:
		Game.notify.emit("Kasa tezgâhı yok: kasiyer tezgâh kurulunca işe başlar.", "warn")
