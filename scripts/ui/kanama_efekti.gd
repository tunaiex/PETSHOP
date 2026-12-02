class_name KanamaEfekti
extends Node3D
## Kesilen tırnaktan gerçekçi kanama:
##  1) Kesitte bir kan damlası birikir. Kalp atışıyla hafifçe atar ve büyüdükçe ağırlaşıp aşağı sarkar.
##  2) Yeterince büyüyünce kopar. Düşerken hızlandıkça uzar.
##  3) Masaya çarpınca ezilir: kenarı koyu, düzensiz bir kan lekesi ve etrafa minik sıçramalar.
##     Aynı yere düşen damlalar gölü büyütür.
##  4) Pudra basılınca damla pudrayla kaplanıp pıhtılaşır, akış durur; göl zamanla kararır.
## Kullanılan Godot sayfası: https://docs.godotengine.org/en/stable/classes/class_standardmaterial3d.html

const G := 9.8
const BEAD_MAX := 0.0017      ## kopmadan önceki damla yarıçapı (m)
const TABLE_Y := 0.0002

var cap_fn: Callable          ## () -> [kesit noktası, tırnak yönü (dışarı), sırt yönü]  (dünya)
var stopped := false
var _bead: MeshInstance3D
var _bead_r := 0.0
var _t := 0.0
var _drops: Array = []        ## {node, vel: Vector3}
var _pools: Array = []        ## {node, area, pos}
var _blood: StandardMaterial3D
var _powder: StandardMaterial3D
var _rng := RandomNumberGenerator.new()
static var _pool_tex: ImageTexture


func setup(cap: Callable) -> void:
	cap_fn = cap
	_rng.randomize()
	_blood = blood_material()
	_powder = StandardMaterial3D.new()
	_powder.albedo_color = Color(0.86, 0.76, 0.48)
	_powder.roughness = 1.0
	_bead = MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 20
	s.rings = 12
	_bead.mesh = s
	_bead.material_override = _blood
	_bead.scale = Vector3.ONE * 0.0001
	add_child(_bead)
	_bead_r = BEAD_MAX * 0.55   # ilk anda kesitte hemen bir damla belirir


static func blood_material() -> StandardMaterial3D:
	## Taze kan: koyu kırmızı, ıslak, üstünde parlak bir cila tabakası
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.30, 0.0, 0.012)
	m.roughness = 0.08
	m.metallic_specular = 0.7
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.04
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.9
	return m


func stop() -> void:
	## Pudra: damla pudrayla kaplanır, biraz küçülür, akış durur
	stopped = true
	_bead.material_override = _powder
	var tw := create_tween()
	tw.tween_property(self, "_bead_r", maxf(_bead_r, BEAD_MAX * 0.5) * 0.8, 0.4)


func _process(delta: float) -> void:
	_t += delta
	var cap: Array = cap_fn.call()
	var p: Vector3 = cap[0]
	var out: Vector3 = cap[1]
	if not stopped:
		_bead_r = minf(_bead_r + delta * 0.0011, BEAD_MAX * 1.02)
	# kalp atışı: iki vuruşlu nabız (lup-dup) ~1.6 Hz
	var ph := fmod(_t * 1.6, 1.0)
	var beat := exp(-pow((ph - 0.05) * 14.0, 2.0)) + 0.6 * exp(-pow((ph - 0.22) * 14.0, 2.0))
	var r := _bead_r * (1.0 + (0.0 if stopped else 0.07 * beat))
	var fill := clampf(_bead_r / BEAD_MAX, 0.0, 1.0)
	# damla kesitten dışarı taşar ve ağırlaştıkça aşağı sarkar
	var down := Vector3.DOWN
	_bead.global_position = p + out * r * 0.45 + down * r * (0.15 + 0.55 * fill * fill)
	_bead.global_basis = Basis.IDENTITY.scaled(Vector3(r, r * (1.0 + 0.35 * fill * fill), r))
	if not stopped and _bead_r >= BEAD_MAX:
		_detach()
	for d in _drops.duplicate():
		var n: MeshInstance3D = d.node
		d.vel += Vector3.DOWN * G * delta
		n.global_position += d.vel * delta
		var stretch := clampf(1.0 + d.vel.length() * 1.1, 1.0, 2.4)
		var rr: float = d.r
		n.global_basis = Basis.IDENTITY.scaled(Vector3(rr / sqrt(stretch), rr * stretch, rr / sqrt(stretch)))
		if n.global_position.y <= TABLE_Y + rr:
			_splat(Vector3(n.global_position.x, TABLE_Y, n.global_position.z), rr)
			n.queue_free()
			_drops.erase(d)
	# göl yavaşça kurur: koyulaşır ve matlaşır
	for pl in _pools:
		var m: StandardMaterial3D = pl.node.material_override
		var age: float = _t - float(pl.born)
		m.albedo_color = Color(0.30, 0.0, 0.012).lerp(Color(0.16, 0.01, 0.01), clampf(age / 40.0, 0.0, 1.0))
		m.roughness = lerpf(0.06, 0.35, clampf(age / 60.0, 0.0, 1.0))


