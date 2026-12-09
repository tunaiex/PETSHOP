class_name Customer
extends Node3D
## Müşteri: içeri girer, tanklara bakar, balık/ürün seçer, sıraya girer, pazarlık eder, çıkar.
## Görünüm: Microsoft Rocketbox karakterleri (assets/models/characters/*.glb, MIT lisansı).
## Animasyonlar RocketboxAnim ile kurulur (sepet taşıma, raftan alma, eğilme, kasa, poşet).
## Karakter dosyası yoksa prosedürel basit insan çizilir.

const CHAR_DIR := "res://assets/models/characters/"
const CHARACTERS := [
	"musteri_kadin_01", "musteri_kadin_02", "musteri_kadin_03", "musteri_kadin_04", "musteri_kadin_05",
	"musteri_kadin_06", "musteri_kadin_07", "musteri_kadin_08", "musteri_kadin_09", "musteri_kadin_10",
	"musteri_erkek_01", "musteri_erkek_02", "musteri_erkek_03", "musteri_erkek_04", "musteri_erkek_05",
	"musteri_erkek_06", "musteri_erkek_07", "musteri_erkek_08", "musteri_erkek_09", "musteri_erkek_10",
	"genc_kadin_01", "genc_kadin_02", "genc_erkek_01", "genc_erkek_02",
]
const AGE_MODELS := {
	"yasli": ["yasli_erkek_01", "yasli_erkek_02", "yasli_erkek_03", "yasli_kadin_01"],
	"genc": ["genc_kadin_01", "genc_kadin_02", "genc_erkek_01", "genc_erkek_02"],
	"cocuk": ["cocuk_kadin_01", "cocuk_kadin_02", "cocuk_erkek_01", "cocuk_erkek_02"],
}

enum State { ENTER, BROWSE, LOOK, SHELF, QUEUE, REGISTER, LEAVE, GONE, PICKUP }

const TYPES := [
	{"title": "Emekli Amca", "patience": 1.4, "stingy": 0.7, "picky": 0.4},
	{"title": "Çocuklu Anne", "patience": 0.9, "stingy": 0.35, "picky": 0.3},
	{"title": "Bilgiç Akvaryumcu", "patience": 1.0, "stingy": 0.45, "picky": 0.9},
	{"title": "Pazarlıkçı", "patience": 1.1, "stingy": 0.9, "picky": 0.5},
	{"title": "Öğrenci", "patience": 0.8, "stingy": 0.6, "picky": 0.2},
]

signal left_shop(c: Customer)

var main: Node
var shop: Shop
var state: State = State.ENTER
var profile: Dictionary
var basket: Array = []       ## {"type":"fish","tank":i,"uid":u,"species":s} | {"type":"product","id":p}
var wait_time: float = 0.0   ## Kasada kalan sabır (sn)
var wait_max: float = 1.0
var angry: bool = false
var haggle: Haggle

const Carry = preload("res://scripts/world/customer_shopping.gd")
var carry := Carry.new()
var appearance_path := ""
var _stand: FurnitureItem
var _gesture := 0.0
var _returning := false
var _picking := false
var _dropping := false
var _bagging := false
var _look_anim := "bak_orta"
var _cart_fixture: FurnitureItem
var _cart := false          ## alışveriş arabasıyla geziyor
var walk_vel := Vector3.ZERO ## son karedeki yürüme hızı (diğer müşteriler yol verirken bakar)
var _once := ""            ## Şu an oynayan tek seferlik hareket (al_*, sepet_al, sepet_birak, poset_al)

func _appearance(pool: Array) -> String:
	var choices := pool.duplicate()
	for other in main.customers:
		if is_instance_valid(other):
			choices.erase(other.appearance_path)
	if choices.is_empty():
		choices = pool
	return choices[_rng.randi_range(0, choices.size()-1)]

static func model_path(model_name: String) -> String:
	return CHAR_DIR + model_name + ".glb"


func _age_models(age: String) -> Array:
	return AGE_MODELS[age].map(func(n): return model_path(n))

func _stand_base() -> Vector3:
	if _cart and is_instance_valid(_cart_fixture):
		return _cart_fixture.global_position
	return _stand.to_global(Vector3(0,.54,0)) if is_instance_valid(_stand) else shop.entrance + Vector3.UP*.52

func _stand_front() -> Vector3:
	if _cart and is_instance_valid(_cart_fixture):
		return _cart_fixture.to_global(Vector3(0, 0, -0.90))
	return _stand.to_global(Vector3(0,0,.56)) if is_instance_valid(_stand) else shop.entrance

func _fish_visibility(items: Array, show_fish: bool) -> void:
	for item in items:
		if item.type != "fish":
			continue
		for aq in shop.aquariums:
			if aq.tank_id == item.tank:
				var fish: Fish = aq.fish_node(item.uid)
				if fish:
					fish.visible = show_fish
				break

func _collect(items: Array) -> void:
	if items.is_empty():
		return
	if not carry.crate:
		carry.pickup(position + Vector3.UP*.55, 0.0)
	carry.collect(items)
	_fish_visibility(items,false)

var _path: Array = []
var _speed: float = 1.25
var _to_visit: Array = []
var _look_timer: float = 0.0
var _current: Node3D           ## Baktığı akvaryum ya da raf
var _walk_anim: String = ""
var _phone_lover: bool = false
var _model: Node3D

## Müdavimlerin her gelişte aynı görünmesi için sabit modelleri (isim/cinsiyet uyumlu)
const REGULAR_MODELS := {
	"Hüseyin Amca": CHAR_DIR + "yasli_erkek_01.glb",
	"Ayşe Hanım": CHAR_DIR + "musteri_kadin_05.glb",
	"Mert": CHAR_DIR + "musteri_erkek_01.glb",
	"Zeynep": CHAR_DIR + "musteri_kadin_01.glb",
	"Kemal Usta": CHAR_DIR + "musteri_erkek_04.glb",
	"Elif Teyze": CHAR_DIR + "yasli_kadin_01.glb",
}
var _idle_anim: String = ""
var _bubble: Label3D
var _bubble_timer: float = 0.0
var _walk_phase: float = 0.0
var _legs: Array = []
var _arms: Array = []
var _rng := RandomNumberGenerator.new()
var _anim: AnimationPlayer
var _queue_index: int = -1
var inspector: bool = false
var kind: String = "normal"     ## normal | regular | complainer | thief | child | special
var regular_name: String = ""
var complaint: Dictionary = {}
var special_order: Dictionary = {}
var question: Dictionary = {}
var _question_timer: float = 0.0
var _tapping: float = 0.0
var _tap_aq: Aquarium
var _happy_bonus: float = 0.0
var _issues: Array = []


func setup(m: Node, s: Shop, seed_value: int) -> void:
	main = m
	shop = s
	_rng.seed = seed_value
	profile = TYPES[_rng.randi_range(0, TYPES.size() - 1)].duplicate()
	_speed = _rng.randf_range(1.0, 1.4)
	add_child(carry)
	carry.holder = self
	_build_body()
	MeshKit.person_shadow(self)
	carry.bind_model(_model)
	_bubble = Label3D.new()
	_bubble.visible = false   # havada yazı yok (kullanıcı isteği)
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.font_size = 36
	_bubble.pixel_size = 0.0028
	_bubble.outline_size = 10
	_bubble.modulate = Color(1, 1, 1)
	_bubble.outline_modulate = Color(0.05, 0.08, 0.1)
	_bubble.position = Vector3(0, 2.05, 0)
	_bubble.no_depth_test = false
	add_child(_bubble)
	position = shop.outside + Vector3(_rng.randf_range(-3, 3), 0, 0)
	# Bakacağı yerler: balıklı tanklar ve dolu raflar
	var targets: Array = []
	for aq in shop.aquariums:
		var tk: Dictionary = Game.tanks[aq.tank_id]
		if not TankSim.living(tk).is_empty() and not tk.get("quarantine", false):
			targets.append(aq)
	for sh in shop.shelves:
		if Game.shelf_total(sh.entry()) > 0:
			targets.append(sh)
	targets.shuffle()
	_to_visit = targets.slice(0, _rng.randi_range(1, max(1, min(3, targets.size()))))
	_path = [shop.entrance + Vector3(_rng.randf_range(-0.4, 0.4), 0, 0)]
	state = State.ENTER


