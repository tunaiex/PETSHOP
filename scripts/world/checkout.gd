class_name Checkout
extends Node3D
## Kasada satış (pazarlıksız): müşteri sepetini tezgâha bırakır, ürünler tezgâha dizilir.
## Oyuncu her ürüne bir kez dokunur: ürün barkod okuyucudan geçer (bip), POS ekranına
## adı ve fiyatı düşer, poşete girer. Hepsi okutulunca müşteri nakit ya da kartla öder:
##  - nakit: tezgâhtaki paraya dokun -> çekmece açılır, para içeri; para üstü varsa
##    çekmeceye dokunup para üstünü ver
##  - kart: kartı POS'tan geçir
## Kasiyer çalışıyorsa aynı adımları kendisi yapar (autoplay).
## Fiyat: oyuncunun fiyat listesi (Game.markup) üzerinden, pazarlık yok.

signal finished(price: int)

const CounterSale := preload("res://scripts/world/counter_sale.gd")

const ITEM_POS := Vector3(-0.3, 0.95, 0.12)      ## ürünlerin dizildiği yer (sepet ile okuyucu arası)
const SCAN_POS := Vector3(0.0, 1.02, 0.01)
const BAG_POS := Vector3(0.57, 0.923, 0.07)
const MONEY_POS := Vector3(-0.86, 0.926, 0.12)
const CHANGE_POS := Vector3(-0.7, 0.926, 0.28)

var counter: FurnitureItem
var customer: Customer
var items: Array[Dictionary] = []
var models: Array[Node3D] = []
var _targets: Array = []        ## Interactable (ürünler)
var bag: Node3D
var total := 0
var paid := 0
var card := false
var scanned := 0
var busy := false
var step := "scan"              ## scan | pay | change | done
var autoplay := false
var _auto_t := 0.0
var _money: Node3D
var _money_target: Interactable
var _drawer_target: Interactable
var _rng := RandomNumberGenerator.new()


func setup(ctr: FurnitureItem, c: Customer) -> void:
	counter = ctr
	customer = c
	_rng.randomize()
	c.validate_basket()
	bag = CounterSale.make_bag()
	add_child(bag)
	bag.position = BAG_POS
	for i in c.basket.size():
		var item: Dictionary = c.basket[i]
		items.append(item.duplicate())
		var model: Node3D
		if item.type == "fish":
			model = AnimalBag.new().setup(item.species)
		else:
			model = ProductDB.instance_fit(item.id, 0.18)
			if model == null:
				model = Node3D.new()
				MeshKit.box(model, Vector3(.085, .14, .075), Vector3.UP * .07, MeshKit.mat(Color.WHEAT))
		add_child(model)
		var slot := ITEM_POS + Vector3(0.11 * (i % 3 - 1), 0.0, 0.11 * (floori(i / 3.0) % 2) - 0.05) + Vector3(0, 0.07 * floori(i / 6.0), 0)
		model.position = slot
		model.visible = false
		models.append(model)
		_targets.append(null)
	for prop in c.carry.packages:
		prop.hide()
	_unload()


## Müşteri ürünleri sepetten/arabadan tek tek alıp tezgâha koyar; her ürün konunca okutulabilir
func _unload() -> void:
	var start := ITEM_POS + Vector3(-0.3, 0.25, 0.25)
	if is_instance_valid(customer.carry.crate):
		start = to_local(customer.carry.crate.global_position + Vector3.UP * (0.85 if customer.carry.cart_mode else 0.3))
	for i in models.size():
		var model: Node3D = models[i]
		var slot: Vector3 = model.position
		var tw := create_tween()
		tw.tween_interval(0.25 + i * 0.6)
		tw.tween_callback(func():
			model.position = start
			model.visible = true
			if customer.has_method("_play_once"):
				customer._play_once("al_orta", 0.6))
		tw.tween_property(model, "position", slot + Vector3(0, 0.12, 0), 0.32).set_trans(Tween.TRANS_SINE)
		tw.tween_property(model, "position", slot, 0.14)
		var idx := i
		tw.tween_callback(func():
			Sfx.play3d("koli", global_position + Vector3(0, 1, 0), -24.0)
			_targets[idx] = Interactable.create(self, Vector3(0.15, 0.2, 0.15), slot + Vector3(0, 0.08, 0),
				func(): return "" if busy or step != "scan" else "Okut · %s · %d ₺" % [item_name(idx), customer.item_value(items[idx])],
				func(_p): scan(idx)))
	if counter.pos:
		counter.pos.begin()


func item_name(i: int) -> String:
	var item := items[i]
	return FishDB.display_name(item.species) if item.type == "fish" else str(ProductDB.get_product(item.id).name)


## Ürüne dokununca: okuyucudan geç, ekrana yaz, poşete koy
func scan(i: int) -> void:
	if busy or step != "scan" or not is_instance_valid(models[i]) or not models[i].visible or _targets[i] == null:
		return
	busy = true
	var model := models[i]
	(_targets[i] as Node).queue_free()
	_targets[i] = null
	var price: int = customer.item_value(items[i])
	var tw := create_tween()
	tw.tween_property(model, "position", SCAN_POS + Vector3(0, 0.12, 0), 0.22).set_trans(Tween.TRANS_SINE)
	tw.tween_property(model, "position", SCAN_POS, 0.12)
	tw.tween_callback(func():
		Sfx.play("scan")
		total += price
		if counter.pos:
			counter.pos.add_line(item_name(i), price))
	tw.tween_property(model, "position", bag.position + Vector3.UP * 0.32, 0.22)
	tw.tween_property(model, "position", bag.position + Vector3.UP * 0.05, 0.16)
	tw.parallel().tween_property(model, "scale", model.scale * 0.25, 0.16)
	tw.tween_callback(func():
		model.hide()
		scanned += 1
		busy = false
		if scanned >= items.size():
			_ask_payment())


