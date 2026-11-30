class_name Christmas
extends Node3D
## Yılbaşı süsleri: binanın sol önünde süslü çam ağacı, ağaçta ve vitrin camlarının üstünde
## yanıp sönen renkli ampuller. Ampuller tek bir MultiMesh (telefonda ucuz), gece daha parlak.
## Ağaç: kullanıcının yüklediği model, Blender'da seyreltildi ve süslendi
##   (tools/blender/noel_agaci_seyrelt.py, tools/blender/noel_agaci_susle.py)
## MultiMesh dokümanı: https://docs.godotengine.org/en/stable/classes/class_multimesh.html

## Kullanıcının tasarladığı ağaç (Yilbasi-Agaci_1.blend), olduğu gibi (tools/blender/yilbasi_agaci_oyun.py, FULL)
const TREE := "res://assets/models/noel/yilbasi_agaci.glb"
const TREE_ENABLED := true
const TREE_LIGHTS := "res://assets/models/noel/yilbasi_ledler.json"
## Mikro LED renk grupları (ağaç dosyasındaki malzemeler)
const LED_COLORS := {"bal": Color(1.0, 0.55, 0.18), "buzlu beyaz": Color(0.82, 0.9, 1.0), "şampanya": Color(1.0, 0.86, 0.62)}
const TREE_POS := Vector3(-5.5, 0.07, 6.5)     ## sol ön kaldırım
const FRONT_Z := 4.92                          ## vitrin camının dış yüzü
const STRAND_Y := 1.9
const AWNING_Y := 1.93                         ## tente saçağının alt kenarı
const AWNING_Z := 5.86

const BULB_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled;
// Her ampulün kendi rengi (COLOR) ve kendi yanıp sönme fazı (INSTANCE_CUSTOM.x)
uniform float night = 0.0;
varying vec4 v_col;
varying float v_phase;
void vertex() {
	v_col = COLOR;
	v_phase = INSTANCE_CUSTOM.x;
}
void fragment() {
	// Yanıp sönme: yavaş nefes (yan-sön) + rastgele kısa sönmeler (flicker) + ara sıra kıvılcım
	float speed = 0.35 + fract(v_phase * 13.7) * 0.6;
	float breathe = 0.5 + 0.5 * sin(TIME * speed * 6.283 + v_phase * 40.0);
	float h = fract(sin(floor(TIME * 4.0 + v_phase * 97.0) * 12.9898 + v_phase * 78.233) * 43758.5453);
	float blink = step(0.1, h);
	float spark = step(0.985, h) * 0.8;
	float tw = (0.2 + 0.8 * breathe) * blink + spark;
	// Gündüz de renkli ampul gibi görünsün (kararmasın); gece parlak yanıp söner
	float glow = mix(1.25 + 0.5 * tw, 0.4 + 3.0 * tw, night);
	ALBEDO = v_col.rgb * glow;
}
"""

const COLORS := [Color(1.0, 0.25, 0.2), Color(1.0, 0.78, 0.3), Color(0.3, 0.9, 0.4), Color(0.35, 0.55, 1.0), Color(1.0, 0.45, 0.85), Color(1.0, 0.95, 0.85)]

var _mat: ShaderMaterial
var _lights: Array = []    ## OmniLight3D (gece yanar)


func build() -> void:
	_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = BULB_SHADER
	_mat.shader = sh
	var points: Array = []       ## [konum (dünya), renk]
	# Ağaç
	# Ağaç (TREE_ENABLED = false yapınca kaldırılır)
	if TREE_ENABLED and ResourceLoader.exists(TREE):
		var t: Node3D = (load(TREE) as PackedScene).instantiate()
		t.position = TREE_POS
		t.rotation.y = 0.4
		add_child(t)
		# Ağaç tam kalitede (kullanıcının isteği); telefon için gölgesi sadece "Yüksek" kalitede,
		# düşük kalitede uzaktan (dükkânın arka tarafından) çizilmez
		GameSettings.load_settings()
		for mi in t.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if GameSettings.quality >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if GameSettings.quality == 0:
				g.visibility_range_end = 16.0
				g.visibility_range_end_margin = 2.0
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.8
		cyl.height = 2.0
		cs.shape = cyl
		sb.add_child(cs)
		sb.position = TREE_POS + Vector3(0, 1.0, 0)
		add_child(sb)
		if FileAccess.file_exists(TREE_LIGHTS):
			var arr: Array = JSON.parse_string(FileAccess.get_file_as_string(TREE_LIGHTS))
			var basis := Basis(Vector3.UP, 0.4)
			var i := 0
			for p in arr:
				var col: Color = LED_COLORS.get(str(p[3]), COLORS[i % COLORS.size()]) if p.size() > 3 else COLORS[i % COLORS.size()]
				points.append([TREE_POS + basis * Vector3(p[0], p[1], p[2]), col])
				i += 1
		var tl := OmniLight3D.new()
		tl.light_color = Color(1.0, 0.75, 0.5)
		tl.omni_range = 4.0
		tl.light_energy = 0.0
		tl.position = TREE_POS + Vector3(0, 1.4, 0.6)
		add_child(tl)
		_lights.append(tl)
	# Tente saçağı boyunca sarkan ampul dizisi (sokaktan görünür) ve vitrin camlarının
	# kenarlarından sarkan dikey diziler (camları çerçeveler)
	var x := -7.1
	var ci := 0
	while x < 7.1:
		var x1: float = min(x + 2.4, 7.1)
		var n := int((x1 - x) / 0.11)
		for k in n + 1:
			var u := float(k) / float(n)
			var sag := 4.0 * u * (1.0 - u) * 0.14
			points.append([Vector3(lerp(x, x1, u), AWNING_Y - sag, AWNING_Z), COLORS[ci % COLORS.size()]])
			ci += 1
		x = x1
	for vx in [-7.0, -4.8, -2.4, 0.0, 2.4, 4.8, 7.0]:
		var y := 1.85
		while y > 0.45:
			points.append([Vector3(vx, y, FRONT_Z), COLORS[ci % COLORS.size()]])
			ci += 1
			y -= 0.12
	for px in [-4.0, 4.4]:
		var wl := OmniLight3D.new()
		wl.light_color = Color(1.0, 0.7, 0.6)
		wl.omni_range = 3.5
		wl.light_energy = 0.0
		wl.position = Vector3(px, STRAND_Y - 0.2, FRONT_Z + 0.4)
		add_child(wl)
		_lights.append(wl)
	# Tek MultiMesh: bütün ampuller
	var bulb := SphereMesh.new()
	bulb.radius = 0.022
	bulb.height = 0.05
	bulb.radial_segments = 8
	bulb.rings = 4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = bulb
	mm.instance_count = points.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1225
	for i in points.size():
		mm.set_instance_transform(i, Transform3D(Basis(), points[i][0]))
		mm.set_instance_color(i, points[i][1])
		mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	Game.time_changed.connect(func(_m): _update())
	_update()


func _update() -> void:
	var night: float = smoothstep(16.5 * 60.0, 19.0 * 60.0, Game.minute)
	_mat.set_shader_parameter("night", night)
	for l in _lights:
		(l as OmniLight3D).light_energy = 1.2 * night