# ------------------------------------------------------------------ Özel müşteri türleri

## Görünüşü belirli bir karakter modeliyle değiştirir.
func set_model(path: String) -> void:
	if not ResourceLoader.exists(path) or _model == null:
		return
	appearance_path = path
	_model.queue_free()
	var inst: Node3D = (load(path) as PackedScene).instantiate()
	inst.rotation.y = PI
	inst.scale = Vector3.ONE
	add_child(inst)
	_model = inst
	carry.bind_model(inst)
	_anim = RocketboxAnim.setup(inst, _rng)
	_phone_lover = _anim != null and _anim.has_animation("telefon") and _rng.randf() < 0.35


func make_regular(r: Dictionary) -> void:
	kind = "regular"
	if REGULAR_MODELS.has(r.name):
		set_model(REGULAR_MODELS[r.name])
	regular_name = r.name
	profile = profile.duplicate()
	profile.title = r.name
	profile.patience = float(profile.patience) * 1.3
	# Sadık müşteri indirim bekler
	if float(r.loyalty) > 60.0:
		profile.stingy = min(1.0, float(profile.stingy) + 0.1)
	r.visits = int(r.get("visits", 0)) + 1
	_bubble.modulate = Color(0.75, 1.0, 0.8)
	say("Merhaba, yine ben! (%s)" % r.name, 3.5)


func make_complainer(c: Dictionary) -> void:
	kind = "complainer"
	complaint = c
	profile = {"title": c.name, "patience": 2.0, "stingy": 0.5, "picky": 0.5}
	_to_visit = []
	_bubble.modulate = Color(1.0, 0.6, 0.5)
	say("Dün aldığım %s öldü!" % FishDB.display_name(c.species), 4.0)


# ------------------------------------------------------------------ Bakım müşterisi
## Köpeğini tırnak kesimine getiren müşteri. Durum akışı (game-ai: tek sahipli küçük FSM):
##  ENTER (içeri gir) -> GIDIYOR (masaya yürü) -> BEKLIYOR (köpek masada, sabır azalır)
##  -> bitti (öde, bahşiş) ya da sabır bitti (kız) -> LEAVE
var groom_table: Node = null
var groom_dog: String = "altin"
var _groom_phase := ""          ## "", gidiyor, bekliyor, bitti
var _groom_wait := 0.0
const GROOM_FEE := 150          ## hizmet ücreti (₺); puan iyiyse bahşiş eklenir
const GROOM_PATIENCE := 150.0   ## oyun saniyesi


func make_groomer(table: Node) -> void:
	kind = "groomer"
	groom_table = table
	table.groom_client = self
	groom_dog = ["altin", "kara", "pamuk"][_rng.randi_range(0, 2)]
	profile = profile.duplicate()
	if twitch_user == "":
		profile.title = "Bakım randevusu"
	_to_visit = []
	_bubble.modulate = Color(0.75, 0.9, 1.0)


func groom_ready() -> bool:
	return _groom_phase == "bekliyor"


func _groom_tick(delta: float, moving: bool) -> void:
	if not is_instance_valid(groom_table):
		if _groom_phase != "bitti":
			_groom_phase = "bitti"
			_leave()
		return
	match _groom_phase:
		"":
			if state == State.ENTER and not moving:
				_groom_phase = "gidiyor"
				_path = shop.path(position, groom_table.groom_point())
		"gidiyor":
			if not moving:
				_groom_phase = "bekliyor"
				_groom_wait = GROOM_PATIENCE * float(profile.get("patience", 1.0))
				_face(groom_table.global_position)
				groom_table.show_groom_dog(groom_dog)
				say("Köpeğimin tırnakları çok uzadı, keser misiniz?", 4.0)
				Game.notify.emit("Bakım masasında müşteri bekliyor: tırnak kesimi.", "info")
		"bekliyor":
			_face(groom_table.global_position)
			_groom_wait -= delta * Game.time_scale
			if _groom_wait < 30.0 and _bubble_timer <= 0.0:
				say("Hâlâ bekliyorum...", 2.5)
			if _groom_wait <= 0.0:
				say("Bu kadar beklenir mi! Başka yere gidiyorum.", 3.5)
				Game.change_reputation(-1.5)
				_end_groom()


## Tırnak kesimi bitti: hizmet ücreti + puana göre bahşiş; kanattıysan bahşiş yok, itibar düşer
func groom_finished(r: Dictionary) -> void:
	var puan: int = int(r.get("puan", 0))
	var bled := false
	for n in r.get("notlar", []):
		if "damar" in str(n):
			bled = true
	var tip: int = 0 if bled else int(round(GROOM_FEE * clampf((puan - 40) / 60.0, 0.0, 1.0)))
	Game.add_money(GROOM_FEE + tip)
	if bled:
		say("Kanattınız! Bir daha getirmem...", 3.5)
		Game.change_reputation(-2.0)
	elif puan >= 80:
		say("Harika olmuş, çok teşekkürler!", 3.0)
		Game.change_reputation(1.5)
	else:
		say("Teşekkürler.", 2.5)
	if main and main.hud:
		main.hud.toast("Bakım: %d ₺ ücret%s (puan %d)" % [GROOM_FEE, (" + %d ₺ bahşiş" % tip) if tip > 0 else "", puan], "good" if puan >= 70 and not bled else "warn")
	_end_groom()


func _end_groom() -> void:
	_groom_phase = "bitti"
	if is_instance_valid(groom_table):
		groom_table.hide_groom_dog()
		if groom_table.groom_client == self:
			groom_table.groom_client = null
	_leave()


func make_thief() -> void:
	kind = "thief"
	_to_visit = shop.shelves.filter(func(sh): return Game.shelf_total(sh.entry()) > 0)
	_to_visit = _to_visit.slice(0, 1)


# ------------------------------------------------------------------ Twitch izleyicisi
var twitch_user: String = ""     ## yayıncı modunda bu müşteri bir izleyici
var _name_tag: Label3D
var _chat_tag: Label3D
var _chat_t: float = 0.0


## İzleyici müşteri: başının üstünde Twitch rengiyle adı, sohbet yazdıkça konuşma balonu
func make_viewer(user: String, display: String, col: Color) -> void:
	twitch_user = user
	profile = profile.duplicate()
	profile.title = display
	_name_tag = Label3D.new()
	_name_tag.text = display
	_name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_tag.font_size = 30
	_name_tag.pixel_size = 0.0026
	_name_tag.outline_size = 9
	_name_tag.modulate = col.lightened(0.15)
	_name_tag.outline_modulate = Color(0.03, 0.04, 0.06)
	_name_tag.position = Vector3(0, 2.0, 0)
	add_child(_name_tag)
	_chat_tag = Label3D.new()
	_chat_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_chat_tag.font_size = 26
	_chat_tag.pixel_size = 0.0025
	_chat_tag.outline_size = 8
	_chat_tag.outline_modulate = Color(0.03, 0.04, 0.06)
	_chat_tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chat_tag.width = 420
	_chat_tag.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_chat_tag.position = Vector3(0, 2.12, 0)
	_chat_tag.visible = false
	add_child(_chat_tag)
	voice_line.call_deferred(1)


