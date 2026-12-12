class_name Employee
extends Node3D
## Çalışan: kasiyer kasada bekleyen müşteriye satış yapar,
## bakımcı tankları dolaşıp yem verir, ölü balıkları çıkarır, kirli suyu değiştirir.

## Rocketbox karakterleri (MIT): kasiyer ve bakımcı
## Önlük Blender'da karakterin gövdesinden üretildi, iskelete bağlı (tools/blender/personel_onluk.py)
const CHARACTERS := ["res://assets/models/characters/kasiyer_kadin_onluk.glb", "res://assets/models/characters/bakimci_erkek_onluk.glb"]

const StaffApron = preload("res://scripts/world/staff_apron.gd")

var role: String = "kasiyer"
var profile: Dictionary = {}
var appearance_path := ""   ## müşteriler aynı kişiyi giymesin
var main: Node
var shop: Shop
var _anim: AnimationPlayer
var _walk: String = ""
var _idle: String = ""
var _path: Array = []
var _wait: float = 0.0
var _work_timer: float = 3.0
var _target: Aquarium
var _label: Label3D


func setup(r: String, m: Node, s: Shop) -> void:
	role = r
	main = m
	shop = s
	profile = Game.staff_profile(role)
	if profile.is_empty():
		profile = StaffDB.default_profile(role)
	var model: String = str(profile.get("model", "kasiyer_kadin"))
	appearance_path = "res://assets/models/characters/%s.glb" % model
	var path: String = StaffDB.model_path(model)
	if not ResourceLoader.exists(path):
		path = CHARACTERS[0 if role == "kasiyer" else 1]
	if ResourceLoader.exists(path):
		var inst: Node3D = (load(path) as PackedScene).instantiate()
		inst.rotation.y = PI
		add_child(inst)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11 + int(profile.get("id", 0))
		_anim = RocketboxAnim.setup(inst, rng)
		if StaffDB.has_baked_apron(model):
			_apron_physics(inst)
		else:
			var apron := StaffApron.new()
			add_child(apron)
			apron.setup(inst)
		if _anim:
			_walk = "walk"
			_idle = "idle"
	MeshKit.person_shadow(self)
	_label = Label3D.new()
	_label.visible = false
	_label.text = "%s\n%s" % [str(profile.get("name", "")), "Kasiyer" if role == "kasiyer" else "Görevli"]
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 30
	_label.pixel_size = 0.0028
	_label.modulate = Color(0.6, 1.0, 0.95)
	_label.outline_size = 8
	_label.position = Vector3(0, 1.95, 0)
	add_child(_label)


func _station() -> Vector3:
	if shop.counter:
		return shop.counter.cashier_point()
	return Vector3(3, 0, 3)


func _process(delta: float) -> void:
	var dt: float = delta * Game.time_scale
	var moving := _follow(dt)
	if _anim:
		var want: String = _walk if moving else _idle
		if not moving and role != "kasiyer" and _target and is_instance_valid(_target):
			want = "bak_orta"  # bakımcı tanka bakıyor
		if want != "" and _anim.current_animation != want:
			_anim.play(want, 0.25)
		_anim.speed_scale = Game.time_scale * (1.3 * speed_mult() / RocketboxAnim.WALK_SPEED if moving else 1.0)
	if role == "kasiyer":
		_cashier(dt, moving)
	else:
		_keeper(dt, moving)


func _cashier(dt: float, moving: bool) -> void:
	if shop.counter == null:
		return
	if not moving and global_position.distance_to(_station()) > 0.3:
		_path = shop.path(global_position, _station())
		return
	if not moving and shop.counter:
		_face(shop.counter.register_point())
	var c: Customer = main.customer_at_register()
	if c == null or (main.hud and main.hud.is_blocking()):
		_wait = 0.0
		return
	# Oyuncuya önce bir şans tanır, sonra kendisi satar (kasiyerlik yeteneği bekleme süresini kısaltır).
	_wait += dt
	if _wait > cashier_delay():
		_wait = 0.0
		if c.kind == "complainer":
			main.resolve_complaint(c, true)
			Game.notify.emit("Kasiyer şikâyetçi müşteriye para iadesi yaptı.", "info")
			return
		# Tezgâhtaki satışı kasiyer kendisi okutur, parayı alır, para üstünü verir
		_sale_effects()
		if is_instance_valid(main.checkout):
			main.checkout.autoplay = true
			return
		c.validate_basket()
		if c.basket.is_empty():
			c.walk_out_angry()
			return
		var price: int = c.basket_value()
		main.complete_sale(c, price)
		Game.notify.emit("Kasiyer sattı: +%d ₺" % price, "good")


