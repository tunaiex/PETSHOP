class_name AdoptionPen
extends Node3D
## Dükkânın önündeki sahiplendirme köşesi: tel örgü oyun parkı, içinde yuva bekleyen 3 hayvan.
##
## - Hayvanların verisi Game.adoption'da (isim, yaş, bakım). Bu düğüm sadece görüntü ve davranış.
## - Oyuncu parka bakıp etkileşince bütün hayvanları besler ve sever (günde bir, hayvan başı küçük ücret).
## - Dükkân açıkken arada kaldırımdan bir müşteri gelir, bir hayvanı beğenir.
##   Oyuncu onunla konuşup onaylarsa hayvanı sahiplenir, ücreti öder ve birlikte giderler.
## - Bakımlı hayvanlar daha çabuk yuva bulur ve ücretleri daha yüksektir.
##
## Modeller: assets/models/props/oyun_parki.glb ve pet_minder.glb (Blender, tools/blender/oyun_parki.py)

const PARK_MODEL := "res://assets/models/props/oyun_parki.glb"
const BED_MODEL := "res://assets/models/props/pet_minder.glb"
const RADIUS := 1.24          ## parkın dış yarıçapı (sekizgen köşeleri)
const INNER := 0.78           ## hayvanların dolaştığı iç yarıçap
const HEIGHT := 0.9
## Hayvan türü -> model, baş yönü, uzunluk (m), yürüme, bekleme, ara sıra oynanan animasyonlar
const PETS := {
	"kopek": {"model": "res://assets/models/animals/kopek_melez.glb", "fwd": Vector3(1, 0, 0), "length": 0.9, "scale": 0.45, "offset": Vector2(0.027, -0.007),
		"walk": "Take 001", "idle": "", "extra": []},
	"yavru": {"model": "res://assets/models/animals/labrador.glb", "fwd": Vector3(0, 0, 1), "length": 0.55, "scale": 0.28, "offset": Vector2(0.001, -0.036),
		"walk": "Walk", "idle": "Idle", "extra": ["Sit_Idle", "Lie_Idle", "Sniff"], "tricks": ["Play_Bow", "Bark", "Shake"]},
	"kedi": {"model": "res://assets/models/animals/kedi_sfenks.glb", "fwd": Vector3(0, 0, 1), "length": 0.5, "scale": 0.52, "offset": Vector2(0.0, 0.014),
		"walk": "Cat_Walk", "idle": "Cat_Idle", "extra": ["Cat_Lick_Paw"], "chase": "Cat_Trot", "pounce": "Cat_Leap_Jump"},
	# Satılık bölme hayvanları (pet_kennels.gd)
	"alman_kurdu": {"model": "res://assets/models/animals/kopek_alman_kurdu.glb", "fwd": Vector3(0, 0, 1), "length": 0.95, "scale": 0.84, "offset": Vector2(0.0, -0.153),
		"walk": "Walk", "idle": "Idle", "extra": ["Play"], "sound": "kopek_buyuk_havlama", "chase": "Run", "zoom": "Run"},
	"shiba": {"model": "res://assets/models/animals/kopek_shiba.glb", "fwd": Vector3(0, 0, 1), "length": 0.62, "scale": 0.77, "offset": Vector2(-0.008, 0.127),
		"walk": "", "idle": "standing_skeletal_3", "extra": ["sitting_skeletal_3", "shake_skeletal_3", "rollover_skeletal_3"], "static": true, "gait": "trot", "tricks": ["play_dead_skeletal_3", "rollover_skeletal_3"], "sound": "kopek_kucuk_havlama"},
	"labrador": {"model": "res://assets/models/animals/labrador.glb", "fwd": Vector3(0, 0, 1), "length": 0.62, "scale": 0.32, "offset": Vector2(0.001, -0.036),
		"walk": "Walk", "idle": "Idle", "extra": ["Sit_Idle", "Lie_Idle", "Sniff"], "tricks": ["Play_Bow", "Bark", "Shake"], "sound": "yavru_havlama"},
	# Köpekler2 paketi: iskelet ve animasyonlar Blender'da (tools/blender/kopek_rig.py),
	# boylar müşterilere göre (yetişkin insan ~1,7 m)
	"corgi": {"model": "res://assets/models/animals/kopek_corgi.glb", "fwd": Vector3(0, 0, 1), "length": 0.66,
		"walk": "Walk", "idle": "Idle", "extra": ["Sniff"], "tricks": ["Happy"], "chase": "Walk", "sound": "kopek_kucuk_havlama"},
	"bulldog": {"model": "res://assets/models/animals/kopek_bulldog.glb", "fwd": Vector3(0, 0, 1), "length": 0.5,
		"walk": "Walk", "idle": "Idle", "extra": ["Sniff"], "tricks": ["Happy"], "chase": "Walk", "sound": "yavru_havlama"},
	"doberman": {"model": "res://assets/models/animals/kopek_doberman.glb", "fwd": Vector3(0, 0, 1), "length": 0.78,
		"walk": "Walk", "idle": "Idle", "extra": ["Sniff"], "tricks": ["Happy"], "chase": "Walk", "sound": "kopek_buyuk_havlama"},
	"chihuahua": {"model": "res://assets/models/animals/kopek_chihuahua.glb", "fwd": Vector3(0, 0, 1), "length": 0.32,
		"walk": "Walk", "idle": "Idle", "extra": ["Sniff"], "tricks": ["Happy"], "chase": "Walk", "sound": "kopek_kucuk_havlama"},
	"munchkin": {"model": "res://assets/models/animals/kedi_munchkin.glb", "fwd": Vector3(0, 0, 1), "length": 0.48, "scale": 0.6, "offset": Vector2(-0.002, -0.093),
		"walk": "", "idle": "", "extra": [], "static": true, "gait": "waddle", "sound": "kedi_miyav"},
	"sfenks": {"model": "res://assets/models/animals/kedi_sfenks.glb", "fwd": Vector3(0, 0, 1), "length": 0.55, "scale": 0.56, "offset": Vector2(0.0, 0.014),
		"walk": "Cat_Walk", "idle": "Cat_Idle", "extra": ["Cat_Lick_Paw"], "chase": "Cat_Trot", "pounce": "Cat_Leap_Jump", "sound": "kedi_miyav"},
}

