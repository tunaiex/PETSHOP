extends SceneTree
## Tanıtım videosu (dikey reels) çekimi: dolu bir dükkân kurar, sinematik kamera yolları izler.
## Godot Movie Maker ile kare kare kaydedilir:
##   godot --path . --rendering-method gl_compatibility --resolution 1080x1920 --fixed-fps 30 \
##         --write-movie out.avi -s res://tools/reels.gd
## Sonra ffmpeg ile müzik, seslendirme ve yazılar eklenir (tools/reels_montaj.sh).

var _main: Node
var _game: Node
var _cam: Camera3D
var _frame := 0
var _t := 0.0
var _shot := -1
const FPS := 30.0

## Çekimler: süre (sn), kamera başlangıç ve bitiş konumu, bakış başlangıç ve bitiş noktası, odak (fov), saat
## Toplam ~28 sn; son 2,5 sn montajda logo kartı.
var SHOTS := [
	[3.6, Vector3(6.5, 7.0, 19.4), Vector3(3.2, 2.4, 12.4), Vector3(1.0, 2.2, 4.0), Vector3(1.2, 1.8, 4.6), 62.0, 10.5],
	[3.2, Vector3(1.2, 1.65, 8.6), Vector3(1.2, 1.6, 3.2), Vector3(1.2, 1.4, 0.0), Vector3(-1.0, 1.3, -2.0), 64.0, 10.5],
	[3.4, Vector3(-4.6, 1.45, 3.4), Vector3(-4.9, 1.35, -1.6), Vector3(-7.0, 1.3, 2.2), Vector3(-7.0, 1.2, -2.8), 52.0, 10.5],
	[3.0, Vector3(1.6, 1.15, 1.6), Vector3(2.3, 1.05, 0.95), Vector3(3.0, 0.95, -0.4), Vector3(3.0, 0.95, -0.4), 46.0, 10.5],
	[3.6, Vector3(-5.6, 1.35, -3.9), Vector3(-1.6, 1.35, -3.9), Vector3(-6.4, 0.4, -6.6), Vector3(-2.4, 0.4, -6.6), 68.0, 10.5],
	[2.6, Vector3(5.5, 1.5, -0.4), Vector3(5.8, 1.45, -2.2), Vector3(6.8, 1.2, -1.3), Vector3(6.8, 1.2, -2.3), 46.0, 10.5],
	[3.0, Vector3(1.0, 3.6, -8.4), Vector3(-1.2, 2.6, -8.0), Vector3(-3.8, 0.2, -10.0), Vector3(-3.8, 0.2, -10.0), 58.0, 10.5],
	[3.0, Vector3(2.6, 1.75, 1.2), Vector3(3.4, 1.7, 2.2), Vector3(5.6, 1.1, 3.4), Vector3(5.6, 1.1, 3.4), 58.0, 10.5],
	[2.8, Vector3(-4.0, 2.8, 15.5), Vector3(1.8, 2.0, 12.0), Vector3(0.0, 2.6, 4.0), Vector3(1.2, 1.9, 4.6), 66.0, 19.6],
]


func _initialize() -> void:
	_game = root.get_node("Game")
	_game.new_game()
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_build()
		_cam = Camera3D.new()
		_cam.near = 0.05
		root.add_child(_cam)
		_cam.make_current()
		_main.hud.visible = false
		_main.player.visible = false
		_main.player.set_physics_process(false)
		_main.player.set_process_unhandled_input(false)
	if _frame < 4:
		return false
	# Önizleme: her çekimin ortasından bir kare (REELS_PREVIEW=klasör)
	if OS.has_environment("REELS_PREVIEW"):
		var idx := (_frame - 4) / 40
		if idx >= SHOTS.size():
			quit()
			return true
		if idx != _shot:
			_shot = idx
			_enter(idx)
		_apply(idx, 0.5)
		if (_frame - 4) % 40 == 39:
			root.get_viewport().get_texture().get_image().save_png("%s/shot%d.png" % [OS.get_environment("REELS_PREVIEW"), idx])
		return false
	# İlk 90 kare (3 sn) ısınma: müşteriler gelsin, balıklar yayılsın; kayıt bu sırada da sürer,
	# montajda baştan kesilir (reels_montaj.sh: -ss 2)
	var warm := 2.0
	_t += 1.0 / FPS
	var tt := _t - warm
	if tt < 0.0:
		_apply(0, 0.0)
		return false
	var acc := 0.0
	for i in SHOTS.size():
		var d: float = SHOTS[i][0]
		if tt < acc + d:
			if i != _shot:
				_shot = i
				_enter(i)
			_apply(i, (tt - acc) / d)
			return false
		acc += d
	quit()
	return true


func _enter(i: int) -> void:
	var hour: float = SHOTS[i][6]
	if abs(float(_game.minute) - hour * 60.0) > 30.0:
		_game.minute = hour * 60.0
		_game.time_changed.emit(int(_game.minute))


func _apply(i: int, k: float) -> void:
	var s: Array = SHOTS[i]
	var e := k * k * (3.0 - 2.0 * k)    # yumuşak başla/dur
	var pos: Vector3 = (s[1] as Vector3).lerp(s[2], e)
	var look: Vector3 = (s[3] as Vector3).lerp(s[4], e)
	_cam.fov = s[5]
	_cam.global_position = pos
	if pos.distance_to(look) > 0.01:
		_cam.look_at(look, Vector3.UP)


