class_name PhoneUI
extends PanelContainer
## Oyuncunun telefonu: "AkvaPazar" alışveriş uygulaması.
## Balık / Ürün / Mobilya mağazası kartlı ızgara + sepet + ödeme ekranı.
## Dükkân, Personel, Müşteriler ve Finans sekmeleri HUD'daki eski doldurma
## fonksiyonlarını koyu bir uygulama sayfasının içinde gösterir.
##
## Kullanılan Godot doküman sayfaları:
##  - Kapsayıcılar (Container): https://docs.godotengine.org/en/stable/tutorials/ui/gui_containers.html
##  - StyleBoxFlat:             https://docs.godotengine.org/en/stable/classes/class_styleboxflat.html
##  - Tween:                    https://docs.godotengine.org/en/stable/classes/class_tween.html
##  - CanvasItem.clip_children: https://docs.godotengine.org/en/stable/classes/class_canvasitem.html#class-canvasitem-property-clip-children

signal closed

const ICON := "res://assets/ui/icons/%s.png"
const HERO := "res://assets/ui/hero_%s.jpg"

# Uygulama renkleri (açık tema, telefon ekranı gibi)
const C_SCREEN := Color("eef3f7")
const C_CARD := Color("ffffff")
const C_INK := Color("15232f")
const C_MUTED := Color("6c7c89")
const C_LINE := Color("dde5ec")
const C_PRIMARY := Color("0aa5b4")
const C_PRIMARY_D := Color("077c88")
const C_ORANGE := Color("ff8b3d")
const C_GREEN := Color("1fb57a")
const C_RED := Color("ef4b5b")
const C_NAV := Color("0d2232")
const C_NAV_2 := Color("153246")

## Sekmeler: id, başlık, ikon (png anahtarı ya da PhoneIcon çizimi)
const TABS := [
	["fish", "Balık", "png:fish_palyaco"],
	["products", "Ürün", "png:prod_yem"],
	["furniture", "Mobilya", "png:furn_akvaryum_beyaz"],
	["licenses", "Ruhsat", "draw:star"],
	["shop", "Dükkân", "draw:home"],
	["staff", "Personel", "draw:staff"],
	["customers", "Müşteri", "draw:users"],
	["finance", "Finans", "draw:wallet"],
	["social", "PatiGram", "draw:heart"],
	["album", "Albüm", "draw:star"],
]

## Kart üstündeki görsel zemini: yaşam alanına göre renk
const HABITAT_TINT := {
	"tatli": [Color("bff3e6"), Color("4cc9b0")],
	"tuzlu": [Color("c7e6ff"), Color("3d8fe0")],
	"turtle": [Color("dff1c4"), Color("7fb54a")],
	"kara": [Color("ffe3c4"), Color("f39b4b")],
	"urun": [Color("ffe1e6"), Color("f2728a")],
	"mobilya": [Color("e6e0ff"), Color("8a7bea")],
}

var hud: HUD
var laptop_market := false
var tab: String = "furniture"
var filter: String = "all"

var _bold: FontVariation
var _screen: PanelContainer
var _content: Control          # nav ile sepet arasındaki alan
var _cart_col: PanelContainer
var _cart_list: VBoxContainer
var _cart_total: Label
var _cart_after: Label
var _cart_btn: Button
var _cart_title: Label
var _nav_btns: Dictionary = {}
var _status_clock: Label
var _status_money: Label
var _status_day: Label
var _grid: GridContainer
var _grid_scroll: ScrollContainer
var _legacy_body: VBoxContainer
var _overlay: Control
var _tick: float = 0.0
var _tex_cache: Dictionary = {}


func _init(h: HUD, start_tab: String, laptop: bool = false) -> void:
	laptop_market = laptop
	hud = h
	tab = start_tab


func _ready() -> void:
	_bold = FontVariation.new()
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = 0.85
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 10
	offset_top = 8
	offset_right = -10
	offset_bottom = -8
	# Telefon gövdesi: siyah çerçeve, yuvarlak köşe, gölge
	var body := StyleBoxFlat.new()
	body.bg_color = Color("07090b")
	body.set_corner_radius_all(16 if laptop_market else 46)
	body.border_color = Color("2b3138")
	body.set_border_width_all(3)
	body.shadow_color = Color(0, 0, 0, 0.55)
	body.shadow_size = 28
	body.content_margin_left = 8
	body.content_margin_right = 20
	body.content_margin_top = 14
	body.content_margin_bottom = 14
	body.anti_aliasing = true
	add_theme_stylebox_override("panel", body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	# Sol çerçeve: kamera deliği
	var cam_strip := Control.new()
	cam_strip.custom_minimum_size = Vector2(22, 0)
	cam_strip.draw.connect(func():
		var c := Vector2(cam_strip.size.x * 0.5, cam_strip.size.y * 0.5)
		cam_strip.draw_circle(c, 6.5, Color("1a1f25"))
		cam_strip.draw_circle(c, 3.0, Color("2f4a63"))
		cam_strip.draw_circle(c + Vector2(-1, -1), 1.0, Color(0.7, 0.85, 1.0, 0.7)))
	row.add_child(cam_strip)
	cam_strip.visible = not laptop_market
	# Ekran
	_screen = PanelContainer.new()
	_screen.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scr := StyleBoxFlat.new()
	scr.bg_color = C_SCREEN
	scr.set_corner_radius_all(32)
	scr.anti_aliasing = true
	_screen.add_theme_stylebox_override("panel", scr)
	# Not: iç içe clip_children (ekran + kart görseli) uyumluluk modunda çizimi bozuyor,
	# bu yüzden ekran köşelerini çubukların kendi yuvarlak köşeleriyle veriyoruz.
	row.add_child(_screen)
	var stack := Control.new()       # ekranın içi + üstüne bindirme (ödeme animasyonu)
	_screen.add_child(stack)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	stack.add_child(col)
	col.add_child(_build_status_bar())
	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 0)
	col.add_child(main)
	main.add_child(_build_nav())
	var cm := MarginContainer.new()
	cm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		cm.add_theme_constant_override("margin_" + side, 14)
	main.add_child(cm)
	_content = cm
	_cart_col = _build_cart()
	main.add_child(_cart_col)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_overlay)
	Game.money_changed.connect(_on_money)
	show_tab(tab)
	_refresh_status()
	# Açılış animasyonu: aşağıdan hafif kayarak gelir
	modulate.a = 0.0
	_intro.call_deferred()


func _intro() -> void:
	pivot_offset = size * 0.5
	scale = Vector2(0.96, 0.96)
	var y := position.y
	position.y = y + 40
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.22)
	tw.tween_property(self, "scale", Vector2.ONE, 0.28)
	tw.tween_property(self, "position:y", y, 0.28)