var shop: Shop
var _pets: Dictionary = {}       ## uid -> PenPet
var _yarn: PetToy
var _ball: PetToy
var _adopter: Adopter
var _adopter_timer: float = 25.0
var _rng := RandomNumberGenerator.new()


func setup(s: Shop) -> void:
	shop = s
	_rng.randomize()
	if ResourceLoader.exists(PARK_MODEL):
		var m: Node3D = (load(PARK_MODEL) as PackedScene).instantiate()
		add_child(m)
		for c in m.find_children("*", "MeshInstance3D", true, false):
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_build_walls()
	_build_props()
	_build_sign()
	_yarn = PetToy.new()
	add_child(_yarn)
	_yarn.setup(true, Vector3(0, 0.013, 0), INNER + 0.25, _rng)
	_ball = PetToy.new()
	add_child(_ball)
	_ball.setup(false, Vector3(0, 0.013, 0), INNER + 0.25, _rng)
	# Parkın tamamı tek etkileşim alanı (tellerin önünde, ışın önce buna çarpsın)
	Interactable.create(self, Vector3(RADIUS * 2.1, HEIGHT + 0.15, RADIUS * 2.1), Vector3(0, (HEIGHT + 0.15) * 0.5, 0), _prompt, _care_all)
	Game.adoption_changed.connect(sync)
	sync()


## 8 tel panel: yürünmez duvar (navigasyon bunların etrafından dolaşır)
func _build_walls() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var w: float = 2.0 * RADIUS * sin(PI / 8.0)
	var apo: float = RADIUS * cos(PI / 8.0)
	for i in 8:
		var a: float = TAU * float(i) / 8.0
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(w + 0.04, HEIGHT, 0.06)
		cs.shape = sh
		cs.position = Vector3(sin(a) * apo, HEIGHT * 0.5, cos(a) * apo)
		cs.rotation.y = a
		body.add_child(cs)


## Minder, mama ve su kabı, oyuncak (oyundaki aksesuar modelleri)
func _build_props() -> void:
	if ResourceLoader.exists(BED_MODEL):
		var bed: Node3D = (load(BED_MODEL) as PackedScene).instantiate()
		bed.position = Vector3(-0.45, 0.013, -0.42)
		add_child(bed)
	var items := [["bowl_food", Vector3(0.5, 0.013, -0.5), 0.07], ["bowl_water", Vector3(0.68, 0.013, -0.22), 0.07],
		["toy_busybuddy", Vector3(0.15, 0.013, 0.45), 0.08]]
	for it in items:
		var n: Node3D = ProductDB.instance_path("pet_aksesuar", it[0], it[2])
		if n:
			n.position = it[1]
			add_child(n)


