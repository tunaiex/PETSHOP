class_name CarPaint
extends RefCounted
## Arabaları renklendirir (shaders/car_paint.gdshader): Türkiye'deki dağılıma yakın renk paleti.

const PALETTE := [
	[Color(0.92, 0.92, 0.92), 30], [Color(0.62, 0.64, 0.66), 18], [Color(0.32, 0.33, 0.35), 12],
	[Color(0.04, 0.04, 0.05), 12], [Color(0.6, 0.05, 0.05), 8], [Color(0.06, 0.12, 0.32), 8],
	[Color(0.35, 0.05, 0.08), 5], [Color(0.85, 0.72, 0.1), 4], [Color(0.75, 0.6, 0.45), 3],
]
static var _shader: Shader


static func random_color(rng: RandomNumberGenerator) -> Color:
	var total := 0
	for p in PALETTE:
		total += int(p[1])
	var r := rng.randi_range(0, total - 1)
	for p in PALETTE:
		r -= int(p[1])
		if r < 0:
			return p[0]
	return PALETTE[0][0]


static func apply(car: Node, color: Color) -> void:
	if _shader == null:
		_shader = load("res://shaders/car_paint.gdshader")
	for mi in car.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			var src := m.get_active_material(s) as BaseMaterial3D
			if src == null or src.albedo_texture == null:
				continue
			var sm := ShaderMaterial.new()
			sm.shader = _shader
			sm.set_shader_parameter("albedo_tex", src.albedo_texture)
			sm.set_shader_parameter("paint", color)
			m.set_surface_override_material(s, sm)