func _process(delta: float) -> void:
	_tick -= delta
	if _tick <= 0.0:
		_tick = 1.0
		_refresh_status()


func _on_money(_v: int) -> void:
	_refresh_status()
	_refresh_cart()


# ------------------------------------------------------------------ yardımcılar

func _lbl(text: String, sz: int = 18, col: Color = C_INK, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	if bold:
		l.add_theme_font_override("font", _bold)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _box(bg: Color, radius: int = 16, pad: int = 10, border: Color = Color(0, 0, 0, 0), shadow: float = 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(1)
	if shadow > 0.0:
		sb.shadow_color = Color(0.1, 0.2, 0.3, shadow)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 3)
	return sb


## Duruma göre renk değiştiren yuvarlak buton
func _pill_btn(text: String, bg: Color, fg: Color, cb: Callable, h: float = 52.0, radius: int = 14, sz: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_font_override("font", _bold)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var c: Color = bg
		match st:
			"hover":
				c = bg.lightened(0.08)
			"pressed":
				c = bg.darkened(0.15)
			"disabled":
				c = Color("c9d3db")
		var sb: StyleBox = _box(c, radius, 0)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		if st == "focus":
			sb = StyleBoxEmpty.new()
		b.add_theme_stylebox_override(st, sb)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, fg)
	b.add_theme_color_override("font_disabled_color", Color("7d8b96"))
	b.pressed.connect(cb)
	b.pressed.connect(func(): _press_fx(b))
	return b


## Basınca küçük "zıplama" efekti
func _press_fx(c: Control) -> void:
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	c.scale = Vector2(0.9, 0.9)
	tw.tween_property(c, "scale", Vector2.ONE, 0.18)


func _icon_btn(kind: String, bg: Color, fg: Color, cb: Callable, s: float = 48.0) -> Button:
	var b := _pill_btn("", bg, fg, cb, s, int(s * 0.5))
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb: StyleBox = b.get_theme_stylebox(st)
		sb.content_margin_left = 0
		sb.content_margin_right = 0
	b.custom_minimum_size = Vector2(s, s)
	var ic := PhoneIcon.make(kind, fg, s * 0.45)
	# Butonun tam ortasına sabitle (buton büyüse de ortada kalsın)
	ic.anchor_left = 0.5
	ic.anchor_right = 0.5
	ic.anchor_top = 0.5
	ic.anchor_bottom = 0.5
	ic.offset_left = -s * 0.225
	ic.offset_right = s * 0.225
	ic.offset_top = -s * 0.225
	ic.offset_bottom = s * 0.225
	b.add_child(ic)
	return b


func _tex(key: String) -> Texture2D:
	if _tex_cache.has(key):
		return _tex_cache[key]
	var p := ICON % key
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	_tex_cache[key] = t
	return t


## Ürün/balık görseli: Blender ikonu varsa o, yoksa çizilmiş yedek ikon
func _visual(key: String, fallback_kind: String, fallback_col: Color, s: float) -> Control:
	var t := _tex(key)
	if t:
		var tr := TextureRect.new()
		tr.texture = t
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(s, s)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return tr
	return PhoneIcon.make(fallback_kind, fallback_col, s * 0.7)


func _gradient(top: Color, bottom: Color, radial: bool = true) -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, top)
	g.set_color(1, bottom)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 64
	if radial:
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.35)
		gt.fill_to = Vector2(1.15, 1.1)
	else:
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
	return gt


func _clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


static func money(v: int) -> String:
	return "%s ₺" % Aquarium._fmt(v)


# ------------------------------------------------------------------ durum çubuğu ve gezinme

func _build_status_bar() -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_NAV
	sb.corner_radius_top_left = 32
	sb.corner_radius_top_right = 32
	sb.anti_aliasing = true
	sb.content_margin_left = 26
	sb.content_margin_right = 22
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	pc.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	pc.add_child(hb)
	_status_clock = _lbl("", 17, Color.WHITE, true)
	hb.add_child(_status_clock)
	_status_day = _lbl("", 15, Color(1, 1, 1, 0.7))
	hb.add_child(_status_day)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)
	var app := _lbl("AkvaPazar" if laptop_market else "Dükkânım", 16, Color(1, 1, 1, 0.85), true)
	hb.add_child(app)
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp2)
	_status_money = _lbl("", 17, Color("7cf0b6"), true)
	hb.add_child(_status_money)
	# sinyal + pil çizimi
	var sig := Control.new()
	sig.custom_minimum_size = Vector2(70, 20)
	sig.draw.connect(func():
		for i in 4:
			var hh := 5.0 + i * 3.5
			sig.draw_rect(Rect2(Vector2(i * 6.0, 18 - hh), Vector2(4, hh)), Color(1, 1, 1, 0.9))
		var bx := Rect2(Vector2(32, 4), Vector2(28, 14))
		var b := StyleBoxFlat.new()
		b.bg_color = Color(0, 0, 0, 0)
		b.border_color = Color(1, 1, 1, 0.85)
		b.set_border_width_all(2)
		b.set_corner_radius_all(4)
		sig.draw_style_box(b, bx)
		sig.draw_rect(Rect2(Vector2(35, 7), Vector2(18, 8)), Color("7cf0b6"))
		sig.draw_rect(Rect2(Vector2(61, 8), Vector2(3, 6)), Color(1, 1, 1, 0.85)))
	hb.add_child(sig)
	var x := _icon_btn("close", Color(1, 1, 1, 0.12), Color.WHITE, func(): hud.close_panel(), 40)
	hb.add_child(x)
	return pc


func _refresh_status() -> void:
	if _status_clock == null:
		return
	_status_clock.text = Game.clock_text()
	_status_day.text = "Gün %d" % Game.day
	_status_money.text = money(Game.money)
	_status_money.add_theme_color_override("font_color", Color("7cf0b6") if Game.money >= 0 else Color("ff8c96"))