func chat_bubble(text: String) -> void:
	if _chat_tag == null or text.strip_edges() == "":
		return
	_chat_tag.text = text
	_chat_tag.visible = true
	_chat_t = 6.0


func _tick_viewer(delta: float) -> void:
	if _chat_tag and _chat_t > 0.0:
		_chat_t -= delta
		if _chat_t <= 0.0:
			_chat_tag.visible = false


func make_child() -> void:
	kind = "child"
	profile = {"title": "Çocuk", "patience": 1.0, "stingy": 1.0, "picky": 0.0}
	set_model(_appearance(_age_models("cocuk")))
	_model.scale = Vector3.ONE * _rng.randf_range(.68,.78)
	_bubble.position.y = 1.55
	_to_visit = shop.aquariums.filter(func(a): return not TankSim.living(Game.tanks[a.tank_id]).is_empty())
	_to_visit.shuffle()
	_to_visit = _to_visit.slice(0, 2)
	_speed *= 1.3
	say("Balıklaaar!", 2.5)


func make_special(o: Dictionary) -> void:
	kind = "special"
	special_order = o
	profile = {"title": o.name, "patience": 2.0, "stingy": 0.2, "picky": 0.4}
	_to_visit = []
	_bubble.modulate = Color(0.8, 0.9, 1.0)
	say("Siparişim hazır mı? %d %s." % [o.qty, FishDB.display_name(o.species)], 4.0)


## Oyuncu müşteriye bakıp ETKİLEŞ dediğinde
func get_prompt() -> String:
	if not question.is_empty():
		return "%s: Soruyu cevapla" % profile.title
	if kind == "child" and _tapping > 0.0:
		return "Çocuğu uyar"
	return ""


func interact(player: Node) -> void:
	if not question.is_empty():
		player.hud.open_question(self)
	elif kind == "child" and _tapping > 0.0:
		_tapping = 0.0
		say("Peki abi, vurmam...", 2.5)
		_to_visit.clear()
		_look_timer = 0.5


func answer_question(idx: int) -> bool:
	var ok: bool = idx == int(question.answer)
	if ok:
		var tip: int = _rng.randi_range(15, 50)
		Game.add_money(tip)
		Game.stats.tips += tip
		Game.change_reputation(1.5)
		_happy_bonus = 0.3
		say("Çok teşekkürler, ne kadar bilgilisiniz! (+%d ₺ bahşiş)" % tip, 3.5)
		if regular_name != "":
			Game.change_loyalty(regular_name, 5.0)
	else:
		Game.change_reputation(-1.0)
		say("Hmm, emin değilim bundan...", 3.0)
	question = {}
	_look_timer = min(_look_timer, 1.0)
	return ok


## Bu müşteriyi belediye müfettişine çevirir: bütün tankları gezer, sorun bulursa ceza keser.
func make_inspector() -> void:
	inspector = true
	profile = {"title": "Müfettiş", "patience": 3.0, "stingy": 1.0, "picky": 1.0}
	_to_visit = shop.aquariums.duplicate()
	_bubble.modulate = Color(1.0, 0.85, 0.4)
	say("Belediye denetimi. Tanklara bakacağım.", 4.0)


func _inspect(aq: Aquarium) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	var alive: Array = TankSim.living(t)
	var found: Array = []
	if t.dirt > 60.0:
		found.append("kirli su")
	if t.sick:
		found.append("hastalık")
	if TankSim.dead_count(t) > 0:
		found.append("ölü balık")
	if not alive.is_empty() and t.cycle < 60.0:
		found.append("olgunlaşmamış su")
	for sp in TankSim.species_in(t):
		var sd: Dictionary = FishDB.get_species(sp)
		if t.temp < sd.temp_min - 1.0 or t.temp > sd.temp_max + 1.0:
			found.append("yanlış sıcaklık")
			break
	if found.is_empty():
		say("Tank %d uygun." % (aq.tank_id + 1), 2.5)
	else:
		say("Tank %d: %s! Not ediyorum." % [aq.tank_id + 1, ", ".join(found)], 3.5)
		_issues.append_array(found)


func _inspection_result() -> void:
	if _issues.is_empty():
		say("Her şey yönetmeliğe uygun. Tebrikler!", 4.0)
		Game.change_reputation(4.0)
		Game.notify.emit("Müfettiş: Dükkân temiz çıktı! İtibar arttı.", "good")
	else:
		var fine: int = min(250 * _issues.size(), 1500)
		Game.add_money(-fine)
		Game.stats.fines += fine
		Game.change_reputation(-5.0)
		say("Ceza tutanağı: %d ₺." % fine, 4.0)
		Game.notify.emit("Müfettiş %d sorun buldu (%s). Ceza: %d ₺" % [_issues.size(), ", ".join(_issues), fine], "bad")


func _go(target: Vector3, exact: bool = false) -> void:
	_path = shop.path(position, target if exact else _free_spot(target))


## Durulacak nokta başka bir müşterinin bulunduğu ya da gittiği yerse yanına kay (iç içe girmesin)
func _free_spot(target: Vector3) -> Vector3:
	if main == null:
		return target
	var dir := target - position
	dir.y = 0
	var side := Vector3(-dir.z, 0, dir.x).normalized() if dir.length() > 0.05 else Vector3.RIGHT
	for off in [0.0, 0.65, -0.65, 1.1, -1.1]:
		var p: Vector3 = target + side * off
		var taken := false
		for o in main.customers:
			if o == self or not is_instance_valid(o):
				continue
			var spot: Vector3 = o._path.back() if not o._path.is_empty() else o.position
			if Vector2(spot.x - p.x, spot.z - p.z).length() < 0.6 or Vector2(o.position.x - p.x, o.position.z - p.z).length() < 0.6:
				taken = true
				break
		if not taken:
			return p
	return target


