class_name Employee
extends Node3D
## Çalışan: kasiyer kasada bekleyen müşteriye satış yapar,
## bakımcı tankları dolaşıp yem verir, ölü balıkları çıkarır, kirli suyu değiştirir.

## Rocketbox karakterleri (MIT): kasiyer ve bakımcı
## Önlük Blender'da karakterin gövdesinden üretildi, iskelete bağlı (tools/blender/personel_onluk.py)
const CHARACTERS := ["res://assets/models/characters/kasiyer_kadin_onluk.glb", "res://assets/models/characters/bakimci_erkek_onluk.glb"]

var role: String = "kasiyer"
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
var _ik: ArmIK               ## kolları hedefe büken IK (koli tutma, barkod okutma)


func setup(r: String, m: Node, s: Shop) -> void:
	role = r
	main = m
	shop = s
	var path: String = CHARACTERS[0 if role == "kasiyer" else 1]
	if ResourceLoader.exists(path):
		var inst: Node3D = (load(path) as PackedScene).instantiate()
		inst.rotation.y = PI
		add_child(inst)
		var rng := RandomNumberGenerator.new()
		rng.seed = 11 if role == "kasiyer" else 23
		_anim = RocketboxAnim.setup(inst, rng)
		for sk in inst.find_children("*", "Skeleton3D", true, false):
			_ik = ArmIK.new()
			sk.add_child(_ik)
			break
		_apron_physics(inst)
		if _anim:
			_walk = "walk"
			_idle = "idle"
	MeshKit.person_shadow(self)
	_label = Label3D.new()
	_label.visible = false
	_label.text = "Kasiyer" if role == "kasiyer" else "Görevli"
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
		if not moving and role != "kasiyer":
			var act := _action_anim()
			if act != "" and _anim.has_animation(act):
				want = act
		elif not moving and role == "kasiyer":
			var act2 := _cashier_anim(dt)
			if act2 != "" and _anim.has_animation(act2):
				want = act2
		if want != "" and _anim.current_animation != want:
			_anim.play(want, 0.25)
		_anim.speed_scale = Game.time_scale * (1.3 / RocketboxAnim.WALK_SPEED if moving else 1.0)
	_update_ik()
	if role == "kasiyer":
		_cashier(dt, moving)
	else:
		_keeper(dt, moving)


## Kasiyer: kasada müşteri varken önce ona bakar, sonra tezgâhtaki ürünlere uzanıp okutur
## (elinde barkod okuyucu). Müşteri yokken bekler.
var _scan_t := 0.0

func _cashier_anim(dt: float) -> String:
	var c: Node = main.customer_at_register() if main else null
	if c == null or shop.counter == null or global_position.distance_to(_station()) > 0.3:
		_scan_t = 0.0
		_show_prop("okuyucu", false)
		return ""
	_scan_t += dt
	_show_prop("okuyucu", true)
	return "idle"   # gövde dik; eller IK ile tezgâhta (_update_ik)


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
	# Oyuncuya önce bir şans tanır, sonra kendisi satar.
	_wait += dt
	if _wait > 6.0:
		_wait = 0.0
		if c.kind == "complainer":
			main.resolve_complaint(c, true)
			Game.notify.emit("Kasiyer şikâyetçi müşteriye para iadesi yaptı.", "info")
			return
		# Tezgâhtaki satışı kasiyer kendisi okutur, parayı alır, para üstünü verir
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
		var t: Dictionary = Game.tanks[_target.tank_id]
		var hungry: bool = not TankSim.living(t).is_empty() and t.food < 35.0 and TankSim.best_food(t, Game.stock) != ""
		_show_can(hungry)
		# elini tanka uzattığı anda yem suya serpilir
		if hungry and not _fed and _wait_total - _wait > 1.1:
			_target.play_feed()
			_fed = true
		if _wait <= 0.0:
			_care(_target)
			_target = null
			_fed = false
			_show_can(false)
		return
	if not _job.is_empty():
		_wait -= dt
		if _job.has("look"):
			_face(_job.look)
		if _wait <= 0.0:
			var j := _job
			_job = {}
			_do_job(j)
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
			_wait = 2.5
			_wait_total = 2.5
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
var _wait_total := 1.0
var _carried: Node3D        ## kucağında taşıdığı koli (görsel)
var _fed := false           ## bu tank ziyaretinde yem serpildi mi


