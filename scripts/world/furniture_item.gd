class_name FurnitureItem
extends Node3D
## Kasa tezgâhı, saksı bitkileri ve paspas gibi genel eşyalar.

const PROPS := "res://assets/models/props/%s.glb"

var furniture_uid: int = 0
var type: String = ""
var main: Node
var _cart_model: Node3D
var _cart_reserved := false
var player_pushing := false
var _cash_drawer: Node3D
var _drawer_closed: Vector3
var _drawer_open := false
var _drawer_tween: Tween


func setup(uid: int, t: String, m: Node) -> void:
	furniture_uid = uid
	type = t
	main = m
	var info: Dictionary = FurnitureDB.item(type)
	match type:
		"kasa":
			_build_counter()
		"jenerator":
			_build_generator()
		"temizlik_arabasi", "dokme_mama", "foto_kosesi":
			var pm := _prop("temizlik_seti" if type == "temizlik_arabasi" else type)
			if pm:
				add_child(pm)
		"tank_masasi":
			_build_tank_table(info)
		"kamera":
			_build_camera()
		"market_arabasi":
			_cart_model = Shop.make_cart_model()
			add_child(_cart_model)
		"paspas":
			MeshKit.box(self, Vector3(info.size.x, 0.012, info.size.y), Vector3(0, 0.006, 0), MeshKit.mat(Color(0.2, 0.22, 0.24), 0.95))
		_:
			if info.get("wall_sign", false):
				_build_wall_sign(info)
			else:
				_build_model(info)
	if not info.get("walkable", false):
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(info.size.x, info.height, info.size.y)
		cs.shape = shape
		cs.position = Vector3(0, info.height * 0.5, 0)
		body.add_child(cs)
		body.set_meta("interact", self)
		add_child(body)
	else:
		# Üzerinden yürünebilir: sadece etkileşim için ince bir alan (2. katman, yolu kapatmaz)
		var it := Interactable.create(self, Vector3(info.size.x, info.height, info.size.y), Vector3(0, info.height * 0.5, 0), get_prompt, interact)
		it.set_meta("interact", self)


func _build_model(info: Dictionary) -> void:
	var sm := FurnitureDB.instance_model(type)
	if sm == null and info.has("glb") and ResourceLoader.exists(str(info.glb)):
		sm = (load(str(info.glb)) as PackedScene).instantiate()
	if sm == null and info.has("product_model"):
		sm = ProductDB.instance_path(info.product_model, str(info.get("part", "")), float(info.get("model_h", 1.0)))
	if sm:
		add_child(sm)
	else:
		_build_plant(info)


func _build_wall_sign(info: Dictionary) -> void:
	var w: float = info.size.x
	var gold := MeshKit.mat(Color(0.82, 0.68, 0.38), 0.35, 1.0)
	var panel := MeshKit.mat(Color(0.16, 0.27, 0.21), 0.55)
	MeshKit.box(self, Vector3(w, 0.36, 0.025), Vector3(0, 0.18, 0.012), gold)
	MeshKit.box(self, Vector3(w - 0.04, 0.32, 0.03), Vector3(0, 0.18, 0.018), panel)
	var label := Label3D.new()
	label.text = info.name
	label.font_size = 64
	label.pixel_size = 0.00265
	label.outline_size = 0
	label.modulate = Color(0.95, 0.9, 0.76)
	label.position = Vector3(0, 0.18, 0.036)
	label.double_sided = false
	add_child(label)


func cart_available() -> bool:
	return type == "market_arabasi" and not _cart_reserved and not player_pushing and visible and not is_queued_for_deletion()


func set_cart_reserved(reserved: bool) -> void:
	_cart_reserved = reserved
	if not reserved:
		show_parked_cart(true)


func show_parked_cart(shown: bool) -> void:
	if is_instance_valid(_cart_model):
		_cart_model.visible = shown


func cart_body() -> StaticBody3D:
	for child in get_children():
		if child is StaticBody3D:
			return child
	return null


func _build_tank_table(info: Dictionary) -> void:
	var wood := MeshKit.mat(Color("826446"), 0.74)
	var steel := MeshKit.mat(Color("2e3840"), 0.42, 0.62)
	MeshKit.box(self, Vector3(info.size.x, 0.075, info.size.y), Vector3(0, info.height - 0.0375, 0), wood)
	for x in [-0.77, 0.77]:
		for z in [-0.52, 0.52]:
			MeshKit.box(self, Vector3(0.07, 0.62, 0.07), Vector3(x, 0.31, z), steel)
	for z in [-0.52, 0.52]:
		MeshKit.box(self, Vector3(1.54, 0.075, 0.05), Vector3(0, 0.58, z), steel)


