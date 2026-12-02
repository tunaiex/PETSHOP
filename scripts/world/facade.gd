class_name Facade
extends Node3D
## Dükkânın dış yüzü ve önü:
##  - Blender'da yapılmış yeşil-krem çizgili mafsallı tenteler (tools/blender/tente.py)
##  - akşam yanan cephe ışıkları: tente altı sıcak spotlar, tabela lambaları, kapı yanı aplikler
##  - kampanya panosu (A pano): günün kampanyasını yazar; dokununca kampanya seçilir
##  - sokak dostları mama-su istasyonu: doldurursan sokak kedisi gelip yer, itibar artar (günde bir)

const TENTE := "res://assets/models/store/dis/tente.glb"
const A_FRAME := "res://assets/models/store/bina/a_frame_sign_a.glb"
const BOWL := "res://assets/models/products/mama_kabi.glb"
const CAT := "res://assets/models/animals/kedi_munchkin.glb"
const AWNING_X := [-6.0, -3.6, -1.2, 3.6, 6.0]

var shop: Shop
var _night_lights: Array = []    ## [Light3D, enerji]
var _glow_mats: Array = []       ## StandardMaterial3D (lamba camları)
var _board_labels: Array = []
var _station_full_day := -1
var _cat: Node3D
var _cat_t := 0.0
var _food_vis: Array = []


func build(s: Shop) -> void:
	shop = s
	_awnings()
	_wall_lights()
	_campaign_board(Vector3(3.1, 0.07, 6.55))
	_feeding_station(Vector3(-3.2, 0.07, 5.55))
	Game.time_changed.connect(func(_m): _update())
	Game.phase_changed.connect(func(_p): _update_board())
	_update()
	_update_board()


func _awnings() -> void:
	if shop._magaza:
		for n in shop._magaza.find_children("awning_*", "", true, false):
			(n as Node3D).visible = false
	if not ResourceLoader.exists(TENTE):
		return
	var sc: PackedScene = load(TENTE)
	for x in AWNING_X:
		var t: Node3D = sc.instantiate()
		t.position = Vector3(x, 2.42, Shop.DOOR.z + 0.02)
		add_child(t)
		# tente altı sıcak ışık (akşam)
		var l := SpotLight3D.new()
		l.light_color = Color(1.0, 0.78, 0.5)
		l.spot_range = 3.2
		l.spot_angle = 55.0
		l.position = Vector3(x, 2.1, Shop.DOOR.z + 0.55)
		l.rotation_degrees = Vector3(-90, 0, 0)
		add_child(l)
		_night_lights.append([l, 1.1])


func _lamp_glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.9, 0.7)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.8, 0.5)
	m.emission_energy_multiplier = 0.0
	_glow_mats.append(m)
	return m


## Tabela üstü kuğu boyunlu lambalar ve kapı yanı aplikler
func _wall_lights() -> void:
	var black := MeshKit.mat(Color(0.08, 0.08, 0.09), 0.4, 0.6)
	var z := Shop.DOOR.z + 0.05
	for x in [Shop.DOOR.x - 0.7, Shop.DOOR.x + 0.7]:
		# kuğu boyun: duvardan çıkan kol + şapka
		var arm := MeshKit.cylinder(self, 0.012, 0.45, Vector3(x, 3.28, z + 0.2), black, 8)
		arm.rotation_degrees.x = 90
		MeshKit.cylinder(self, 0.07, 0.08, Vector3(x, 3.26, z + 0.42), black, 16)
		MeshKit.cylinder(self, 0.05, 0.01, Vector3(x, 3.215, z + 0.42), _lamp_glass(), 16)
		var sp := SpotLight3D.new()
		sp.light_color = Color(1.0, 0.85, 0.6)
		sp.spot_range = 1.6
		sp.spot_angle = 40.0
		sp.position = Vector3(x, 3.2, z + 0.42)
		sp.rotation_degrees = Vector3(-115, 0, 0)
		add_child(sp)
		_night_lights.append([sp, 1.6])
	# Kapı yanı aplikler (fener)
	for x in [Shop.DOOR.x - 1.25, Shop.DOOR.x + 1.25]:
		MeshKit.box(self, Vector3(0.12, 0.2, 0.06), Vector3(x, 2.05, z + 0.03), black)
		MeshKit.box(self, Vector3(0.1, 0.16, 0.1), Vector3(x, 2.05, z + 0.1), _lamp_glass())
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.78, 0.5)
		o.omni_range = 2.6
		o.position = Vector3(x, 2.05, z + 0.25)
		add_child(o)
		_night_lights.append([o, 0.7])