func _build_sign() -> void:
	var lbl := Label3D.new()
	lbl.text = "SAHİPLENDİRME KÖŞESİ"
	lbl.font_size = 64
	lbl.pixel_size = 0.00075
	lbl.modulate = Color(0.98, 0.95, 0.88)
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.18, 0.1, 0.04)
	# Tahtanın ön yüzüne yapışık (tahta: merkez z 1.207, kalınlık 2,5 cm, y 0.96-1.16)
	lbl.position = Vector3(0, HEIGHT + 0.19, 1.196)
	lbl.double_sided = false
	add_child(lbl)
	var sub := Label3D.new()
	sub.text = "Yuva arıyoruz"
	sub.font_size = 44
	sub.pixel_size = 0.00075
	sub.modulate = Color(1.0, 0.82, 0.55)
	sub.outline_size = 6
	sub.outline_modulate = Color(0.18, 0.1, 0.04)
	sub.position = lbl.position + Vector3(0, -0.06, 0)
	sub.double_sided = false
	add_child(sub)


## Game.adoption ile parktaki hayvanları eşitle
func sync() -> void:
	var want := {}
	for a in Game.adoption:
		want[int(a.uid)] = a
	for uid in _pets.keys():
		var p: PenPet = _pets[uid]
		if not want.has(uid) and not p.leaving:
			p.queue_free()
			_pets.erase(uid)
	for uid in want:
		if not _pets.has(uid):
			var p := PenPet.new()
			add_child(p)
			p.setup(self, want[uid])
			_pets[uid] = p
		_pets[uid].data = want[uid]
		_pets[uid].toy = _yarn if str(want[uid].kind) == "kedi" else _ball


func _prompt() -> String:
	if Game.adoption.is_empty():
		return "Sahiplendirme köşesi: şu an yuva bekleyen yok"
	var hungry: Array = Game.adoption.filter(func(a): return int(a.cared_day) != Game.day)
	var names: String = ", ".join(PackedStringArray(Game.adoption.map(func(a): return "%s (%s, bakım %%%d)" % [a.name, a.age, int(a.care)])))
	if hungry.is_empty():
		return "%s · Bugün beslendiler" % names
	return "%s · Besle ve sev (%d ₺)" % [names, hungry.size() * Game.ADOPT_CARE_COST]


func _care_all(_p: Node) -> void:
	var any := false
	for a in Game.adoption.duplicate():
		if int(a.cared_day) != Game.day:
			any = Game.care_adoption(int(a.uid)) or any
	if any:
		Sfx.play("good")
		for uid in _pets:
			(_pets[uid] as PenPet).cheer()


# ------------------------------------------------------------------ Sahiplenmeye gelen müşteri

func _process(delta: float) -> void:
	if shop == null or Game.phase != "open" or Game.adoption.is_empty():
		return
	if _adopter and is_instance_valid(_adopter):
		return
	_adopter_timer -= delta * clamp(Game.time_scale, 1.0, 3.0)
	if _adopter_timer > 0.0:
		return
	# Bakım ortalaması yüksekse daha sık gelirler (kabaca 1,5 - 4 dakikada bir)
	var care: float = 0.0
	for a in Game.adoption:
		care += float(a.care)
	care /= Game.adoption.size()
	_adopter_timer = _rng.randf_range(90.0, 240.0) * (1.4 - care / 100.0 * 0.7)
	_spawn_adopter()


func _spawn_adopter() -> void:
	# En bakımlı hayvanı seçme şansı daha yüksek
	var pick: Dictionary = Game.adoption[0]
	var best: float = -1.0
	for a in Game.adoption:
		var score: float = float(a.care) + _rng.randf_range(0.0, 60.0)
		if score > best:
			best = score
			pick = a
	_adopter = Adopter.new()
	get_parent().add_child(_adopter)
	var from_right: bool = _rng.randf() < 0.5
	var street_z: float = position.z + RADIUS + 0.55
	_adopter.position = Vector3(position.x + (7.0 if from_right else -7.0), 0, street_z)
	_adopter.setup(self, int(pick.uid), Vector3(position.x, 0, street_z), from_right, _rng)


func pet_node(uid: int) -> PenPet:
	return _pets.get(uid, null)


## Sahiplenilen hayvan parktan çıkıp yeni sahibinin peşinden gider
func release_pet(uid: int, owner_node: Node3D) -> void:
	var p: PenPet = _pets.get(uid, null)
	if p == null:
		return
	_pets.erase(uid)
	p.leaving = true
	var gp: Vector3 = p.global_position
	remove_child(p)
	owner_node.get_parent().add_child(p)
	p.global_position = gp
	p.follow(owner_node)