func _build_body() -> void:
	Shop.add_blob_shadow(self, Vector2(0.8, 0.8), 0.4)
	var avail: Array = CHARACTERS.map(func(n): return model_path(n)).filter(func(p): return ResourceLoader.exists(p))
	if not avail.is_empty():
		var stature := _rng.randf_range(.94,1.055)
		if profile.title == "Emekli Amca" or _rng.randf() < .15:
			avail = _age_models("yasli")
			stature *= .96
			_speed *= .85
		elif profile.title == "Öğrenci" and _rng.randf() < .35:
			avail = _age_models("cocuk")
			stature *= .75
		elif profile.title == "Öğrenci" or _rng.randf() < .24:
			avail = _age_models("genc")
			stature *= .93
		appearance_path = _appearance(avail)
		var inst: Node3D = (load(appearance_path) as PackedScene).instantiate()
		_model = inst
		inst.rotation.y = PI  # modeller +Z'ye bakıyor, müşteri -Z yönünde yürür
		inst.scale = Vector3.ONE * stature
		add_child(inst)
		_add_collider()
		_anim = RocketboxAnim.setup(inst, _rng)
		if _anim:
			_walk_anim = "walk"
			_idle_anim = "idle"
			# Bazı müşteriler sepeti bıraktıktan sonra kasada telefonla konuşur
			_phone_lover = _anim.has_animation("telefon") and _rng.randf() < 0.35
		return
	var skins := [Color(0.96, 0.8, 0.68), Color(0.87, 0.67, 0.5), Color(0.72, 0.52, 0.38), Color(0.5, 0.35, 0.25)]
	var hairs := [Color(0.08, 0.06, 0.05), Color(0.3, 0.2, 0.12), Color(0.55, 0.4, 0.22), Color(0.75, 0.75, 0.75)]
	var shirt: Color = Color.from_hsv(_rng.randf(), _rng.randf_range(0.3, 0.7), _rng.randf_range(0.3, 0.8))
	var pants: Color = [Color(0.15, 0.18, 0.3), Color(0.25, 0.25, 0.27), Color(0.75, 0.68, 0.55), Color(0.1, 0.1, 0.1)][_rng.randi_range(0, 3)]
	var skin: Color = skins[_rng.randi_range(0, 3)]
	var hair: Color = hairs[_rng.randi_range(0, 3)]
	var skin_m := MeshKit.mat(skin, 0.6)
	var shirt_m := MeshKit.mat(shirt, 0.8)
	var pants_m := MeshKit.mat(pants, 0.85)
	var shoe_m := MeshKit.mat(Color(0.08, 0.08, 0.09), 0.5)
	var hair_m := MeshKit.mat(hair, 0.7)
	var body := Node3D.new()
	body.scale = Vector3.ONE * _rng.randf_range(0.93, 1.06)
	add_child(body)
	# Bacaklar
	for side in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.position = Vector3(side * 0.1, 0.9, 0)
		body.add_child(hip)
		var leg := _capsule(0.075, 0.88, pants_m)
		leg.position = Vector3(0, -0.44, 0)
		hip.add_child(leg)
		var shoe := MeshKit.box(hip, Vector3(0.1, 0.07, 0.24), Vector3(0, -0.87, -0.04), shoe_m)
		shoe.name = "Shoe"
		_legs.append(hip)
	# Gövde
	var torso := _capsule(0.19, 0.68, shirt_m)
	torso.position = Vector3(0, 1.22, 0)
	torso.scale = Vector3(1.0, 1.0, 0.68)
	body.add_child(torso)
	var belt := MeshKit.cylinder(body, 0.165, 0.08, Vector3(0, 0.93, 0), pants_m, 20)
	belt.scale = Vector3(1, 1, 0.7)
	# Kollar
	for side in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.position = Vector3(side * 0.23, 1.47, 0)
		body.add_child(sh)
		var arm := _capsule(0.05, 0.6, shirt_m)
		arm.position = Vector3(side * 0.015, -0.28, 0)
		sh.add_child(arm)
		var hand := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = 0.045
		hs.height = 0.1
		hand.mesh = hs
		hand.material_override = skin_m
		hand.position = Vector3(side * 0.015, -0.6, 0)
		sh.add_child(hand)
		_arms.append(sh)
	# Boyun ve baş
	MeshKit.cylinder(body, 0.05, 0.1, Vector3(0, 1.58, 0), skin_m, 12)
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.11
	hm.height = 0.25
	head.mesh = hm
	head.material_override = skin_m
	head.position = Vector3(0, 1.72, 0)
	body.add_child(head)
	var hair_mi := MeshInstance3D.new()
	var hhm := SphereMesh.new()
	hhm.radius = 0.118
	hhm.height = 0.2
	hhm.is_hemisphere = true
	hair_mi.mesh = hhm
	hair_mi.material_override = hair_m
	hair_mi.position = Vector3(0, 1.75, 0.012)
	hair_mi.rotation_degrees.x = -12
	body.add_child(hair_mi)
	# Burun ve gözler küçük detaylar
	var nose := MeshInstance3D.new()
	var nm := SphereMesh.new()
	nm.radius = 0.018
	nm.height = 0.04
	nose.mesh = nm
	nose.material_override = skin_m
	nose.position = Vector3(0, 1.71, -0.11)
	body.add_child(nose)
	for side in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.012
		em.height = 0.024
		eye.mesh = em
		eye.material_override = MeshKit.mat(Color(0.05, 0.05, 0.05), 0.2)
		eye.position = Vector3(side * 0.04, 1.745, -0.1)
		body.add_child(eye)
	_add_collider()


func _add_collider() -> void:
	# Oyuncunun içinden geçmemesi için çarpışma
	var ab := AnimatableBody3D.new()
	ab.sync_to_physics = false
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0, 0.875, 0)
	ab.add_child(cs)
	ab.set_meta("interact", self)
	add_child(ab)


