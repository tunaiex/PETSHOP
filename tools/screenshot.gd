extends SceneTree
## Geliştirici aracı: örnek bir dükkân kurup farklı açılardan ekran görüntüsü alır.
##   godot --path . --rendering-method gl_compatibility -s res://tools/screenshot.gd -- <çıktı_klasörü>

var _frame := 0
const SHOT_EVERY := 24
var _main: Node
var _game: Node
## ad, oyuncu konumu, bakış (yaw), eğim (pitch), kurulmuş dükkân mı
var _shots := [
	["genel", Vector3(5.6, 0.05, 4.0), 55.0, -10.0, true],
	["sol_duvar", Vector3(-3.5, 0.05, 1.0), 75.0, -6.0, true],
	["arka_duvar", Vector3(-1.0, 0.05, 2.6), 0.0, -4.0, true],
	["kasa", Vector3(3.6, 0.05, 3.6), -90.0, -14.0, true],
	["sahiplendirme", Vector3(1.4, 0.05, 9.8), -42.0, -16.0, true, "sahiplen"],
	["kopek_odasi", Vector3(-1.2, 0.05, -4.0), 38.0, -12.0, true, "bolme"],
	["bolme_yakin", Vector3(-4.6, 0.05, -4.9), 20.0, -30.0, true, "bolme"],
	["avlu", Vector3(6.6, 0.05, -12.2), 122.0, -12.0, true],
	["tabela", Vector3(4.4, 0.05, 9.4), 0.0, -12.0, true],
	["raf_alt", Vector3(4.3, 0.05, -0.6), 0.0, -32.0, true],
	["raf_ust", Vector3(4.3, 0.05, -0.4), 0.0, 4.0, true],
	["cctv", Vector3(1.4, 0.05, 2.0), 0.0, -4.0, true, "cctv"],
	["cctv_tek", Vector3(1.4, 0.05, 2.0), 0.0, -4.0, true, "cctv_tek"],
	["ev", Vector3(401.3, 0.05, 2.0), 30.0, -12.0, true, "ev"],
	["ev_sabah", Vector3(401.3, 0.05, 2.0), 30.0, -12.0, true, "ev_sabah"],
	["cadde", Vector3(3.0, 0.05, 17.5), -10.0, 6.0, true],
	["cadde_sol", Vector3(-12.0, 0.05, 12.0), 60.0, 4.0, true],
	["cadde_gece", Vector3(3.0, 0.05, 17.5), -10.0, 6.0, true, "gece"],
	["kus", Vector3(-2.4, 0.05, 3.6), 0.0, -12.0, true],
	["fiyat", Vector3(1.4, 0.05, 2.0), 0.0, -4.0, true, "fiyat"],
	["patigram", Vector3(1.4, 0.05, 2.0), 0.0, -4.0, true, "patigram"],
	["noel", Vector3(-0.5, 0.05, 11.5), 28.0, 6.0, true],
	["noel_gece", Vector3(-0.5, 0.05, 11.5), 28.0, 6.0, true, "gece"],
	["yagmur", Vector3(1.2, 0.05, 2.0), 180.0, 0.0, true, "yagmur"],
	["kasa_pos", Vector3(3.6, 0.05, 3.6), -90.0, -14.0, true, "kasa_pos"],
	["akv_yakin", Vector3(2.6, 0.05, 1.45), 0.0, -8.0, true],
	["akv_cok_yakin", Vector3(2.75, -0.35, 0.95), 0.0, -2.0, true],
	["baslangic", Vector3(5.2, 0.05, 4.2), 52.0, -9.0, false, "starter"],
	["baslangic2", Vector3(2.0, 0.05, 3.0), 120.0, -6.0, false, "starter"],
	["mama_rafi", Vector3(2.55, 0.05, -1.6), 0.0, -8.0, false, "starter"],
	["cephe", Vector3(1.2, 0.05, 12.0), 0.0, 8.0, false, "starter"],
	["cephe_gece", Vector3(1.2, 0.05, 12.0), 0.0, 8.0, false, "gece"],
	["on_alan", Vector3(-1.0, 0.05, 8.6), 20.0, -18.0, false, "starter"],
	["akv_duvar", Vector3(-5.3, -0.25, 0.3), 90.0, -4.0, false, "starter"],
	["raf_yakin", Vector3(4.3, -0.6, -1.0), 0.0, -30.0, true],
]
var _idx := 0
var _out := "user://shots"
var _built := false
var _seen_starter := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	if args.size() > 1:
		var only: Array = Array(args[1].split(","))
		_shots = _shots.filter(func(s): return only.has(s[0]))
	DirAccess.make_dir_recursive_absolute(_out)


