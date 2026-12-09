class_name PetKennels
extends Node3D
## Kedi & Köpek Odası (eski depo): arka duvar boyunca camlı bölmeler.
##
## - Bölme verisi Game.kennels'ta. Bu düğüm görüntü, etkileşim ve satış müşterisini yönetir.
## - Bölmeye bakıp etkileşince menü açılır: boşsa hayvan sipariş et; doluysa besle, fiyat belirle, tasma tak.
## - Tasmalı hayvan oyuncunun peşinden gelir; bölmesine dönüp "Geri koy" deyince yerine girer.
## - Dükkân açıkken arada bir müşteri odaya gelir, bölmeye bakar, sorar. Fiyat değerine yakınsa satın alır.
## Model: assets/models/props/kedi_kopek_bolme.glb (Blender, tools/blender/kedi_kopek_bolme.py)

const MODEL := "res://assets/models/props/kedi_kopek_bolme.glb"
const W := 1.38      ## bölme genişliği
const D := 1.15      ## derinlik
const H := 1.95
const PET_RADIUS := 0.3

var shop: Shop
var _pets: Dictionary = {}      ## slot -> AdoptionPen.PenPet
var _plates: Array = []         ## slot -> Label3D (plakanın üstünde)
var _toys: Dictionary = {}      ## slot -> PetToy (kedide yün yumağı, köpekte top)
var leash_slot: int = -1
var _buyer: KennelBuyer
var _buyer_timer: float = 40.0
var _rng := RandomNumberGenerator.new()


func setup(s: Shop) -> void:
	shop = s
	_rng.randomize()
	for i in Game.KENNEL_COUNT:
		var x: float = i * W
		if ResourceLoader.exists(MODEL):
			var m: Node3D = (load(MODEL) as PackedScene).instantiate()
			m.position = Vector3(x, 0, 0)
			add_child(m)
		_build_colliders(x)
		_build_props(x)
		# Plaka (0,9 x 0,24 m): üstte isim, ortada tür, altta fiyat
		var lines: Array = []
		for spec in [[1.81, 52, Color(0.1, 0.12, 0.14)], [1.75, 30, Color(0.35, 0.38, 0.42)], [1.685, 50, Color(0.05, 0.42, 0.25)]]:
			var l := Label3D.new()
			l.position = Vector3(x, spec[0], D * 0.5 + 0.0075)
			l.font_size = spec[1]
			l.pixel_size = 0.00105
			l.modulate = spec[2]
			l.outline_size = 0
			l.double_sided = false
			l.width = 820.0
			l.autowrap_mode = TextServer.AUTOWRAP_OFF
			add_child(l)
			lines.append(l)
		_plates.append(lines)
		var slot := i
		Interactable.create(self, Vector3(W - 0.1, 1.8, 0.14), Vector3(x, 0.95, D * 0.5 + 0.09),
			func(): return _prompt(slot), func(_p): _interact(slot))
	Game.kennels_changed.connect(sync)
	sync()


## Bölme içi: mama ve su kabı (arka sağ), küçük minder (arka sol)
func _build_props(x: float) -> void:
	for it in [["bowl_food", Vector3(x + 0.42, 0.05, -0.4)], ["bowl_water", Vector3(x + 0.24, 0.05, -0.42)]]:
		var n: Node3D = ProductDB.instance_path("pet_aksesuar", it[0], 0.06)
		if n:
			n.position = it[1]
			add_child(n)
	if ResourceLoader.exists(AdoptionPen.BED_MODEL):
		var bed: Node3D = (load(AdoptionPen.BED_MODEL) as PackedScene).instantiate()
		bed.scale = Vector3.ONE * 0.62
		bed.position = Vector3(x - 0.36, 0.052, -0.3)
		add_child(bed)


## Yanlar, arka ve ön cam: yürünmez (ön cam yüksek, hayvan çıkamaz)
func _build_colliders(x: float) -> void:
	var body := StaticBody3D.new()
	add_child(body)
	var parts := [[Vector3(0.03, H, D), Vector3(x - W * 0.5 + 0.015, H * 0.5, 0)], [Vector3(0.03, H, D), Vector3(x + W * 0.5 - 0.015, H * 0.5, 0)],
		[Vector3(W, H, 0.04), Vector3(x, H * 0.5, D * 0.5 - 0.02)]]
	for p in parts:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = p[0]
		cs.shape = sh
		cs.position = p[1]
		body.add_child(cs)


func slot_center(i: int) -> Vector3:
	return to_global(Vector3(i * W, 0.05, -0.02))


## Bölmenin önünde durulacak nokta (müşteri, geri koyma)
func slot_front(i: int) -> Vector3:
	return to_global(Vector3(i * W, 0, D * 0.5 + 0.75))