func _prop(id: String) -> Node3D:
	var path := PROPS % id
	if not ResourceLoader.exists(path):
		return null
	return (load(path) as PackedScene).instantiate()


## Kasa üstü cihazlar (tezgâha göre yerel konum, Y dönüşü) — mağaza paketinin yerleşiminden
var _sale_display: Label3D
var pos: PosScreen        ## yazar kasa ekranı (okutulan ürünler, toplam, para üstü)


func _build_counter() -> void:
	var model: Node3D = preload("res://assets/models/props/checkout_aegean.glb").instantiate()
	add_child(model)
	_cash_drawer = model.find_child("CashDrawer", true, false) as Node3D
	if _cash_drawer:
		_drawer_closed = _cash_drawer.position
	var rack := model.find_child("BagRack",true,false) as Node3D
	if rack:
		rack.position.x += 1.16
	# Yazar kasa ekranı: monitörün ekran yüzeyine canlı POS görüntüsü
	pos = PosScreen.new()
	add_child(pos)
	var scr := model.find_child("PC_Screen", true, false) as MeshInstance3D
	if scr:
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.albedo_texture = pos.get_texture()
		scr.material_override = sm
	Interactable.create(self,Vector3(.50,.36,.40),Vector3(1.3,1.10,-.67),
		func(): return "Laptop · AkvaPazar",
		func(player): player.hud.open_laptop_market())


func set_cash_drawer(open: bool) -> void:
	if not is_instance_valid(_cash_drawer) or open == _drawer_open:
		return
	_drawer_open = open
	if _drawer_tween and _drawer_tween.is_valid():
		_drawer_tween.kill()
	# The register owns the tween so it survives the sale being freed.
	_drawer_tween = create_tween()
	var target := _drawer_closed + (Vector3(0, 0, -0.2) if open else Vector3.ZERO)
	_drawer_tween.tween_property(_cash_drawer, "position", target, 0.22).set_trans(Tween.TRANS_SINE)


func cash_drawer_target() -> Vector3:
	if not is_instance_valid(_cash_drawer):
		return Vector3(-1.31, 1.0, -0.52)
	var open_offset := _cash_drawer.get_parent_node_3d().global_basis * Vector3(0, 0, -0.20)
	var closed := _cash_drawer.get_parent_node_3d().to_global(_drawer_closed)
	return to_local(closed + open_offset + Vector3.UP * 0.025)


func set_sale_display(message: String) -> void:
	if _sale_display:
		_sale_display.text = message
	elif pos:
		pos.message(message.replace("\n", "  "))


func _build_generator() -> void:
	var yellow := MeshKit.mat(Color(0.95, 0.75, 0.1), 0.45)
	var dark := MeshKit.mat(Color(0.12, 0.12, 0.13), 0.4)
	MeshKit.box(self, Vector3(0.9, 0.55, 0.5), Vector3(0, 0.38, 0), yellow)
	for x in [-0.4, 0.4]:
		for z in [-0.2, 0.2]:
			MeshKit.box(self, Vector3(0.05, 0.12, 0.05), Vector3(x, 0.06, z), dark)
	MeshKit.box(self, Vector3(0.6, 0.06, 0.06), Vector3(0, 0.7, 0.2), dark)
	MeshKit.box(self, Vector3(0.6, 0.06, 0.06), Vector3(0, 0.7, -0.2), dark)
	MeshKit.cylinder(self, 0.05, 0.25, Vector3(0.35, 0.75, 0), dark, 10)
	var panel := StandardMaterial3D.new()
	panel.albedo_color = Color(0.1, 0.3, 0.1)
	panel.emission_enabled = true
	panel.emission = Color(0.2, 1.0, 0.3)
	MeshKit.box(self, Vector3(0.15, 0.08, 0.01), Vector3(-0.2, 0.45, 0.255), panel)