func _build_nav() -> Control:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(98, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_NAV
	sb.corner_radius_bottom_left = 32
	sb.anti_aliasing = true
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	pc.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	scroll.add_child(vb)
	for t in TABS:
		if (t[0] in MARKET_TABS) != laptop_market:
			continue
		var b := Button.new()
		b.custom_minimum_size = Vector2(82, 78)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(show_tab.bind(t[0]))
		b.pressed.connect(func(): _press_fx(b))
		var inner := VBoxContainer.new()
		inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.add_theme_constant_override("separation", 2)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(inner)
		var ic: Control
		var spec: String = t[2]
		if spec.begins_with("png:"):
			ic = _visual(spec.substr(4), "box", Color.WHITE, 40)
		else:
			ic = PhoneIcon.make(spec.substr(5), Color.WHITE, 32)
		ic.custom_minimum_size = Vector2(40, 36)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		inner.add_child(ic)
		var l := _lbl(t[1], 14, Color(1, 1, 1, 0.85), true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inner.add_child(l)
		vb.add_child(b)
		_nav_btns[t[0]] = b
	return pc


func _style_nav() -> void:
	for id in _nav_btns:
		var b: Button = _nav_btns[id]
		var on: bool = id == tab
		var sb := _box(C_NAV_2 if on else Color(0, 0, 0, 0), 16, 0)
		if on:
			sb.border_color = C_PRIMARY
			sb.border_width_left = 4
		for st in ["normal", "hover", "pressed", "focus"]:
			var s2: StyleBoxFlat = sb.duplicate()
			if st == "hover" and not on:
				s2.bg_color = Color(1, 1, 1, 0.06)
			b.add_theme_stylebox_override(st, s2)
		b.modulate = Color.WHITE if on else Color(1, 1, 1, 0.62)


# ------------------------------------------------------------------ sekmeler

const MARKET_TABS := ["fish", "products", "furniture", "licenses"]


func show_tab(t: String) -> void:
	if (t in MARKET_TABS) != laptop_market:
		return
	if t != tab:
		filter = "all"
	tab = t
	hud.phone_last_tab = t
	_style_nav()
	_clear(_content)
	_grid = null
	_legacy_body = null
	var store: bool = t in ["fish", "products", "furniture"]
	_cart_col.visible = t in ["fish", "products"]
	if store:
		_build_store()
	elif t == "licenses":
		_build_licenses()
	elif t == "album":
		_build_album()
	elif t == "social":
		_build_social()
	else:
		_build_legacy()
	_refresh_cart()


func _build_store() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_content.add_child(vb)
	var titles := {
		"fish": ["Balık Pazarı", "Canlı balık & hayvanlar • Poşette kapına gelir", "fish"],
		"products": ["Mama & Bakım", "Yem, mama, aksesuar • Koli halinde kapıya", "prod"],
		"furniture": ["Dükkân Mobilyası", "Akvaryum, raf, kafes • Ödeme yerleştirince", "furn"],
	}
	var ti: Array = titles[tab]
	vb.add_child(_hero(ti[0], ti[1], ti[2]))
	vb.add_child(_chips())
	_grid_scroll = ScrollContainer.new()
	_grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_grid_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_bottom", 12)
	pad.add_theme_constant_override("margin_right", 6)
	_grid_scroll.add_child(pad)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(_grid)
	if not get_viewport().size_changed.is_connected(_fit_columns):
		get_viewport().size_changed.connect(_fit_columns)
	_last_w = -1.0
	_fill_grid()
	_fit_columns()


var _last_w: float = -1.0


func _fit_columns() -> void:
	if _grid == null or not is_instance_valid(_grid):
		return
	# Izgara genişliği ekrandan hesaplanır (içerikten değil), yoksa
	# sütun sayısı <-> genişlik birbirini tetikleyip sonsuz döngüye girebilir.
	var vw: float = get_viewport_rect().size.x
	var w: float = vw - 20.0 - 50.0 - 98.0 - 28.0 - (318.0 if _cart_col.visible else 0.0) - 18.0
	if absf(w - _last_w) < 1.0 and _grid.columns > 0:
		return
	_last_w = w
	var min_card: float = 232.0 if tab != "furniture" else 250.0
	_grid.columns = max(1, int((w + 12.0) / (min_card + 12.0)))


func _hero(title: String, sub: String, img: String) -> Control:
	var clip := PanelContainer.new()
	clip.add_theme_stylebox_override("panel", _box(C_NAV, 22, 0))
	clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	clip.custom_minimum_size = Vector2(0, 132)
	var stack := Control.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(stack)
	var p := HERO % img
	if ResourceLoader.exists(p):
		var tr := TextureRect.new()
		tr.texture = load(p)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(tr)
	# soldan sağa koyulaşan gölge: yazı okunsun
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.07, 0.12, 0.85))
	g.set_color(1, Color(0.02, 0.07, 0.12, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0.62, 0)
	shade.texture = gt
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(shade)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_top", 16)
	m.add_theme_constant_override("margin_bottom", 16)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(m)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(vb)
	var t := _lbl(title, 32, Color.WHITE, true)
	t.add_theme_constant_override("outline_size", 6)
	t.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.25))
	vb.add_child(t)
	vb.add_child(_lbl(sub, 16, Color(1, 1, 1, 0.88)))
	var pill := PanelContainer.new()
	var ps := _box(Color(1, 1, 1, 0.18), 12, 0)
	ps.content_margin_left = 10
	ps.content_margin_right = 12
	ps.content_margin_top = 3
	ps.content_margin_bottom = 3
	pill.add_theme_stylebox_override("panel", ps)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ph := HBoxContainer.new()
	ph.add_theme_constant_override("separation", 6)
	pill.add_child(ph)
	ph.add_child(PhoneIcon.make("truck", Color("7cf0b6"), 20))
	ph.add_child(_lbl("Kargo bedava • Hemen teslim", 14, Color.WHITE, true))
	vb.add_child(pill)
	return clip


func _chip_defs() -> Array:
	match tab:
		"fish":
			return [["all", "Tümü"], ["tatli", "Tatlı su"], ["tuzlu", "Tuzlu su"], ["turtle", "Kaplumbağa"], ["kara", "Kara hayvanları"]]
		"products":
			return [["all", "Tümü"], ["bakim", "Akvaryum bakım"], ["mama", "Kedi & köpek"], ["aksesuar", "Aksesuar"]]
		_:
			var out := [["all", "Tümü"]]
			for c in FurnitureDB.CATEGORIES:
				out.append([c[0], c[1]])
			return out


func _chips() -> Control:
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.custom_minimum_size = Vector2(0, 50)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	sc.add_child(hb)
	for c in _chip_defs():
		var on: bool = c[0] == filter
		var b := _pill_btn(c[1], C_INK if on else C_CARD, Color.WHITE if on else C_INK, _set_filter.bind(c[0]), 46, 23, 16)
		if not on:
			var sb: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
			sb.border_color = C_LINE
			sb.set_border_width_all(1)
			b.add_theme_stylebox_override("normal", sb)
		hb.add_child(b)
	return sc


func _set_filter(f: String) -> void:
	filter = f
	show_tab(tab)


# ------------------------------------------------------------------ ızgara ve kartlar