func sync() -> void:
	for i in Game.KENNEL_COUNT:
		var k: Dictionary = Game.kennels[i]
		var have: AdoptionPen.PenPet = _pets.get(i, null)
		if have and (k.is_empty() or int(have.data.uid) != int(k.uid)):
			if i == leash_slot:
				leash_slot = -1
			if not have.leaving:
				have.queue_free()
			_pets.erase(i)
			have = null
		if not k.is_empty() and have == null:
			var p := AdoptionPen.PenPet.new()
			add_child(p)
			p.center = Vector3(i * W, 0.05, -0.02)
			p.setup(self, k, PET_RADIUS)
			p.set_meta("home", p.position)
			_pets[i] = p
		# Oyuncak: kedide yün yumağı, köpekte top
		var want_cat: int = -1 if k.is_empty() else (0 if Game.KENNEL_KINDS[k.kind].dog else 1)
		var toy: PetToy = _toys.get(i, null)
		if toy and (want_cat == -1 or int(toy.cat) != want_cat):
			toy.queue_free()
			_toys.erase(i)
			toy = null
		if toy == null and want_cat != -1:
			toy = PetToy.new()
			add_child(toy)
			toy.setup(want_cat == 1, Vector3(i * W, 0.05, -0.02), 0.5, _rng)
			_toys[i] = toy
		if _pets.has(i):
			(_pets[i] as AdoptionPen.PenPet).data = k
			(_pets[i] as AdoptionPen.PenPet).toy = toy
		var pl: Array = _plates[i]
		if k.is_empty():
			pl[0].text = "BOŞ BÖLME"
			pl[1].text = "Hayvan getirmek için bak"
			pl[2].text = ""
		else:
			pl[0].text = str(k.name).to_upper()
			pl[1].text = "%s · %s%s" % [Game.KENNEL_KINDS[k.kind].title, k.age, " · AŞILI" if k.get("asi", false) else ""]
			pl[2].text = "%s ₺" % Aquarium._fmt(int(k.price))


func _prompt(i: int) -> String:
	var k: Dictionary = Game.kennels[i]
	if leash_slot == i:
		return "%s'i bölmesine geri koy" % k.name
	if k.is_empty():
		return "Boş bölme: hayvan getir"
	return "%s (%s) · bakım %%%d · fiyat %d ₺" % [k.name, k.age, int(k.care), int(k.price)]


func _interact(i: int) -> void:
	if leash_slot == i:
		put_back()
		return
	if shop.main and shop.main.hud:
		shop.main.hud.open_kennel(self, i)


# ------------------------------------------------------------------ Tasma

func leash(i: int, who: Node3D) -> void:
	if leash_slot >= 0 or not _pets.has(i):
		return
	var p: AdoptionPen.PenPet = _pets[i]
	leash_slot = i
	p.radius = 0.0
	var gp: Vector3 = p.global_position
	remove_child(p)
	shop.add_child(p)
	p.global_position = gp
	p.follow(who)
	Sfx.play3d("kopek_nefes" if Game.KENNEL_KINDS[p.data.kind].dog else "kedi_mirlama", gp + Vector3(0, 0.3, 0), -16.0)
	Game.notify.emit("%s tasmayla peşinden geliyor. Bölmesine dönünce 'Geri koy' de." % p.data.name, "info")


func put_back() -> void:
	if leash_slot < 0 or not _pets.has(leash_slot):
		leash_slot = -1
		return
	var i: int = leash_slot
	var p: AdoptionPen.PenPet = _pets[i]
	leash_slot = -1
	p.queue_free()
	_pets.erase(i)
	# Gezdirmek hayvanı mutlu eder
	var k: Dictionary = Game.kennels[i]
	if not k.is_empty():
		k.care = min(100.0, float(k.care) + 15.0)
	sync()


func is_leashed() -> bool:
	return leash_slot >= 0


# ------------------------------------------------------------------ Satın almaya gelen müşteri

func _process(delta: float) -> void:
	if shop == null or Game.phase != "open" or Net.is_client():
		return   # co-op: sahiplendirme aileleri yalnız ev sahibinde gelir (arkadaşta kukla)
	if _buyer and is_instance_valid(_buyer):
		return
	var full: Array = []
	for i in Game.KENNEL_COUNT:
		if not (Game.kennels[i] as Dictionary).is_empty() and i != leash_slot:
			full.append(i)
	if full.is_empty():
		return
	_buyer_timer -= delta * clamp(Game.time_scale, 1.0, 3.0)
	if _buyer_timer > 0.0:
		return
	_buyer_timer = _rng.randf_range(80.0, 200.0) / float(Game.event_today.get("adopt", 1.0))
	_buyer = KennelBuyer.new()
	shop.add_child(_buyer)
	_buyer.setup(self, full[_rng.randi_range(0, full.size() - 1)], _rng)


