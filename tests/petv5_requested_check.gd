extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, what: String) -> void:
	print("OK " if ok else "FAIL ", what)
	if not ok:
		failures += 1


func _run() -> void:
	var game = root.get_node("Game")
	game.new_game()
	check(game.day == 1 and game.weather == "gunesli" and game.furniture.is_empty() and game.tanks.is_empty() and game.stock.is_empty() and game.money == game.START_MONEY, "empty, sunny new game")
	game.rng.seed = 5813
	var rain := 0
	var consecutive := false
	for i in range(2, 366):
		game.day = i
		var old: String = game.weather
		game.roll_day()
		if game.weather == "yagmurlu":
			rain += 1
			consecutive = consecutive or old == game.weather
	check(not consecutive and rain > 8 and rain < 70, "rain only on some days (%d/364)" % rain)
	game.weather = "yagmurlu"
	check(game.from_dict(game.to_dict()) and game.weather == "yagmurlu", "weather survives save and load")
	game.new_game()
	var voices := 0
	for voice in ["kadin_genc","kadin_orta","erkek_genc","erkek_orta","erkek_yasli"]:
		for n in range(1,35):
			var stream := load("res://assets/sesler/konusma/%s_%02d.ogg" % [voice,n]) as AudioStream
			if stream != null and stream.get_length() > .08:
				voices += 1
	check(voices == 170, "all 170 original speech clips load")
	var sfx = root.get_node("Sfx")
	check(sfx.voice("kadin_genc", 1, Vector3.ZERO) > 0.08 and sfx._voice_pool[0].playing, "recorded greeting plays on speech channel")

	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	main.hud.close_panel()
	check(main.shop.counter == null and main.shop.nodes.is_empty(), "new store contains no free preplaced furniture")
	game.money = -50
	for id: String in ["kasa","market_arabasi","sepet_standi"] + FurnitureDB.in_category("tabela"):
		check(int(FurnitureDB.item(id).price) == 0 and game.spend(int(FurnitureDB.item(id).price)), id + " free even in debt")
	check(game.money == -50, "free fixtures debit no money")
	var mount: Dictionary = main.builder._wall_mount(Vector3(0,2.40,0), Vector3(0,0,-1))
	check(not mount.is_empty() and absf(mount.position.y-2.20) < .051, "wall signs snap at aimed height")
	var sign_entry: Dictionary = game.add_furniture("tabela_akvaryum", mount.position.x, mount.position.z, mount.rotation, mount.position.y)
	var sign_node: Node3D = main.shop.node_for(int(sign_entry.uid))
	check(sign_node.get_node_or_null("CollisionShape3D") == null and absf(sign_node.position.y - 2.2) < .051, "sign is saved at wall height")

	game.money = 4000
	game.add_furniture("kasa", 4.5, 2.6, 0)
	var counter = main.shop.counter
	var drawer := counter.find_child("CashDrawer", true, false) as Node3D
	var closed := drawer.position
	for cash in [100, 150, 200]:
		var sale = load("res://scripts/world/checkout.gd").new()
		sale.counter = counter
		sale.step = "pay"
		sale.total = 100
		sale.paid = cash
		counter.add_child(sale)
		sale.set_process(false)
		sale._money = Node3D.new()
		sale.add_child(sale._money)
		sale.take_payment()
		await create_timer(0.40).timeout
		if cash > 100:
			check(drawer.position.distance_to(closed) > .15 and is_instance_valid(sale._drawer_target), "cash drawer opens and change is reachable")
			if cash == 150:
				sale._drawer_target.interact(null)
			else:
				sale.cancel()
		await create_timer(1.15).timeout
		check(drawer.position.distance_to(closed) < .001, "cash drawer recloses for scenario %d" % cash)
	var entry: Dictionary = game.add_furniture("market_arabasi", 0.0, 1.1, 0)
	var cart = main.shop.node_for(int(entry.uid))
	main.player.global_position = cart.to_global(Vector3(0,0,-0.98))
	main.player.start_pushing_cart(cart)
	check(cart.player_pushing and main.player.hands.kind() == "cart", "player can grip the cart handle")
	var initial: Vector3 = cart.global_position
	Input.action_press("move_forward")
	for i in 20:
		await physics_frame
	Input.action_release("move_forward")
	check(cart.global_position.distance_to(initial) > .12 and main.player.hands.kind() == "cart", "cart rolls with the player")
	main.player.try_interact()
	var saved: Dictionary = game.furniture_by_uid(int(entry.uid))
	check(not cart.player_pushing and main.player.hands.kind() == "" and absf(float(saved.z) - cart.position.z) < .001, "interaction releases cart and saves position")
	var customer = main.spawn_customer()
	customer.set_process(false)
	customer.global_position = cart.to_global(Vector3(0,0,-.89))
	customer._face(cart.global_position)
	customer.carry.pickup(cart.global_position, 0.0, true)
	customer.carry.crate.global_rotation.y = cart.global_rotation.y
	var grip: SkeletonModifier3D = customer.carry._cart_grip
	check(is_instance_valid(grip) and customer.carry.skeleton.find_bone("Bip01 L Forearm") >= 0, "shopper has a cart hand rig")
	if is_instance_valid(grip):
		customer.carry.set_cart_grip(true, true)
		for i in 8:
			await process_frame
		check(grip.active, "shopper grips while the cart is active")
	main.queue_free()
	await process_frame
	print("REQUESTED FIXES FAILED: ", failures)
	quit(1 if failures else 0)