## Kasiyerlik 10 → 3 sn, 5 → 6 sn, 1 → 8,4 sn
func _who() -> String:
	return str(profile.get("name", "Görevli")).get_slice(" ", 0)


func cashier_delay() -> float:
	return 9.0 - 6.0 * Game.skill(role, "kasa")


## Güler yüz itibarı artırır; dikkat düşükse arada para üstü yanlış verilir.
func _sale_effects() -> void:
	var smile: float = Game.skill(role, "guler")
	if absf(smile - 0.5) > 0.05:
		Game.change_reputation((smile - 0.5) * 0.6)
	var care: float = Game.skill(role, "dikkat")
	if care < 0.5 and randf() < (0.5 - care) * 0.5:
		var lost: int = randi_range(5, 25)
		Game.add_money(-lost)
		Game.notify.emit("%s para üstünü yanlış verdi: -%d ₺" % [str(profile.get("name", "Kasiyer")), lost], "warn")


## Hız yeteneği: 1 → ×0,76, 5 → ×1, 10 → ×1,3
func speed_mult() -> float:
	return 0.7 + 0.6 * Game.skill(role, "hiz")


## Dükkân görevlisi (eski bakımcı): sırayla iş seçer ve yerine yürüyüp yapar:
##  1) tanklar: ölüleri çıkarır, aç balığı besler, kirli suyu değiştirir
##  2) satılık bölmelerdeki kedi-köpekleri besler ve sever (günde bir)
##  3) kapıya gelen ürün kolilerini depoya taşır
##  4) azalan rafları depodan doldurur
##  5) depoda biten ürünü (Game.settings.auto_order açıksa) günlük bütçe sınırı içinde sipariş eder
var _job: Dictionary = {}        ## {"kind", "pos", "look", ...}


func _keeper(dt: float, moving: bool) -> void:
	if moving:
		return
	if _target and is_instance_valid(_target):
		_wait -= dt
		_face(_target.look_target())
		if _wait <= 0.0:
			_care(_target)
			_target = null
		return
	if not _job.is_empty():
		_wait -= dt
		if _job.has("look"):
			_face(_job.look)
		if _wait <= 0.0:
			_do_job(_job)
			_job = {}
		return
	_work_timer -= dt
	if _work_timer > 0.0:
		return
	_work_timer = 5.0
	# 1) Tanklar
	for aq in shop.aquariums:
		var t: Dictionary = Game.tanks[aq.tank_id]
		if TankSim.dead_count(t) > 0 or (not TankSim.living(t).is_empty() and t.food < 35.0) or t.dirt > 60.0:
			_target = aq
			_wait = 2.5 / speed_mult()
			var vp: Vector3 = aq.view_point()
			_path = shop.path(global_position, Vector3(vp.x, 0, vp.z))
			return
	# 2) Kedi-köpek bölmeleri
	if shop.kennels:
		for i in Game.kennels.size():
			var k: Dictionary = Game.kennels[i]
			if not k.is_empty() and int(k.cared_day) != Game.day and float(k.care) < 85.0 and Game.money >= Game.ADOPT_CARE_COST * 2:
				_start_job({"kind": "kennel", "slot": i, "look": shop.kennels.slot_center(i)}, shop.kennels.slot_front(i), 3.0)
				return
	# 3) Kapıdaki ürün kolileri
	for b in Game.boxes:
		if not Game.is_animal_box(b):
			_start_job({"kind": "box", "uid": int(b.uid), "look": Shop.DELIVERY}, Shop.DELIVERY + Vector3(0, 0, -0.6), 1.2)
			return
	# 4) Raflar
	for sh in shop.shelves:
		var e: Dictionary = sh.entry()
		if e.is_empty() or not e.has("shelf"):
			continue
		var cap: int = Game.shelf_capacity(e)
		if cap > 0 and Game.shelf_total(e) < int(cap * 0.6) and not _restock_list(e).is_empty():
			_start_job({"kind": "shelf", "uid": int(e.uid), "look": sh.look_target()}, sh.view_point(), 3.0)
			return
	# 5) Sipariş (saatte bir bakar)
	if int(Game.minute) / 60 != _order_hour:
		_order_hour = int(Game.minute) / 60
		_auto_order()