func release_to(slot: int, who: Node3D) -> void:
	if not _pets.has(slot):
		return
	var p: AdoptionPen.PenPet = _pets[slot]
	_pets.erase(slot)
	p.leaving = true
	var gp: Vector3 = p.global_position
	remove_child(p)
	shop.add_child(p)
	p.global_position = gp
	p.follow(who)


## Veteriner ziyareti: içeri girer, dolu bölmelerin önünde tek tek durup muayene eder, çıkar.
func spawn_vet() -> void:
	var v := VetVisit.new()
	add_child(v)
	v.setup(self, _rng)


class VetVisit:
	extends Node3D
	var room: PetKennels
	var _stops: Array = []
	var _path: Array = []
	var _wait: float = 0.0
	var _leaving := false
	var _ap: AnimationPlayer

	func setup(r: PetKennels, rng: RandomNumberGenerator) -> void:
		room = r
		var p: String = Customer.CHAR_DIR + "musteri_kadin_%02d.glb" % rng.randi_range(1, 10)
		if ResourceLoader.exists(p):
			var m: Node3D = (load(p) as PackedScene).instantiate()
			m.rotation.y = PI
			add_child(m)
			_ap = RocketboxAnim.setup(m, rng)
			MeshKit.person_shadow(self)
		for i in Game.KENNEL_COUNT:
			if not (Game.kennels[i] as Dictionary).is_empty():
				_stops.append(i)
		global_position = room.shop.outside
		_next()

	func _next() -> void:
		if _stops.is_empty():
			_leaving = true
			_path = room.shop.path(global_position, room.shop.outside)
			return
		_path = room.shop.path(global_position, room.slot_front(int(_stops[0])))

	func _process(delta: float) -> void:
		var dt: float = delta * clamp(Game.time_scale, 1.0, 3.0)
		if _wait > 0.0:
			_wait -= dt
			if _wait <= 0.0:
				_stops.pop_front()
				_next()
			return
		if _path.is_empty():
			if _leaving:
				queue_free()
				return
			# Muayene: bölmeye dönüp eğilir, hayvan sesi
			var i: int = int(_stops[0])
			var c: Vector3 = room.slot_center(i)
			look_at(Vector3(c.x, global_position.y, c.z), Vector3.UP)
			if _ap and _ap.has_animation("bak_alt"):
				_ap.play("bak_alt", 0.3)
			elif _ap and _ap.has_animation("bak_orta"):
				_ap.play("bak_orta", 0.3)
			var k: Dictionary = Game.kennels[i]
			if not k.is_empty():
				Sfx.play3d("kopek_sizlanma" if Game.KENNEL_KINDS[k.kind].dog else "kedi_miyav", c + Vector3(0, 0.3, 0), -12.0)
				var pet = room._pets.get(i)
				if pet and is_instance_valid(pet):
					pet.greet_visitor(self)
			_wait = 3.5
			return
		var t: Vector3 = _path[0]
		var to: Vector3 = t - global_position
		to.y = 0.0
		var d: float = to.length()
		if d < 0.1:
			_path.pop_front()
			return
		global_position += to / d * min(d, RocketboxAnim.WALK_SPEED * dt)
		transform.basis = transform.basis.orthonormalized().slerp(Basis.looking_at(to / d, Vector3.UP), clamp(dt * 6.0, 0.0, 1.0))
		if _ap and _ap.has_animation("walk") and _ap.current_animation != "walk":
			_ap.play("walk", 0.3)


