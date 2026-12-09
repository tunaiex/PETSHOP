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
			match str(t.kind):
				"question":
					return "%s: Soruyu cevapla" % str(t.title)
				"child":
					return "Çocuğu uyar"
			return "%s: başvurusuna bak" % str(t.title),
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


## Müşterinin sepeti ve poşeti: ev sahibindeki dünya konumlarına yerleştir (yoksa gizle)
var _crate: Node3D
var _paper: Node3D
var _crate_to = null
var _paper_to = null


var _box: Node3D
var _name_l: Label3D
var _chat_l: Label3D


## Twitch izleyici müşterinin adı ve sohbet yazısı (ev sahibinde görünenin aynısı)
func tags(nm: String, chat: String) -> void:
	if nm != "" and _name_l == null:
		_name_l = Label3D.new()
		_name_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name_l.font_size = 30
		_name_l.pixel_size = 0.0026
		_name_l.outline_size = 8
		_name_l.position = Vector3(0, 2.0, 0)
		add_child(_name_l)
	if _name_l:
		_name_l.text = nm
		_name_l.visible = nm != ""
	if chat != "" and _chat_l == null:
		_chat_l = Label3D.new()
		_chat_l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_chat_l.font_size = 26
		_chat_l.pixel_size = 0.0024
		_chat_l.outline_size = 8
		_chat_l.width = 600
		_chat_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_chat_l.position = Vector3(0, 2.15, 0)
		add_child(_chat_l)
	if _chat_l:
		_chat_l.text = chat
		_chat_l.visible = chat != ""


func props(crate_xf, paper_xf, box_xf = null) -> void:
	_crate_to = crate_xf
	_paper_to = paper_xf
	# görevlinin kucağındaki koli
	if box_xf != null and _box == null:
		_box = Node3D.new()
		_box.top_level = true
		add_child(_box)
		MeshKit.box(_box, Vector3(0.42, 0.3, 0.32), Vector3.ZERO, MeshKit.mat(Color(0.72, 0.55, 0.36), 0.85))
		MeshKit.box(_box, Vector3(0.43, 0.012, 0.06), Vector3(0, 0.151, 0), MeshKit.mat(Color(0.62, 0.5, 0.36), 0.6))
	if _box:
		_box.visible = box_xf != null
		if box_xf != null:
			_box.global_position = (box_xf as Transform3D).origin
			_box.global_rotation.y = rotation.y
	if crate_xf != null and _crate == null:
		_crate = (load("res://assets/models/props/kirmizi_sepet.glb") as PackedScene).instantiate()
		_crate.top_level = true
		add_child(_crate)
	if paper_xf != null and _paper == null:
		_paper = Node3D.new()
		_paper.top_level = true
		add_child(_paper)
		var kraft := MeshKit.mat(Color(.61, .43, .24), .93)
		for side in [-1, 1]:
			MeshKit.box(_paper, Vector3(.34, .20, .008), Vector3(0, .10, side * .10), kraft)
			MeshKit.box(_paper, Vector3(.008, .20, .20), Vector3(side * .166, .10, 0), kraft)
			for x in [-.06, .06]:
				MeshKit.box(_paper, Vector3(.009, .13, .009), Vector3(x, .265, side * .082), kraft)
			MeshKit.box(_paper, Vector3(.13, .009, .009), Vector3(0, .33, side * .082), kraft)
	if _crate:
		_crate.visible = crate_xf != null
		if crate_xf != null and _crate.global_position.distance_to((crate_xf as Transform3D).origin) > 1.5:
			_crate.global_transform = crate_xf
	if _paper:
		_paper.visible = paper_xf != null
		if paper_xf != null and _paper.global_position.distance_to((paper_xf as Transform3D).origin) > 1.5:
			_paper.global_transform = paper_xf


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
	var k := clampf(delta * 12.0, 0.0, 1.0)
	if _crate and _crate_to != null:
		_crate.global_transform = _crate.global_transform.interpolate_with(_crate_to, k)
	if _paper and _paper_to != null:
		_paper.global_transform = _paper.global_transform.interpolate_with(_paper_to, k)
	if _anim == null:
		return
	var a := _want_anim
	if a == "":
		var speed := (global_position - _last_pos).length() / maxf(delta, 0.0001)
		a = "walk" if speed > 0.35 else "idle"
	_last_pos = global_position
	if _anim.has_animation(a) and _anim.current_animation != a:
		_anim.play(a, 0.25)
