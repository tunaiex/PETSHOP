extends SceneTree
## Hikâyeli tanıtım videosu (dikey, 30 sn): araba gelir ve park eder, kamera kapıdan içeri girer,
## sık bitkili ve balık dolu akvaryumlar sinematik çekilir, müşteriler gezer, kasada sıra ve
## poşetler, sonda geniş dükkân görüntüsü. Godot Movie Maker ile kare kare kaydedilir:
##   godot --path . --rendering-method gl_compatibility --resolution 1080x1920 --fixed-fps 30 \
##         --write-movie ham.avi -s res://tools/tanitim.gd
## Dikey kayıt için proje kökünde geçici override.cfg gerekir (proje ayarı 1280x720 yatay; Movie Maker onu kullanır):
##   [display] window/size/viewport_width=720  window/size/viewport_height=1280   (çekimden sonra silin)
## Önizleme (her çekimin ortasından bir kare): TANITIM_PREVIEW=<klasör> ile aynı komut, --write-movie olmadan.
## Montaj: tools/tanitim_montaj.sh

var _main: Node
var _game: Node
var _cam: Camera3D
var _car: Node3D
var _parked := Vector3.ZERO
var _park_rot := 0.0
var _frame := 0
var _t := 0.0
var _shot := -1
var _car_prev := Vector3.ZERO
const FPS := 30.0
const WARM := 4.0        ## kayıt başındaki ısınma (montajda kesilir); bu sırada zaman 8 kat hızlı akar (~32 sn)

## [süre, kamera baş, kamera son, bakış baş, bakış son, fov, özel]
var SHOTS := [
	[3.6, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 58.0, "araba"],
	[3.4, Vector3(-1.4, 1.7, 10.6), Vector3(1.2, 1.6, 1.8), Vector3(1.2, 1.5, 4.8), Vector3(0.6, 1.3, -2.5), 62.0, "kapi"],
	[3.0, Vector3(-4.4, 1.45, 3.6), Vector3(-4.8, 1.35, -1.4), Vector3(-7.0, 1.25, 2.4), Vector3(-7.0, 1.2, -2.6), 50.0, ""],
	[3.0, Vector3(-6.79, 0, 0.16), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 34.0, "tank"],
	[3.0, Vector3(-5.26, 0, -3.19), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 34.0, "tank"],
	[1.5, Vector3(-2.6, 0, 2.4), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 36.0, "tank"],
	[1.5, Vector3(-2.6, 0, 0.6), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 36.0, "hamster"],
	[3.0, Vector3(2.35, 1.1, 0.95), Vector3(2.75, 1.02, 0.5), Vector3(3.0, 0.98, -0.45), Vector3(3.05, 0.95, -0.45), 34.0, ""],
	[3.6, Vector3(3.3, 1.7, 5.0), Vector3(4.0, 1.5, 4.4), Vector3(5.5, 1.0, 3.0), Vector3(5.6, 0.95, 2.9), 50.0, "kasa"],
	[2.6, Vector3(-3.6, 2.4, 4.4), Vector3(-5.4, 3.0, 4.6), Vector3(1.0, 0.9, -0.6), Vector3(1.5, 0.8, -0.8), 66.0, ""],
]


func _initialize() -> void:
	_game = root.get_node("Game")
	_game.new_game()
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 2:
		_build()
		_cam = Camera3D.new()
		_cam.near = 0.03
		root.add_child(_cam)
		_cam.make_current()
		_main.hud.visible = false
		_main.player.visible = false
		_main.player.set_physics_process(false)
		_main.player.set_process_unhandled_input(false)
		_car = _main.shop._magaza.get_node_or_null("Bina/DisMekan/car_hatchback")
		if _car:
			_parked = _car.global_position
			_park_rot = _car.rotation.y
			CarPaint.apply(_car, Color(0.08, 0.2, 0.42))
	if _frame < 4:
		return false
	if _frame % 10 == 0:
		_hide_signs()
	if OS.has_environment("TANITIM_PREVIEW"):
		return _preview()
	_t += 1.0 / FPS
	var tt := _t - WARM
	if tt < 0.0:
		Engine.time_scale = 8.0
		_apply(0, 0.0)
		return false
	Engine.time_scale = 1.0
	var acc := 0.0
	for i in SHOTS.size():
		var d: float = SHOTS[i][0]
		if tt < acc + d:
			if i != _shot:
				_shot = i
			_apply(i, (tt - acc) / d)
			return false
		acc += d
	quit()
	return true