func _capsule(r: float, h: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = r
	cm.height = h
	cm.radial_segments = 16
	cm.rings = 6
	mi.mesh = cm
	mi.material_override = m
	return mi


func say(text: String, secs: float = 3.5) -> void:
	_bubble.text = text
	_bubble_timer = secs
	_speak_for(text)


# ------------------------------------------------------------------ Sesli konuşma
## Kayıtlı cümleler (assets/sesler/konusma/<ses>_<no>.ogg):
## 1 Merhaba, iyi günler. 2 Bu ne kadar? 3 Çok güzelmiş bunlar. 4 Biraz pahalı değil mi? 5 Tamam, bunu alıyorum.
## 6 Teşekkürler, kolay gelsin. 7 Hmm, bir bakayım. 8 Bunlar neyle besleniyor? 9 Vay, ne kadar renkli! 10 Ne tatlı şey!
## 11 Başka zaman uğrarım. 12-20: iki müşteri arasındaki sohbet cümleleri (Main._try_chat).
const VOICE_MAP := [
	["kaç aylık", [27]], ["aşıları", [28]], ["uysal", [29]], ["sevebilir miyim", [30]],
	["büyüyünce", [31]], ["tuvalet eğitim", [32]], ["mamayı öner", [33]], ["onu alıyorum", [34]],
	["merhaba", [1]], ["ne kadar", [2]], ["güzelmiş", [3, 9]], ["çok güzel", [3, 9]], ["tatlı", [10]],
	["pahalı", [4]], ["indirim", [4]], ["alayım", [5]], ["istiyorum", [5]], ["teşekkür", [6]], ["kolay gelsin", [6]],
	["yine gelirim", [6]], ["hmm", [7]], ["emin değilim", [7]], ["fiyatlara bakıyorum", [7]], ["uğrarım", [11]],
	["bakmaya geldim", [11]], ["almayayım", [11]], ["aradığımı", [11]], ["balıklar", [9]],
]
var voice_key: String = ""
var voice_pitch: float = 1.0
var _voice_busy: float = 0.0


func _pick_voice() -> void:
	var f: String = appearance_path.get_file()
	var female: bool = f.contains("kadin")
	if f.begins_with("cocuk"):
		voice_key = "kadin_genc"
		voice_pitch = 1.28 if not female else 1.35
	elif f.begins_with("yasli"):
		voice_key = "kadin_orta" if female else "erkek_yasli"
		voice_pitch = 0.95
	else:
		var young: bool = f.begins_with("genc") or _rng.randf() < 0.5
		voice_key = ("kadin_genc" if young else "kadin_orta") if female else ("erkek_genc" if young else "erkek_orta")
		voice_pitch = _rng.randf_range(0.96, 1.05)


func _speak_for(text: String) -> void:
	var t: String = text.to_lower()
	for pair in VOICE_MAP:
		if t.contains(pair[0]):
			var opts: Array = pair[1]
			voice_line(opts[_rng.randi_range(0, opts.size() - 1)])
			return


## Kasada beklerken arada bir seslenir; sabrı azaldıkça sesi değişir.
## 21 Bakar mısınız? 22 Pardon, kasada kimse yok mu? 23 Hesabı alabilir miyiz? 24 Biraz acele edebilir misiniz?
## 25 Kartla ödeyebilir miyim? 26 Poşet alabilir miyim?
var _call_timer: float = -1.0


func _register_call(delta: float, frac: float) -> void:
	if _call_timer < 0.0:
		_call_timer = _rng.randf_range(2.0, 4.0)
	_call_timer -= delta
	if _call_timer > 0.0:
		return
	_call_timer = _rng.randf_range(8.0, 15.0)
	var opts: Array
	if frac < 0.3:
		opts = [24, 22]
	elif frac < 0.6:
		opts = [21, 22, 21]
	else:
		opts = [23, 21, 25, 26]
	voice_line(opts[_rng.randi_range(0, opts.size() - 1)])


## Kayıtlı cümleyi sesli söyler; süresini döndürür (konuşuyorsa 0)
## Oyuncuyla ilgili cümleler (kasa, satın alma, teşekkür, sahiplendirme): bunlar susturulmaz
const IMPORTANT_LINES := [4, 5, 6, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34]


func voice_line(n: int, force: bool = false) -> float:
	if voice_key == "":
		_pick_voice()
	if voice_key == "" or _voice_busy > 0.0:
		return 0.0
	var d: float = Sfx.voice(voice_key, n, global_position + Vector3(0, 1.6, 0), voice_pitch, force or n in IMPORTANT_LINES)
	_voice_busy = d
	return d


# ------------------------------------------------------------------ Davranış

func _process(delta: float) -> void:
	_voice_busy = maxf(0.0, _voice_busy - delta)
	if _bubble_timer > 0.0:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0 and state != State.REGISTER:
			_bubble.text = ""
	var moving := _follow_path(delta * Game.time_scale)
	if twitch_user != "":
		_tick_viewer(delta)
	if carry.cart_mode:
		# Hedefe 0,9 m kala araba yana çekilir (rafa gömülmesin)
		var left := 0.0
		var p0 := position
		for q in _path:
			left += Vector2(p0.x - q.x, p0.z - q.z).length()
			p0 = q
		carry.parked = not moving or left < 0.9
	carry.set_cart_grip(not carry.desk and not (_returning and _dropping), _gesture <= 0.0, delta * Game.time_scale)
	_animate(delta, moving)
	_gesture = maxf(0,_gesture-delta*Game.time_scale)
	carry.tick(delta*Game.time_scale,shop.counter,_stand_base() if _returning and not moving else Vector3.INF)
	if kind == "groomer" and state != State.LEAVE and state != State.GONE:
		_groom_tick(delta, moving)
		return
	match state:
		State.ENTER:
			if not moving:
				if inspector or kind in ["child","complainer","thief"]:
					_next_browse()
				elif kind in ["normal", "regular"] and _rng.randf() < 0.3 and _reserve_cart():
					# Çok alışveriş yapacak: kapının önündeki arabalardan birini alır, daha çok rafa uğrar
					_cart = true
					for sh in shop.shelves:
						if not _to_visit.has(sh) and Game.shelf_total(sh.entry()) > 0 and _to_visit.size() < 5:
							_to_visit.append(sh)
					_go(_stand_front())
					state = State.PICKUP
				else:
					for fixture in shop.nodes.values():
						if fixture is FurnitureItem and fixture.type == "sepet_standi":
							_stand = fixture
							break
					_go(_stand_front())
					state = State.PICKUP
		State.PICKUP:
			if not moving:
				_face(_stand_base())
				if not _picking:
					_picking = true
					if _cart and is_instance_valid(_cart_fixture):
						_cart_fixture.show_parked_cart(false)
						carry.pickup(_cart_fixture.global_position, 0.4, true)
						carry.crate.global_rotation.y = _cart_fixture.global_rotation.y
						_gesture = 0.6
					else:
						_cart = false
						_play_once("sepet_al")
						carry.pickup(_stand_base())
				elif _gesture <= 0:
					_next_browse()
		State.BROWSE:
			if not moving:
				state = State.LOOK
				_look_timer = _rng.randf_range(3.0, 6.0)
				if is_instance_valid(_current):
					var previous := basket.size()
					_face(_current.look_target())
					_look_anim = _look_level(_current)
					if inspector and _current is Aquarium:
						_inspect(_current)
					elif _current is Aquarium:
						_evaluate_tank(_current)
					elif _current is Shelf:
						_evaluate_shelf(_current)
					if basket.size() > previous:
						var added := basket.slice(previous)
						_collect(added)
						var reaches: int = carry.reach_count(added)
						if reaches > 0:
							_play_once(_reach_level(added), reaches * Carry.REACH_LEN)
							_look_timer = maxf(_look_timer, reaches * Carry.REACH_LEN + 0.5)
		State.LOOK:
			_look_timer -= delta * Game.time_scale
			if _tapping > 0.0 and is_instance_valid(_tap_aq):
				_tapping -= delta * Game.time_scale
				_tap_aq.scare()
				for f in TankSim.living(Game.tanks[_tap_aq.tank_id]):
					f.health = max(1.0, f.health - 0.6 * delta * Game.time_scale)
				if _bubble_timer <= 0.0:
					say("Tık tık tık!", 1.0)
				if _tapping <= 0.0:
					_look_timer = 0.5
			if not question.is_empty():
				_question_timer -= delta * Game.time_scale
				if _bubble_timer <= 0.0:
					say("Bir sorum var! (bana bak)", 1.5)
				if _question_timer <= 0.0:
					question = {}
					say("Neyse, kimse ilgilenmiyor...", 2.5)
					Game.change_reputation(-0.5)
				else:
					return
			if _look_timer <= 0.0 and _tapping <= 0.0:
				_next_browse()
		State.QUEUE:
			if not moving and shop.counter:
				_face(shop.counter.register_face())
				wait_time -= delta * Game.time_scale * 0.5
				if wait_time <= 0.0:
					_give_up()
		State.REGISTER:
			if not moving:
				if shop.counter:
					_face(shop.counter.register_face())
				if carry.crate and not carry.desk:
					carry.put_on_desk()
					if not carry.cart_mode:
						_play_once("sepet_birak")
				if haggle == null:
					wait_time -= delta * Game.time_scale
					var frac: float = wait_time / wait_max
					_register_call(delta, frac)
					if frac < 0.3:
						_bubble.text = "Hadi ama!"
					elif frac < 0.6:
						_bubble.text = "Bakar mısınız?"
					else:
						_bubble.text = "Hesap lütfen ✓"
					if wait_time <= 0.0:
						_give_up()
		State.LEAVE:
			if not moving:
				if _bagging:
					# Poşeti tezgâhtan alıyor; bitince çıkışa yürür
					if _gesture > 0:
						return
					_bagging = false
					_path = shop.path(position, shop.entrance)
					_path.append(shop.outside + Vector3(_rng.randf_range(-6, 6), 0, 0))
					return
				if _returning:
					# Ödemeden çıkan müşteri sepeti stanta geri bırakır
					if not _dropping:
						_face(_stand_base())
						if not carry.cart_mode:
							_play_once("sepet_birak")
						_dropping = true
						return
					if _gesture > 0:
						return
					_returning = false
					carry.crate.visible = false
					_path = shop.path(position,shop.entrance)
					_path.append(shop.outside)
					return
				state = State.GONE
				left_shop.emit(self)
				queue_free()


func _reserve_cart() -> bool:
	_cart_fixture = shop.available_cart()
	if not is_instance_valid(_cart_fixture):
		return false
	_cart_fixture.set_cart_reserved(true)
	tree_exiting.connect(_release_cart)
	return true


func _release_cart() -> void:
	if is_instance_valid(_cart_fixture):
		_cart_fixture.set_cart_reserved(false)


func _next_browse() -> void:
	while not _to_visit.is_empty():
		_current = _to_visit.pop_front()
		if not is_instance_valid(_current):
			continue
		# Rafta elini uzatabileceği kadar yaklaşır, akvaryuma biraz uzaktan bakar
		var vp: Vector3 = _current.reach_point() if _current is Shelf else _current.view_point()
		vp.y = 0
		var off: Vector3 = _current.global_transform.basis.x * _rng.randf_range(-0.4, 0.4)
		_go(vp + off)
		state = State.BROWSE
		return
	_go_queue()


func _evaluate_tank(aq: Aquarium) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	var alive: Array = TankSim.living(t)
	if kind == "child":
		_tapping = _rng.randf_range(6.0, 10.0)
		_tap_aq = aq
		_look_timer = _tapping + 1.0
		return
	if (kind == "normal" or kind == "regular") and not alive.is_empty() and _rng.randf() < 0.2:
		question = Quiz.make(_rng, TankSim.species_in(t))
		_question_timer = 25.0
		_look_timer = 25.0
		say("Bir sorum var! (bana bak)", 3.0)
	if alive.is_empty():
		say("Bu tank boş...")
		return
	var picky: float = profile.picky
	if t.dirt > 75.0 - picky * 25.0:
		say("Su çok kirli, yazık balıklara.")
		Game.change_reputation(-0.6)
		return
	if t.sick:
		say("Balıklarda beyaz benek var!")
		Game.change_reputation(-1.0)
		return
	var dead: int = TankSim.dead_count(t)
	if dead > 0:
		say("Iyy, ölü balık var!")
		Game.change_reputation(-1.5)
		return
	var appeal: float = TankSim.appeal(t)
	if not t.get("light", false) and _rng.randf() < 0.6:
		say("Bu tank çok karanlık, hiçbir şey görünmüyor.")
		return
	if t.get("decor", []).is_empty() and str(t.get("gravel", "")) == "" and _rng.randf() < 0.4:
		say("Bomboş cam kutu... Hiç özenilmemiş.")
	# Balık seç
	var reserved: Array = main.reserved_uids()
	var choices: Array = alive.filter(func(f): return not reserved.has(int(f.uid)) and f.growth > 0.3)
	if choices.is_empty():
		return
	var rares: Array = choices.filter(func(f): return f.get("rare", false))
	if not rares.is_empty() and _rng.randf() < 0.6:
		var rf: Dictionary = rares[0]
		if _rng.randf() < Game.price_reject_chance(str(rf.species)) * 0.6:
			say("Nadir ama bu fiyat da fazla...")
			return
		basket.append({"type": "fish", "tank": aq.tank_id, "uid": int(rf.uid), "species": rf.species})
		say("Vay! Şu %s %s'yı istiyorum, ne kadar?" % [rf.get("rare_name", "Nadir"), FishDB.display_name(rf.species)])
		return
	var sp: String = choices[_rng.randi_range(0, choices.size() - 1)].species
	var same: Array = choices.filter(func(f): return f.species == sp and not f.get("rare", false))
	if same.is_empty():
		return
	var want: int = 1
	var s: Dictionary = FishDB.get_species(sp)
	if float(s.schooling) > 0.6:
		want = _rng.randi_range(3, 6)
	elif s.value < 80:
		want = _rng.randi_range(1, 3)
	want = min(want, same.size())
	var avg_h := 0.0
	for i in want:
		avg_h += same[i].health
	avg_h /= max(1, want)
	if avg_h < 55.0 + picky * 20.0:
		say("Bunlar biraz halsiz görünüyor.")
		return
	if regular_name != "" and float(Game.regular(regular_name).get("loyalty", 0)) > 70.0:
		want = min(want + 1, same.size())
	var rej: float = Game.price_reject_chance(sp) * (0.6 + float(profile.stingy) * 0.8)
	if rej > 0.0 and _rng.randf() < rej:
		say(["Bu fiyata çok pahalı.", "Fiyatlar uçmuş burada!", "Başka yerde daha ucuzu var."][_rng.randi_range(0, 2)], 3.0)
		return
	if _rng.randf() < clamp(0.3 + appeal * 0.0065 + _happy_bonus - min(rej, 0.0), 0.2, 0.97):
		for i in want:
			basket.append({"type": "fish", "tank": aq.tank_id, "uid": int(same[i].uid), "species": sp})
		var special := {"palyaco": "Aaa Nemo! Bunu alıyorum!", "cerrah": "Dory'yi buldum!", "arowana": "Vay be, ejderha balığı!", "pirana": "Pirana mı bu? Harika!", "denizati": "Deniz atı! Çok narin..."}
		if special.has(sp) and _rng.randf() < 0.7:
			say(special[sp])
		else:
			say("%d tane %s alayım." % [want, s.name] if want > 1 else "Şu %s çok güzel!" % s.name)
	else:
		say(["Güzelmiş.", "Hmm...", "Çok tatlılar!"][_rng.randi_range(0, 2)], 2.5)
		_maybe_special_order(t)


## Aradığını bulamayan müşteri bazen özel sipariş verir.
func _maybe_special_order(t: Dictionary) -> void:
	if kind != "normal" and kind != "regular":
		return
	if _rng.randf() > 0.12 or Game.special_orders.size() >= 4:
		return
	var pool: Array = FishDB.salt_ids(bool(t.get("salt", false))).filter(func(x): return Game.is_unlocked("fish", x))
	if pool.is_empty():
		return
	var sp: String = pool[_rng.randi_range(0, pool.size() - 1)]
	var qty: int = _rng.randi_range(2, 4) if TankSim.space_of(sp) <= 2 else 1
	var o := {"id": Game.rng.randi(), "name": profile.title, "species": sp, "qty": qty, "ready": Game.day + 1, "due": Game.day + 3}
	Game.special_orders.append(o)
	say("Bana %d %s bulabilir misiniz? İki üç güne uğrarım." % [qty, FishDB.display_name(sp)], 4.5)
	Game.notify.emit("Özel sipariş: %s, %d %s istiyor (en geç Gün %d). Getirirsen %%50 fazla öder." % [o.name, qty, FishDB.display_name(sp), o.due], "info")


func _evaluate_shelf(sh: Shelf) -> void:
	var e: Dictionary = sh.entry()
	var ids: Array = []
	for pid in e.get("shelf", {}):
		if int(e.shelf[pid]) > 0:
			ids.append(pid)
	if ids.is_empty():
		say("Raf bomboş!")
		Game.change_reputation(-0.5)
		return
	if kind != "thief" and _rng.randf() < 0.3:
		say(["Fiyatlara bakıyorum sadece.", "Hmm, şimdilik almayayım."][_rng.randi_range(0, 1)], 2.5)
		return
	ids.shuffle()
	for i in min(_rng.randi_range(2, 4) if _cart else _rng.randi_range(1, 2), ids.size()):
		var pid: String = ids[i]
		if _rng.randf() < Game.price_reject_chance(pid) * (0.6 + float(profile.stingy) * 0.8):
			say("%s bu fiyata alınmaz." % ProductDB.get_product(pid).name, 2.5)
			continue
		e.shelf[pid] = int(e.shelf[pid]) - 1
		if e.shelf[pid] <= 0:
			e.shelf.erase(pid)
		basket.append({"type": "product", "id": pid, "shelf": sh.furniture_uid})
	Game.stock_changed.emit()
	if kind == "thief":
		_steal()
		return
	say("Bunu da alayım.", 2.0)


func _steal() -> void:
	_to_visit.clear()
	var n: int = basket.size()
	if Game.has_furniture("kamera"):
		Sfx.play("alarm")
		say("Eyvah, kamera!", 2.5)
		Game.notify.emit("HIRSIZ! Güvenlik kamerası yakaladı, %d ürün geri alındı." % n, "good")
		Game.change_reputation(0.5)
		_leave()  # ürünler rafa geri konur
	else:
		Game.stats.stolen += n
		basket.clear()
		state = State.LEAVE
		_speed *= 1.6
		_path = shop.path(position, shop.entrance)
		_path.append(shop.outside + Vector3(_rng.randf_range(-6, 6), 0, 0))


func _go_queue() -> void:
	if kind == "complainer":
		_join_counter()
		return
	if kind == "special":
		_fill_special_basket()
		if basket.is_empty():
			if Game.day >= int(special_order.due):
				say("Sözünüzü tutmadınız! Bir daha gelmem.", 4.0)
				Game.special_orders.erase(special_order)
				Game.change_reputation(-3.0)
			else:
				say("Henüz gelmemiş. Yarın tekrar uğrarım.", 3.5)
			_leave()
			return
		say("Harika, buldunuz!", 2.5)
	if kind == "child":
		_leave()
		return
	if inspector:
		_inspection_result()
		state = State.LEAVE
		_path = shop.path(position, shop.entrance)
		_path.append(shop.outside)
		return
	if not basket.is_empty() and shop.counter == null:
		say("Kasa bile yok, nereye ödeyeceğim?")
		Game.record_lost_customer(true)
		_leave()
		return
	if basket.is_empty():
		say(["Bugünlük bakmaya geldim.", "Sonra uğrarım.", "Aradığımı bulamadım."][_rng.randi_range(0, 2)])
		Game.record_lost_customer(false)
		_leave()
		return
	_join_counter()


func _join_counter() -> void:
	if shop.counter == null:
		_leave()
		return
	wait_max = 60.0 * float(profile.patience)
	wait_time = wait_max
	state = State.QUEUE
	main.join_queue(self)


func _fill_special_basket() -> void:
	var need: int = int(special_order.qty)
	var reserved: Array = main.reserved_uids()
	var found: Array = []
	for aq in shop.aquariums:
		var t: Dictionary = Game.tanks[aq.tank_id]
		if t.get("quarantine", false):
			continue
		for f in TankSim.living(t):
			if f.species == special_order.species and f.health > 50.0 and not reserved.has(int(f.uid)) and found.size() < need:
				found.append({"type": "fish", "tank": aq.tank_id, "uid": int(f.uid), "species": f.species, "mult": 1.5})
	if found.size() >= need:
		basket = found
		_collect(found)


## main sıra düzenini değiştirdiğinde çağırır.
func set_queue_slot(index: int) -> void:
	_queue_index = index
	if state != State.QUEUE and state != State.REGISTER:
		return
	if shop.counter == null:
		return
	if index == 0:
		state = State.REGISTER
		_go(shop.counter.register_point(), true)
		if wait_time < wait_max * 0.6:
			wait_time = wait_max * 0.6
	else:
		state = State.QUEUE
		_go(shop.counter.queue_point(index - 1), true)


func basket_value() -> int:
	var total := 0
	for item in basket:
		total += item_value(item)
	return total


func item_value(item: Dictionary) -> int:
	if item.type == "product":
		var pv: int = int(round(float(ProductDB.get_product(item.id).price) * Game.get_markup(str(item.id))))
		if Game.campaign.get("target", "") == "products":
			pv = int(pv * (1.0 - float(Game.campaign.pct) / 100.0))
		return pv
	var f: Dictionary = main.find_fish(int(item.tank), int(item.uid))
	if f.is_empty() or not f.alive:
		return 0
	var v: float = FishDB.fish_value(f) * float(item.get("mult", 1.0)) * Game.get_markup(str(f.species))
	if Game.campaign.get("target", "") == "fish":
		v *= 1.0 - float(Game.campaign.pct) / 100.0
	return int(v)


## Satış öncesi: ölen/satılamayan kalemleri sepetten çıkar.
func validate_basket() -> void:
	var keep: Array = []
	for item in basket:
		if item.type == "product":
			keep.append(item)  # raftan alındı, elinde
		else:
			var f: Dictionary = main.find_fish(int(item.tank), int(item.uid))
			if not f.is_empty() and f.alive:
				keep.append(item)
	if keep.size() != basket.size() and carry.crate:
		_fish_visibility(basket.filter(func(item): return item not in keep),true)
		carry.empty_unpaid()
		carry.collect(keep)
	basket = keep


func start_haggle() -> Haggle:
	validate_basket()
	if basket.is_empty():
		return null
	haggle = Haggle.new(basket_value(), float(profile.stingy), Game.reputation, _rng)
	return haggle


func finish_sale() -> void:
	carry.paid = true
	if regular_name != "":
		Game.change_loyalty(regular_name, 5.0)
	if kind == "special":
		Game.special_orders.erase(special_order)
		Game.notify.emit("Özel sipariş teslim edildi!", "good")
		Game.add_xp(60, "özel sipariş")
		Game.stats.specials = int(Game.stats.get("specials", 0)) + 1
	haggle = null
	say(["Teşekkürler, iyi günler!", "Kolay gelsin!", "Yine gelirim."][_rng.randi_range(0, 2)])
	basket.clear()
	_leave()


func _give_up() -> void:
	if regular_name != "":
		Game.change_loyalty(regular_name, -10.0)
	angry = true
	say("Bu ne yavaşlık! Gidiyorum.")
	Game.record_lost_customer(true)
	_leave()


func walk_out_calm() -> void:
	haggle = null
	_leave()


func walk_out_angry() -> void:
	haggle = null
	angry = true
	Game.record_lost_customer(true)
	_leave()


func _leave() -> void:
	if state == State.LEAVE or state == State.GONE:
		return
	main.leave_queue(self)
	if not carry.paid:
		_fish_visibility(basket,true)
		carry.empty_unpaid()
	# Ödenmemiş ürünleri rafa (raf yoksa depoya) geri koy
	for item in basket:
		if item.type == "product":
			var e: Dictionary = Game.furniture_by_uid(int(item.get("shelf", -1)))
			if not e.is_empty() and e.has("shelf"):
				e.shelf[item.id] = int(e.shelf.get(item.id, 0)) + 1
			else:
				Game.stock[item.id] = int(Game.stock.get(item.id, 0)) + 1
	if not basket.is_empty():
		Game.stock_changed.emit()
	basket.clear()
	state = State.LEAVE
	if carry.paid and carry.crate and carry.desk and shop.counter:
		# Ödedi: poşeti alır, sepet girişteki standa döner.
		carry.pack_to_go(shop.counter)
		carry.return_basket(_stand_base())
		_path.clear()
		_face(shop.counter.register_face())
		_play_once("poset_al")
		_bagging = true
		return
	carry.desk = false
	if carry.crate:
		_returning = true
		_go(_stand_front())
		return
	_path = shop.path(position, shop.entrance)
	_path.append(shop.outside + Vector3(_rng.randf_range(-6, 6), 0, 0))


## Ödeme alınabilir mi: kasada ve yürümüyor (kısa bir jest/el hareketi ödemeyi engellemez)
func can_pay() -> bool:
	return state == State.REGISTER and _path.is_empty()


func is_waiting_at_register() -> bool:
	return state == State.REGISTER and _path.is_empty() and (not carry.crate or (carry.desk and _gesture <= 0))


# ------------------------------------------------------------------ Hareket

func _follow_path(delta: float) -> bool:
	if _path.is_empty():
		walk_vel = Vector3.ZERO
		return false
	var target: Vector3 = _path[0]
	var to := target - position
	to.y = 0
	var d := to.length()
	if d < 0.05:
		position = Vector3(target.x, position.y, target.z)
		_path.pop_front()
		return not _path.is_empty()
	var step: float = min(d, _speed * delta)
	var dir := to / d
	# Önünde başka müşteri varsa içinden geçme: yavaşla ve sağından dolaş
	var block := _blocker(dir)
	if block:
		var away: Vector3 = position - block.position
		away.y = 0
		var dist := away.length()
		var bv: Vector3 = block.get("walk_vel") if block.get("walk_vel") != null else Vector3.ZERO
		if bv.dot(dir) > 0.3 * _speed:
			# aynı yöne yürüyor: geçmeye çalışma, arkasından mesafeyi koruyarak takip et
			step = minf(step, maxf(0.0, dist - 0.62))
		elif bv.dot(dir) < -0.3 * _speed or bv.length() < 0.05 or block.get_instance_id() < get_instance_id():
			# karşıdan geliyorsa ikisi de sağa kayar; duran birine de yol verir
			# duran birine ya da önceliği olan karşıdakine yol ver: yavaşla, sağından dolaş
			var right := Vector3(-dir.z, 0, dir.x)
			var slide := (right * 0.7 + away.normalized() * 0.3).normalized()
			position += slide * step * 0.7
			step *= 0.3
	walk_vel = dir * (step / maxf(delta, 0.0001))
	position += dir * step
	_keep_apart()
	var want := Basis.looking_at(dir, Vector3.UP)
	transform.basis = transform.basis.orthonormalized().slerp(want, clamp(delta * 8.0, 0.0, 1.0))
	return true


## Kesin sınır: başka bir müşteriye ya da köpeğe 0,45 m'den fazla yaklaşma; yaklaştıysan geri çekil.
## Geri çekilirken gezilebilir alanda kal (eşyanın içine itilme).
func _keep_apart() -> void:
	if main == null:
		return
	var push := Vector3.ZERO
	var others: Array = main.customers.duplicate()
	if shop and is_instance_valid(shop.dog):
		others.append(shop.dog)
	for o in others:
		if o == self or not is_instance_valid(o):
			continue
		var v: Vector3 = global_position - o.global_position
		v.y = 0
		var d := v.length()
		if d < 0.45:
			push += (v / d if d > 0.001 else Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()) * (0.45 - d)
	if push == Vector3.ZERO:
		return
	var p := global_position + push * 0.6
	var map: RID = get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) > 0:
		var cp: Vector3 = NavigationServer3D.map_get_closest_point(map, p)
		p = Vector3(cp.x, global_position.y, cp.z)
	global_position = p


