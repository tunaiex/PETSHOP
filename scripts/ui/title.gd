extends Control
## Giriş ekranı: Blender'da render edilen poster (assets/ui/baslangic_poster.jpg), logo ve menü.
## Devam Et (kayıt varsa) · Yeni Oyun · Ayarlar · Emeği Geçenler · Çıkış
## Açılışta siyahtan aydınlanır, poster yavaşça yakınlaşır, düğmeler sırayla kayarak gelir.

const POSTER := "res://assets/ui/baslangic_poster.jpg"
const GAME_SCENE := "res://scenes/main.tscn"
const C_ACCENT := Color(0.18, 0.72, 0.74)

var _poster: TextureRect
var _menu: VBoxContainer
var _panel: PanelContainer
var _fade: ColorRect
var _busy := false


func _ready() -> void:
	GameSettings.apply(get_tree())
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.04)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_poster = TextureRect.new()
	if ResourceLoader.exists(POSTER):
		_poster.texture = load(POSTER)
	_poster.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_poster.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_poster.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_poster)
	# Soldan koyu geçiş: yazılar okunsun
	var grad := Gradient.new()
	grad.set_color(0, Color(0.01, 0.02, 0.03, 0.92))
	grad.set_color(1, Color(0.01, 0.02, 0.03, 0.0))
	grad.add_point(0.45, Color(0.01, 0.02, 0.03, 0.7))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 512
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_build_logo()
	_build_menu()
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 1.2)
	resized.connect(_layout)
	_layout()
	_ken_burns()


func _ken_burns() -> void:
	_poster.pivot_offset = size * 0.5
	var tw := create_tween().set_loops()
	tw.tween_property(_poster, "scale", Vector2(1.08, 1.08), 24.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_poster, "scale", Vector2.ONE, 24.0).set_trans(Tween.TRANS_SINE)


func _layout() -> void:
	_poster.pivot_offset = size * 0.5


func _lbl(text: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 3)
	return l