## Görevlinin o an yaptığı işe göre hareketi (yerine vardıktan sonra):
##  akvaryum: önce tanka bakar, sonra yüksekliğine göre çömelip/uzanıp yem verir, temizler
##  bölme: eğilip hayvanı besler ve sever · raf: alt, orta, üst rafa sırayla uzanıp dizer
##  koli: eğilip yerden alır. Boştaysa "" (bekleme animasyonu).
func _action_anim() -> String:
	var elapsed := _wait_total - _wait
	if _target and is_instance_valid(_target):
		var h: float = _target.look_target().y - global_position.y
		if elapsed < 0.8:
			return "bak_alt" if h < 0.75 else ("bak_orta" if h < 1.45 else "bak_ust")
		return "al_alcak" if h < 0.75 else ("al_orta" if h < 1.45 else "al_yuksek")
	if _job.is_empty():
		return ""
	if _carried and _wait_total - _wait < 0.5:
		return ""   # koliyi taşırken: kollar IK ile kolide
	match str(_job.kind):
		"kennel", "box", "box_store":
			return "al_alcak"
		"shelf":
			return ["al_alcak", "al_orta", "al_yuksek"][int(elapsed) % 3]
	return ""


func _start_job(job: Dictionary, at: Vector3, secs: float) -> void:
	_job = job
	_wait = secs
	_wait_total = secs
	_path = shop.path(global_position, Vector3(at.x, 0, at.z))


func _do_job(job: Dictionary) -> void:
	match str(job.kind):
		"kennel":
			var i: int = int(job.slot)
			if Game.care_kennel(i):
				var k: Dictionary = Game.kennels[i]
				var dog: bool = Game.KENNEL_KINDS[k.kind].dog
				Sfx.play3d("kopek_mama" if dog else "kedi_mirlama", shop.kennels.slot_center(i), -8.0)
				Game.notify.emit("Görevli %s'i besledi ve sevdi." % k.name, "info")
		"box":
			# koliyi yerden alır ve kucağında depo kapısına taşır
			for b in Game.boxes:
				if int(b.uid) == int(job.uid):
					Game.boxes.erase(b)
					Game.boxes_changed.emit()
					Sfx.play3d("koli", global_position + Vector3(0, 0.6, 0), -12.0)
					_carry_box(b)
					var dp := _depot_point()
					_start_job({"kind": "box_store", "box": b, "look": dp[1]}, dp[0], 1.0)
					return
		"box_store":
			var b: Dictionary = job.box
			Game.add_stock(str(b.pid), int(b.n))
			Sfx.play3d("koli", global_position + Vector3(0, 0.4, 0), -10.0)
			Game.notify.emit("Görevli koliyi depoya taşıdı: %d %s." % [int(b.n), ProductDB.get_product(b.pid).name], "info")
			if _carried:
				_carried.queue_free()
				_carried = null
		"shelf":
			var e: Dictionary = Game.furniture_by_uid(int(job.uid))
			var moved := 0
			for pid in _restock_list(e):
				moved += Game.stock_shelf(int(job.uid), pid, 6)
			if moved > 0:
				Game.notify.emit("Görevli rafa %d ürün dizdi." % moved, "info")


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
		if not _fed:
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
	global_position += to / d * min(d, 1.3 * dt)
	transform.basis = transform.basis.orthonormalized().slerp(Basis.looking_at(to / d, Vector3.UP), clamp(dt * 8.0, 0.0, 1.0))
	return true