## Yürüme yönünde 0,8 m içinde, önümüzde duran ya da yürüyen bir müşteri
func _blocker(dir: Vector3) -> Node3D:
	if main == null:
		return null
	var others: Array = main.customers.duplicate()
	if shop and is_instance_valid(shop.dog):
		others.append(shop.dog)
	for o in others:
		if o == self or not is_instance_valid(o):
			continue
		var v: Vector3 = o.global_position - global_position
		v.y = 0
		var dist := v.length()
		if dist > 0.01 and dist < 0.8 and v.dot(dir) / dist > 0.45:
			return o
	return null


func _face(p: Vector3) -> void:
	var to := p - position
	to.y = 0
	if to.length() > 0.01:
		transform.basis = Basis.looking_at(to.normalized(), Vector3.UP)
		if carry.crate:
			carry.tick(0.0, shop.counter)  # dönünce sepet aynı karede yanına gelsin


func _animate(delta: float, moving: bool) -> void:
	if _anim:
		var holding: bool = carry.crate != null and carry.crate.visible and not carry.desk and not (_returning and _dropping)
		var bag: bool = carry.paper != null and is_instance_valid(carry.paper)
		var suffix := "_sepet" if holding and not carry.cart_mode else ("_poset" if bag else "")
		var want_anim: String
		if _gesture > 0 and _once != "":
			want_anim = _once
		elif moving:
			want_anim = _walk_anim + suffix
		elif state == State.LOOK and _current is Aquarium:
			want_anim = _look_anim + ("_sepet" if holding and not carry.cart_mode else "")
		elif _phone_lover and suffix == "" and (state == State.QUEUE or state == State.REGISTER) and haggle == null:
			want_anim = "telefon"
		else:
			want_anim = _idle_anim + suffix
		if not _anim.has_animation(want_anim):
			want_anim = _walk_anim if moving else _idle_anim
		# Tek seferlik hareket bittiyse ve süre kaldıysa (ikinci ürün) yeniden oynat
		if want_anim != "" and (_anim.current_animation != want_anim or (want_anim == _once and not _anim.is_playing())):
			_anim.play(want_anim, 0.3)
		_anim.speed_scale = (Game.time_scale * _speed / RocketboxAnim.WALK_SPEED) if moving else Game.time_scale
		return
	if moving:
		_walk_phase += delta * _speed * 5.5 * Game.time_scale
	else:
		_walk_phase = lerp(_walk_phase, round(_walk_phase / PI) * PI, clamp(delta * 6.0, 0.0, 1.0))
	var swing: float = sin(_walk_phase) * 0.5
	if _legs.size() == 2:
		_legs[0].rotation.x = swing
		_legs[1].rotation.x = -swing
		_arms[0].rotation.x = -swing * 0.7
		_arms[1].rotation.x = swing * 0.7