func _preview() -> bool:
	# önce ~16 sn simülasyon (müşteriler içeri girsin), sonra her çekimden bir kare
	if _frame < 4 + 120:
		Engine.time_scale = 8.0
		_apply(0, 0.0)
		return false
	Engine.time_scale = 1.0
	var idx := (_frame - 124) / 30
	if idx >= SHOTS.size():
		quit()
		return true
	_apply(idx, 0.55)
	if (_frame - 124) % 30 == 29:
		root.get_viewport().get_texture().get_image().save_png("%s/shot%d.png" % [OS.get_environment("TANITIM_PREVIEW"), idx])
		if SHOTS[idx][6] == "kasa":
			var q := 0
			for c in _main.customers:
				if int(c.state) in [4, 5]:   # QUEUE, REGISTER
					q += 1
			var inside := 0
			for c in _main.customers:
				if c.global_position.z < 4.6:
					inside += 1
			var f := FileAccess.open("%s/kasa.txt" % OS.get_environment("TANITIM_PREVIEW"), FileAccess.WRITE)
			f.store_string("kasada/sırada %d, içeride %d, toplam %d\n" % [q, inside, _main.customers.size()])
	return false


func _apply(i: int, k: float) -> void:
	var s: Array = SHOTS[i]
	var e := k * k * (3.0 - 2.0 * k)
	_cam.fov = s[5]
	match s[6]:
		"araba":
			_car_shot(k)
			return
		"kapi":
			# arabadan inip kapıya yürüyüş: oyuncu (görünmez) kameranın altında, kapı ona açılır
			_park_car()
			# kavis: arabanın yanından kapının tam karşısına, sonra kapının ortasından içeri
			var mid := Vector3(1.2, 1.65, 7.6)
			var pos: Vector3 = (s[1] as Vector3).lerp(mid, e).lerp(mid.lerp(s[2], e), e)
			pos.y += sin(k * TAU * 3.0) * 0.012   # hafif yürüme sallantısı
			_main.player.global_position = Vector3(pos.x, 0.05, pos.z)
			_cam.look_at_from_position(pos, (s[3] as Vector3).lerp(s[4], e), Vector3.UP)
			return
	_main.player.global_position = Vector3(0, 0.05, 30.0)   # kapıdan uzak
	if s[6] == "tank":
		_tank_shot(s[1], e)
		return
	if s[6] == "kasa":
		_checkout_shot(e)
		return
	if s[6] == "hamster":
		_animal_shot("hamster.glb", e)
		return
	var p: Vector3 = (s[1] as Vector3).lerp(s[2], e)
	_cam.look_at_from_position(p, (s[3] as Vector3).lerp(s[4], e), Vector3.UP)


## Araba sokaktan gelir, kavisle döner, dükkânın önüne park eder. Kamera arkasından takip eder.
func _car_shot(k: float) -> void:
	if _car == null:
		_cam.look_at_from_position(Vector3(6.5, 3.0, 19.0), Vector3(1.2, 1.6, 5.0), Vector3.UP)
		return
	_arrive_pose(clampf(k * 1.05, 0.0, 1.0))
	var cp := _car.global_position
	var fwd := (cp - _car_prev)
	fwd.y = 0
	_car_prev = cp
	var dir := Vector3(sin(_car.rotation.y), 0, cos(_car.rotation.y))
	if fwd.length() > 0.0005 and dir.dot(fwd) < 0:
		dir = -dir
	# arkadan takip, sonda yükselip dükkâna bakar
	var e := smoothstep(0.55, 1.0, k)
	var chase := cp - dir * 5.2 + Vector3(-1.2, 1.9, 0)
	var high := _parked + Vector3(-4.6, 2.6, 6.0)
	var pos := chase.lerp(high, e)
	var look := (cp + dir * 3.0 + Vector3(0, 0.9, 0)).lerp(Vector3(1.2, 2.2, 4.8), e)
	_cam.look_at_from_position(pos, look, Vector3.UP)


## Akvaryuma sinematik yakın çekim: kamera tankın ön camının karşısında, hafif yandan başlayıp
## yavaşça öne kayar ve yaklaşır. Tank, verilen konuma en yakın akvaryumdan bulunur.
var _tank_cache := {}