class KennelBuyer:
	extends Node3D
	var room: PetKennels
	var slot: int
	var _path: Array = []
	var _state: String = "come"   ## come | look | leave
	var _look: float = 0.0
	var _asked: int = 0
	var _ap: AnimationPlayer
	var _voice: String = ""
	var _rng: RandomNumberGenerator
	var applicant: Dictionary = {}     ## başvuru kartı (PetMatch.make_applicant)
	var _wait_t: float = 0.0
	var _mark: Label3D
	var _decided := false
	var model_path := ""

	func setup(r: PetKennels, s: int, rng: RandomNumberGenerator) -> void:
		room = r
		slot = s
		_rng = rng
		var female: bool = rng.randf() < 0.5
		var pool: Array = []
		for i in range(1, 11):
			var p: String = Customer.CHAR_DIR + "musteri_%s_%02d.glb" % ["kadin" if female else "erkek", i]
			if ResourceLoader.exists(p):
				pool.append(p)
		if not pool.is_empty():
			model_path = pool[rng.randi_range(0, pool.size() - 1)]
			var m: Node3D = (load(model_path) as PackedScene).instantiate()
			m.rotation.y = PI
			add_child(m)
			_ap = RocketboxAnim.setup(m, rng)
			MeshKit.person_shadow(self)
		_voice = (["kadin_genc", "kadin_orta"] if female else ["erkek_genc", "erkek_orta"])[rng.randi_range(0, 1)]
		global_position = room.shop.outside
		_path = room.shop.path(global_position, room.slot_front(slot))
		Sfx.play("chime", -12.0)
		var top := 0
		for k in Game.kennels:
			if not (k as Dictionary).is_empty():
				top = maxi(top, int(k.price))
		applicant = PetMatch.make_applicant(rng, maxi(top, 4000))
		# Başının üstünde küçük işaret: başvurusuna bakılmayı bekliyor
		_mark = Label3D.new()
		_mark.text = "!"
		_mark.font_size = 64
		_mark.pixel_size = 0.004
		_mark.outline_size = 12
		_mark.modulate = Color(1.0, 0.8, 0.25)
		_mark.outline_modulate = Color(0.15, 0.08, 0.0)
		_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_mark.position = Vector3(0, 2.05, 0)
		_mark.visible = false
		add_child(_mark)
		Interactable.create(self, Vector3(0.7, 1.7, 0.7), Vector3(0, 0.85, 0), get_prompt, interact)

	func talk_ready() -> bool:
		return _state == "look" and not _decided

	func get_prompt() -> String:
		if _state == "look" and not _decided:
			return "%s: başvurusuna bak" % applicant.get("name", "Müşteri")
		return ""

	func interact(_p: Node) -> void:
		if _state != "look" or _decided:
			return
		var hud = room.shop.main.hud if room.shop.main else null
		if hud:
			hud.open_adoption(room, self)

	## Oyuncunun önerdiği bölmedeki yavru (HUD'dan çağrılır)
	func propose(s: int) -> Dictionary:
		if _decided:
			return {}
		_decided = true
		_mark.visible = false
		var res: Dictionary = Game.match_sale(s, applicant)
		if res.get("sold", false):
			_say(34)
			room.release_to(s, self)
			Sfx.play("kaching", -8.0)
		else:
			_say(11)
		_leave()
		return res

	func _say(n: int) -> float:
		return Sfx.voice(_voice, n, global_position + Vector3(0, 1.6, 0))

	func _play(n: String) -> void:
		if _ap and _ap.has_animation(n) and _ap.current_animation != n:
			_ap.play(n, 0.3)

	func _process(delta: float) -> void:
		var dt: float = delta * clamp(Game.time_scale, 1.0, 3.0)
		match _state:
			"come", "leave":
				if _walk(dt):
					if _state == "leave":
						queue_free()
						return
					_state = "look"
					_look = 0.0
					_play("bak_orta")
					var c: Vector3 = room.slot_center(slot)
					look_at(Vector3(c.x, global_position.y, c.z), Vector3.UP)
			"look":
				if _decided:
					return
				_look += dt
				if _look > 1.0 and _asked == 0:
					_asked = 1
					_mark.visible = true
					_say([27, 28, 30, 31][_rng.randi_range(0, 3)])
					Game.notify.emit("%s yavru sahiplenmek istiyor. Kedi-köpek odasında başvurusuna bak!" % applicant.name, "info")
				elif _look > 20.0 and _asked == 1:
					_asked = 2
					_say([33, 28, 29][_rng.randi_range(0, 2)])
				elif _look > 75.0:
					# Kimse ilgilenmedi: kendi seçer (en çok baktığı bölme)
					var k: Dictionary = Game.kennels[slot]
					if k.is_empty() or room.leash_slot == slot:
						_decided = true
						_mark.visible = false
						_leave()
						return
					propose(slot)

	func _decide(k: Dictionary) -> void:
		var ratio: float = float(k.price) / float(max(1, Game.kennel_value(k)))
		var chance: float = 0.9 if ratio <= 1.0 else (0.5 if ratio <= 1.2 else (0.15 if ratio <= 1.4 else 0.0))
		if _rng.randf() < chance:
			_say(34)
			Game.sell_kennel_pet(slot)
			room.release_to(slot, self)
			Sfx.play("kaching", -8.0)
		else:
			_say(4)
			Game.notify.emit("Müşteri %s'e baktı ama fiyatı pahalı buldu (%d ₺)." % [k.name, int(k.price)], "info")
		_leave()

	func _leave() -> void:
		_state = "leave"
		_path = room.shop.path(global_position, room.shop.outside)

	func _walk(dt: float) -> bool:
		if _path.is_empty():
			return true
		var t: Vector3 = _path[0]
		var to: Vector3 = t - global_position
		to.y = 0.0
		var d: float = to.length()
		if d < 0.1:
			_path.pop_front()
			return _path.is_empty()
		global_position += to / d * min(d, RocketboxAnim.WALK_SPEED * dt)
		var want := Basis.looking_at(to / d, Vector3.UP)
		transform.basis = transform.basis.orthonormalized().slerp(want, clamp(dt * 6.0, 0.0, 1.0))
		_play("walk")
		return false
