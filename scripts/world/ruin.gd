class_name Ruin
extends Node3D
## Yeni oyunun başlangıcı: dükkân yıllardır kapalı, harap. Oyuncu önce temizler, sonra dükkânı
## adam eder (duvarları boyar, sigortayı onarıp ışıkları yakar), ancak ondan sonra açabilir.
##  - çöp yığınları, yırtık koliler, yerde toz, tavan köşelerinde örümcek ağı, duvarda rutubet lekesi
##  - duvarlar kirli sarı-gri, ışıklar loş ve titrek
## Durum Game.renovation'da (kayıtla saklanır). Görevler Goals.TUTORIAL'ın ilk üç adımı.

const PROPS := "res://assets/models/props/%s.glb"
const KIR := "res://assets/textures/kir/"
const DINGY := Color(0.56, 0.5, 0.4)
const CLEAN := Color(0.94, 0.89, 0.8)

var shop: Shop
var _nodes: Dictionary = {}       ## spot id -> Node3D
var _paint_kit: Node3D
var _fuse: Node3D
var _flicker_t: float = 0.0
var _rng := RandomNumberGenerator.new()


func setup(s: Shop) -> void:
	shop = s
	_rng.randomize()
	var r: Dictionary = Game.renovation
	for sp in r.get("spots", []):
		if not (int(sp.id) in r.get("cleaned", [])):
			_spawn_spot(sp)
	if not bool(r.get("painted", false)):
		_set_wall(DINGY)
		_set_decor(false)
		_paint_kit = _place_prop("boya_seti", Vector3(Shop.ROOM.end.x - 1.2, 0, Shop.ROOM.position.y + 1.0), -0.4)
		Interactable.create(_paint_kit, Vector3(0.9, 0.5, 0.8), Vector3(0.15, 0.25, 0), _paint_prompt, _paint)
	if not bool(r.get("lights", false)):
		_fuse = _place_prop("sigorta_kutusu", Vector3(Shop.ROOM.position.x + 0.02, 0, Shop.ROOM.position.y + 2.2), PI * 0.5)
		Interactable.create(_fuse, Vector3(0.6, 0.7, 0.4), Vector3(0, 1.5, -0.1), _fuse_prompt, _fix_lights)


func _place_prop(id: String, at: Vector3, yaw: float) -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = at
	holder.rotation.y = yaw
	if ResourceLoader.exists(PROPS % id):
		holder.add_child((load(PROPS % id) as PackedScene).instantiate())
	return holder


func _spawn_spot(sp: Dictionary) -> void:
	var at := Vector3(float(sp.x), 0.0, float(sp.z))
	var yaw: float = float(sp.get("rot", 0.0))
	var n: Node3D
	match str(sp.kind):
		"cop":
			n = _place_prop("cop_yigini", at, yaw)
			Interactable.create(n, Vector3(1.2, 0.7, 1.0), Vector3(0, 0.35, 0), func(): return "Çöpleri topla", _clean.bind(int(sp.id)))
		"koli":
			n = _place_prop("kirik_koliler", at, yaw)
			Interactable.create(n, Vector3(1.3, 0.6, 1.1), Vector3(0, 0.3, 0), func(): return "Yırtık kolileri at", _clean.bind(int(sp.id)))
		"toz":
			n = Node3D.new()
			add_child(n)
			n.global_position = at
			_decal(n, "toz", Vector2(float(sp.get("w", 1.8)), float(sp.get("l", 1.5))), yaw)
			Interactable.create(n, Vector3(1.4, 0.25, 1.2), Vector3(0, 0.12, 0), func(): return "Tozu paspasla", _clean.bind(int(sp.id)))
		"ag":
			n = Node3D.new()
			add_child(n)
			n.global_position = Vector3(float(sp.x), float(sp.get("y", 2.6)), float(sp.z))
			n.rotation.y = yaw
			var q := MeshInstance3D.new()
			var pm := QuadMesh.new()
			pm.size = Vector2(0.9, 0.9)
			q.mesh = pm
			var m := StandardMaterial3D.new()
			m.albedo_texture = load(KIR + "orumcek_agi_color.png")
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(1, 1, 1, 0.75)
			q.material_override = m
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			q.position = Vector3(0.32, -0.32, 0.32)
			q.rotation = Vector3(0, PI * 0.25, 0)     # köşede çapraz gerili
			n.add_child(q)
			Interactable.create(n, Vector3(1.0, 1.0, 1.0), Vector3(0.3, -0.3, 0.3), func(): return "Örümcek ağını süpür", _clean.bind(int(sp.id)))
		"leke":
			n = Node3D.new()
			add_child(n)
			n.global_position = Vector3(float(sp.x), float(sp.get("y", 1.6)), float(sp.z))
			var d := Decal.new()
			d.texture_albedo = load(KIR + "duvar_lekesi_color.png")
			d.size = Vector3(1.1, 0.4, 1.6)
			d.rotation = Vector3(PI * 0.5, 0, 0)       # duvara (z yönüne) yansıt
			d.upper_fade = 0.2
			d.lower_fade = 0.2
			n.add_child(d)
			Interactable.create(n, Vector3(1.2, 1.6, 0.6), Vector3(0, 0, 0.3), func(): return "Duvar lekesini sil", _clean.bind(int(sp.id)))
	if n:
		_nodes[int(sp.id)] = n