func _fish_group(sp: String) -> String:
	var h: String = FishDB.habitat(sp)
	if h == "turtle":
		return "turtle"
	if h != "su":
		return "kara"
	return "tuzlu" if FishDB.is_salt(sp) else "tatli"


func _prod_group(pid: String) -> String:
	var p: Dictionary = ProductDB.get_product(pid)
	if p.get("use", false) or pid in ["filtre", "dekor", "kum", "donuk_artemia"]:
		return "bakim"
	if pid.begins_with("kopek_") or pid.begins_with("kedi_") or pid.begins_with("konserve") or pid.begins_with("ae_") or pid == "kus_yemi":
		return "mama" if pid not in ["kedi_tuvaleti", "kedi_oyuncagi", "kedi_kumu"] else "aksesuar"
	return "aksesuar"


func _fill_grid() -> void:
	match tab:
		"fish":
			var order: Array = FishDB.salt_ids(false) + FishDB.salt_ids(true) + FishDB.ids_in_habitat("turtle") \
				+ FishDB.ids_in_habitat("kuru") + FishDB.ids_in_habitat("hamster") + FishDB.ids_in_habitat("civciv") + FishDB.ids_in_habitat("tavsan") + FishDB.ids_in_habitat("kus")
			for sp in order:
				if filter == "all" or _fish_group(sp) == filter:
					_grid.add_child(_fish_card(sp))
		"products":
			for pid in ProductDB.ids():
				if filter == "all" or _prod_group(pid) == filter:
					_grid.add_child(_prod_card(pid))
		"furniture":
			for cat in FurnitureDB.CATEGORIES:
				if filter != "all" and filter != cat[0]:
					continue
				for id in FurnitureDB.in_category(cat[0]):
					_grid.add_child(_furn_card(id))


func _trend_badge(id: String) -> Control:
	var m: float = float(Game.price_mult.get(id, 1.0))
	if m > 0.9 and m < 1.15:
		return null
	var cheap: bool = m <= 0.9
	return _badge("ucuz" if cheap else "pahalı", C_GREEN if cheap else C_RED, "down" if cheap else "up")


func _badge(text: String, col: Color, icon: String = "") -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := _box(col, 10, 0)
	sb.content_margin_left = 7
	sb.content_margin_right = 9
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	pc.add_child(hb)
	if icon != "":
		hb.add_child(PhoneIcon.make(icon, Color.WHITE, 14))
	hb.add_child(_lbl(text, 13, Color.WHITE, true))
	return pc


func _meta(icon: String, text: String) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(PhoneIcon.make(icon, C_MUTED, 16))
	hb.add_child(_lbl(text, 14, C_MUTED))
	return hb


## Kartın üst kısmı: renkli zemin + görsel + rozetler
func _card_image(key: String, fb_kind: String, fb_col: Color, tint: Array, badges_l: Array, badges_r: Array, h: float = 128.0) -> Control:
	var clip := PanelContainer.new()
	clip.add_theme_stylebox_override("panel", _box(tint[0], 14, 0))
	clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	clip.custom_minimum_size = Vector2(0, h)
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stack := Control.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(stack)
	var bg := TextureRect.new()
	bg.texture = _gradient(Color(1, 1, 1, 0.95), tint[1])
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.modulate = Color(1, 1, 1, 0.9)
	stack.add_child(bg)
	var v := _visual(key, fb_kind, fb_col, h)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 6
	v.offset_bottom = -6
	stack.add_child(v)
	var bl := VBoxContainer.new()
	bl.position = Vector2(8, 8)
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl.add_theme_constant_override("separation", 4)
	for b in badges_l:
		if b:
			bl.add_child(b)
	stack.add_child(bl)
	var br := VBoxContainer.new()
	br.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	br.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	br.offset_right = -8
	br.offset_top = 8
	br.alignment = BoxContainer.ALIGNMENT_BEGIN
	br.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for b in badges_r:
		if b:
			b.size_flags_horizontal = Control.SIZE_SHRINK_END
			br.add_child(b)
	stack.add_child(br)
	return clip


func _card_shell() -> Array:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(C_CARD, 18, 10, C_LINE, 0.10))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	return [card, vb]


func _fish_card(sp: String) -> Control:
	var s: Dictionary = FishDB.get_species(sp)
	var shell := _card_shell()
	var vb: VBoxContainer = shell[1]
	var grp := _fish_group(sp)
	var homes: String = hud._homes_for(sp)
	var right := []
	if homes == "":
		right.append(_badge("yer yok", C_ORANGE, "warn"))
	if FishDB.BREED.has(sp):
		right.append(_badge("ürer", C_PRIMARY))
	vb.add_child(_card_image("fish_" + sp, "box", HABITAT_TINT[grp][1], HABITAT_TINT[grp], [_trend_badge(sp)], right))
	var name := _lbl(s.name, 19, C_INK, true)
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	vb.add_child(name)
	var lat := _lbl(str(s.get("latin", "")), 13, C_MUTED)
	lat.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lat.clip_text = true
	vb.add_child(lat)
	var meta := HBoxContainer.new()
	meta.add_theme_constant_override("separation", 12)
	meta.add_child(_meta("temp", "%d–%d°C" % [int(s.temp_min), int(s.temp_max)]))
	meta.add_child(_meta("space", "%d yer" % TankSim.space_of(sp)))
	vb.add_child(meta)
	if homes == "":
		var w := _lbl("Önce bir %s kur." % FishDB.habitat_name(FishDB.habitat(sp)), 13, C_ORANGE.darkened(0.15))
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(w)
	if not _lock_row(vb, "fish", sp, shell[0]):
		vb.add_child(_price_row(sp, "fish", Game.buy_price(sp), "Değer ~%s" % money(int(s.value)), 1))
	return shell[0]


func _prod_card(pid: String) -> Control:
	var p: Dictionary = ProductDB.get_product(pid)
	var shell := _card_shell()
	var vb: VBoxContainer = shell[1]
	var depo: int = int(Game.stock.get(pid, 0))
	var right := []
	if depo > 0:
		right.append(_badge("depo %d" % depo, C_INK))
	if p.get("use", false):
		right.append(_badge("bakım", C_PRIMARY))
	vb.add_child(_card_image("prod_" + pid, str(p.get("shape", "box")), p.get("color", C_PRIMARY), HABITAT_TINT["urun"], [_trend_badge(pid)], right))
	var name := _lbl(p.name, 18, C_INK, true)
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	vb.add_child(name)
	var d := _lbl(str(p.get("desc", "")), 13, C_MUTED)
	d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	d.clip_text = true
	vb.add_child(d)
	if not _lock_row(vb, "prod", pid, shell[0]):
		vb.add_child(_price_row(pid, "prod", Game.buy_price(pid), "5 adet • rafta %s" % money(int(p.price)), 5))
	return shell[0]


