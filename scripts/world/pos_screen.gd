class_name PosScreen
extends SubViewport
## Kasadaki bilgisayarın ekranı (yazar kasa / POS): okutulan ürünler satır satır düşer,
## toplam, alınan para ve para üstü görünür. Bir SubViewport'a çizilir, tezgâhtaki
## monitörün ekran yüzeyine doku olarak verilir.
## Doküman: https://docs.godotengine.org/en/stable/tutorials/rendering/viewports.html

const BG := Color("0b2a6b")
const FG := Color("e8f0ff")
const DIM := Color("8fb0e8")
const ACCENT := Color("ffd76a")
const OK := Color("7ef0a6")

var _lines: VBoxContainer
var _title: Label
var _total: Label
var _info: Label
var _clock: Label
var _items: Array = []      ## [ad, fiyat]


func _init() -> void:
	size = Vector2i(520, 452)
	transparent_bg = false
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 18)
	add_child(m)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	m.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	_title = _lbl("MY LITTLE PETSHOP", 30, FG)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_clock = _lbl("", 24, DIM)
	head.add_child(_clock)
	var sep := ColorRect.new()
	sep.color = DIM
	sep.custom_minimum_size = Vector2(0, 2)
	vb.add_child(sep)
	_lines = VBoxContainer.new()
	_lines.add_theme_constant_override("separation", 2)
	_lines.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_lines)
	var sep2 := ColorRect.new()
	sep2.color = DIM
	sep2.custom_minimum_size = Vector2(0, 2)
	vb.add_child(sep2)
	_total = _lbl("", 38, ACCENT)
	vb.add_child(_total)
	_info = _lbl("", 26, FG)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_info)
	idle()


func _lbl(t: String, s: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", s)
	l.add_theme_color_override("font_color", c)
	return l


func _process(_d: float) -> void:
	if Engine.get_process_frames() % 30 == 0:
		var g := get_node_or_null("/root/Game")
		if g:
			_clock.text = str(g.clock_text())


## Boşta: karşılama
func idle() -> void:
	_items.clear()
	for c in _lines.get_children():
		c.queue_free()
	var w := _lbl("KASA HAZIR", 34, FG)
	_lines.add_child(w)
	_lines.add_child(_lbl("Müşteri sepetini bıraktığında\nürünlere dokunarak okut.", 24, DIM))
	_total.text = ""
	_info.text = ""


func begin() -> void:
	_items.clear()
	for c in _lines.get_children():
		c.queue_free()
	_total.text = "TOPLAM  0 ₺"
	_info.text = "Ürünleri okut"
	_info.add_theme_color_override("font_color", FG)


## Okutulan ürün satırı; çok satır olunca en eskiler yukarı kayar
func add_line(item_name: String, price: int) -> void:
	_items.append([item_name, price])
	var row := HBoxContainer.new()
	var n := _lbl(item_name.to_upper(), 24, FG)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.clip_text = true
	row.add_child(n)
	row.add_child(_lbl("%d ₺" % price, 24, FG))
	_lines.add_child(row)
	while _lines.get_child_count() > 8:
		_lines.get_child(0).free()
	var t := 0
	for it in _items:
		t += int(it[1])
	_total.text = "TOPLAM  %d ₺   (%d ürün)" % [t, _items.size()]


func show_payment(total: int, paid: int, card: bool) -> void:
	if card:
		_info.text = "KART İLE ÖDEME\nKartı okut: %d ₺" % total
	else:
		_info.text = "NAKİT  Alınan: %d ₺\nPara üstü: %d ₺" % [paid, paid - total]
	_info.add_theme_color_override("font_color", ACCENT)


func show_done(total: int) -> void:
	_info.text = "ÖDEME ALINDI  ✓  %d ₺\nTeşekkür ederiz!" % total
	_info.add_theme_color_override("font_color", OK)


func message(text: String) -> void:
	_info.text = text
	_info.add_theme_color_override("font_color", FG)
