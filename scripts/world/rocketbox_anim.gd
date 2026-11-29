class_name RocketboxAnim
extends RefCounted
## Microsoft Rocketbox karakterleri (MIT) için animasyon kurulumu.
##
## Animasyonlar iki ortak dosyada: rb_anim_kadin.glb ve rb_anim_erkek.glb.
## Hepsi aynı "Bip01" iskeletini kullandığı için her karaktere uyar:
## - Kemik dönüşleri olduğu gibi kopyalanır.
## - Pelvis (kök kemik) konumu karakterin boyuna göre ölçeklenir (çocuklar havada kalmasın diye).
## - Diğer kemiklerin konum/ölçek izleri silinir; her karakter kendi kemik boylarını korur.
##
## Animasyon adları:
##   idle, walk                         Boş el
##   idle_sepet, walk_sepet             Sol elde market sepeti
##   idle_poset, walk_poset             Sağ elde poşet
##   bak_alt / bak_orta / bak_ust       Akvaryuma eğilerek / düz / başını kaldırıp bakma (+ "_sepet")
##   al_alcak / al_orta / al_yuksek     Raftan ürünü alıp sepete koyma (tek sefer)
##   sepet_al, sepet_birak, poset_al    Sepeti stanttan alma, kasaya bırakma, poşeti kasadan alma (tek sefer)
##   telefon                            Telefonla konuşma

const DIR := "res://assets/models/characters/"
const PELVIS := "Bip01 Pelvis"
const WALK_SPEED := 1.21   ## yürüme animasyonunun kendi hızı (m/sn)
const ONE_SHOT := ["al_alcak", "al_orta", "al_yuksek", "sepet_al", "sepet_birak", "poset_al"]

static var _src: Dictionary = {}    ## cinsiyet -> {"anims": {ad: Animation}, "rest": Vector3}
static var _libs: Dictionary = {}   ## model dosyası -> AnimationLibrary
static var _fixed: Dictionary = {}  ## malzemesi düzeltilmiş model dosyaları


## Dosya adından cinsiyet: "musteri_kadin_03.glb" -> "kadin"
static func gender_of(path: String) -> String:
	return "kadin" if path.get_file().contains("_kadin") else "erkek"


## Modelin altına AnimationPlayer ekler ve "idle" oynatır.
static func setup(model: Node3D, rng: RandomNumberGenerator, gender: String = "") -> AnimationPlayer:
	var sk: Skeleton3D = null
	for c in model.find_children("*", "Skeleton3D", true, false):
		sk = c
		break
	if sk == null:
		return null
	var key: String = model.scene_file_path
	if gender == "":
		gender = gender_of(key)
	_fix_materials(model, key)
	var lib: AnimationLibrary = _libs.get(key)
	if lib == null:
		lib = _build_library(sk, str(model.get_path_to(sk)), gender)
		if lib == null:
			return null
		if key != "":
			_libs[key] = lib
	var ap := AnimationPlayer.new()
	model.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", lib)
	ap.play("idle")
	ap.seek(rng.randf() * 5.0, true)
	return ap


static func _load_source(gender: String) -> Dictionary:
	if _src.has(gender):
		return _src[gender]
	var path: String = DIR + "rb_anim_%s.glb" % gender
	if not ResourceLoader.exists(path):
		return {}
	var inst: Node = (load(path) as PackedScene).instantiate()
	var data := {"anims": {}, "rest": Vector3(0, 0.92, 0)}
	for sk in inst.find_children("*", "Skeleton3D", true, false):
		var b: int = (sk as Skeleton3D).find_bone(PELVIS)
		if b >= 0:
			data.rest = (sk as Skeleton3D).get_bone_rest(b).origin
		break
	for ap in inst.find_children("*", "AnimationPlayer", true, false):
		for anim_name in (ap as AnimationPlayer).get_animation_list():
			data.anims[str(anim_name)] = (ap as AnimationPlayer).get_animation(anim_name)
		break
	inst.free()
	_src[gender] = data
	return data


static func _build_library(sk: Skeleton3D, skel_path: String, gender: String) -> AnimationLibrary:
	var src := _load_source(gender)
	if src.is_empty():
		return null
	var src_rest: Vector3 = src.rest
	var pelvis: int = sk.find_bone(PELVIS)
	var my_rest: Vector3 = sk.get_bone_rest(pelvis).origin if pelvis >= 0 else src_rest
	var ratio: float = my_rest.y / src_rest.y if absf(src_rest.y) > 0.01 else 1.0
	var lib := AnimationLibrary.new()
	for anim_name in src.anims:
		var a: Animation = (src.anims[anim_name] as Animation).duplicate(true)
		for i in range(a.get_track_count() - 1, -1, -1):
			var bone: String = str(a.track_get_path(i).get_concatenated_subnames())
			var type: int = a.track_get_type(i)
			if bone == "" or sk.find_bone(bone) < 0 or type == Animation.TYPE_SCALE_3D \
					or (type == Animation.TYPE_POSITION_3D and bone != PELVIS):
				a.remove_track(i)
				continue
			a.track_set_path(i, NodePath("%s:%s" % [skel_path, bone]))
			if type == Animation.TYPE_POSITION_3D:
				for k in a.track_get_key_count(i):
					var v: Vector3 = a.track_get_key_value(i, k)
					a.track_set_key_value(i, k, my_rest + (v - src_rest) * ratio)
		a.loop_mode = Animation.LOOP_NONE if anim_name in ONE_SHOT else Animation.LOOP_LINEAR
		lib.add_animation(anim_name, a)
	return lib


## Saç ve kirpik gibi şeffaf kısımlar: alfa kesme (telefonda ucuz, sıralama sorunu yok).
static func _fix_materials(model: Node3D, key: String) -> void:
	if _fixed.has(key):
		return
	_fixed[key] = true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s) as BaseMaterial3D
			if m == null:
				continue
			if m.resource_name.contains("opacity"):
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				# Saç dokusunun saydam kenarları siyah: eşiği yükselt ki uçlarda siyah hare kalmasın,
				# MSAA açıksa kenarlar alpha-to-coverage ile yumuşar.
				m.alpha_scissor_threshold = 0.62
				m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
				m.alpha_antialiasing_edge = 0.3
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