func _ask_payment() -> void:
	step = "pay"
	card = _rng.randf() < 0.4
	if card:
		paid = total
		_money = Node3D.new()
		var blue := MeshKit.mat(Color(0.1, 0.3, 0.75), 0.35, 0.2)
		MeshKit.box(_money, Vector3(0.086, 0.002, 0.054), Vector3(0, 0.001, 0), blue)
		MeshKit.box(_money, Vector3(0.014, 0.0025, 0.011), Vector3(-0.025, 0.002, 0.008), MeshKit.mat(Color(0.85, 0.72, 0.35), 0.3, 1.0))
		customer.say("Kartla ödeyeceğim.", 2.5)
	else:
		paid = _cash_amount(total)
		_money = CounterSale._money_stack(paid)
		customer.say("Buyurun." if paid == total else "%d ₺ veriyorum." % paid, 2.5)
	add_child(_money)
	_money.position = MONEY_POS
	if counter.pos:
		counter.pos.show_payment(total, paid, card)
	_money_target = Interactable.create(self, Vector3(0.2, 0.12, 0.16), MONEY_POS + Vector3(0, 0.04, 0),
		func(): return "" if busy else ("Kartı POS'tan geçir · %d ₺" % total if card else "Parayı al · %d ₺" % paid),
		func(_p): take_payment())


## Müşterinin verdiği para: bazen tam, çoğu zaman yuvarlak banknot
func _cash_amount(t: int) -> int:
	if _rng.randf() < 0.3:
		return t
	var unit := 10 if t < 100 else (50 if t < 500 else 100)
	if _rng.randf() < 0.3 and t < 200:
		unit = 50 if t < 50 else 100
	return int(ceil(float(t) / unit) * unit)


func take_payment() -> void:
	if busy or step != "pay":
		return
	busy = true
	if is_instance_valid(_money_target):
		_money_target.queue_free()
	var tw := create_tween()
	if card:
		tw.tween_property(_money, "position", Vector3(-1.31, 1.05, -0.55), 0.3)
		tw.tween_callback(func(): Sfx.play("scan"))
		tw.tween_interval(0.5)
		tw.tween_callback(func():
			_money.queue_free()
			busy = false
			_finish())
		return
	# Nakit: çekmece açılır, para içine
	_drawer(true)
	tw.tween_property(_money, "position", Vector3(-1.31, 0.99, -0.5), 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		_money.queue_free()
		Sfx.play("kaching", -8.0)
		busy = false
		if paid > total:
			step = "change"
			if counter.pos:
				counter.pos.message("Para üstü: %d ₺\nÇekmeceye dokun, ver." % (paid - total))
			_drawer_target = Interactable.create(self, Vector3(0.5, 0.15, 0.4), Vector3(-1.31, 1.0, -0.52),
				func(): return "" if busy else "Para üstünü ver · %d ₺" % (paid - total),
				func(_p): give_change())
		else:
			_drawer(false)
			_finish())


func give_change() -> void:
	if busy or step != "change":
		return
	busy = true
	if is_instance_valid(_drawer_target):
		_drawer_target.queue_free()
	var ch: Node3D = CounterSale._money_stack(paid - total)
	add_child(ch)
	ch.position = Vector3(-1.31, 0.99, -0.5)
	var tw := create_tween()
	tw.tween_property(ch, "position", CHANGE_POS, 0.35).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.5)
	tw.tween_callback(func():
		ch.queue_free()
		_drawer(false)
		busy = false
		_finish())


func _drawer(open: bool) -> void:
	var d: Node3D = counter.find_child("CashDrawer", true, false) as Node3D
	if d == null:
		return
	if not d.has_meta("z0"):
		d.set_meta("z0", d.position.z)
	var z0: float = d.get_meta("z0")
	create_tween().tween_property(d, "position:z", z0 - (0.2 if open else 0.0), 0.25).set_trans(Tween.TRANS_BACK)


func _finish() -> void:
	step = "done"
	if counter.pos:
		counter.pos.show_done(total)
	if is_instance_valid(customer) and customer.state == Customer.State.REGISTER:
		bag.reparent(customer.carry, true)
		customer.carry.accept_counter_bag(bag)
		finished.emit(total)
	get_tree().create_timer(2.5).timeout.connect(func():
		if is_instance_valid(counter) and counter.pos:
			counter.pos.idle())
	queue_free()


## Müşteri vazgeçti / gitti: tezgâhı temizle, sepetteki ürünleri geri göster
func cancel() -> void:
	if is_instance_valid(customer):
		for prop in customer.carry.packages:
			if is_instance_valid(prop):
				prop.show()
	if step in ["pay", "change"]:
		_drawer(false)
	if is_instance_valid(counter) and counter.pos:
		counter.pos.idle()
	queue_free()


func _process(delta: float) -> void:
	if step == "done":
		return
	if not is_instance_valid(customer) or customer.state != Customer.State.REGISTER:
		cancel()
		return
	if autoplay and not busy:
		_auto_t -= delta
		if _auto_t <= 0.0:
			_auto_t = 0.55
			match step:
				"scan":
					for i in models.size():
						if _targets[i] != null and is_instance_valid(_targets[i]):
							scan(i)
							break
				"pay":
					take_payment()
				"change":
					give_change()