func _detach() -> void:
	var d := MeshInstance3D.new()
	d.mesh = _bead.mesh
	d.material_override = _blood
	get_parent().add_child(d)
	var r := _bead_r * 0.85
	d.global_position = _bead.global_position
	d.global_basis = Basis.IDENTITY.scaled(Vector3.ONE * r)
	_drops.append({"node": d, "vel": Vector3(_rng.randf_range(-0.01, 0.01), 0.0, _rng.randf_range(-0.01, 0.01)), "r": r})
	_bead_r = BEAD_MAX * _rng.randf_range(0.35, 0.5)


func _splat(pos: Vector3, r: float) -> void:
	# aynı yere düşen damla gölü büyütür
	var vol := r * r * r * 4.2
	for pl in _pools:
		if Vector2(pl.pos.x - pos.x, pl.pos.z - pos.z).length() < float(pl.size) * 0.45 + 0.002:
			pl.area += vol / 0.0004
			var sz := sqrt(pl.area) * 1.0
			pl.size = sz
			var n: MeshInstance3D = pl.node
			var tw := n.create_tween()
			tw.tween_property(n, "scale", Vector3(sz, 1.0, sz * pl.aspect), 0.25).set_ease(Tween.EASE_OUT)
			_spray(pos, r, 2)
			return
	var quad := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	quad.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = pool_texture()
	m.albedo_color = Color(0.30, 0.0, 0.012)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic_specular = 0.8
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.03
	quad.material_override = m
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(quad)
	var area := vol / 0.0004 * 1.4
	var size := sqrt(area)
	var aspect := _rng.randf_range(0.8, 1.2)
	quad.global_position = pos + Vector3.UP * (0.00005 * (_pools.size() + 1))
	quad.rotation.y = _rng.randf() * TAU
	quad.scale = Vector3(size * 0.3, 1.0, size * 0.3 * aspect)
	quad.create_tween().tween_property(quad, "scale", Vector3(size, 1.0, size * aspect), 0.18).set_ease(Tween.EASE_OUT)
	_pools.append({"node": quad, "area": area, "size": size, "aspect": aspect, "pos": pos, "born": _t})
	_spray(pos, r, 5)


func _spray(pos: Vector3, r: float, count: int) -> void:
	## çarpmada etrafa saçılan minik damlacıklar
	for k in count:
		var s := MeshInstance3D.new()
		s.mesh = _bead.mesh
		s.material_override = _blood
		get_parent().add_child(s)
		var a := _rng.randf() * TAU
		var dist := _rng.randf_range(0.0025, 0.007)
		var rr := r * _rng.randf_range(0.12, 0.25)
		s.global_position = pos + Vector3(cos(a), 0, sin(a)) * dist + Vector3.UP * rr * 0.2
		s.global_basis = Basis.IDENTITY.scaled(Vector3(rr * 1.4, rr * 0.35, rr * 1.4))


static func pool_texture() -> ImageTexture:
	## Düzensiz kenarlı kan lekesi: kenarda koyu pıhtı halkası, ortada parlak ince tabaka
	if _pool_tex:
		return _pool_tex
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.045
	noise.fractal_octaves = 3
	for y in n:
		for x in n:
			var v := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5) / (n * 0.5)
			var ang := v.angle()
			var edge := 0.78 + 0.16 * noise.get_noise_2d(cos(ang) * 40.0, sin(ang) * 40.0) + 0.05 * noise.get_noise_2d(x * 2.0, y * 2.0)
			var d := v.length() / edge
			var a := clampf((1.0 - d) * 9.0, 0.0, 1.0)
			var rim := clampf(1.0 - absf(d - 0.9) * 9.0, 0.0, 1.0)
			var shade := 1.0 - 0.45 * rim + 0.1 * noise.get_noise_2d(x * 3.0, y * 3.0)
			img.set_pixel(x, y, Color(shade, shade, shade, a))
	img.generate_mipmaps()
	_pool_tex = ImageTexture.create_from_image(img)
	return _pool_tex