# ------------------------------------------------------------------ Hareket seçimi

## Tek seferlik hareketi başlatır; 'secs' boyunca sürer (birden çok ürün alırken tekrarlanır).
func _play_once(anim_name: String, secs: float = -1.0) -> void:
	_once = anim_name
	if secs < 0.0:
		secs = _anim.get_animation(anim_name).length if _anim and _anim.has_animation(anim_name) else 1.0
	_gesture = secs
	if _anim and _anim.has_animation(anim_name):
		_anim.play(anim_name, 0.25)


## Akvaryumun yüksekliğine göre bakış: alttakine çömelir, üsttekine başını kaldırır.
func _look_level(target: Node3D) -> String:
	if not target is Aquarium:
		return "bak_orta"
	var h: float = target.look_target().y - global_position.y
	if h < 0.75:
		return "bak_alt"
	if h > 1.5:
		return "bak_ust"
	return "bak_orta"


## Alınan ürünün raftaki yüksekliğine göre uzanma: alt kat çömelerek, üst kat yukarı uzanarak.
func _reach_level(items: Array) -> String:
	if not _current is Shelf:
		return "al_orta"
	var h := 1.0
	for item in items:
		if item.type == "product":
			h = (_current as Shelf).product_height(item.id) - global_position.y
			break
	if h < 0.5:
		return "al_alcak"
	if h > 1.25:
		return "al_yuksek"
	return "al_orta"