func _furn_card(id: String) -> Control:
	var info: Dictionary = FurnitureDB.item(id)
	var shell := _card_shell()
	var vb: VBoxContainer = shell[1]
	var maxed: bool = info.has("max") and Game.count_furniture(id) >= int(info.max)
	var owned: int = Game.count_furniture(id)
	var right := []
	if owned > 0:
		right.append(_badge("sende %d" % owned, C_INK))
	if info.has("appeal"):
		right.append(_badge("+çekicilik", C_GREEN, "star"))
	vb.add_child(_card_image("furn_" + id, "box", HABITAT_TINT["mobilya"][1], HABITAT_TINT["mobilya"], [], right, 140))
	var name := _lbl(info.name, 18, C_INK, true)
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.clip_text = true
	vb.add_child(name)
	var d := _lbl(str(info.get("desc", "")), 13, C_MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.max_lines_visible = 2
	d.custom_minimum_size = Vector2(0, 36)
	vb.add_child(d)
	if _lock_row(vb, "furn", id, shell[0]):
		return shell[0]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var cost := int(info.price)
	var price := _lbl("Ücretsiz" if cost == 0 else money(cost), 22, C_PRIMARY_D if Game.can_afford(cost) else C_RED, true)
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(price)
	var ok: bool = not maxed and Game.can_afford(cost)
	var b := _pill_btn("Var" if maxed else ("Yerleştir" if cost == 0 else "Satın al"), C_PRIMARY, Color.WHITE, func(): hud._buy_furniture(id), 50, 14, 17)
	b.disabled = not ok
	row.add_child(b)
	vb.add_child(row)
	return shell[0]


## Ruhsatı yoksa kartı soluklaştırır ve fiyat yerine kilit satırı koyar (true döner).
## Kilitli kartlar bilerek görünür kalır: oyuncu (ve yayını izleyen) neyin açılacağını görür.
func _lock_row(vb: VBoxContainer, kind: String, id: String, card: Control) -> bool:
	if Game.is_unlocked(kind, id):
		return false
	var l: Dictionary = LicenseDB.license_for(kind, id)
	card.modulate = Color(1, 1, 1, 0.62)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(PhoneIcon.make("lock", C_MUTED, 26))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(_lbl(str(l.name), 15, C_INK, true))
	var can: bool = Game.store_level() >= int(l.lv)
	tv.add_child(_lbl("Ruhsat alınabilir" if can else "Seviye %d'de açılır" % int(l.lv), 12, C_GREEN if can else C_MUTED))
	row.add_child(tv)
	var b := _pill_btn("Ruhsat", C_INK, Color.WHITE, func(): show_tab("licenses"), 44, 12, 15)
	row.add_child(b)
	vb.add_child(row)
	return true


## Albüm: satılan her tür bir kart (satılmayanlar gölge), üstte başarımlar
func _build_album() -> void:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(scroll)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 12)
	scroll.add_child(vb)
	var pct: int = Game.album_pct()
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", _box(C_NAV, 22, 16))
	var hv := VBoxContainer.new()
	head.add_child(hv)
	hv.add_child(_lbl("Koleksiyon Albümü  %%%d" % pct, 26, Color.WHITE, true))
	hv.add_child(_lbl("Sattığın her tür albüme girer. Başarımlar: %d / %d" % [Game.achievements.size(), AchievementDB.LIST.size()], 14, Color(1, 1, 1, 0.75)))
	vb.add_child(head)
	vb.add_child(_lbl("Başarımlar", 20, C_INK, true))
	var ag := GridContainer.new()
	ag.columns = 3
	ag.add_theme_constant_override("h_separation", 10)
	ag.add_theme_constant_override("v_separation", 10)
	vb.add_child(ag)
	for a in AchievementDB.LIST:
		var got: bool = a.id in Game.achievements
		var c := PanelContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_stylebox_override("panel", _box(C_CARD if got else Color("eef1f3"), 14, 10, C_GREEN if got else C_LINE))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		c.add_child(hb)
		hb.add_child(PhoneIcon.make("star" if got else "lock", Color("f2b33d") if got else C_MUTED, 30))
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", -2)
		tv.add_child(_lbl(str(a.name), 16, C_INK if got else C_MUTED, true))
		var d := _lbl("%s · %s" % [a.desc, money(int(a.reward))], 12, C_MUTED)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size.x = 150
		tv.add_child(d)
		hb.add_child(tv)
		ag.add_child(c)
	vb.add_child(_lbl("Türler", 20, C_INK, true))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)
	var sold: Dictionary = Game.lifetime.get("species", {})
	for id in AchievementDB.album_ids(FishDB.ids(), Game.KENNEL_KINDS.keys()):
		var n: int = int(sold.get(id, 0))
		var kennel: bool = Game.KENNEL_KINDS.has(id)
		var c := PanelContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_stylebox_override("panel", _box(C_CARD, 14, 8, C_GREEN if n > 0 else C_LINE))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 2)
		c.add_child(cv)
		var img: Control
		if kennel and Game.portrait(id) != "":
			var tr := TextureRect.new()
			tr.texture = load(Game.portrait(id))
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.custom_minimum_size = Vector2(0, 70)
			img = tr
		else:
			img = _visual("fish_" + id, "box", C_PRIMARY, 70)
		if n == 0:
			img.modulate = Color(0, 0, 0, 0.55)    # gölge: henüz satılmadı
		cv.add_child(img)
		var nm: String = Game.KENNEL_KINDS[id].title if kennel else FishDB.display_name(id)
		var l := _lbl(nm if n > 0 else "?", 13, C_INK if n > 0 else C_MUTED, n > 0)
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		cv.add_child(l)
		cv.add_child(_lbl("%d satıldı" % n if n > 0 else "satılmadı", 11, C_MUTED))
		grid.add_child(c)


## Ruhsatlar sekmesi: dükkân seviyesi, XP çubuğu ve ruhsat kartları
func _build_licenses() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_content.add_child(vb)
	var lv: int = Game.store_level()
	var pr: Array = LicenseDB.progress(Game.store_xp)
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", _box(C_NAV, 22, 16))
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 6)
	head.add_child(hv)
	hv.add_child(_lbl("Dükkân Seviyesi %d" % lv, 26, Color.WHITE, true))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 14)
	bar.max_value = float(pr[1])
	bar.value = float(pr[0])
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.12)
	bg.set_corner_radius_all(7)
	var fg := StyleBoxFlat.new()
	fg.bg_color = C_GREEN
	fg.set_corner_radius_all(7)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	hv.add_child(bar)
	var sub := "Maksimum seviye!" if lv >= LicenseDB.max_level() else "%d / %d XP · satış, mutlu müşteri, özel sipariş ve iyi itibar XP kazandırır" % [pr[0], pr[1]]
	hv.add_child(_lbl(sub, 13, Color(1, 1, 1, 0.75)))
	vb.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for l in LicenseDB.LICENSES:
		list.add_child(_license_card(l))