func _decal(parent: Node3D, tex: String, size: Vector2, yaw: float) -> Decal:
	var d := Decal.new()
	d.texture_albedo = load(KIR + tex + "_color.png")
	if ResourceLoader.exists(KIR + tex + "_normal.png"):
		d.texture_normal = load(KIR + tex + "_normal.png")
	d.size = Vector3(size.x, 0.3, size.y)
	d.upper_fade = 0.3
	d.lower_fade = 0.3
	parent.add_child(d)
	d.position = Vector3(0, 0.05, 0)
	d.rotation.y = yaw
	return d


func _clean(_p: Node, id: int) -> void:
	var n: Node3D = _nodes.get(id)
	if n == null:
		return
	_nodes.erase(id)
	Sfx.play3d("koli", n.global_position + Vector3(0, 0.3, 0), -10.0, _rng.randf_range(0.9, 1.2))
	_dust_puff(n.global_position + Vector3(0, 0.3, 0))
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE * 0.05, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(n.queue_free)
	Game.renovation_clean(id)


func _dust_puff(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.amount = 26
	p.one_shot = true
	p.explosiveness = 0.9
	p.lifetime = 1.2
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0, -0.4, 0)
	p.scale_amount_min = 0.06
	p.scale_amount_max = 0.16
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.68, 0.6, 0.35)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p.material_override = m
	add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(2.0).timeout.connect(p.queue_free)


func _all_clean() -> bool:
	return _nodes.is_empty()


func _paint_prompt() -> String:
	if not _all_clean():
		return "Boya seti: önce dükkânı temizle (%d kaldı)" % _nodes.size()
	return "Duvarları boya"


func _paint(_p: Node) -> void:
	if not _all_clean() or bool(Game.renovation.get("painted", false)):
		Game.notify.emit("Önce çöpleri, tozu ve örümcek ağlarını temizle.", "warn")
		return
	Sfx.play("good")
	var mat: ShaderMaterial = shop.plaster_material()
	if mat:
		var tw := create_tween()
		tw.tween_method(func(c: Color): mat.set_shader_parameter("paint", c), DINGY, CLEAN, 2.5)
	if _paint_kit:
		var kit := _paint_kit
		_paint_kit = null
		get_tree().create_timer(2.6).timeout.connect(kit.queue_free)
	get_tree().create_timer(2.6).timeout.connect(_set_decor.bind(true))
	Game.renovation_paint()


func _fuse_prompt() -> String:
	return "Sigorta kutusu: ışıkları onar"


func _fix_lights(_p: Node) -> void:
	if bool(Game.renovation.get("lights", false)):
		return
	Sfx.play("click")
	Game.renovation_lights()
	for l in shop.room_lights():
		if l.has_meta("e"):
			l.light_energy = float(l.get_meta("e"))
	Game.notify.emit("Şalter kalktı, ışıklar yandı! Dükkân aydınlandı.", "good")
	if _fuse:
		var f := _fuse
		_fuse = null
		get_tree().create_timer(1.0).timeout.connect(f.queue_free)


## Duvar süsleri (çerçeveli fotoğraflar, tabelalar) boya bitince asılır
func _set_decor(on: bool) -> void:
	var dec := shop.find_child("DuvarSusleri", true, false) as Node3D
	if dec:
		dec.visible = on


func _set_wall(c: Color) -> void:
	var mat: ShaderMaterial = shop.plaster_material()
	if mat:
		mat.set_shader_parameter("paint", c)


## Onarılmamış ışıklar: loş ve arada titrer, söner
func _process(delta: float) -> void:
	if bool(Game.renovation.get("lights", true)):
		return
	_flicker_t -= delta
	if _flicker_t > 0.0:
		return
	_flicker_t = _rng.randf_range(0.05, 0.4)
	for l in shop.room_lights():
		if not l.has_meta("e"):
			l.set_meta("e", l.light_energy)
		var base: float = float(l.get_meta("e"))
		l.light_energy = base * (0.0 if _rng.randf() < 0.12 else _rng.randf_range(0.18, 0.32))
