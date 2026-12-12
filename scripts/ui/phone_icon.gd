class_name PhoneIcon
extends Control
## Telefon arayüzündeki küçük çizim ikonları.
## Emoji/yazı tipine güvenmeden _draw() ile çizilir, böylece her telefonda aynı görünür.
## Doküman: https://docs.godotengine.org/en/stable/tutorials/2d/custom_drawing_in_2d.html

var kind: String = "box"
var color: Color = Color.WHITE
var width: float = 2.6


static func make(k: String, c: Color, s: float = 24.0) -> PhoneIcon:
	var i := PhoneIcon.new()
	i.kind = k
	i.color = c
	i.custom_minimum_size = Vector2(s, s)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


func _draw() -> void:
	var s: float = min(size.x, size.y)
	if s < 4.0:
		return  # henüz boyutu yok: dejenere çokgen çizmeyelim
	var o := (size - Vector2(s, s)) * 0.5
	var w: float = max(1.5, width * s / 24.0)
	# Tüm çizimler 0..1 birim karede, sonra s ile ölçeklenir
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	match kind:
		"home":
			draw_polyline(PackedVector2Array([P.call(0.12, 0.5), P.call(0.5, 0.15), P.call(0.88, 0.5)]), color, w, true)
			draw_polyline(PackedVector2Array([P.call(0.22, 0.42), P.call(0.22, 0.86), P.call(0.78, 0.86), P.call(0.78, 0.42)]), color, w, true)
			draw_rect(Rect2(P.call(0.42, 0.6), Vector2(0.16, 0.26) * s), color)
		"staff":
			draw_arc(P.call(0.5, 0.32), 0.16 * s, 0, TAU, 24, color, w, true)
			draw_arc(P.call(0.5, 0.95), 0.36 * s, PI * 1.08, PI * 1.92, 24, color, w, true)
		"users":
			draw_arc(P.call(0.36, 0.34), 0.13 * s, 0, TAU, 20, color, w, true)
			draw_arc(P.call(0.36, 0.9), 0.27 * s, PI * 1.1, PI * 1.9, 20, color, w, true)
			draw_arc(P.call(0.7, 0.3), 0.11 * s, 0, TAU, 20, color, w * 0.85, true)
			draw_arc(P.call(0.72, 0.8), 0.22 * s, PI * 1.25, PI * 1.9, 20, color, w * 0.85, true)
		"wallet":
			_round_rect(Rect2(P.call(0.1, 0.25), Vector2(0.8, 0.58) * s), 0.1 * s, color, false, w)
			draw_line(P.call(0.1, 0.4), P.call(0.9, 0.4), color, w, true)
			draw_circle(P.call(0.72, 0.6), 0.06 * s, color)
		"cart":
			draw_polyline(PackedVector2Array([P.call(0.06, 0.2), P.call(0.2, 0.2), P.call(0.3, 0.66), P.call(0.8, 0.66), P.call(0.9, 0.32), P.call(0.24, 0.32)]), color, w, true)
			draw_circle(P.call(0.36, 0.82), 0.07 * s, color)
			draw_circle(P.call(0.74, 0.82), 0.07 * s, color)
		"check":
			draw_polyline(PackedVector2Array([P.call(0.2, 0.52), P.call(0.42, 0.74), P.call(0.82, 0.3)]), color, w * 1.3, true)
		"plus":
			draw_line(P.call(0.5, 0.2), P.call(0.5, 0.8), color, w * 1.2, true)
			draw_line(P.call(0.2, 0.5), P.call(0.8, 0.5), color, w * 1.2, true)
		"minus":
			draw_line(P.call(0.22, 0.5), P.call(0.78, 0.5), color, w * 1.2, true)
		"close":
			draw_line(P.call(0.25, 0.25), P.call(0.75, 0.75), color, w * 1.2, true)
			draw_line(P.call(0.75, 0.25), P.call(0.25, 0.75), color, w * 1.2, true)
		"temp":
			draw_line(P.call(0.5, 0.18), P.call(0.5, 0.62), color, w * 1.6, true)
			draw_circle(P.call(0.5, 0.74), 0.14 * s, color)
		"space":
			for i in 3:
				for j in 2:
					_round_rect(Rect2(P.call(0.12 + i * 0.27, 0.28 + j * 0.27), Vector2(0.21, 0.21) * s), 0.04 * s, color, true)
		"truck":
			_round_rect(Rect2(P.call(0.05, 0.28), Vector2(0.55, 0.4) * s), 0.05 * s, color, true)
			draw_colored_polygon(PackedVector2Array([P.call(0.62, 0.4), P.call(0.82, 0.4), P.call(0.95, 0.56), P.call(0.95, 0.68), P.call(0.62, 0.68)]), color)
			draw_circle(P.call(0.25, 0.75), 0.09 * s, color)
			draw_circle(P.call(0.78, 0.75), 0.09 * s, color)
		"warn":
			draw_colored_polygon(PackedVector2Array([P.call(0.5, 0.1), P.call(0.95, 0.88), P.call(0.05, 0.88)]), color)
			draw_line(P.call(0.5, 0.38), P.call(0.5, 0.62), Color(1, 1, 1), w, true)
			draw_circle(P.call(0.5, 0.74), 0.045 * s, Color(1, 1, 1))
		"up":
			draw_colored_polygon(PackedVector2Array([P.call(0.5, 0.2), P.call(0.85, 0.72), P.call(0.15, 0.72)]), color)
		"down":
			draw_colored_polygon(PackedVector2Array([P.call(0.5, 0.8), P.call(0.85, 0.28), P.call(0.15, 0.28)]), color)
		"lock":
			# Asma kilit: halka + gövde + anahtar deliği
			draw_arc(P.call(0.5, 0.42), 0.2 * s, PI, TAU, 16, color, w * 1.4, true)
			draw_line(P.call(0.3, 0.42), P.call(0.3, 0.5), color, w * 1.4, true)
			draw_line(P.call(0.7, 0.42), P.call(0.7, 0.5), color, w * 1.4, true)
			_round_rect(Rect2(P.call(0.2, 0.48), Vector2(0.6, 0.42) * s), 0.07 * s, color, true)
			draw_circle(P.call(0.5, 0.66), 0.06 * s, color.darkened(0.6))
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var r: float = 0.45 if i % 2 == 0 else 0.19
				var a: float = -PI / 2 + i * PI / 5
				pts.append(P.call(0.5 + cos(a) * r, 0.53 + sin(a) * r))
			draw_colored_polygon(pts, color)
		"can":
			_round_rect(Rect2(P.call(0.26, 0.14), Vector2(0.48, 0.74) * s), 0.08 * s, color, true)
			_round_rect(Rect2(P.call(0.26, 0.36), Vector2(0.48, 0.3) * s), 0.02 * s, color.lightened(0.6), true)
			_round_rect(Rect2(P.call(0.22, 0.1), Vector2(0.56, 0.08) * s), 0.03 * s, color.darkened(0.35), true)
		"bag":
			draw_colored_polygon(PackedVector2Array([P.call(0.26, 0.16), P.call(0.74, 0.16), P.call(0.8, 0.88), P.call(0.2, 0.88)]), color)
			_round_rect(Rect2(P.call(0.32, 0.42), Vector2(0.36, 0.24) * s), 0.05 * s, color.lightened(0.6), true)
			draw_line(P.call(0.26, 0.24), P.call(0.74, 0.24), color.darkened(0.35), w, true)
		"clock":
			draw_arc(P.call(0.5, 0.5), 0.38 * s, 0, TAU, 32, color, w, true)
			draw_line(P.call(0.5, 0.5), P.call(0.5, 0.26), color, w, true)
			draw_line(P.call(0.5, 0.5), P.call(0.68, 0.58), color, w, true)
		"sun":
			draw_circle(P.call(0.5, 0.5), 0.18 * s, color)
			for i in 8:
				var a: float = i * TAU / 8.0
				draw_line(P.call(0.5 + cos(a) * 0.28, 0.5 + sin(a) * 0.28), P.call(0.5 + cos(a) * 0.42, 0.5 + sin(a) * 0.42), color, w, true)
		"cloud", "rain":
			draw_circle(P.call(0.36, 0.52), 0.16 * s, color)
			draw_circle(P.call(0.56, 0.42), 0.2 * s, color)
			draw_circle(P.call(0.7, 0.56), 0.14 * s, color)
			draw_rect(Rect2(P.call(0.3, 0.52), Vector2(0.44, 0.16) * s), color)
			if kind == "rain":
				for x in [0.36, 0.52, 0.68]:
					draw_line(P.call(x, 0.76), P.call(x - 0.05, 0.92), color, w, true)
		"paw":
			draw_circle(P.call(0.5, 0.64), 0.17 * s, color)
			for c in [Vector2(0.26, 0.42), Vector2(0.42, 0.26), Vector2(0.58, 0.26), Vector2(0.74, 0.42)]:
				draw_circle(P.call(c.x, c.y), 0.08 * s, color)
		"menu":
			for y in [0.3, 0.5, 0.7]:
				draw_line(P.call(0.2, y), P.call(0.8, y), color, w * 1.2, true)
		"fast":
			draw_colored_polygon(PackedVector2Array([P.call(0.14, 0.24), P.call(0.5, 0.5), P.call(0.14, 0.76)]), color)
			draw_colored_polygon(PackedVector2Array([P.call(0.5, 0.24), P.call(0.86, 0.5), P.call(0.5, 0.76)]), color)
		"phone":
			_round_rect(Rect2(P.call(0.3, 0.1), Vector2(0.4, 0.8) * s), 0.08 * s, color, false)
			draw_line(P.call(0.44, 0.8), P.call(0.56, 0.8), color, w, true)
		"cctv":
			_round_rect(Rect2(P.call(0.12, 0.3), Vector2(0.56, 0.32) * s), 0.06 * s, color, true)
			draw_colored_polygon(PackedVector2Array([P.call(0.68, 0.38), P.call(0.9, 0.28), P.call(0.9, 0.64), P.call(0.68, 0.54)]), color)
			draw_line(P.call(0.3, 0.62), P.call(0.3, 0.86), color, w, true)
			draw_circle(P.call(0.22, 0.42), 0.05 * s, Color(1, 0.3, 0.3))
		"heart", "heart_full":
			var pts := PackedVector2Array()
			for i in 40:
				var t: float = TAU * float(i) / 40.0
				var x: float = 16.0 * pow(sin(t), 3)
				var y: float = 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
				pts.append(P.call(0.5 + x / 38.0, 0.47 - y / 38.0))
			if kind == "heart_full":
				draw_colored_polygon(pts, color)
			else:
				pts.append(pts[0])
				draw_polyline(pts, color, w, true)
		"comment":
			_round_rect(Rect2(P.call(0.14, 0.18), Vector2(0.72, 0.52) * s), 0.18 * s, color, false, w)
			draw_line(P.call(0.3, 0.68), P.call(0.22, 0.86), color, w, true)
			draw_line(P.call(0.22, 0.86), P.call(0.44, 0.7), color, w, true)
		"camera":
			_round_rect(Rect2(P.call(0.12, 0.3), Vector2(0.76, 0.52) * s), 0.08 * s, color, false, w)
			draw_arc(P.call(0.5, 0.56), 0.14 * s, 0, TAU, 24, color, w, true)
			draw_line(P.call(0.36, 0.3), P.call(0.42, 0.2), color, w, true)
			draw_line(P.call(0.42, 0.2), P.call(0.58, 0.2), color, w, true)
			draw_line(P.call(0.58, 0.2), P.call(0.64, 0.3), color, w, true)
		"info":
			draw_arc(P.call(0.5, 0.5), 0.38 * s, 0, TAU, 32, color, w, true)
			draw_line(P.call(0.5, 0.44), P.call(0.5, 0.72), color, w * 1.2, true)
			draw_circle(P.call(0.5, 0.31), 0.04 * s, color)
		"bolt":
			draw_colored_polygon(PackedVector2Array([P.call(0.56, 0.08), P.call(0.24, 0.56), P.call(0.48, 0.56), P.call(0.42, 0.92), P.call(0.76, 0.42), P.call(0.52, 0.42)]), color)
		"build":  # çekiç
			draw_line(P.call(0.3, 0.86), P.call(0.62, 0.42), color, w * 1.4, true)
			draw_colored_polygon(PackedVector2Array([P.call(0.42, 0.3), P.call(0.66, 0.12), P.call(0.9, 0.36), P.call(0.78, 0.46), P.call(0.66, 0.36), P.call(0.54, 0.46)]), color)
		"rot_l", "rot_r":
			var flip: float = -1.0 if kind == "rot_r" else 1.0
			draw_arc(P.call(0.5, 0.54), 0.3 * s, PI * (1.15 if flip > 0 else -0.15), PI * (2.35 if flip > 0 else 0.85), 28, color, w, true)
			var tip: Vector2 = P.call(0.5 - 0.3 * flip * 0.94, 0.54 - 0.3 * 0.36)
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-0.13 * flip, -0.06) * s, tip + Vector2(0.1 * flip, -0.12) * s, tip + Vector2(0.03 * flip, 0.12) * s]), color)
		"zoom_in", "zoom_out":
			draw_arc(P.call(0.42, 0.42), 0.26 * s, 0, TAU, 28, color, w, true)
			draw_line(P.call(0.61, 0.61), P.call(0.86, 0.86), color, w * 1.4, true)
			draw_line(P.call(0.3, 0.42), P.call(0.54, 0.42), color, w, true)
			if kind == "zoom_in":
				draw_line(P.call(0.42, 0.3), P.call(0.42, 0.54), color, w, true)
		"back":
			draw_polyline(PackedVector2Array([P.call(0.8, 0.2), P.call(0.8, 0.62), P.call(0.22, 0.62)]), color, w * 1.2, true)
			draw_colored_polygon(PackedVector2Array([P.call(0.1, 0.62), P.call(0.34, 0.44), P.call(0.34, 0.8)]), color)
		"trash":
			draw_line(P.call(0.2, 0.26), P.call(0.8, 0.26), color, w, true)
			draw_line(P.call(0.4, 0.26), P.call(0.42, 0.14), color, w, true)
			draw_line(P.call(0.42, 0.14), P.call(0.58, 0.14), color, w, true)
			draw_line(P.call(0.58, 0.14), P.call(0.6, 0.26), color, w, true)
			draw_polyline(PackedVector2Array([P.call(0.26, 0.32), P.call(0.32, 0.88), P.call(0.68, 0.88), P.call(0.74, 0.32)]), color, w, true)
			for x in [0.42, 0.58]:
				draw_line(P.call(x, 0.42), P.call(x, 0.78), color, w * 0.8, true)
		"move":
			draw_line(P.call(0.5, 0.12), P.call(0.5, 0.88), color, w, true)
			draw_line(P.call(0.12, 0.5), P.call(0.88, 0.5), color, w, true)
			for d in [Vector2(0, -1), Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)]:
				var t2: Vector2 = P.call(0.5 + d.x * 0.4, 0.5 + d.y * 0.4)
				var side := Vector2(-d.y, d.x)
				draw_colored_polygon(PackedVector2Array([t2 + d * 0.06 * s, t2 - d * 0.1 * s + side * 0.1 * s, t2 - d * 0.1 * s - side * 0.1 * s]), color)
		_:  # box
			_round_rect(Rect2(P.call(0.16, 0.24), Vector2(0.68, 0.6) * s), 0.06 * s, color, true)
			draw_line(P.call(0.16, 0.42), P.call(0.84, 0.42), color.darkened(0.3), w, true)
			draw_rect(Rect2(P.call(0.44, 0.24), Vector2(0.12, 0.18) * s), color.lightened(0.5))


func _round_rect(r: Rect2, rad: float, c: Color, filled: bool, w: float = 2.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	if filled:
		sb.bg_color = c
	else:
		sb.bg_color = Color(0, 0, 0, 0)
		sb.border_color = c
		sb.set_border_width_all(int(max(1.0, w)))
	draw_style_box(sb, r)