func _process(_d: float) -> bool:
	_frame += 1
	if _frame == 2:
		_game = root.get_node("Game")
		_game.new_game()
		_main = load("res://scenes/main.tscn").instantiate()
		root.add_child(_main)
	if _frame == 10:
		_main.hud.close_panel()
	if _frame > 10 and _frame % SHOT_EVERY == 0:
		if _idx > 0 and _idx <= _shots.size():
			root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, _shots[_idx - 1][0]])
			if _shots[_idx - 1][0] == "cctv" and OS.has_environment("CCTV_DUMP"):
				for i in _main.shop.cctv.viewports.size():
					_main.shop.cctv.texture(i).get_image().save_png("%s/cam%d.png" % [_out, i])
		if _idx >= _shots.size():
			quit()
			return true
		var s: Array = _shots[_idx]
		if s[4] and not _built:
			_build()
		_main.hud.close_panel()
		var action: String = s[5] if s.size() > 5 else ""
		match action:
			"bolme":
				_game.money = 99999
				for i in 6:
					if _game.kennels[i].is_empty():
						_game.order_kennel_pet(i, ["alman_kurdu", "shiba", "labrador", "munchkin", "sfenks", "alman_kurdu"][i])
			"sahiplen":
				var pen = _main.shop.adoption_pen
				if pen:
					pen._spawn_adopter()
					pen._adopter.global_position = pen._adopter._stand + Vector3(0.4, 0, 0)
			"cctv":
				_main.hud.open_cctv()
			"cctv_tek":
				_main.hud.open_cctv(3)
			"ev", "ev_sabah":
				for c in _main.get_children():
					if c.get("home") != null:
						c.home.set_morning(action == "ev_sabah")
			"gece":
				_game.minute = 21 * 60
				_game.time_changed.emit(int(_game.minute))
			"fiyat":
				_game.set_markup("neon", 1.25)
				_game.set_markup("melek", 0.85)
				_main.hud.open_prices()
			"patigram":
				_main.hud.open_phone("social")
			"yagmur":
				_game.weather = "yagmurlu"
				_game.time_changed.emit(int(_game.minute))
			"kasa_pos":
				# Kasiyerin gözünden tezgâh (POS ekranı ve sepet)
				var ctr: Node3D = _main.shop.counter
				var cam := Camera3D.new()
				ctr.add_child(cam)
				cam.position = Vector3(-0.3, 1.75, -1.15)
				cam.fov = 62
				cam.look_at(ctr.to_global(Vector3(-0.9, 1.0, -0.3)))
				cam.make_current()
				ctr.pos.begin()
				ctr.pos.add_line("Kedi Maması 1,5 kg", 180)
				ctr.pos.add_line("Paslanmaz Mama Kabı", 65)
				ctr.pos.add_line("Neon Tetra", 25)
				ctr.pos.show_payment(270, 300, false)
			"starter":
				if not _seen_starter:
					_seen_starter = true
					_game.starter_shop()
					for tk in _game.tanks:
						_game.tank_changed.emit(tk.id)
			"kepce":
				_main.hud._open_catch(null, 100, "", 0, {"neon": 2})
			"telefon":
				_main.hud.open_phone("finance")
			"koli":
				_game.pick_box(int(_game.boxes[0].uid))
			"aksam":
				_game.carry_to_depot()
				_game.minute = 19 * 60 + 25
				_game.time_changed.emit(int(_game.minute))
			"kargo":
				for b in _game.boxes:
					if b.has("species") and b.species == "hamster":
						_game.pick_box(int(b.uid))
						break
			"yem":
				_main.player.hands.hold_food("yem_japon")
				_main.player.hands._anim = 1000.0
			"yerlestir":
				_game.minute = 12 * 60
				_game.time_changed.emit(int(_game.minute))
				_main.builder.start_new("akvaryum_beyaz")
		var p = _main.player
		p.position = s[1]
		p._yaw = deg_to_rad(s[2])
		p._pitch = deg_to_rad(s[3])
		_idx += 1
	return false


