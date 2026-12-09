class_name NetPuppet
extends Node3D
## Co-op'ta başka bilgisayardaki bir karakterin (oyuncu, müşteri, çalışan) görüntüsü.
## Konum ve yön ağdan saniyede ~10 kez gelir; aradaki kareler yumuşak geçişle doldurulur.
## Animasyon adı geldiyse o oynar, gelmediyse (oyuncu) hızına göre yürür ya da bekler.

var _anim: AnimationPlayer
var _to_pos := Vector3.ZERO
var _to_yaw := 0.0
var _have := false
var _want_anim := ""
var _last_pos := Vector3.ZERO


func setup(model: String, label: String) -> void:
	if ResourceLoader.exists(model):
		var inst: Node3D = (load(model) as PackedScene).instantiate()
		inst.rotation.y = PI
		add_child(inst)
		_anim = RocketboxAnim.setup(inst, RandomNumberGenerator.new())
	MeshKit.person_shadow(self)
	var key := str(name)
	Interactable.create(self, Vector3(0.7, 1.7, 0.7), Vector3(0, 0.85, 0),
		func():
			var t: Dictionary = Net.remote_talk.get(key, {})
			if t.is_empty():
				return ""
			return ("%s: Soruyu cevapla" if str(t.kind) == "question" else "%s: başvurusuna bak") % str(t.title),
		func(_p): Net.open_talk(key))
	if label != "":
		var l := Label3D.new()
		l.text = label
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.font_size = 30
		l.pixel_size = 0.0026
		l.outline_size = 8
		l.modulate = Color(0.55, 1.0, 0.9)
		l.position = Vector3(0, 2.0, 0)
		add_child(l)


func target(pos: Vector3, yaw: float, anim: String) -> void:
	if not _have:
		global_position = pos
		rotation.y = yaw
		_last_pos = pos
		_have = true
	_to_pos = pos
	_to_yaw = yaw
	_want_anim = anim


func _process(delta: float) -> void:
	if not _have:
		return
	global_position = global_position.lerp(_to_pos, clampf(delta * 12.0, 0.0, 1.0))
	rotation.y = lerp_angle(rotation.y, _to_yaw, clampf(delta * 10.0, 0.0, 1.0))
	if _anim == null:
		return
	var a := _want_anim
	if a == "":
		var speed := (global_position - _last_pos).length() / maxf(delta, 0.0001)
		a = "walk" if speed > 0.35 else "idle"
	_last_pos = global_position
	if _anim.has_animation(a) and _anim.current_animation != a:
		_anim.play(a, 0.25)