# ================================================================== Parktaki hayvan
class PenPet:
	extends Node3D
	var data: Dictionary
	var pen: Node
	var radius: float = AdoptionPen.INNER
	var center := Vector3.ZERO      ## dolaştığı alanın merkezi (ebeveyne göre)
	var toy: PetToy                 ## oynadığı oyuncak (yumak / top), aynı ebeveynde
	var _kicks: int = 0
	var _holder: Node3D
	var _t: float = 0.0
	var leaving: bool = false
	var _cfg: Dictionary
	var _ap: AnimationPlayer
	var _target: Vector3
	var _timer: float = 0.0
	var _state: String = "idle"
	var _follow: Node3D
	var _rng := RandomNumberGenerator.new()
	var _speed: float = 0.35
	var _tag: Label3D
	var _rig: PetRig
	var _visitor: Node3D            ## bölmeye bakan müşteri (birkaç saniye ona bakar)
	var _visitor_t: float = 0.0
	var _excite_boost: float = 0.0
	var _gait_t: float = 0.0
	var _moving: bool = false
	var _hop: float = -1.0          ## prosedürel zıplama (0..1), -1: yok
	var _zoom_left: int = 0

	func setup(p: Node, d: Dictionary, r: float = AdoptionPen.INNER) -> void:
		pen = p
		data = d
		radius = r
		_rng.seed = int(d.uid) * 3571 + Time.get_ticks_msec()
		_cfg = AdoptionPen.PETS[d.kind]
		var m: Node3D = (load(_cfg.model) as PackedScene).instantiate()
		AnimalLook.apply(m, _cfg.model)
		var holder := Node3D.new()
		var fwd: Vector3 = _cfg.fwd
		# Başı -Z'ye (bu düğümün ileri yönü) çevir
		if fwd.is_equal_approx(Vector3(0, 0, 1)):
			holder.rotation.y = PI
		elif fwd.is_equal_approx(Vector3(1, 0, 0)):
			holder.rotation.y = PI * 0.5
		elif fwd.is_equal_approx(Vector3(-1, 0, 0)):
			holder.rotation.y = -PI * 0.5
		if _cfg.has("scale"):
			# Ölçek Blender'da ölçülen gerçek boydan (tools: hayvan boyları): köpek ve kedi doğru oranda
			var k0: float = float(_cfg.scale)
			var off: Vector2 = _cfg.get("offset", Vector2.ZERO)
			m.scale = Vector3.ONE * k0
			m.position = -Vector3(off.x, 0, off.y) * k0
			holder.add_child(m)
			add_child(holder)
			_holder = holder
			_finish_setup(m)
			return
		var box: AABB = MeshKit.model_aabb(m)
		# Deri giydirilmiş modelde mesh kutusu yanıltabilir: iskeletin dinlenme pozundan ölç
		for skn in m.find_children("*", "Skeleton3D", true, false):
			var sk: Skeleton3D = skn
			var sxf := Transform3D.IDENTITY
			var q: Node = sk
			while q != m and q != null:
				sxf = (q as Node3D).transform * sxf
				q = q.get_parent()
			var bb := AABB(sxf * sk.get_bone_global_rest(0).origin, Vector3.ZERO)
			for bi in sk.get_bone_count():
				bb = bb.expand(sxf * sk.get_bone_global_rest(bi).origin)
			var ratio: float = bb.size.length() / max(box.size.length(), 0.0001)
			if ratio > 3.0 or ratio < 0.33:
				box = bb.grow(bb.size.length() * 0.06)
			break
		var along: float = abs(box.size.dot(fwd.abs()))
		var k: float = float(_cfg.length) / max(along, 0.001)
		m.scale = Vector3.ONE * k
		m.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k
		holder.add_child(m)
		add_child(holder)
		_holder = holder
		_finish_setup(m)

	func _finish_setup(m: Node3D) -> void:
		# Temas gölgesi: hayvan zeminde süzülüyor gibi durmasın
		var ln: float = float(_cfg.length)
		MeshKit.blob_shadow(self, Vector2(ln * 0.5, ln * 0.95), 0.5, 0.7)
		MeshKit.blob_shadow(self, Vector2(ln * 0.32, ln * 0.7), 0.35, 0.3)
		for c in m.find_children("*", "MeshInstance3D", true, false):
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for a in m.find_children("*", "AnimationPlayer", true, false):
			_ap = a
			break
		if _ap:
			for n in [_cfg.walk, _cfg.idle] + Array(_cfg.extra):
				if n != "" and _ap.has_animation(n):
					_ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_speed = 0.3 + float(_cfg.length) * 0.35
		if _cfg.has("gait"):
			_speed *= 0.55
		if _cfg.get("static", false) and _ap and _cfg.idle == "":
			_ap.stop()   # anlamsız tek kayıt: duruş bozulmasın, nefes prosedürel
			_ap = null
		_rig = PetRig.attach(m, _is_cat(), self)
		position = _random_spot()
		rotation.y = _rng.randf() * TAU
		_set_idle()
		MeshKit.blob_shadow(self, Vector2(float(_cfg.length) * 0.45, float(_cfg.length)), 0.35)
		_tag = Label3D.new()
		_tag.visible = false
		_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_tag.font_size = 40
		_tag.pixel_size = 0.0018
		_tag.outline_size = 10
		_tag.outline_modulate = Color(0.05, 0.05, 0.06)
		_tag.position = Vector3(0, float(_cfg.length) * 0.75 + 0.12, 0)
		add_child(_tag)
		_update_tag()

	func _is_cat() -> bool:
		var k := str(data.kind)
		return k in ["kedi", "sfenks", "munchkin"]

	## Kendi başına yürüyebilir mi (iskelet yürüyüşü ya da prosedürel adım)
	func _mobile() -> bool:
		return not _cfg.get("static", false) or _cfg.has("gait")

	## Türe özgü numara: labrador selam/havlama/silkinme, shiba ölü taklidi, alman kurdu tur atar
	func _try_trick() -> bool:
		if _cfg.has("zoom") and _rng.randf() < 0.25:
			_state = "zoom"
			_zoom_left = _rng.randi_range(4, 7)
			_target = _zoom_point()
			_play(_cfg.zoom)
			_excite_boost = 1.0
			return true
		var tricks: Array = _cfg.get("tricks", [])
		if tricks.is_empty() or _rng.randf() > 0.3:
			return false
		var n: String = tricks[_rng.randi_range(0, tricks.size() - 1)]
		if _ap == null or not _ap.has_animation(n):
			return false
		_ap.get_animation(n).loop_mode = Animation.LOOP_NONE
		_ap.play(n, 0.25)
		_state = "trick"
		_timer = _ap.get_animation(n).length + 0.3
		_excite_boost = 0.8
		if n == "Bark":
			Sfx.play3d(_cfg.get("sound", "kopek_havlama"), global_position + Vector3(0, 0.3, 0), -12.0, _rng.randf_range(1.0, 1.1))
		return true

	func _zoom_point() -> Vector3:
		var a: float = atan2(position.z - center.z, position.x - center.x) + 1.3
		return center + Vector3(cos(a), 0, sin(a)) * radius * 0.75

	func _update_tag() -> void:
		if _tag:
			_tag.text = "%s · %s" % [data.name, data.age]
			_tag.modulate = Color(1, 1, 1) if float(data.care) >= 50.0 else Color(1.0, 0.75, 0.6)

	func _random_spot() -> Vector3:
		var a: float = _rng.randf() * TAU
		var r: float = sqrt(_rng.randf()) * radius
		return center + Vector3(cos(a) * r, 0, sin(a) * r)

	func _play(n: String, blend: float = 0.25) -> void:
		if _ap == null:
			return
		if n == "":
			# Bekleme animasyonu olmayan modelde (tek yürüyüş kaydı) yerinde dur
			_ap.pause()
			return
		if _ap.has_animation(n):
			if _ap.current_animation != n or not _ap.is_playing():
				_ap.play(n, blend)

	func _set_idle() -> void:
		_state = "idle"
		_timer = _rng.randf_range(2.0, 7.0)
		var extra: Array = _cfg.extra
		if not extra.is_empty() and _rng.randf() < 0.35:
			_play(extra[_rng.randi_range(0, extra.size() - 1)])
			_timer += 4.0
		else:
			_play(_cfg.idle)

	var _sound_timer: float = 0.0

	## Türüne göre rastgele bir ses (havlama, kaşınma, hapşırma, esneme, oyuncak...)
	const SOUNDS := {
		"kopek": [["kopek_havlama", -12.0], ["kopek_kasinma", -14.0], ["kopek_hapsirma", -14.0], ["kopek_esneme", -14.0],
			["kopek_oyuncak", -16.0]],
		"yavru": [["yavru_havlama", -12.0], ["kopek_sizlanma", -14.0], ["kopek_oyuncak", -16.0], ["kopek_esneme", -14.0], ["kopek_hapsirma", -14.0]],
		"kedi": [["kedi_miyav", -10.0], ["kedi_miyav", -10.0], ["kedi_mirlama", -14.0], ["kedi_tislama", -16.0]],
	}

	func _random_sound() -> void:
		if _cfg.has("sound") and _rng.randf() < 0.6:
			Sfx.play3d(_cfg.sound, global_position + Vector3(0, 0.3, 0), -18.0, _rng.randf_range(0.95, 1.08))
			return
		var list: Array = SOUNDS.get(str(data.kind), SOUNDS.kedi if not bool(Game.KENNEL_KINDS.get(str(data.kind), {}).get("dog", true)) else SOUNDS.kopek)
		if list.is_empty():
			return
		var s: Array = list[_rng.randi_range(0, list.size() - 1)]
		Sfx.play3d(s[0], global_position + Vector3(0, 0.3, 0), s[1], _rng.randf_range(0.95, 1.08))

	## Bölmeye bir müşteri bakınca: sevinir (kuyruk + numara), müşteriye döner
	func greet_visitor(who: Node3D = null) -> void:
		_excite_boost = 1.0
		if who:
			_visitor = who
			_visitor_t = 4.0
		if _state in ["trick", "zoom"] or _ap == null:
			return
		var tricks: Array = _cfg.get("tricks", [])
		if tricks.is_empty():
			return
		var n: String = tricks[_rng.randi_range(0, tricks.size() - 1)]
		if not _ap.has_animation(n):
			return
		_ap.get_animation(n).loop_mode = Animation.LOOP_NONE
		_ap.play(n, 0.25)
		_state = "trick"
		_timer = _ap.get_animation(n).length + 0.3

	func cheer() -> void:
		# Mama kabına koşar: önce yer, sonra su içer
		var kedi: bool = str(data.kind) == "kedi"
		Sfx.play3d("kedi_mirlama" if kedi else "kopek_mama", global_position + Vector3(0, 0.3, 0), -8.0)
		if not kedi:
			var wr: WeakRef = weakref(self)
			get_tree().create_timer(7.5).timeout.connect(func():
				var me := wr.get_ref() as Node3D
				if me:
					Sfx.play3d("kopek_su", me.global_position + Vector3(0, 0.3, 0), -10.0))
		_update_tag()
		_excite_boost = 1.0
		if not _mobile():
			var extra: Array = _cfg.extra
			if not extra.is_empty():
				_play(extra[0])
			return
		_state = "walk"
		_target = center + Vector3(_rng.randf_range(-0.3, 0.3) * radius, 0, radius * 0.8)  # öne, oyuncuya doğru koşar
		_play(_cfg.walk)

	func follow(n: Node3D) -> void:
		_follow = n
		_state = "follow"
		if _tag:
			_tag.queue_free()
			_tag = null

	func _process(delta: float) -> void:
		var dt: float = delta * clamp(Game.time_scale, 1.0, 3.0)
		_sound_timer -= delta
		if _sound_timer <= 0.0:
			if _sound_timer > -1.0 and _state != "follow":
				_random_sound()
			_sound_timer = _rng.randf_range(25.0, 70.0)
		if _state == "follow":
			if not is_instance_valid(_follow):
				queue_free()
				return
			var behind: Vector3 = _follow.global_position + _follow.global_transform.basis.z * 0.7
			_move_to(behind, dt, 1.25, 0.25)
			return
		_t += delta
		_excite_boost = max(0.0, _excite_boost - delta * 0.15)
		if _rig:
			var cam := get_viewport().get_camera_3d()
			_visitor_t -= delta
			_rig.look_target = _visitor if (_visitor_t > 0.0 and is_instance_valid(_visitor)) else cam
			var near: float = 0.0
			if cam and cam.global_position.distance_to(global_position) < 2.5:
				near = 0.45
			_rig.excite = clamp(max(_excite_boost, near) + (0.5 if _state in ["play", "follow", "zoom"] else 0.0), 0.0, 1.0)
		if _holder:
			_gait(delta)
		if _ap == null and _holder:
			# Animasyonsuz model: hafif nefes alma
			_holder.scale = Vector3(1.0, 1.0 + 0.018 * sin(_t * 2.4), 1.0)
		if _state == "trick":
			_timer -= dt
			if _timer <= 0.0:
				_set_idle()
			return
		if _state == "zoom":
			if _move_to(_target, dt, _speed * 3.2, 0.12):
				_zoom_left -= 1
				if _zoom_left <= 0:
					Sfx.play3d("kopek_nefes", global_position + Vector3(0, 0.3, 0), -20.0)
					_set_idle()
				else:
					_target = _zoom_point()
			return
		if _state == "idle":
			_timer -= dt
			if _timer <= 0.0:
				if _try_trick():
					return
				if not _mobile():
					# Dolaşmayan model: yerinde döner, başka bir poz alır
					_timer = _rng.randf_range(3.0, 8.0)
					rotation.y += _rng.randf_range(-0.9, 0.9)
					var extra: Array = _cfg.extra
					if not extra.is_empty() and _rng.randf() < 0.5:
						_play(extra[_rng.randi_range(0, extra.size() - 1)])
					else:
						_play(_cfg.idle)
					return
				# Arada bir oyuncağa koşup iter, peşinden kovalar
				if is_instance_valid(toy) and _mobile() and _rng.randf() < 0.45:
					_state = "play"
					_kicks = _rng.randi_range(2, 4)
					_play(_cfg.get("chase", _cfg.walk))
					return
				_state = "walk"
				_target = _random_spot()
				_play(_cfg.walk)
			return
		if _state == "play":
			_play_tick(dt)
			return
		if _move_to(_target, dt, _speed, 0.05):
			_set_idle()

	## Oyuncağa koş, yetişince it; birkaç kez kovaladıktan sonra dinlen
	func _play_tick(dt: float) -> void:
		if not is_instance_valid(toy) or _kicks <= 0:
			_set_idle()
			return
		var reach: float = float(_cfg.length) * 0.45 + toy.radius
		var tp: Vector3 = Vector3(toy.position.x, position.y, toy.position.z)
		if _move_to(tp, dt, _speed * 1.6, reach, _cfg.get("chase", _cfg.walk)):
			# Kedi önce sinip atlar (pounce); animasyonu yoksa prosedürel zıplar
			if _cfg.has("pounce") and _ap and _ap.has_animation(_cfg.pounce) and _rng.randf() < 0.5:
				_ap.get_animation(_cfg.pounce).loop_mode = Animation.LOOP_NONE
				_ap.play(_cfg.pounce, 0.15)
			elif _cfg.has("gait"):
				_hop = 0.0
			var dir: Vector3 = (tp - position).rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7))
			toy.kick(dir, _rng.randf_range(0.6, 1.3) * (0.8 if toy.cat else 1.1))
			_kicks -= 1
			var dog: bool = not toy.cat
			if dog and _rng.randf() < 0.3:
				Sfx.play3d("yavru_havlama" if float(_cfg.length) < 0.6 else "kopek_havlama", global_position + Vector3(0, 0.3, 0), -16.0, 1.1)

	## Hedefe yürür; vardıysa true
	## Prosedürel yürüyüş (iskelet yürüyüşü olmayan modeller): munchkin paytak paytak, shiba tırıs
	func _gait(delta: float) -> void:
		var g: String = _cfg.get("gait", "")
		var y := 0.0
		var roll := 0.0
		var pitch := 0.0
		if g != "" and _moving:
			_gait_t += delta * (16.0 if g == "waddle" else 12.0)
			if g == "waddle":
				y = abs(sin(_gait_t)) * 0.012
				roll = sin(_gait_t) * 0.09
			else:
				y = abs(sin(_gait_t)) * 0.018
				pitch = sin(_gait_t * 2.0) * 0.03
		if _hop >= 0.0:
			_hop += delta * 2.6
			if _hop >= 1.0:
				_hop = -1.0
			else:
				y += sin(_hop * PI) * 0.1
				pitch -= sin(_hop * TAU) * 0.18
		_moving = false
		var k: float = clamp(delta * 12.0, 0.0, 1.0)
		_holder.position.y = lerp(_holder.position.y, y, k)
		_holder.rotation.z = lerp(_holder.rotation.z, roll, k)
		_holder.rotation.x = lerp(_holder.rotation.x, pitch, k)

	func _move_to(target: Vector3, dt: float, spd: float, stop: float, anim: String = "") -> bool:
		var to: Vector3 = target - (global_position if _state == "follow" else position)
		to.y = 0.0
		var d: float = to.length()
		if d < stop:
			if _state == "follow":
				_play(_cfg.idle)
			return true
		var step: Vector3 = to / d * min(d, spd * dt)
		if _state == "follow":
			global_position += step
		else:
			position += step
		var want := Basis.looking_at(to / d, Vector3.UP)
		transform.basis = transform.basis.orthonormalized().slerp(want, clamp(dt * 6.0, 0.0, 1.0))
		_moving = true
		if _state == "zoom" and _cfg.has("zoom"):
			anim = _cfg.zoom
		var an: String = anim if anim != "" else _cfg.walk
		if an == "" and _cfg.has("gait"):
			an = _cfg.idle
		if _ap and _ap.has_animation(_cfg.get("pounce", "")) and _ap.current_animation == _cfg.get("pounce", "") and _ap.is_playing():
			return false
		_play(an)
		if _ap:
			_ap.speed_scale = clamp(spd / (0.3 + float(_cfg.length) * 0.35), 0.7, 2.2)
		return false


