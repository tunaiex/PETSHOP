extends SceneTree
## Co-op duman testi: iki ayrı Godot kopyası.
##   timeout 60 godot --headless --path . -s res://tests/coop_smoke.gd -- --host > host.log &
##   timeout 50 godot --headless --path . -s res://tests/coop_smoke.gd -- --join 127.0.0.1 > client.log
## Client sonunda "COOP_OK" ya da "COOP_FAIL <neden>" yazar.

var _f := 0
var _role := ""
var _g: Node
var _net: Node
var _main: Node
var _feed_sent := false
var _food_before := -1.0
var _t0 := 0
var _sell_stage := 0
var _talk_key := ""
var _money_before := 0
var _shot_wait := 0
var _last_print := 0


func _initialize() -> void:
	_g = root.get_node("Game")
	_net = root.get_node("Net")
	var args := OS.get_cmdline_user_args()
	if "--host" in args:
		_role = "host"
		_g.new_game()
		_main = load("res://scenes/main.tscn").instantiate()
		root.add_child(_main)
		current_scene = _main
	elif "--join" in args:
		_role = "client"


func _process(_d: float) -> bool:
	_f += 1
	if _f == 1:
		_t0 = Time.get_ticks_msec()
	var ms := Time.get_ticks_msec() - _t0
	var tick := ms - _last_print >= 1000
	if tick:
		_last_print = ms
	if _role == "host":
		if _f == 3:
			_g.money = 12345
			_g.add_furniture("kasa", 5.6, 3.3, -90.0)
			var a: Dictionary = _g.add_furniture("akvaryum_kabin", -6.79, 0.16, 90.0)
			var ids: Array = a.tanks if a.has("tanks") else [a.tank]
			for id in ids:
				var t: Dictionary = _g.tanks[int(id)]
				t.food = 10.0
				for n in 4:
					t.fish.append(TankSim.new_fish("neon", 0.9))
			_g.add_stock("yem", 10)
			_g.receive_boxes([{"uid": 4242, "pid": "yem", "n": 6}])
			var r: Dictionary = _g.add_furniture("reyon", 2.6, 1.2, 0.0)
			for pid in ProductDB.ids():
				_g.add_stock(pid, 30)
				_g.stock_shelf(int(r.uid), pid, 4)
			_g.time_scale = 4.0
			_g.employees = {"kasiyer": "--sell" not in OS.get_cmdline_user_args(), "bakimci": false}
			_g.furniture_changed.emit()
			_g.open_shop()
			_main.sync_employees()
			for n in 3:
				_main.spawn_customer(false)
			if "--talk" in OS.get_cmdline_user_args():
				_main.customers[0].question = {"text": "Neon balığı kaç derecede yaşar?", "options": ["18", "26"], "answer": 1, "explain": "Tropikal: 24-27 °C."}
			print("host: ", _net.host())
			_main.player.global_position = Vector3(3.4, 0.05, 1.6)   # ev sahibi kasanın yanında
			_main.player.rotation.y = -PI * 0.5
		if tick and ms % 5000 < 1000:
			print("host: mobilya=", _g.furniture.size())
			print("host: para=", _g.money, " tank0_yem=", snappedf(float(_g.tanks[0].food), 0.1), " isimler=", _net.names)
		return ms > (170000 if "--long" in OS.get_cmdline_user_args() else 50000)
	# client
	if _f == 2:
		var args := OS.get_cmdline_user_args()
		var i := args.find("--join")
		_net.my_name = "Test"
		print("join: ", _net.join(args[i + 1] if i + 1 < args.size() else "127.0.0.1"))
	if tick:
		var pup: Node = _net.get_node_or_null("Kuklalar")
		var n: int = pup.get_child_count() if pup else 0
		var cs := current_scene
		print("client: sahne=", cs.scene_file_path if cs else "-", " kukla=", n, " para=", _g.money, " tank=", _g.tanks.size())
		if "--shot" in OS.get_cmdline_user_args() and cs and cs.scene_file_path == "res://scenes/main.tscn" and n >= 2:
			_shot_wait += 1
			if _shot_wait == 1:
				cs.hud.visible = false
				cs.player.global_position = Vector3(1.0, 0.05, 3.6)
				var to: Vector3 = Vector3(3.4, 0.05, 1.6) - cs.player.global_position
				cs.player.rotation = Vector3(0, atan2(-to.x, -to.z), 0)
			elif _shot_wait >= 4:
				var a := OS.get_cmdline_user_args()
				root.get_texture().get_image().save_png(a[a.find("--shot") + 1])
				print("COOP_SHOT")
				return true
		elif cs and cs.scene_file_path == "res://scenes/main.tscn" and n >= 2 and not _feed_sent and _g.tanks.size() > 0:
			_food_before = float(_g.tanks[0].food)
			# arkadaş kendi oyununda normal iş yapar: tankı besler, reyon kurar, para harcar
			TankSim.feed(_g.tanks[0], ProductDB.get_product(_feed_pid()).food)
			_g.use_stock(_feed_pid())
			_g.money -= 500
			_g.add_furniture("reyon", 0.6, -0.2, 0.0)
			# arkadaş kapıdaki koliyi kucağına alır: ev sahibi artık o koliyi görmemeli (ikilenme yok)
			for b in _g.boxes.duplicate():
				if int(b.uid) == 4242:
					_g.boxes.erase(b)
					_g.carrying = b
			_feed_sent = true
		elif _feed_sent and _sell_stage == 0 and "--talk" not in OS.get_cmdline_user_args() and _g.furniture.size() >= 3 and _host_seen():
			print("COOP_OK koli ev sahibinden düştü; kukla=", n, " para=", _g.money, " yem ", snappedf(_food_before, 0.1), "->", snappedf(float(_g.tanks[0].food), 0.1))
			if "--sell" not in OS.get_cmdline_user_args():
				return true
			_sell_stage = 1
		if "--talk" in OS.get_cmdline_user_args() and _sell_stage == 0 and cs and cs.scene_file_path == "res://scenes/main.tscn":
			for k in _net.remote_talk:
				if str(_net.remote_talk[k].kind) == "question":
					print("client: soru göründü: ", _net.remote_talk[k].text)
					_talk_key = k
					_net.request("answer", {"key": k, "idx": 1})
					_sell_stage = 5
		elif _sell_stage == 5 and not _net.remote_talk.has(_talk_key):
			print("COOP_TALK_OK soru ev sahibinde cevaplandı")
			return true
		if _sell_stage == 1 and _net.remote_register:
			_money_before = int(_net._base.money)
			_net.request("sell", {})
			_sell_stage = 2
			print("client: kasada müşteri var, satış isteği gönderildi")
		elif _sell_stage == 2 and int(_net._base.money) > _money_before:
			var crates := 0
			for k in _net.get_node("Kuklalar").get_children():
				if k.get("_crate") != null and k._crate.visible:
					crates += 1
			print("COOP_SELL_OK para ", _money_before, "->", int(_net._base.money), " sepetli_kukla=", crates)
			return true
	if ms > (160000 if "--shot" in OS.get_cmdline_user_args() or "--sell" in OS.get_cmdline_user_args() or "--talk" in OS.get_cmdline_user_args() else 40000):
		print("COOP_FAIL zaman aşımı")
		return true
	return false


## Ev sahibinin onayladığı kayıt arkadaşın değişikliğini içeriyor mu (reyon, para farkı)
func _host_seen() -> bool:
	var b: Dictionary = _net._base
	if b.is_empty():
		return false
	var has_reyon := false
	for f in b.get("furniture", []):
		if str(f.get("type", "")) == "reyon":
			has_reyon = true
	var box_gone := (b.get("boxes", []) as Array).all(func(x): return int(x.get("uid", 0)) != 4242)
	return has_reyon and box_gone and float(b.tanks[0].food) > _food_before + 1.0


func _feed_pid() -> String:
	for pid in ProductDB.ids():
		if str(ProductDB.get_product(pid).get("food", "")) != "" and int(_g.stock.get(pid, 0)) > 0:
			return pid
	return "yem"