## Vitrin dükkân: duvarlar boyu akvaryumlar, ortada showcase tank, kuş kafesleri, hamster, civciv,
## teraryum, ürün rafları, kedi ağacı, saksılar; bölmelerde köpek ve kediler.
func _build() -> void:
	var g := _game
	g.money = 99999
	var tanks_fresh := [["neon", 9], ["lepistes", 8], ["melek", 3], ["diskus", 3], ["japon", 4], ["beta", 1],
		["zebra", 8], ["moli", 6], ["kedi", 2], ["aksolotl", 1], ["japon", 4], ["koi", 2]]
	var tanks_salt := [["palyaco", 3], ["cerrah", 2], ["denizati", 2], ["mandarin", 1], ["palyaco", 3], ["aslan", 1]]
	var furn := [
		["akvaryum_kabin", -6.79, -2.28, 90.0, "fresh"], ["akvaryum_kabin", -6.79, 0.16, 90.0, "fresh"], ["akvaryum_kabin", -6.79, 2.6, 90.0, "fresh"],
		["akvaryum_kabin", -5.26, -3.19, 0.0, "salt"], ["balikci_duvari_siyah", -2.82, -3.19, 0.0, "fresh"], ["akvaryum_kabin", -0.38, -3.19, 0.0, "fresh"],
		["duvar_rafi_m", 1.95, -3.27, 0.0, ""], ["duvar_rafi_m", 3.2, -3.27, 0.0, ""],
		["kus_kafesi_sari", 6.77, -2.6, -90.0, "kus"], ["kus_kafesi_yesil", 6.77, -1.75, -90.0, "kus"], ["kus_kafesi_mavi", 6.77, -0.9, -90.0, "kus"],
		["akvaryum_ceviz", 3.0, -0.4, 0.0, "show"], ["teraryum", 3.0, 1.3, 180.0, "kuru"],
		["hamster_kafesi", -2.6, 0.6, 0.0, "hamster"], ["civciv_kafesi", -2.6, 2.4, 0.0, "civciv"],
		["reyon", 0.6, -0.2, 0.0, ""], ["kedi_agaci", -0.6, 3.1, 0.0, ""],
		["kasa", 5.6, 3.3, -90.0, ""], ["kasa_onu_raf", 5.6, 1.9, -90.0, ""], ["sepet_standi", -0.6, 4.3, 0.0, ""],
		["saksi_agave", 3.2, 4.2, 0.0, ""], ["saksi_egrelti", -4.0, 4.2, 0.0, ""], ["saksi_calilik", 6.6, 0.4, 0.0, ""],
	]
	var fi := 0
	var si := 0
	for f in furn:
		var e: Dictionary = g.add_furniture(f[0], f[1], f[2], f[3])
		var kind: String = f[4]
		var ids: Array = []
		if e.has("tanks"):
			ids = e.tanks
		elif e.has("tank"):
			ids = [e.tank]
		for id in ids:
			var t: Dictionary = g.tanks[int(id)]
			t.light = true; t.air = true; t.filter = 2; t.cycle = 100.0; t.dirt = 0.0
			match kind:
				"fresh", "show":
					var sp: Array = tanks_fresh[fi % tanks_fresh.size()]
					fi += 1
					t.gravel = "natural"
					t.heater_on = sp[0] not in ["japon", "koi", "aksolotl"]
					t.temp = 21.0 if not t.heater_on else 26.0
					t.decor = ["bitki", "kilic_bitki", "kok", "kaya", "bitki", "bitki"] if kind == "show" else ["bitki", "kaya", "kilic_bitki"]
					for n in (sp[1] if kind != "show" else 0):
						t.fish.append(TankSim.new_fish(sp[0], 0.9))
					if kind == "show":
						for pair in [["melek", 3], ["neon", 10], ["diskus", 2], ["lepistes", 6]]:
							for n in pair[1]:
								t.fish.append(TankSim.new_fish(pair[0], 0.95))
				"salt":
					var sp2: Array = tanks_salt[si % tanks_salt.size()]
					si += 1
					t.salt = true; t.gravel = "white"; t.heater_on = true; t.temp = 26.0
					t.decor = ["resif", "deniz_yildizi", "kabuk", "resif"]
					for n in sp2[1]:
						t.fish.append(TankSim.new_fish(sp2[0], 0.9))
				"kus":
					for n in 3:
						t.fish.append(TankSim.new_fish("cennet_papagani", 0.95))
				"hamster":
					for n in 3:
						t.fish.append(TankSim.new_fish("hamster", 0.95))
				"civciv":
					for n in 8:
						t.fish.append(TankSim.new_fish("civciv", 0.95))
				"kuru":
					t.kind = "kuru"; t.gravel = "toprak"; t.decor = ["kok", "kaya"]
					t.fish.append(TankSim.new_fish("mamba", 0.95))
	for pid in ProductDB.ids():
		g.add_stock(pid, 80)
	for f in g.furniture:
		if f.has("shelf"):
			for pid in ProductDB.ids():
				g.stock_shelf(int(f.uid), pid, 4)
	for i in 6:
		g.order_kennel_pet(i, ["alman_kurdu", "shiba", "labrador", "munchkin", "sfenks", "labrador"][i])
	g.employees = {"kasiyer": true, "bakimci": false}
	g.weather = "gunesli"
	g.reputation = 80.0
	g.minute = 10.5 * 60.0
	for tk in g.tanks:
		g.tank_changed.emit(tk.id)
	g.furniture_changed.emit()
	g.open_shop()
	_main.sync_employees()
	for n in 5:
		_main.spawn_customer(false)
	# Tanklardaki bilgi yazıları videoda görünmesin
	for l in _main.find_children("*", "Label3D", true, false):
		if str((l as Label3D).text).begins_with("TANK") or str((l as Label3D).text).contains("°C"):
			(l as Label3D).visible = false