var _order_hour := -1


func _start_job(job: Dictionary, at: Vector3, secs: float) -> void:
	_job = job
	_wait = secs / speed_mult()
	_path = shop.path(global_position, Vector3(at.x, 0, at.z))


func _do_job(job: Dictionary) -> void:
	match str(job.kind):
		"kennel":
			var i: int = int(job.slot)
			if Game.care_kennel(i):
				var k: Dictionary = Game.kennels[i]
				# Hayvan bakımı yeteneği: iyi bakıcı daha çok sever
				k.care = clampf(float(k.care) + (Game.skill(role, "bakim") - 0.5) * 24.0, 0.0, 100.0)
				var dog: bool = Game.KENNEL_KINDS[k.kind].dog
				Sfx.play3d("kopek_mama" if dog else "kedi_mirlama", shop.kennels.slot_center(i), -8.0)
				Game.notify.emit("%s, %s'i besledi ve sevdi." % [_who(), k.name], "info")
		"box":
			for b in Game.boxes:
				if int(b.uid) == int(job.uid):
					Game.boxes.erase(b)
					Game.add_stock(str(b.pid), int(b.n))
					Game.boxes_changed.emit()
					Sfx.play3d("koli", global_position + Vector3(0, 1, 0), -10.0)
					Game.notify.emit("%s koliyi depoya taşıdı: %d %s." % [_who(), int(b.n), ProductDB.get_product(b.pid).name], "info")
					break
		"shelf":
			var e: Dictionary = Game.furniture_by_uid(int(job.uid))
			var moved := 0
			for pid in _restock_list(e):
				moved += Game.stock_shelf(int(job.uid), pid, int(round(3.0 + 7.0 * Game.skill(role, "duzen"))))
			if moved > 0:
				Game.notify.emit("%s rafa %d ürün dizdi." % [_who(), moved], "info")


## Rafa konabilecek, depoda olan ürünler (rafta az olandan başlayarak)
func _restock_list(e: Dictionary) -> Array:
	var out: Array = []
	for pid in ProductDB.ids():
		if int(Game.stock.get(pid, 0)) > 0 and FurnitureDB.shelf_accepts(e.type, pid):
			out.append(pid)
	out.sort_custom(func(a, b): return int(e.shelf.get(a, 0)) < int(e.shelf.get(b, 0)))
	return out


## Depoda ve rafta toplam 4'ün altına düşen, daha önce satılan ürünleri sipariş eder.
## Günlük bütçe: Game.settings.staff_budget (varsayılan 600 ₺). Ödeme hemen, koli kapıya gelir.
func _auto_order() -> void:
	if not bool(Game.settings.get("auto_order", true)):
		return
	var budget: int = int(Game.settings.get("staff_budget", 600)) - int(Game.staff_spent.get(str(Game.day), 0))
	if budget <= 0:
		return
	var on_shelf := {}
	for f in Game.furniture:
		for pid in f.get("shelf", {}):
			on_shelf[pid] = int(on_shelf.get(pid, 0)) + int(f.shelf[pid])
	var ordered: Array = []
	for pid in ProductDB.ids():
		var known: bool = Game.stock.has(pid) or on_shelf.has(pid)
		if not known:
			continue
		var have: int = int(Game.stock.get(pid, 0)) + int(on_shelf.get(pid, 0))
		if have >= 4:
			continue
		var qty := 10
		var cost: int = Game.buy_price(pid) * qty
		if cost > budget or Game.money - cost < 200:
			continue
		if Game.spend(cost):
			budget -= cost
			Game.staff_spent[str(Game.day)] = int(Game.staff_spent.get(str(Game.day), 0)) + cost
			Game.add_delivery(pid, qty)
			ordered.append(ProductDB.get_product(pid).name)
	if not ordered.is_empty():
		Game.notify.emit("Görevli stok siparişi verdi: %s (-%d ₺ bütçeden)." % [", ".join(ordered), int(Game.staff_spent.get(str(Game.day), 0))], "info")