func _tank_shot(near: Vector3, e: float) -> void:
	var key := str(near)
	if not _tank_cache.has(key):
		var best: Node3D = null
		var bd := 1e9
		for a in _main.find_children("*", "Aquarium", true, false):
			var d := Vector2(a.global_position.x - near.x, a.global_position.z - near.z).length()
			if d < bd:
				bd = d
				best = a
		var aabb := AABB()
		var first := true
		for mi in best.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			if b.size.length() > 3.0:
				continue
			aabb = b if first else aabb.merge(b)
			first = false
		var c := aabb.get_center()
		var room := Vector3(0, c.y, 0.5) - c
		var fz: Vector3 = best.global_basis.z.normalized()
		var fx: Vector3 = best.global_basis.x.normalized()
		var front := fz if absf(fz.dot(room.normalized())) >= absf(fx.dot(room.normalized())) else fx
		if front.dot(room) < 0:
			front = -front
		front.y = 0
		front = front.normalized()
		_tank_cache[key] = [c, front]
	var cf: Array = _tank_cache[key]
	var c: Vector3 = cf[0]
	var front: Vector3 = cf[1]
	var side := front.cross(Vector3.UP).normalized()
	var pos := c + front * lerpf(0.95, 0.62, e) + side * lerpf(0.32, 0.06, e) + Vector3.UP * lerpf(0.05, -0.02, e)
	var look := c + side * lerpf(0.10, -0.04, e) - Vector3.UP * 0.03
	_cam.look_at_from_position(pos, look, Vector3.UP)


## Kasa: tezgâha poşetini/sepetini bırakan müşteri ve arkasındaki sıra. Kadraj, çekim başında
## kasada ve sırada olan müşterilerin yerine göre kurulur (yoksa tezgâhın önü).
var _kasa := {}

func _checkout_shot(e: float) -> void:
	# oyunun kasa tezgâhı ve onun sıra noktaları (müşterilerin durduğu yer)
	if _kasa.is_empty():
		var c: Node3D = _main.shop.counter
		var q0: Vector3 = c.queue_point(0)
		var q2: Vector3 = c.queue_point(2)
		var cp := c.global_position
		var out := q0 - cp
		out.y = 0
		out = out.normalized()
		var line := q0 - q2
		line.y = 0
		line = line.normalized()
		_kasa = {"look": (cp + q0) * 0.5 + Vector3.UP * 1.0, "q0": q0, "out": out, "line": line}
	var q0: Vector3 = _kasa.q0
	var out: Vector3 = _kasa.out
	var line: Vector3 = _kasa.line
	# sıranın arkasından, müşteri tarafından çapraz; yavaşça yaklaşır
	var pos := q0 + out * lerpf(2.1, 1.6, e) - line * lerpf(1.5, 1.0, e) + Vector3.UP * lerpf(1.7, 1.5, e)
	_cam.look_at_from_position(pos, _kasa.look, Vector3.UP)


## Kafesteki hayvanlara yakın çekim: hayvan modellerinin ortası, dükkânın ortasından bakış
var _animal := {}

func _animal_shot(model: String, e: float) -> void:
	if not _animal.has(model):
		var sum := Vector3.ZERO
		var n := 0
		for node in _main.find_children("*", "Node3D", true, false):
			if str(node.scene_file_path).ends_with(model):
				sum += node.global_position
				n += 1
		var c := sum / maxf(n, 1) + Vector3.UP * 0.05
		var front := Vector3(0, 0, 2.5) - c
		front.y = 0
		_animal[model] = [c, front.normalized()]
	var c: Vector3 = _animal[model][0]
	var front: Vector3 = _animal[model][1]
	var side := front.cross(Vector3.UP).normalized()
	var pos := c + front * lerpf(0.85, 0.6, e) + side * lerpf(0.25, 0.05, e) + Vector3.UP * 0.22
	_cam.look_at_from_position(pos, c, Vector3.UP)


func _park_car() -> void:
	if _car:
		_car.global_position = _parked
		_car.rotation.y = _park_rot


func _arrive_pose(t: float) -> void:
	var lane := _parked + Vector3(-3.4, 0, 3.5)
	if t < 0.55:
		var k := t / 0.55
		_car.global_position = lane + Vector3(-16.0 * (1.0 - k), 0, 0)
		_car.rotation.y = _park_rot - PI * 0.5
	else:
		var k2 := (t - 0.55) / 0.45
		var a := lane
		var c := _parked + Vector3(0, 0, 3.5)
		_car.global_position = a.lerp(c, k2).lerp(c.lerp(_parked, k2), k2)
		_car.rotation.y = lerp_angle(_park_rot - PI * 0.5, _park_rot, smoothstep(0.0, 1.0, k2))