# ================================================================== Sahiplenmeye gelen müşteri
class Adopter:
	extends Node3D
	var pen: AdoptionPen
	var pet_uid: int
	var _stand: Vector3
	var _exit: Vector3
	var _state: String = "come"   ## come | wait | leave
	var _wait: float = 45.0
	var _ap: AnimationPlayer
	var _bubble: Label3D
	var _rng: RandomNumberGenerator
	var _happy: bool = false
	var _voice: String = ""
	var _ask_timer: float = 0.0

	## 27 Bu köpek kaç aylık? 28 Aşıları yapıldı mı? 29 Çok uysal görünüyor. 30 Bunu sevebilir miyim?
	## 31 Büyüyünce ne kadar olur? 32 Kediler tuvalet eğitimli mi? 33 Hangi mamayı öneriyorsunuz? 34 Tamam, onu alıyorum!
	func _say_line(n: int) -> float:
		if _voice == "":
			return 0.0
		return Sfx.voice(_voice, n, global_position + Vector3(0, 1.6, 0))

	func _ask() -> void:
		var pet: Dictionary = _pet()
		var kedi: bool = not pet.is_empty() and str(pet.kind) == "kedi"
		var opts: Array = [29, 30, 33, 28, 32] if kedi else [27, 28, 29, 30, 31, 33]
		_say_line(opts[_rng.randi_range(0, opts.size() - 1)])

	func setup(p: AdoptionPen, uid: int, stand: Vector3, from_right: bool, rng: RandomNumberGenerator) -> void:
		pen = p
		pet_uid = uid
		_rng = rng
		_stand = stand
		_exit = Vector3(stand.x + (-8.0 if from_right else 8.0), 0, stand.z)
		var pool: Array = []
		for i in range(1, 11):
			pool.append(Customer.CHAR_DIR + "musteri_%s_%02d.glb" % ["kadin" if rng.randf() < 0.5 else "erkek", i])
		pool = pool.filter(func(x): return ResourceLoader.exists(x))
		if not pool.is_empty():
			var path: String = pool[rng.randi_range(0, pool.size() - 1)]
			var female: bool = path.get_file().contains("kadin")
			_voice = (["kadin_genc", "kadin_orta"] if female else ["erkek_genc", "erkek_orta"])[rng.randi_range(0, 1)]
			var m: Node3D = (load(path) as PackedScene).instantiate()
			m.rotation.y = PI   # modeller +Z'ye bakar, bu düğüm -Z'ye yürür
			add_child(m)
			_ap = RocketboxAnim.setup(m, rng)
		_bubble = Label3D.new()
		_bubble.visible = false
		_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bubble.font_size = 36
		_bubble.pixel_size = 0.0028
		_bubble.outline_size = 10
		_bubble.outline_modulate = Color(0.05, 0.08, 0.1)
		_bubble.position = Vector3(0, 2.05, 0)
		add_child(_bubble)
		Interactable.create(self, Vector3(0.6, 1.8, 0.6), Vector3(0, 0.9, 0), _prompt, _interact)
		_play("walk")

	func _pet() -> Dictionary:
		return Game.adoption_pet(pet_uid)

	func _prompt() -> String:
		var pet: Dictionary = _pet()
		if _state != "wait" or pet.is_empty():
			return ""
		return "%s'i sahiplendir (+%d ₺)" % [pet.name, Game.adoption_fee(pet)]

	func _interact(_p: Node) -> void:
		var pet: Dictionary = _pet()
		if _state != "wait" or pet.is_empty():
			return
		var name: String = str(pet.name)
		Game.adopt(pet_uid)
		Sfx.play("good")
		_say_line(34)
		_happy = true
		_bubble.text = "Teşekkürler! %s artık ailemizden biri." % name
		pen.release_pet(pet_uid, self)
		_state = "leave"
		_play("walk")

	func _play(n: String) -> void:
		if _ap and _ap.has_animation(n) and _ap.current_animation != n:
			_ap.play(n, 0.3)

	func _process(delta: float) -> void:
		var dt: float = delta * clamp(Game.time_scale, 1.0, 3.0)
		match _state:
			"come":
				if _walk_to(_stand, dt):
					_state = "wait"
					_play("bak_alt")
					look_at(Vector3(pen.position.x, global_position.y, pen.position.z), Vector3.UP)
					var pet: Dictionary = _pet()
					if pet.is_empty():
						_state = "leave"
					else:
						_bubble.text = "Ne tatlı! %s'i sahiplenebilir miyim?" % pet.name
						Game.notify.emit("Sahiplendirme köşesinde bir müşteri %s ile ilgileniyor. Yanına git!" % pet.name, "info")
			"wait":
				_ask_timer -= delta
				if _ask_timer <= 0.0:
					_ask_timer = _rng.randf_range(7.0, 12.0)
					_ask()
				_wait -= dt
				if _pet().is_empty() or _wait <= 0.0:
					_bubble.text = "Belki başka zaman..."
					_state = "leave"
					_play("walk")
			"leave":
				if _walk_to(_exit, dt):
					queue_free()

	func _walk_to(target: Vector3, dt: float) -> bool:
		var to: Vector3 = target - global_position
		to.y = 0.0
		var d: float = to.length()
		if d < 0.06:
			return true
		global_position += to / d * min(d, RocketboxAnim.WALK_SPEED * dt)
		var want := Basis.looking_at(to / d, Vector3.UP)
		transform.basis = transform.basis.orthonormalized().slerp(want, clamp(dt * 6.0, 0.0, 1.0))
		_play("walk")
		if _ap:
			_ap.speed_scale = clamp(Game.time_scale, 1.0, 3.0)
		return false