func _update() -> void:
	var night: float = smoothstep(17.0 * 60.0, 19.0 * 60.0, Game.minute)
	var rain: bool = Game.weather == "yagmurlu"
	if rain:
		night = max(night, 0.6)
	for e in _night_lights:
		var l: Light3D = e[0]
		l.visible = night > 0.05
		l.light_energy = float(e[1]) * night
	for m in _glow_mats:
		(m as StandardMaterial3D).emission_energy_multiplier = 3.0 * night
	if _cat and int(Game.minute) > 20 * 60:
		_cat.visible = false


# ------------------------------------------------------------------ Kampanya panosu

func _campaign_board(pos: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = -0.35
	add_child(holder)
	if ResourceLoader.exists(A_FRAME):
		var m: Node3D = (load(A_FRAME) as PackedScene).instantiate()
		var box := MeshKit.model_aabb(m)
		var k: float = 1.0 / max(box.size.y, 0.01)
		m.scale = Vector3.ONE * k
		m.position = Vector3(-box.get_center().x * k, -box.position.y * k, -box.get_center().z * k)
		holder.add_child(m)
	# Yazı tahtası (iki yüz): koyu yeşil kara tahta, tebeşir yazısı
	var chalk := StandardMaterial3D.new()
	chalk.albedo_color = Color(0.12, 0.2, 0.16)
	chalk.roughness = 0.95
	for side in [1, -1]:
		var pl := MeshKit.box(holder, Vector3(0.5, 0.56, 0.01), Vector3(0, 0.62, side * 0.105), chalk)
		pl.rotation_degrees.x = side * -11.0
		pl.visible = false
		var lb := Label3D.new()
		lb.font_size = 40
		lb.pixel_size = 0.0024
		lb.outline_size = 0
		lb.modulate = Color(0.97, 0.95, 0.88)
		lb.width = 190
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lb.position = Vector3(0, 0.62, side * 0.112)
		lb.rotation_degrees = Vector3(side * -11.0, 0 if side > 0 else 180, 0)
		lb.visible = false   # pano üstü yazı yok (kullanıcı isteği)
		holder.add_child(lb)
		_board_labels.append(lb)
	Interactable.create(holder, Vector3(0.6, 1.0, 0.4), Vector3(0, 0.5, 0),
		func(): return "Kampanya panosu: günün kampanyasını seç" if Game.campaign.is_empty() else "Kampanya panosu",
		func(p): p.hud.open_phone("finance"))


func _update_board() -> void:
	var t := "AEGEAN\nPET SHOP\n\nTaze AegeanEats\nmamaları geldi!"
	if not Game.campaign.is_empty():
		t = "BUGÜNE ÖZEL\n\n%s\n%%%d\nİNDİRİM!" % ["BALIKLARDA" if Game.campaign.get("target", "") == "fish" else "ÜRÜNLERDE", int(Game.campaign.get("pct", 0))]
	for lb in _board_labels:
		(lb as Label3D).text = t


# ------------------------------------------------------------------ Sokak dostları istasyonu

func _feeding_station(pos: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = pos
	add_child(holder)
	var wood := MeshKit.mat(Color(0.55, 0.38, 0.22), 0.7)
	MeshKit.box(holder, Vector3(0.9, 0.04, 0.45), Vector3(0, 0.02, 0), wood)
	# küçük ahşap kulübe (sokak kedileri için)
	MeshKit.box(holder, Vector3(0.42, 0.32, 0.36), Vector3(0.22, 0.2, -0.02), wood)
	var roof := MeshKit.box(holder, Vector3(0.5, 0.03, 0.44), Vector3(0.22, 0.4, -0.02), MeshKit.mat(Color(0.3, 0.12, 0.1), 0.8))
	roof.rotation_degrees.z = 8
	MeshKit.cylinder(holder, 0.09, 0.005, Vector3(0.22, 0.2, 0.161), MeshKit.mat(Color(0.05, 0.04, 0.03), 0.9), 16).rotation_degrees.x = 90
	for i in 2:
		var bx := -0.25 + i * 0.22
		if ResourceLoader.exists(BOWL):
			var b := ProductDB.instance_fit("mama_kabi", 0.17)
			if b:
				b.position = Vector3(bx, 0.04, 0.05)
				holder.add_child(b)
		var fill := MeshKit.cylinder(holder, 0.055, 0.012, Vector3(bx, 0.07, 0.05),
			MeshKit.mat(Color(0.5, 0.3, 0.15) if i == 0 else Color(0.5, 0.75, 0.9), 0.6 if i == 0 else 0.05), 16)
		fill.visible = false
		_food_vis.append(fill)
	var plate := Label3D.new()
	plate.text = "SOKAK DOSTLARI\nmama · su"
	plate.font_size = 34
	plate.pixel_size = 0.0022
	plate.outline_size = 0
	plate.modulate = Color(0.98, 0.95, 0.85)
	plate.position = Vector3(0.22, 0.27, 0.165)
	plate.visible = false   # eşya üstü yazı yok (kullanıcı isteği)
	holder.add_child(plate)
	Interactable.create(holder, Vector3(0.9, 0.5, 0.5), Vector3(0, 0.25, 0),
		func(): return "Sokak dostları: bugün mama ve su konuldu ✓" if _station_full_day == Game.day else "Sokak dostlarına mama ve su koy (1 kedi maması)",
		func(_p): _fill_station(holder))


func _fill_station(holder: Node3D) -> void:
	if _station_full_day == Game.day:
		return
	var food := ""
	for pid in ["kedi_etli", "kedi_somonlu", "kedi_karidesli", "kedi_kuzulu", "kedi_konservesi"]:
		if int(Game.stock.get(pid, 0)) > 0:
			food = pid
			break
	if food == "":
		Game.notify.emit("Depoda kedi maması yok. AkvaPazar'dan sipariş et.", "warn")
		return
	Game.use_stock(food)
	_station_full_day = Game.day
	for f in _food_vis:
		(f as Node3D).visible = true
	Sfx.play3d("kopek_mama", holder.global_position + Vector3(0, 0.3, 0), -8.0)
	Game.change_reputation(1.5)
	Game.followers += 15
	Game.notify.emit("Sokak dostlarına mama koydun. Mahalle bunu sevdi: itibar ve takipçi arttı.", "good")
	# Biraz sonra bir sokak kedisi gelip yer
	get_tree().create_timer(6.0).timeout.connect(func(): _spawn_cat(holder))


func _spawn_cat(holder: Node3D) -> void:
	if not ResourceLoader.exists(CAT) or is_instance_valid(_cat):
		return
	_cat = Node3D.new()
	var m: Node3D = (load(CAT) as PackedScene).instantiate()
	AnimalLook.apply(m, CAT)
	m.scale = Vector3.ONE * 0.5
	_cat.add_child(m)
	holder.add_child(_cat)
	_cat.position = Vector3(-3.0, 0.0, 1.2)
	_cat_t = 0.0
	Sfx.play3d("kedi_miyav", holder.global_position, -12.0, 1.15)


func _process(delta: float) -> void:
	if not is_instance_valid(_cat):
		return
	_cat_t += delta
	var goal := Vector3(-0.12, 0.0, 0.32)
	var to := goal - _cat.position
	to.y = 0.0
	if to.length() > 0.05:
		_cat.position += to.normalized() * min(to.length(), delta * 0.45)
		_cat.rotation.y = atan2(-to.x, -to.z) + PI
		_cat.position.y = abs(sin(_cat_t * 14.0)) * 0.01
	else:
		# yemek yer: başını eğip kaldırır
		_cat.rotation.x = 0.12 + 0.08 * sin(_cat_t * 5.0)