## Vitrin dükkân: duvarlar boyu akvaryumlar, her biri sık bitkili ve uyumlu türlerle dolu.
func _build() -> void:
	var g := _game
	g.money = 99999
	# Uyumlu topluluklar (sıcak su tropikal, soğuk su, yırtıcı olmayan resif)
	# Her tankta tek tür (ya da doğal ikili), seyrek ve gerçekçi sayıda
	var fresh := [
		[["neon", 12]],
		[["melek", 4]],
		[["japon", 5]],
		[["lepistes", 10]],
		[["diskus", 4]],
		[["zebra", 10]],
		[["koi", 3]],
		[["moli", 6]],
		[["beta", 1]],
	]
	var salt := [
		[["palyaco", 3]],
		[["cerrah", 2]],
	]
	var plants := ["bitki", "kilic_bitki", "anubias", "egrelti", "kok", "bitki", "kaya", "egrelti"]
	var furn := [
		["akvaryum_kabin", -6.79, -2.28, 90.0, "fresh"], ["akvaryum_kabin", -6.79, 0.16, 90.0, "fresh"], ["akvaryum_kabin", -6.79, 2.6, 90.0, "fresh"],
		["akvaryum_kabin", -5.26, -3.19, 0.0, "salt"], ["balikci_duvari_siyah", -2.82, -3.19, 0.0, "fresh"], ["akvaryum_kabin", -0.38, -3.19, 0.0, "fresh"],
		["duvar_rafi_m", 1.95, -3.27, 0.0, ""], ["duvar_rafi_m", 3.2, -3.27, 0.0, ""],
		["kus_kafesi_sari", 6.77, -2.6, -90.0, "kus"], ["kus_kafesi_yesil", 6.77, -1.75, -90.0, "kus"], ["kus_kafesi_mavi", 6.77, -0.9, -90.0, "kus"],
		["akvaryum_ceviz", 3.0, -0.4, 0.0, "show"], ["teraryum", 3.0, 1.3, 180.0, "kuru"],
		["hamster_kafesi", -2.6, 0.6, 0.0, "hamster"], ["akvaryum_kabin", -2.6, 2.4, 0.0, "civciv"],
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
					var com: Array = [["diskus", 5]] if kind == "show" else fresh[fi % fresh.size()]
					fi += 1
					t.gravel = "natural"
					var cold: bool = com[0][0] in ["japon", "koi"]
					t.heater_on = not cold
					t.temp = 21.0 if cold else 26.0
					t.decor = plants.duplicate()
					for pair in com:
						for n in pair[1]:
							t.fish.append(TankSim.new_fish(pair[0], 0.95))
				"salt":
					var com2: Array = salt[si % salt.size()]
					si += 1
					t.salt = true; t.gravel = "white"; t.heater_on = true; t.temp = 26.0
					t.decor = ["resif", "deniz_yildizi", "kabuk", "resif", "kestane", "resif", "kabuk"]
					for pair in com2:
						for n in pair[1]:
							t.fish.append(TankSim.new_fish(pair[0], 0.95))
				"kus":
					for n in 3:
						t.fish.append(TankSim.new_fish("cennet_papagani", 0.95))
				"hamster":
					for n in 3:
						t.fish.append(TankSim.new_fish("hamster", 0.95))
				"civciv":
					if ids.find(id) >= 2:
						t.gravel = "natural"; t.heater_on = true; t.temp = 26.0
						t.decor = plants.duplicate()
						for n in 12:
							t.fish.append(TankSim.new_fish("neon", 0.95))
						continue
					# civcivler boş (susuz) bir akvaryumda, zemin çim halısı
					t.kind = "kuru"; t.gravel = "natural"; t.decor = []
					t.heater_on = false; t.air = false; t.filter = 0
					for n in 6:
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
	g.reputation = 90.0
	g.minute = 11.0 * 60.0
	for tk in g.tanks:
		g.tank_changed.emit(tk.id)
	g.furniture_changed.emit()
	g.open_shop()
	_main.sync_employees()
	# Alışveriş arabaları videoda kullanılmasın (müşteriler sepetle gezer, çarpışma olmasın)
	for node in _main.shop.nodes.values():
		if is_instance_valid(node) and node.has_method("cart_available") and node.cart_available():
			node.set_cart_reserved(true)
	for n in 6:
		_main.spawn_customer(false)
	_hide_signs()


## Videoda yazı levhası/tabela istemiyoruz: tank, kafes, eşya etiketleri, müşteri isim ve konuşma
## etiketleri ve kaldırımdaki kampanya panosu gizlenir. (Dükkânın cephe tabelası bir model, kalır.)
func _hide_signs() -> void:
	for l in root.find_children("*", "Label3D", true, false):
		(l as Label3D).visible = false
		var p := l.get_parent()
		var gp := p.get_parent() if p else null
		if gp and gp.get_script() and gp.get_script().get_global_name() == "Facade" and (l as Label3D).font_size == 40:
			(p as Node3D).visible = false   # kampanya panosu (A tabela)