func _build_logo() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(72, 70)
	box.add_theme_constant_override("separation", -6)
	add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	row.add_child(PhoneIcon.make("paw", C_ACCENT.lightened(0.2), 54))
	row.add_child(_lbl("My Little", 92, Color(0.97, 0.98, 0.98)))
	var sub := _lbl("P E T S H O P", 34, C_ACCENT.lightened(0.25))
	box.add_child(sub)
	var tag := _lbl("Akvaryumdan köpeğe, kendi pet shop'unu büyüt.", 20, Color(0.8, 0.86, 0.9))
	box.add_child(tag)
	box.modulate.a = 0.0
	box.position.x = 40
	var tw := box.create_tween().set_parallel(true)
	tw.tween_property(box, "modulate:a", 1.0, 0.9).set_delay(0.5)
	tw.tween_property(box, "position:x", 72.0, 0.9).set_delay(0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _btn_style(fill: Color, edge: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = edge
	sb.set_border_width_all(1)
	sb.border_width_left = 4
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	return sb


func _menu_button(text: String, sub: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text if sub == "" else "%s\n%s" % [text, sub]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(380, 62 if sub == "" else 76)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 24 if sub == "" else 22)
	var base := Color(0.05, 0.12, 0.14, 0.82) if not primary else Color(0.08, 0.36, 0.38, 0.92)
	b.add_theme_stylebox_override("normal", _btn_style(base, Color(C_ACCENT, 0.55)))
	b.add_theme_stylebox_override("hover", _btn_style(base.lightened(0.12), C_ACCENT))
	b.add_theme_stylebox_override("pressed", _btn_style(base.lightened(0.25), C_ACCENT.lightened(0.3)))
	b.add_theme_color_override("font_color", Color(0.94, 0.98, 0.98))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.mouse_entered.connect(func():
		var t := b.create_tween()
		t.tween_property(b, "position:x", 10.0, 0.12))
	b.mouse_exited.connect(func():
		var t := b.create_tween()
		t.tween_property(b, "position:x", 0.0, 0.12))
	b.pressed.connect(func():
		Sfx.play("click", -8.0)
		cb.call())
	_menu.add_child(b)
	return b


func _build_menu() -> void:
	_menu = VBoxContainer.new()
	_menu.position = Vector2(72, 300)
	_menu.add_theme_constant_override("separation", 12)
	add_child(_menu)
	var has_save := Game.has_save()
	if has_save:
		_menu_button("Devam Et", "Gün %d  ·  %s ₺" % [Game.day, _fmt(Game.money)], _continue, true)
	_menu_button("Yeni Oyun", "", _new_game, not has_save)
	_menu_button("Arkadaşa Katıl", "Co-op: aynı dükkânı birlikte işletin", _join_friend)
	_menu_button("Ayarlar", "", _settings)
	_menu_button("Emeği Geçenler", "", _credits)
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		_menu_button("Çıkış", "", func(): get_tree().quit())
	var i := 0
	for c in _menu.get_children():
		var b := c as Control
		b.modulate.a = 0.0
		var tw := b.create_tween().set_parallel(true)
		tw.tween_property(b, "modulate:a", 1.0, 0.45).set_delay(0.9 + i * 0.09)
		i += 1
	var ver := _lbl("v0.9 · Godot 4.7", 14, Color(0.6, 0.66, 0.7))
	ver.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	ver.position = Vector2(72, -40)
	ver.offset_top = -40
	ver.offset_left = 72
	add_child(ver)


static func _fmt(v: int) -> String:
	var s := str(abs(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


func _go() -> void:
	if _busy:
		return
	_busy = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.8)
	tw.tween_callback(func(): get_tree().change_scene_to_file(GAME_SCENE))


## Co-op: arkadaşının açtığı dükkâna bağlan (aynı ağda; adres arkadaşının oyun menüsünde yazar)
func _join_friend() -> void:
	var body := _open_panel("Arkadaşa Katıl")
	body.add_child(_lbl("Arkadaşın oyun menüsünden 'Arkadaşla oyna' desin; orada yazan adresi gir.", 20, Color(0.85, 0.9, 0.93)))
	var nm := LineEdit.new()
	nm.placeholder_text = "Adın"
	nm.text = Net.my_name
	nm.custom_minimum_size = Vector2(420, 48)
	body.add_child(nm)
	var ip := LineEdit.new()
	ip.placeholder_text = "Adres (ör. 192.168.1.23)"
	ip.custom_minimum_size = Vector2(420, 48)
	body.add_child(ip)
	var info := _lbl("", 18, Color(0.95, 0.8, 0.5))
	body.add_child(info)
	Net.status_changed.connect(func(t: String): if is_instance_valid(info): info.text = t)
	var go := Button.new()
	go.text = "Bağlan"
	go.custom_minimum_size = Vector2(200, 52)
	go.pressed.connect(func():
		if ip.text.strip_edges() == "":
			info.text = "Adres yaz."
			return
		Net.my_name = nm.text.strip_edges() if nm.text.strip_edges() != "" else "Arkadaş"
		var err := Net.join(ip.text)
		if err != "":
			info.text = err)
	body.add_child(go)


func _continue() -> void:
	_go()


func _new_game() -> void:
	if Game.has_save():
		var body := _open_panel("Yeni oyun")
		body.add_child(_lbl("Kayıtlı oyunun silinecek. Emin misin?", 22, Color(0.9, 0.93, 0.95)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		body.add_child(row)
		var yes := Button.new()
		yes.text = "Evet, sıfırdan başla"
		yes.pressed.connect(_pick_mode)
		row.add_child(yes)
		var no := Button.new()
		no.text = "Vazgeç"
		no.pressed.connect(_close_panel)
		row.add_child(no)
		return
	_pick_mode()


## Zorluk modu seçimi: Orta, Zor, Kaos kartları
func _pick_mode() -> void:
	var body := _open_panel("Mod seç")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	var cols := {"orta": Color(0.18, 0.62, 0.66), "zor": Color(0.85, 0.5, 0.15), "kaos": Color(0.85, 0.2, 0.3)}
	for id in ["orta", "zor", "kaos"]:
		var m: Dictionary = Game.MODES[id]
		var card := Button.new()
		card.custom_minimum_size = Vector2(215, 230)
		card.focus_mode = Control.FOCUS_NONE
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.09, 0.11, 0.95)
		sb.border_color = cols[id]
		sb.set_border_width_all(3)
		sb.border_width_top = 10
		sb.set_corner_radius_all(18)
		var hv := sb.duplicate()
		hv.bg_color = Color(cols[id], 0.25)
		card.add_theme_stylebox_override("normal", sb)
		card.add_theme_stylebox_override("hover", hv)
		card.add_theme_stylebox_override("pressed", hv)
		var vb := VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 16
		vb.offset_right = -16
		vb.offset_top = 22
		vb.offset_bottom = -12
		vb.add_theme_constant_override("separation", 8)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(vb)
		var t := _lbl(str(m.name).to_upper(), 30, cols[id].lightened(0.25))
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(t)
		var d := _lbl(str(m.desc), 16, Color(0.85, 0.9, 0.93))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(d)
		var st := _lbl("Başlangıç %d ₺ · XP ×%.1f" % [int(m.money), float(m.xp)], 14, Color(0.6, 0.7, 0.75))
		st.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(st)
		card.pressed.connect(func():
			Game.delete_save()
			Game.new_game(id, true)      # yeni dükkân harap başlar: önce temizlik
			_go())
		row.add_child(card)

func _open_panel(title: String) -> VBoxContainer:
	_close_panel()
	_panel = PanelContainer.new()
	var sb := _btn_style(Color(0.04, 0.08, 0.1, 0.95), Color(C_ACCENT, 0.6))
	sb.set_content_margin_all(24)
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.position = Vector2(500, 260)
	_panel.custom_minimum_size = Vector2(560, 0)
	add_child(_panel)
	move_child(_panel, _fade.get_index())
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	_panel.add_child(body)
	var head := HBoxContainer.new()
	body.add_child(head)
	var t := _lbl(title, 30, Color.WHITE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var x := Button.new()
	x.text = "  ✕  "
	x.pressed.connect(_close_panel)
	head.add_child(x)
	_panel.modulate.a = 0.0
	_panel.create_tween().tween_property(_panel, "modulate:a", 1.0, 0.2)
	return body


func _close_panel() -> void:
	if _panel and is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null


func _slider(body: VBoxContainer, label: String, mn: float, mx: float, val: float, step: float, cb: Callable) -> void:
	body.add_child(_lbl(label, 20, Color(0.85, 0.9, 0.93)))
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.value = val
	s.custom_minimum_size = Vector2(480, 28)
	s.value_changed.connect(func(v):
		cb.call(v)
		GameSettings.save_settings()
		GameSettings.apply(get_tree()))
	body.add_child(s)


func _settings() -> void:
	var body := _open_panel("Ayarlar")
	GameSettings.build_ui(body, get_tree(), _lbl, _settings)


func _credits() -> void:
	var body := _open_panel("Emeği Geçenler")
	var txt := """MY LITTLE PETSHOP

Tasarım ve geliştirme: My Little Petshop ekibi
Motor: Godot Engine 4.7 (MIT)

Karakterler: Microsoft Rocketbox Avatar Library (MIT)
Sahiplendirme ve bölme hayvanları:
  • Sphynx Cat – Animal Animator (CC-BY 4.0)
  • Dog animated – MAXDESIGN-3D (CC-BY 4.0)
  • Dancing Crab – Bohdan Lvov (CC-BY 4.0)
  • Shiba Inu, Munchkin Cat, Love Birds – Nyilonelycompany (CC-BY-NC)
Balıklar: 3D Fish Pack – polyy.ai (CC0)
Mağaza: Retail Store Props (lisanslı paket)
Sesler ve Türkçe seslendirme: ElevenLabs ile üretildi
Blender modelleri: akvaryum kabini, bölmeler, oyun parkı, oyuncaklar, tabelalar"""
	var l := _lbl(txt, 17, Color(0.85, 0.9, 0.93))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(500, 0)
	body.add_child(l)
