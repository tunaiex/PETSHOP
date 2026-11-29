extends SceneTree
## Geliştirici aracı: Rocketbox müşterilerini gerçek alışveriş akışında takip edip ekran görüntüsü alır.
##   godot --path . --rendering-method gl_compatibility --fixed-fps 10 -s res://tools/musteri_onizleme.gd -- <klasör>
## Her müşteri için: sepeti alma, raftan alma, akvaryuma bakma, kasaya bırakma, poşet alma, poşetle çıkış.

var _frame := 0
var _main: Node
var _game: Node
var _out := "user://onizleme"
var _cam: Camera3D
var _c
var _done := {}
var _queue: Array = []   ## sıradaki müşterilerin gezecekleri
var _n := 0
var _shelf
var _rack: Node3D
var _side := 1.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)


func _process(_d: float) -> bool:
	_frame += 1
	if _frame == 2:
		_game = root.get_node("Game")
		_game.new_game()
		_main = load("res://scenes/main.tscn").instantiate()
		root.add_child(_main)
	if _frame == 6:
		_setup()
	if _frame < 12:
		return false
	if _frame > 6000:
		quit()
		return true
	if not is_instance_valid(_c) or _c.state == 7:
		if _queue.is_empty():
			quit()
			return true
		_spawn(_queue.pop_front())
		return false
	_follow()
	_capture_events()
	if _c.is_waiting_at_register():
		_main.complete_sale(_c, _c.basket_value())
	return false


func _setup() -> void:
	_main.hud.close_panel()
	_main.hud.visible = false
	_game.money = 50000
	if not _main.shop.counter:
		_game.add_furniture("kasa", 3, 2, 0)
	var raf: Dictionary = _game.add_furniture("duvar_rafi_m", -2.2, 1.0, 0.0)
	_game.add_furniture("sepet_standi", 2.2, 3.4, 0.0)
	var rk: Dictionary = _game.add_furniture("tank_rafi", 4.3, -1.9, 0.0)
	for lv in 3:
		_game.buy_rack_tank(int(rk.uid), lv)
		var t: Dictionary = _game.tanks[int(rk.tanks[lv])]
		t.gravel = "natural"; t.light = true; t.filter = 2; t.cycle = 100.0
		t.heater_on = true; t.heater = 25.0; t.temp = 25.0
		t.decor = ["bitki", "kaya"]
		for i in 5:
			t.fish.append(TankSim.new_fish(["neon", "lepistes", "japon"][lv], 0.9))
	for pid in ProductDB.ids():
		_game.add_stock(pid, 40)
		_game.stock_shelf(int(raf.uid), pid, 6)
	_game.stock_changed.emit()
	_game.time_changed.emit(int(_game.minute))
	_cam = Camera3D.new()
	_cam.fov = 55
	_main.add_child(_cam)
	_cam.make_current()
	await process_frame
	_shelf = _main.shop.shelves.back()
	var tanks: Array = _main.shop.aquariums.filter(func(a): return a.global_position.distance_to(Vector3(4.3, 0, -1.9)) < 1.5)
	tanks.sort_custom(func(a, b): return a.look_target().y < b.look_target().y)
	# 1: raftan alır, alttaki akvaryuma bakar. 2: üstteki akvaryuma bakar, raftan alır. 3: raftan alır.
	_queue = [[_shelf, tanks[0]], [tanks[-1], _shelf], [_shelf]]


func _spawn(visit: Array) -> void:
	_n += 1
	_done.clear()
	_c = _main.spawn_customer()
	_c._to_visit = visit
	_c._speed = 1.3
	_c.profile.patience = 3.0


func _follow() -> void:
	var b: Basis = _c.global_transform.basis
	var fwd: Vector3 = -b.z
	var right: Vector3 = b.x
	var focus: Vector3 = _c.global_position + Vector3.UP * 1.0 + fwd * 0.2
	var want: Vector3 = focus + fwd * 2.1 + right * 1.3 * _side + Vector3.UP * 0.45
	if _c.state == 2:  # rafta/akvaryumda: yandan bak (raf kamerayı kapatmasın)
		want = focus + right * 2.3 + fwd * 0.5 + Vector3.UP * 0.3
	_cam.global_position = _cam.global_position.lerp(want, 0.25) if _frame > 13 else want
	_cam.look_at(focus, Vector3.UP)


func _capture_events() -> void:
	var ap: AnimationPlayer = _c._anim
	if ap == null:
		return
	var a: String = ap.current_animation
	var t: float = ap.current_animation_position
	var moments := {"sepet_al": 0.55, "al_alcak": 0.6, "al_orta": 0.6, "al_yuksek": 0.6, "sepet_birak": 0.9, "poset_al": 0.9,
		"bak_alt_sepet": 2.0, "bak_orta_sepet": 2.0, "bak_ust_sepet": 2.0, "walk_sepet": 0.6, "walk_poset": 0.6, "telefon": 3.0}
	if moments.has(a) and not _done.has(a) and t >= moments[a]:
		_done[a] = true
		# poşetle yürürken arkadan-yandan, diğerleri önden-yandan
		_shot("%d_%s" % [_n, a])


func _shot(shot_name: String) -> void:
	await process_frame
	root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, shot_name])
	print("SHOT ", shot_name)
