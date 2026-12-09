extends SceneTree

var frames := 0
var main
var game
var shopper
var shelf
var before: int
var stage := 0
var checkout_actions := 0
var saw_crate := false
var took_bag := false

func fail_test(message: String) -> bool:
	printerr("FAIL ",message)
	quit(1)
	return true

func press_button(fragment: String) -> bool:
	for button in main.hud._panel.find_children("*","Button",true,false):
		if fragment in button.text:
			button.pressed.emit()
			return true
	return false

func _process(_dt: float) -> bool:
	frames += 1
	if frames == 2:
		game = root.get_node("Game")
		game.new_game()
		main = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
	if frames == 5:
		main.hud.close_panel()
		if not main.shop.counter:
			game.add_furniture("kasa",3,2,0)
		game.add_furniture("kavisli_raf",-2,1,0)
	if frames == 9:
		shelf = main.shop.shelves.back()
		shelf.entry().shelf = {"yem":3}
		game.stock_changed.emit()
		shopper = main.spawn_customer()
		shopper._to_visit = [shelf]
		shopper._speed = 3
	if frames < 10:
		return false
	if frames > 3400:  # yeni hareketler (sepet alma, uzanma, bırakma, poşet) biraz zaman alır
		return fail_test("Müşteri zamanında çıkmadı, aşama %d" % stage)
	if not is_instance_valid(shopper):
		if stage == 2 and saw_crate and took_bag and shelf.entry().shelf.yem == 2:
			print("PASS giriş, sepet, raf, kasa taraması, ödeme, sepet standa döndü, poşetle çıkış")
			quit()
			return true
		return fail_test("Alışveriş yarım kaldı")
	if shopper.state == 1:
		# First float draw from this seed is above the shelf's browsing-only threshold.
		shopper._rng.seed = 54321
	if shopper.carry.crate:
		saw_crate = true
		# Elde taşınan sepet müşterinin içine girmemeli
		if shopper.carry.crate.visible and not shopper.carry.desk and shopper.carry._crate_wait <= 0.0 and shopper.carry._crate_blend >= 1.0:
			var side: Vector3 = shopper.global_transform.basis.x
			var lateral: float = absf((shopper.carry.crate.global_position - shopper.global_position).dot(side))
			if lateral < 0.35:
				return fail_test("Sepet müşterinin içine girdi (%.2f m)" % lateral)
	if stage == 0 and shopper.is_waiting_at_register():
		if not shopper.carry.desk or shopper.carry.packages.size()!=1:
			return fail_test("Tezgâhtaki sepet")
		before = game.money
		main.hud.open_register()
		if not press_button("Sepeti kasadan"):
			return fail_test("Kasa oturumu açılmadı")
		stage = 1
	elif stage == 1:
		var sale = main.hud._counter_sale
		if not is_instance_valid(sale):
			return fail_test("Kasa oturumu erken kapandı")
		if sale.busy:
			return false
		if game.money != before:
			return fail_test("Onaydan önce ödeme")
		var steps := ["Sepetten al", "Barkodu okut", "Soldaki poşete koy", "Jetonu al"]
		if not press_button(steps[checkout_actions]):
			return fail_test("Kasa adımı: " + steps[checkout_actions])
		checkout_actions += 1
		if checkout_actions == steps.size():
			if not shopper.carry.paid or game.money <= before:
				return fail_test("Ödeme (ödendi=%s para %d->%d kasada=%s sepet=%d)" % [shopper.carry.paid, before, game.money, shopper.is_waiting_at_register(), shopper.basket.size()] + " durum=%d yol=%d sepet_var=%s tezgah=%s jest=%.2f" % [shopper.state, shopper._path.size(), shopper.carry.crate != null, shopper.carry.desk, shopper._gesture])
			var paid_once: int = game.money
			main.complete_sale(shopper,100)
			if game.money != paid_once:
				return fail_test("Çifte ödeme")
			took_bag = shopper.carry.paper != null
			if shopper._returning or shopper.carry.crate.visible or shopper.carry.desk:
				return fail_test("Sepet çıkış standına dönmedi")
			stage = 2
	if stage == 2 and shopper.carry.paper and shopper.carry.paper.global_position.y - shopper.global_position.y < 0.2:
		return fail_test("Poşet yere düştü")
	return false