## Örnek dükkân: 4 akvaryum (tatlı, deniz, soğuk su, melek), 2 raf, kasa, bitkiler.
func _build() -> void:
	_built = true
	var g := _game
	g.money = 20000
	var a: Dictionary = g.add_furniture("akvaryum_ceviz", 2.6, 0.3, 0.0)
	var rk: Dictionary = g.add_furniture("tank_rafi", 4.3, -1.9, 0.0)
	var hk: Dictionary = g.add_furniture("hamster_kafesi", 0.4, -0.2, 0.0)
	var ck: Dictionary = g.add_furniture("civciv_kafesi", 0.5, 2.2, 0.0)
	g.add_furniture("kedi_agaci", -0.4, 3.9, 0.0)
	g.add_furniture("kasa", 5.6, 3.3, -90.0)
	var kk: Dictionary = g.add_furniture("kus_kafesi_yesil", -2.4, 2.4, 0.0)
	g.employees = {"kasiyer": true, "bakimci": false}
	var t: Dictionary = g.tanks[int(a.tank)]
	t.gravel = "natural"; t.light = true; t.air = true; t.filter = 2
	t.heater_on = true; t.heater = 25.0; t.temp = 25.0; t.cycle = 100.0
	t.decor = ["kaya", "bitki", "bitki", "kok", "kilic_bitki", "bitki"]
	for sp in {"neon": 6, "lepistes": 4, "melek": 2}:
		for i in {"neon": 6, "lepistes": 4, "melek": 2}[sp]:
			t.fish.append(TankSim.new_fish(sp, 0.85))
	var rack_fish := [{"japon": 2, "aksolotl": 1, "yengec": 2}, {"palyaco": 2}, {"mamba": 1}]
	for lv in 3:
		g.buy_rack_tank(int(rk.uid), lv)
		var rt: Dictionary = g.tanks[int(rk.tanks[lv])]
		rt.salt = lv == 1
		rt.gravel = "white" if lv == 1 else "natural"
		if lv == 2:
			rt.kind = "kuru"
			rt.gravel = "toprak"
		rt.heater_on = lv == 1; rt.heater = 26.0; rt.temp = 21.0 if lv == 0 else 26.0
		rt.filter = 1; rt.cycle = 100.0
		rt.decor = [["bitki", "kaya"], ["resif", "deniz_yildizi"], ["kok", "kaya"]][lv]
		for sp in rack_fish[lv]:
			for i in rack_fish[lv][sp]:
				rt.fish.append(TankSim.new_fish(sp, 0.85))
	for i in 3:
		g.tanks[int(hk.tank)].fish.append(TankSim.new_fish("hamster", 0.9))
	for i in 7:
		g.tanks[int(ck.tank)].fish.append(TankSim.new_fish("civciv", 0.9))
	if kk.has("tank"):
		for i in 3:
			g.tanks[int(kk.tank)].fish.append(TankSim.new_fish("cennet_papagani", 0.9))
	for pid in ProductDB.ids():
		g.add_stock(pid, 80)
	var first_wall := true
	for f in g.furniture:
		if f.has("shelf"):
			if f.type == "duvar_rafi_m" and first_wall:
				first_wall = false
				g.place_shelf_tank(int(f.uid), 2)
				var stt: Dictionary = g.tanks[int(f.shelf_tanks["2"])]
				stt.gravel = "natural"; stt.cycle = 100.0; stt.heater_on = true; stt.temp = 25.0
				for i in 5:
					stt.fish.append(TankSim.new_fish("neon", 0.85))
			for pid in ProductDB.ids():
				g.stock_shelf(int(f.uid), pid, 4)
	# Akvaryum duvarlarına balık
	var sps := ["lepistes", "neon", "moli", "zebra", "melek", "japon", "palyaco", "beta"]
	var k := 0
	for f in g.furniture:
		if f.type == "akvaryum_kabin":
			for id in f.tanks:
				var tk: Dictionary = g.tanks[int(id)]
				var sp: String = sps[k % sps.size()]
				k += 1
				if sp == "palyaco":
					continue
				tk.heater_on = sp != "japon"
				tk.temp = 21.0 if sp == "japon" else 25.0
				for i in (3 if sp in ["melek", "beta"] else 7):
					tk.fish.append(TankSim.new_fish(sp, 0.8))
	g.order_animals("neon", 6)
	g.add_delivery("kedi_kumu", 10)
	g.weather = "gunesli"
	for tk in g.tanks:
		g.tank_changed.emit(tk.id)
	g.furniture_changed.emit()
	g.open_shop()
	_main.sync_employees()