func _license_card(l: Dictionary) -> Control:
	var owned: bool = Game.has_license(str(l.id))
	var can_lv: bool = Game.store_level() >= int(l.lv)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(C_CARD, 18, 12, C_GREEN if owned else C_LINE, 0.08))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	var img: Control = _visual(str(l.icon), "star", C_PRIMARY, 64) if str(l.icon) != "" else PhoneIcon.make("paw", C_PRIMARY, 48)
	img.custom_minimum_size = Vector2(64, 64)
	row.add_child(img)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 2)
	tv.add_child(_lbl("%s  ·  Seviye %d" % [l.name, int(l.lv)], 19, C_INK, true))
	var d := _lbl(str(l.desc), 13, C_MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(d)
	row.add_child(tv)
	if owned:
		row.add_child(_badge("SENDE", C_GREEN, "check"))
	elif not can_lv:
		var lk := HBoxContainer.new()
		lk.add_child(PhoneIcon.make("lock", C_MUTED, 22))
		lk.add_child(_lbl("Seviye %d" % int(l.lv), 15, C_MUTED, true))
		lk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(lk)
	else:
		var price := int(l.price)
		var b := _pill_btn("Al · %s" % money(price), C_PRIMARY, Color.WHITE, func():
			var err: String = Game.buy_license(str(l.id))
			if err != "":
				hud.toast(err, "bad")
			else:
				Sfx.play("good")
				show_tab("licenses"), 50, 14, 16)
		b.disabled = not Game.can_afford(price)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
	return card


## Fiyat + sepete ekle / adet seçici
func _price_row(id: String, kind: String, unit: int, sub: String, step: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", -2)
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var price_txt: String = money(unit * step)
	pv.add_child(_lbl(price_txt, 21, C_PRIMARY_D if Game.money >= unit * step else C_RED, true))
	pv.add_child(_lbl(sub, 12, C_MUTED))
	row.add_child(pv)
	var q := cart_qty(kind, id)
	if q <= 0:
		var b := _pill_btn("Sepete", C_PRIMARY, Color.WHITE, func(): cart_add(kind, id, step), 50, 14, 16)
		var ic := PhoneIcon.make("plus", Color.WHITE, 18)
		b.add_child(ic)
		b.custom_minimum_size.x = 104
		b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ic.position = Vector2(12, 16)
		row.add_child(b)
	else:
		row.add_child(_stepper(kind, id, q, step, 46))
	return row


func _stepper(kind: String, id: String, q: int, step: int, s: float) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _box(Color("e3f6f8"), int(s * 0.5), 2, Color("bfe7ec")))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 2)
	pc.add_child(hb)
	hb.add_child(_icon_btn("minus" if q > step else "close", C_CARD, C_PRIMARY_D, func(): cart_add(kind, id, -step), s))
	var l := _lbl(str(q), 18, C_PRIMARY_D, true)
	l.custom_minimum_size = Vector2(34, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(l)
	hb.add_child(_icon_btn("plus", C_PRIMARY, Color.WHITE, func(): cart_add(kind, id, step), s))
	return pc


# ------------------------------------------------------------------ sepet

func cart_qty(kind: String, id: String) -> int:
	for it in hud.phone_cart:
		if it.kind == kind and it.id == id:
			return int(it.qty)
	return 0


func cart_add(kind: String, id: String, d: int) -> void:
	var found := false
	for it in hud.phone_cart:
		if it.kind == kind and it.id == id:
			it.qty = int(it.qty) + d
			found = true
	if not found and d > 0:
		hud.phone_cart.append({"kind": kind, "id": id, "qty": d})
	hud.phone_cart = hud.phone_cart.filter(func(it): return int(it.qty) > 0)
	Sfx.play("click")
	_rebuild_grid_keep_scroll()
	_refresh_cart()
	if d > 0:
		_bump_cart()


func cart_total() -> int:
	var t := 0
	for it in hud.phone_cart:
		t += Game.buy_price(it.id) * int(it.qty)
	return t


func _rebuild_grid_keep_scroll() -> void:
	if _grid == null or not is_instance_valid(_grid):
		return
	var sv: int = _grid_scroll.scroll_vertical
	_clear(_grid)
	_fill_grid()
	_grid_scroll.set_deferred("scroll_vertical", sv)


func _build_cart() -> PanelContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(318, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_CARD
	sb.border_color = C_LINE
	sb.border_width_left = 1
	sb.corner_radius_bottom_right = 32
	sb.anti_aliasing = true
	sb.content_margin_left = 16
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 16
	pc.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(PhoneIcon.make("cart", C_INK, 26))
	_cart_title = _lbl("Sepetim", 21, C_INK, true)
	_cart_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_cart_title)
	var clr := Button.new()
	clr.text = "Boşalt"
	clr.flat = true
	clr.add_theme_color_override("font_color", C_RED)
	clr.add_theme_color_override("font_hover_color", C_RED.darkened(0.2))
	clr.add_theme_font_size_override("font_size", 15)
	clr.pressed.connect(func():
		hud.phone_cart.clear()
		_rebuild_grid_keep_scroll()
		_refresh_cart())
	head.add_child(clr)
	vb.add_child(head)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	_cart_list = VBoxContainer.new()
	_cart_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cart_list.add_theme_constant_override("separation", 8)
	sc.add_child(_cart_list)
	vb.add_child(_hline())
	var kargo := HBoxContainer.new()
	var kl := _lbl("Kargo", 16, C_MUTED)
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kargo.add_child(kl)
	kargo.add_child(_lbl("Ücretsiz", 16, C_GREEN, true))
	vb.add_child(kargo)
	var tot := HBoxContainer.new()
	var tl := _lbl("Toplam", 20, C_INK, true)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tot.add_child(tl)
	_cart_total = _lbl("", 24, C_INK, true)
	tot.add_child(_cart_total)
	vb.add_child(tot)
	_cart_after = _lbl("", 14, C_MUTED)
	_cart_after.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vb.add_child(_cart_after)
	_cart_btn = _pill_btn("Siparişi Ver", C_GREEN, Color.WHITE, _checkout, 62, 18, 21)
	vb.add_child(_cart_btn)
	return pc


func _hline() -> Control:
	var c := ColorRect.new()
	c.color = C_LINE
	c.custom_minimum_size = Vector2(0, 1)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _refresh_cart() -> void:
	if _cart_list == null or not _cart_col.visible:
		return
	_clear(_cart_list)
	var n := 0
	for it in hud.phone_cart:
		n += int(it.qty)
		_cart_list.add_child(_cart_row(it))
	if hud.phone_cart.is_empty():
		var empty := VBoxContainer.new()
		empty.alignment = BoxContainer.ALIGNMENT_CENTER
		empty.custom_minimum_size = Vector2(0, 220)
		var ic := PhoneIcon.make("cart", Color("c3ced7"), 70)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		empty.add_child(ic)
		var l := _lbl("Sepetin boş", 18, C_MUTED, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_child(l)
		var l2 := _lbl("Kartlardaki \"Sepete\" ile ekle.", 14, C_MUTED)
		l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_child(l2)
		_cart_list.add_child(empty)
	_cart_title.text = "Sepetim" if n == 0 else "Sepetim (%d)" % n
	var total := cart_total()
	_cart_total.text = money(total)
	var after: int = Game.money - total
	_cart_after.text = "Bakiye: %s  →  %s\nKargo: %s" % [money(Game.money), money(after), Game.eta_text()]
	_cart_after.add_theme_color_override("font_color", C_MUTED if after >= 0 else C_RED)
	_cart_btn.disabled = hud.phone_cart.is_empty() or after < 0
	_cart_btn.text = "Bakiye yetersiz" if after < 0 else "Siparişi Ver"


func _cart_row(it: Dictionary) -> Control:
	var fish: bool = it.kind == "fish"
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	var thumb := PanelContainer.new()
	var tint: Array = HABITAT_TINT[_fish_group(it.id)] if fish else HABITAT_TINT["urun"]
	thumb.add_theme_stylebox_override("panel", _box(tint[0], 12, 2))
	thumb.custom_minimum_size = Vector2(56, 56)
	var p: Dictionary = {} if fish else ProductDB.get_product(it.id)
	var v := _visual(("fish_" if fish else "prod_") + it.id, str(p.get("shape", "box")), p.get("color", C_PRIMARY), 50)
	thumb.add_child(v)
	hb.add_child(thumb)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nm: String = FishDB.display_name(it.id) if fish else str(p.name)
	var l := _lbl(nm, 15, C_INK, true)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.custom_minimum_size = Vector2(60, 0)
	info.add_child(l)
	info.add_child(_lbl(money(Game.buy_price(it.id) * int(it.qty)), 15, C_PRIMARY_D, true))
	hb.add_child(info)
	hb.add_child(_stepper(it.kind, it.id, int(it.qty), 1 if fish else 5, 36))
	return hb


func _bump_cart() -> void:
	if _cart_title:
		_press_fx(_cart_title)


func _checkout() -> void:
	var total := cart_total()
	if hud.phone_cart.is_empty():
		return
	if not Game.spend(total):
		hud.toast("Yeterli paran yok.", "bad")
		return
	var animals := 0
	var boxes := 0
	for it in hud.phone_cart:
		var q: int = int(it.qty)
		if it.kind == "fish":
			var rare: int = Game.order_animals(it.id, q)
			animals += q
			if rare > 0:
				Game.notify.emit("Şanslı günün! Gelenlerden %d tanesi NADİR %s!" % [rare, FishDB.display_name(it.id)], "good")
				Sfx.play("good")
		else:
			Game.add_delivery(it.id, q)
			boxes += q
	var parts: Array = []
	if animals > 0:
		parts.append("%d canlı hayvan poşet/kutuda" % animals)
	if boxes > 0:
		parts.append("%d ürün kolide" % boxes)
	Game.notify.emit("Sipariş geldi: %s kapının önünde." % " ve ".join(parts), "good")
	Sfx.play("chime")
	hud.phone_cart.clear()
	_rebuild_grid_keep_scroll()
	_refresh_cart()
	_success(total)


## Ödeme sonrası büyük yeşil tik animasyonu
func _success(total: int) -> void:
	_clear(_overlay)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.1, 0.16, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(C_CARD, 28, 30, Color(0, 0, 0, 0), 0.3))
	card.custom_minimum_size = Vector2(380, 0)
	center.add_child(card)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var ring := Control.new()
	ring.custom_minimum_size = Vector2(110, 110)
	ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var prog := {"t": 0.0}
	ring.draw.connect(func():
		var c := ring.size * 0.5
		ring.draw_circle(c, 52, Color(C_GREEN, 0.15))
		ring.draw_circle(c, 40 * clampf(prog.t * 1.6, 0, 1), C_GREEN)
		var k := clampf((prog.t - 0.45) / 0.55, 0, 1)
		if k > 0.0:
			var a := c + Vector2(-17, 2)
			var b := c + Vector2(-5, 14)
			var d := c + Vector2(19, -12)
			var pts := PackedVector2Array([a])
			if k < 0.4:
				pts.append(a.lerp(b, k / 0.4))
			else:
				pts.append(b)
				pts.append(b.lerp(d, (k - 0.4) / 0.6))
			ring.draw_polyline(pts, Color.WHITE, 7, true))
	vb.add_child(ring)
	var t := _lbl("Siparişin geldi!", 26, C_INK, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var s := _lbl("%s ödendi. Kargo kapının önünde:\nal ve tanka / rafa bırak." % money(total), 16, C_MUTED)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(s)
	var ok := _pill_btn("Tamam", C_PRIMARY, Color.WHITE, _close_overlay, 54, 16, 18)
	vb.add_child(ok)
	card.pivot_offset = Vector2(190, 140)
	card.scale = Vector2(0.7, 0.7)
	card.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(dim, "color:a", 0.45, 0.2)
	tw.tween_property(card, "modulate:a", 1.0, 0.18)
	tw.tween_property(card, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float):
		prog.t = v
		if is_instance_valid(ring):
			ring.queue_redraw(), 0.0, 1.0, 0.7).set_delay(0.1)
	var tw2 := create_tween()
	tw2.tween_interval(2.6)
	tw2.tween_callback(_close_overlay)


func _close_overlay() -> void:
	if _overlay == null or _overlay.get_child_count() == 0:
		return
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kids := _overlay.get_children()
	var tw := create_tween().set_parallel()
	for k in kids:
		tw.tween_property(k, "modulate:a", 0.0, 0.18)
	tw.chain().tween_callback(func():
		for k in kids:
			if is_instance_valid(k):
				k.queue_free())


# ------------------------------------------------------------------ eski sekmeler (koyu sayfa içinde)

func _build_legacy() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_content.add_child(vb)
	var names := {"shop": "Dükkân Ayarları", "staff": "Personel", "customers": "Müşteriler", "finance": "Finans"}
	vb.add_child(_lbl(names.get(tab, ""), 28, C_INK, true))
	var page := PanelContainer.new()
	page.add_theme_stylebox_override("panel", _box(C_NAV, 22, 20))
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(page)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(sc)
	_legacy_body = VBoxContainer.new()
	_legacy_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_legacy_body.add_theme_constant_override("separation", 10)
	sc.add_child(_legacy_body)
	match tab:
		"finance":
			hud._fill_finance(_legacy_body)
		"customers":
			hud._fill_customers(_legacy_body)
		"shop":
			hud._fill_shop_settings(_legacy_body)
		"staff":
			hud._fill_staff(_legacy_body)


# ------------------------------------------------------------------ PatiGram (sosyal medya)
## Dikey kaydırılan akış: oyuncunun paylaştığı tank fotoğrafları, müşterilerin dükkân hakkındaki
## gönderileri, sahiplendirilen hayvanların fotoğrafları. Beğeni ve yorumlar Game.social'da saklanır.

const PG_PINK := Color("e1306c")
var _img_cache: Dictionary = {}


func _pg_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if _img_cache.has(path):
		return _img_cache[path]
	var tex: Texture2D = null
	if path.begins_with("res://"):
		if ResourceLoader.exists(path):
			tex = load(path)
	elif FileAccess.file_exists(path):
		var img := Image.load_from_file(path)
		if img:
			tex = ImageTexture.create_from_image(img)
	_img_cache[path] = tex
	return tex


func _avatar(user: String, sz: int) -> Control:
	var hue: float = float(hash(user) % 360) / 360.0
	var p := Panel.new()
	p.custom_minimum_size = Vector2(sz, sz)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.from_hsv(hue, 0.45, 0.85)
	sb.set_corner_radius_all(sz / 2)
	sb.border_color = PG_PINK
	sb.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", sb)
	var l := _lbl(user.substr(0, 1).to_upper(), int(sz * 0.45), Color.WHITE, true)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _build_social() -> void:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_child(vb)
	# Başlık: uygulama adı, takipçi, paylaş düğmesi
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	vb.add_child(head)
	var title := _lbl("PatiGram", 30, C_INK, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_lbl("%s takipçi" % Aquarium._fmt(Game.followers), 18, C_MUTED, true))
	var info := _lbl("Paylaşmak için bir tanka/kafese bak > Fotoğraf çek ve paylaş.", 15, C_MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(info)
	# Hikâyeler: sahiplendirme parkı ve satılık bölmelerdeki hayvanlar
	var stories := HBoxContainer.new()
	stories.add_theme_constant_override("separation", 12)
	var ss := ScrollContainer.new()
	ss.custom_minimum_size.y = 96
	ss.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ss.add_child(stories)
	vb.add_child(ss)
	var pets: Array = []
	for a in Game.adoption:
		pets.append([str(a.name), str(a.kind)])
	for k in Game.kennels:
		if not k.is_empty():
			pets.append([str(k.name), str(k.kind)])
	for pt in pets:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		var ring := Panel.new()
		ring.custom_minimum_size = Vector2(64, 64)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.WHITE
		sb.set_corner_radius_all(32)
		sb.border_color = PG_PINK
		sb.set_border_width_all(3)
		ring.add_theme_stylebox_override("panel", sb)
		ring.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var tex := _pg_texture(Game.portrait(pt[1]))
		if tex:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.set_anchors_preset(Control.PRESET_FULL_RECT)
			tr.offset_left = 4; tr.offset_top = 4; tr.offset_right = -4; tr.offset_bottom = -4
			ring.add_child(tr)
		col.add_child(ring)
		var nl := _lbl(pt[0], 13, C_INK)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(nl)
		stories.add_child(col)
	# Akış
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(scroll)
	var feed := VBoxContainer.new()
	feed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feed.add_theme_constant_override("separation", 14)
	scroll.add_child(feed)
	if Game.social.is_empty():
		feed.add_child(_lbl("Henüz gönderi yok.", 18, C_MUTED))
	for i in Game.social.size():
		feed.add_child(_post_card(Game.social[i]))


func _post_card(p: Dictionary) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(C_CARD, 18, 12, C_LINE, 4.0))
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)
	var user: String = str(Game.settings.get("name", "")).to_lower().replace(" ", "") if p.get("mine", false) else str(p.user)
	top.add_child(_avatar(user, 40))
	var who := _lbl(user, 17, C_INK, true)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(who)
	var ago: int = Game.day - int(p.get("day", Game.day))
	top.add_child(_lbl("bugün" if ago <= 0 else "%d gün önce" % ago, 14, C_MUTED))
	var tex := _pg_texture(str(p.get("img", "")))
	if tex:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(0, 380)
		tr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(tr)
	# Beğeni: kalbe dokununca dolar ve sayı artar
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", 10)
	vb.add_child(acts)
	var liked: bool = p.get("liked", false)
	var hb := Button.new()
	hb.flat = true
	hb.focus_mode = Control.FOCUS_NONE
	hb.custom_minimum_size = Vector2(40, 40)
	var hi := PhoneIcon.make("heart_full" if liked else "heart", PG_PINK if liked else C_INK, 30)
	hi.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.add_child(hi)
	acts.add_child(hb)
	var ci := PhoneIcon.make("comment", C_INK, 30)
	acts.add_child(ci)
	var likes := _lbl("%d beğeni" % int(p.likes), 16, C_INK, true)
	vb.add_child(likes)
	hb.pressed.connect(func():
		var on: bool = not p.get("liked", false)
		p["liked"] = on
		p.likes = int(p.likes) + (1 if on else -1)
		hi.kind = "heart_full" if on else "heart"
		hi.color = PG_PINK if on else C_INK
		hi.queue_redraw()
		likes.text = "%d beğeni" % int(p.likes)
		var tw := hi.create_tween()
		hi.pivot_offset = hi.size * 0.5
		tw.tween_property(hi, "scale", Vector2(1.35, 1.35), 0.08)
		tw.tween_property(hi, "scale", Vector2.ONE, 0.12))
	var cap := _lbl("%s  %s" % [user, str(p.get("text", ""))], 16, C_INK)
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(cap)
	for c in p.get("comments", []):
		if c is Array and c.size() >= 2:
			var cl := _lbl("%s  %s" % [str(c[0]), str(c[1])], 15, C_MUTED)
			cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(cl)
	return card