## Kucakta koli: göğüs hizasında, önünde
func _carry_box(b: Dictionary) -> void:
	if _carried:
		_carried.queue_free()
	_carried = Node3D.new()
	var mesh := Node3D.new()
	_carried.add_child(mesh)
	DeliveryBox.build_mesh(mesh, b)
	# koli modelinin orijini köşede: merkezini ellerin arasına getir
	var box := AABB()
	var first := true
	for mi in mesh.find_children("*", "MeshInstance3D", true, false):
		var bb: AABB = (mi as MeshInstance3D).transform * (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	mesh.position = -box.get_center()
	_carried.scale = Vector3.ONE * 0.75
	_carried.position = Vector3(0, 0.92, -0.34)
	add_child(_carried)


## Depo (arka oda) kapısının dükkân tarafındaki önü: mağaza modelindeki arka duvar kapısı
## (wall_swing_door_120); dükkânın içine en yakın olanı. Bulunamazsa arka duvar.
func _depot_point() -> Array:
	var best: Node3D = null
	var bd := 1e9
	if shop:
		for n in shop.find_children("wall_swing_door*", "Node3D", true, false):
			var p: Vector3 = (n as Node3D).global_position
			var d := Vector2(p.x - 1.0, p.z - 0.5).length()
			if d < bd:
				bd = d
				best = n
	if best == null:
		return [Vector3(3.0, 0, -2.6), Vector3(3.0, 1.0, -3.4)]
	var dp := best.global_position
	var inward := Vector3(1.0, 0, 0.5) - dp
	inward.y = 0
	inward = inward.normalized()
	return [Vector3(dp.x, 0, dp.z) + inward * 0.75, Vector3(dp.x, 1.0, dp.z)]


## Sağ elde küçük eşya: "yem" (balık yemi kutusu) ya da "okuyucu" (barkod okuyucu)
var _props := {}

func _show_can(on: bool) -> void:
	_show_prop("yem", on)


func _show_prop(kind: String, on: bool) -> void:
	if on and not _props.has(kind):
		var sk: Skeleton3D = null
		for c in find_children("*", "Skeleton3D", true, false):
			sk = c
			break
		if sk == null or sk.find_bone("Bip01 R Hand") < 0:
			return
		var ba := BoneAttachment3D.new()
		ba.bone_name = "Bip01 R Hand"
		sk.add_child(ba)
		if kind == "yem":
			var body := MeshKit.cylinder(ba, 0.032, 0.1, Vector3(0.09, 0.02, 0.0), MeshKit.mat(Color(0.95, 0.55, 0.12), 0.5), 16)
			body.rotation_degrees = Vector3(0, 0, 90)
			var lid := MeshKit.cylinder(body, 0.034, 0.018, Vector3(0.0, 0.058, 0.0), MeshKit.mat(Color(0.15, 0.45, 0.85), 0.4), 16)
			lid.visible = true
		else:
			# barkod okuyucu: avuçta, parmak yönünde (el kemiğinin +X'i) uzanan ince gövde;
			# kırmızı tarama camı parmak ucunda
			var dark := MeshKit.mat(Color(0.12, 0.12, 0.13), 0.45)
			var body2 := MeshKit.box(ba, Vector3(0.15, 0.032, 0.055), Vector3(0.07, 0.0, 0.0), dark)
			var lens := MeshKit.box(ba, Vector3(0.004, 0.026, 0.046), Vector3(0.147, 0.0, 0.0), MeshKit.mat(Color(0.9, 0.08, 0.06), 0.2))
			var m: StandardMaterial3D = lens.material_override
			m.emission_enabled = true
			m.emission = Color(1.0, 0.1, 0.05)
			m.emission_energy_multiplier = 2.0
			body2.visible = true
		_props[kind] = ba
	if _props.has(kind):
		(_props[kind] as Node3D).visible = on


## Kol hedefleri: koli taşırken iki el kolinin iki yanında; kasiyer okuturken sağ el (okuyucu)
## tezgâhın üstünde ürünlerin üzerinde gezinir, sol el ürünü tutar. Diğer zamanlar animasyon.
func _update_ik() -> void:
	if _ik == null:
		return
	var fwd := -global_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var right := fwd.cross(Vector3.UP).normalized()
	var base := global_position
	_ik.left_target = Vector3.INF
	_ik.right_target = Vector3.INF
	if _carried and is_instance_valid(_carried):
		var c := base + fwd * 0.34 + Vector3.UP * 1.0
		_carried.global_position = c
		_ik.left_target = c - right * 0.17 - Vector3.UP * 0.02
		_ik.right_target = c + right * 0.17 - Vector3.UP * 0.02
		_ik.left_pole = c - right * 0.7 - fwd * 0.3 - Vector3.UP * 0.3
		_ik.right_pole = c + right * 0.7 - fwd * 0.3 - Vector3.UP * 0.3
	elif role == "kasiyer" and _scan_t > 0.0:
		var sway := sin(_scan_t * 3.2) * 0.11
		var top := base + fwd * 0.42 + Vector3.UP * 1.12
		_ik.right_target = top + right * (0.06 + sway) + Vector3.UP * absf(sway) * 0.4
		_ik.left_target = top - right * 0.14 - fwd * 0.03
		_ik.left_pole = base - right * 0.8 - fwd * 0.2 + Vector3.UP * 0.6
		_ik.right_pole = base + right * 0.8 - fwd * 0.2 + Vector3.UP * 0.6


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