func _build_camera() -> void:
	var grey := MeshKit.mat(Color(0.85, 0.85, 0.87), 0.35)
	var dark := MeshKit.mat(Color(0.1, 0.1, 0.11), 0.3)
	MeshKit.cylinder(self, 0.04, 2.3, Vector3(0, 1.15, 0), grey, 10)
	MeshKit.cylinder(self, 0.16, 0.03, Vector3(0, 0.015, 0), grey, 16)
	var head := MeshKit.box(self, Vector3(0.12, 0.1, 0.24), Vector3(0, 2.3, 0.08), grey)
	head.rotation_degrees.x = 15
	MeshKit.cylinder(self, 0.035, 0.02, Vector3(0, 2.27, 0.21), dark, 12).rotation_degrees.x = 90
	var led := StandardMaterial3D.new()
	led.emission_enabled = true
	led.emission = Color(1, 0.1, 0.1)
	led.albedo_color = Color(1, 0.1, 0.1)
	MeshKit.box(self, Vector3(0.015, 0.015, 0.01), Vector3(0.04, 2.33, 0.2), led)


func _build_plant(info: Dictionary) -> void:
	var pot := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.16
	cm.height = 0.45
	pot.mesh = cm
	pot.position = Vector3(0, 0.225, 0)
	pot.material_override = MeshKit.mat(Color(0.85, 0.83, 0.8), 0.6)
	add_child(pot)
	var model := _prop(info.get("model", ""))
	if model:
		var box := AABB()
		var first := true
		for c in model.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (c as MeshInstance3D).transform * (c as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
		var k: float = float(info.get("plant_size", 0.7)) / max(box.size.x, box.size.z)
		model.scale = Vector3.ONE * k
		model.position = Vector3(-box.get_center().x * k, 0.43 - box.position.y * k, -box.get_center().z * k)
		add_child(model)


## Kasada sırası gelen müşterinin durduğu yer (yazar kasanın önü)
func register_point() -> Vector3:
	return to_global(Vector3(0, 0, 0.91))


## Müşterinin kasada baktığı nokta
func register_face() -> Vector3:
	return to_global(Vector3(0, 0, 0))


## Kasiyerin durduğu yer (tezgâhın arkası)
func cashier_point() -> Vector3:
	return to_global(Vector3(0, 0, -0.85))


## Sıradaki i. müşterinin yeri: tezgâh boyunca bir çizgi
func queue_point(i: int) -> Vector3:
	# Aralık geniş: sepetler (sol elde) önceki müşteriye değmesin
	return to_global(Vector3(0.45 - 0.95 * (i + 1), 0, 0.85 + 0.12 * (i % 2)))


# ------------------------------------------------------------------ Radyo
## Kanal mobilya kaydında (entry.channel) tutulur: kayıtla saklanır, co-op'ta arkadaşa da gider.
const RADIO := ["", "res://assets/sesler/radyo/kanal1_akustik.ogg", "res://assets/sesler/radyo/kanal2_lofi.ogg"]
const RADIO_NAMES := ["Kapalı", "Kanal 1 · Akustik", "Kanal 2 · Lo-fi"]
var _radio: AudioStreamPlayer3D
var _radio_ch := -1
var _radio_t := 0.0


func _radio_entry() -> Dictionary:
	return Game.furniture_by_uid(furniture_uid)


func _radio_tick(delta: float) -> void:
	_radio_t -= delta
	if _radio_t > 0.0:
		return
	_radio_t = 0.5
	var ch: int = int(_radio_entry().get("channel", 0)) % RADIO.size()
	if ch == _radio_ch:
		return
	_radio_ch = ch
	if _radio == null:
		_radio = AudioStreamPlayer3D.new()
		_radio.bus = "Muzik"
		_radio.unit_size = 3.0
		_radio.max_distance = 18.0
		_radio.volume_db = -6.0
		_radio.position = Vector3(0, 0.15, 0.05)
		add_child(_radio)
	if ch == 0 or not ResourceLoader.exists(RADIO[ch]):
		_radio.stop()
		return
	var st: AudioStream = load(RADIO[ch])
	if st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	_radio.stream = st
	_radio.play()


func radio_next() -> void:
	var e := _radio_entry()
	if e.is_empty():
		return
	e.channel = (int(e.get("channel", 0)) + 1) % RADIO.size()
	_radio_t = 0.0
	Sfx.play("click", -10.0)


# ------------------------------------------------------------------ Bakım masası
var groom_client: Node = null      ## masada bekleyen bakım müşterisi
var _groom_dog: Node3D
const GROOM_DOGS := {"altin": "kopek_melez", "kara": "kopek_doberman", "pamuk": "kopek_chihuahua"}


## Müşterinin masanın önünde duracağı yer (müşteri tarafı +Z)
func groom_point() -> Vector3:
	return to_global(Vector3(0.0, 0, 0.75))


func groom_free() -> bool:
	return type == "bakim_masasi" and not is_instance_valid(groom_client)


## Müşterinin köpeği masanın tablasına çıkar (bekleme animasyonuyla)
func show_groom_dog(key: String) -> void:
	hide_groom_dog()
	var path := "res://assets/models/animals/%s.glb" % GROOM_DOGS.get(key, "kopek_melez")
	if not ResourceLoader.exists(path):
		return
	var m: Node3D = (load(path) as PackedScene).instantiate()
	var box := MeshKit.model_aabb(m)
	var k: float = 0.42 / maxf(box.size.y, 0.01)
	m.scale = Vector3.ONE * k
	m.position = Vector3(-box.get_center().x * k, 0.812 - box.position.y * k, -box.get_center().z * k)
	m.rotation.y = PI * 0.5
	_groom_dog = Node3D.new()
	_groom_dog.add_child(m)
	add_child(_groom_dog)
	for ap in m.find_children("*", "AnimationPlayer", true, false):
		var names: PackedStringArray = (ap as AnimationPlayer).get_animation_list()
		var pick := ""
		for nm in names:
			if "idle" in nm.to_lower() or "sit" in nm.to_lower():
				pick = nm
				break
		if pick == "" and names.size() > 0:
			pick = names[0]
		if pick != "":
			var an: Animation = (ap as AnimationPlayer).get_animation(pick)
			an.loop_mode = Animation.LOOP_LINEAR
			(ap as AnimationPlayer).play(pick)
		break


func hide_groom_dog() -> void:
	if is_instance_valid(_groom_dog):
		_groom_dog.queue_free()
	_groom_dog = null


func _process(delta: float) -> void:
	if type == "radyo":
		_radio_tick(delta)


func get_prompt() -> String:
	if type == "radyo":
		return "Radyo: %s · kanalı değiştir" % RADIO_NAMES[int(_radio_entry().get("channel", 0)) % RADIO.size()]
	if type == "bakim_masasi" and Net.is_client():
		if Net.remote_groom.has(furniture_uid):
			return "Tırnak kes (%s bekliyor)" % String(TirnakOyunu.DOGS[Net.remote_groom[furniture_uid]].ad).get_slice(" (", 0)
		return "Bakım masası: randevu bekleniyor"
	if type == "bakim_masasi":
		if is_instance_valid(groom_client) and groom_client.groom_ready():
			return "Tırnak kes (%s bekliyor)" % String(TirnakOyunu.DOGS[groom_client.groom_dog].ad).get_slice(" (", 0)
		return "Bakım masası: randevu bekleniyor"
	if type == "market_arabasi" and not cart_available():
		return "Market arabası kullanımda"
	if type == "kasa" and Net.is_client():
		if not Net.remote_complaint.is_empty():
			return "Kasa: Şikâyeti dinle"
		return "Kasa: müşteriye sat" if Net.remote_register else "Kasa tezgâhı (bekleyen müşteri yok)"
	if type == "kasa":
		var wc: Customer = main.customer_at_register() if main else null
		if wc and wc.kind == "complainer":
			return "Kasa: Şikâyeti dinle"
		if wc:
			return "Müşteri kasada: tezgâhtaki ürünlere dokunarak okut"
		return "Kasa tezgâhı (bekleyen müşteri yok)"
	return FurnitureDB.item(type).name


func interact(player: Node) -> void:
	if type == "radyo":
		radio_next()
		player.hud.toast("Radyo: %s" % RADIO_NAMES[int(_radio_entry().get("channel", 0)) % RADIO.size()], "info")
		return
	if type == "market_arabasi" and not cart_available():
		return
	if Net.is_client() and type == "kasa":
		if not Net.remote_complaint.is_empty():
			player.hud.open_remote_complaint(Net.remote_complaint)
			return
		if Net.remote_register:
			Net.request("sell", {})
			player.hud.toast("Satış yapıldı (ev sahibinin kasası)", "good")
		return
	if Net.is_client() and type == "bakim_masasi":
		if Net.remote_groom.has(furniture_uid):
			var uid: int = furniture_uid
			player.hud.open_grooming(Net.remote_groom[uid], func(r: Dictionary): Net.request("groom", {"uid": uid, "result": r}))
		return
	if type == "bakim_masasi":
		if is_instance_valid(groom_client) and groom_client.groom_ready():
			var c: Node = groom_client
			player.hud.open_grooming(c.groom_dog, func(r: Dictionary): c.groom_finished(r))
			return
	if type == "kasa" and main and main.customer_at_register():
		if main.customer_at_register().kind == "complainer":
			player.hud.open_register()
	else:
		player.hud.open_furniture(self)
