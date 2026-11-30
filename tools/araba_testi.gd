extends SceneTree
## Geliştirici testi: arabalı müşteri yürürken eller sapta mı, rafın önünde durunca araba
## rafa girmeden yanına çekiliyor mu.
##   godot --headless --path . -s res://tools/araba_testi.gd

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var game = root.get_node("Game")
	game.new_game()
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	main.hud.close_panel()
	game.money = 50000
	var e: Dictionary = game.add_furniture("duvar_rafi_m", 0.0, -3.27, 0.0)
	var c: Dictionary = game.add_furniture("market_arabasi", 0.0, 1.1, 0)
	game.furniture_changed.emit()
	for i in 3:
		await process_frame
	var shelf: Node3D = main.shop.node_for(int(e.uid))
	var cart: Node3D = main.shop.node_for(int(c.uid))
	var cu = main.spawn_customer()
	cu.set_process(false)
	cu.global_position = Vector3(0, cu.global_position.y, 1.0)
	cu._face(cu.global_position + Vector3(0, 0, -1))
	cu.carry.pickup(cart.global_position, 0.0, true)
	cart.show_parked_cart(false)
	var sk: Skeleton3D = cu.carry.skeleton
	var worst := [0.0]
	var meas := [false]
	sk.skeleton_updated.connect(func():
		if not meas[0]:
			return
		for side in ["L", "R"]:
			var h := sk.to_global(sk.get_bone_global_pose(sk.find_bone("Bip01 %s Hand" % side)).origin)
			var grip: Vector3 = cu.carry.crate.to_global(Vector3(0.205 * (-1 if side == "L" else 1), 0.96, -0.6))
			worst[0] = maxf(worst[0], h.distance_to(grip)))
	# Rafa doğru yürü (z azalır), rafın 0,6 m önünde dur
	var stop_z: float = shelf.global_position.z + 0.75
	var dt := 1.0 / 60.0
	for f in 400:
		var moving: bool = cu.global_position.z > stop_z
		if moving:
			cu.global_position.z -= 1.0 * dt
		cu.carry.parked = not moving or (cu.global_position.z - stop_z) < 0.9
		cu.carry.set_cart_grip(true, true, dt)
		cu.carry.tick(dt, null)
		await process_frame
		meas[0] = moving and not cu.carry.parked and f > 40
	var box: AABB = MeshKit.model_aabb(cu.carry.crate)
	var cpos: Vector3 = cu.carry.crate.global_position
	print("el-sap en kotu mesafe %.2f m" % worst[0])
	print("araba merkezi ", cpos.snapped(Vector3.ONE * 0.01), " raf ", shelf.global_position.snapped(Vector3.ONE * 0.01), " musteri ", cu.global_position.snapped(Vector3.ONE * 0.01))
	print("arabanin rafa en yakin z: %.2f  raf on yuzu z: %.2f" % [cpos.z - 0.3, shelf.global_position.z + 0.3])
	print("tutus agirligi ", cu.carry._grip_w)
	quit()