func _care(aq: Aquarium) -> void:
	var t: Dictionary = Game.tanks[aq.tank_id]
	var did: Array = []
	var dead := TankSim.remove_dead(t)
	if dead > 0:
		did.append("%d ölü balığı çıkardı" % dead)
	var food_pid: String = TankSim.best_food(t, Game.stock)
	if not TankSim.living(t).is_empty() and t.food < 35.0 and food_pid != "":
		Game.use_stock(food_pid)
		TankSim.feed(t, ProductDB.get_product(food_pid).food)
		aq.play_feed()
		did.append("yem verdi")
	if t.dirt > 60.0 and Game.stock.get("su_duzenleyici", 0) > 0:
		Game.use_stock("su_duzenleyici")
		TankSim.water_change(t)
		did.append("suyu değiştirdi")
	if not did.is_empty():
		Game.tank_changed.emit(aq.tank_id)
		Game.notify.emit("Bakımcı (Tank %d): %s." % [aq.tank_id + 1, ", ".join(did)], "info")
	elif TankSim.best_food(t, Game.stock) == "":
		Game.notify.emit("Bakımcı: Depoda yem kalmadı!", "warn")


func _follow(dt: float) -> bool:
	if _path.is_empty():
		return false
	var target: Vector3 = _path[0]
	var to := target - global_position
	to.y = 0
	var d := to.length()
	if d < 0.05:
		_path.pop_front()
		return not _path.is_empty()
	global_position += to / d * min(d, 1.3 * speed_mult() * dt)
	transform.basis = transform.basis.orthonormalized().slerp(Basis.looking_at(to / d, Vector3.UP), clamp(dt * 8.0, 0.0, 1.0))
	return true


func _face(p: Vector3) -> void:
	var to := p - global_position
	to.y = 0
	if to.length() > 0.01:
		transform.basis = Basis.looking_at(to.normalized(), Vector3.UP)


## Önlük eteği: Blender'da eklenen Etek_L/M/R kemik zincirleri yay kemiğiyle sallanır,
## uyluk ve dizdeki küreler eteğin bacağın içinden geçmesini engeller.
func _apron_physics(inst: Node3D) -> void:
	var list := inst.find_children("*", "Skeleton3D", true, false)
	if list.is_empty():
		return
	var sk: Skeleton3D = list[0]
	if sk.find_bone("Etek_M1") < 0:
		return
	var k := 1.0
	var n: Node = sk
	while n and n != inst.get_parent():
		if n is Node3D:
			k *= (n as Node3D).scale.x
		n = n.get_parent()
	var unit: float = 1.0 / max(0.0001, k)
	var sim := SpringBoneSimulator3D.new()
	sim.name = "OnlukFizik"
	sk.add_child(sim)
	var chains := ["Etek_L", "Etek_M", "Etek_R"]
	sim.set_setting_count(chains.size())
	for i in chains.size():
		var b1: String = chains[i] + "1"
		var b2: String = chains[i] + "2"
		sim.set_root_bone_name(i, b1)
		sim.set_end_bone_name(i, b2)
		sim.set_extend_end_bone(i, true)
		sim.set_end_bone_length(i, sk.get_bone_rest(sk.find_bone(b2)).origin.length())
		sim.set_radius(i, 0.025 * unit)
		sim.set_stiffness(i, 2.2)
		sim.set_drag(i, 0.55)
		sim.set_gravity(i, 0.4 * unit)
		sim.set_gravity_direction(i, Vector3.DOWN)
	# Bacak çarpışmaları: kalça eklemi ve diz
	for pair in [["Bip01 L Thigh", 0.085], ["Bip01 R Thigh", 0.085], ["Bip01 L Calf", 0.07], ["Bip01 R Calf", 0.07]]:
		if sk.find_bone(pair[0]) < 0:
			continue
		var c := SpringBoneCollisionSphere3D.new()
		sim.add_child(c)
		c.set_bone_name(pair[0])
		c.radius = float(pair[1]) * unit
	for i in chains.size():
		sim.set_enable_all_child_collisions(i, true)
