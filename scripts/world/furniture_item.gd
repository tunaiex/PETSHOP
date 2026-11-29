class_name FurnitureItem
extends Node3D
## Kasa tezgâhı, saksı bitkileri ve paspas gibi genel eşyalar.

const PROPS := "res://assets/models/props/%s.glb"

var furniture_uid: int = 0
var type: String = ""
var main: Node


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
		"tank_masasi":
			_build_tank_table(info)
		"kamera":
			_build_camera()
		"paspas":
			MeshKit.box(self, Vector3(info.size.x, 0.012, info.size.y), Vector3(0, 0.006, 0), MeshKit.mat(Color(0.2, 0.22, 0.24), 0.95))
		_:
			var sm: Node3D = FurnitureDB.instance_model(type)
			if sm == null and info.has("product_model"):
				sm = ProductDB.instance_path(info.product_model, str(info.get("part", "")), float(info.get("model_h", 1.0)))
			if sm:
				add_child(sm)
			else:
				_build_plant(info)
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
		var it := Interactable.create(self, Vector3(info.size.x, 0.1, info.size.y), Vector3(0, 0.05, 0), get_prompt, interact)
		it.set_meta("interact", self)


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


func get_prompt() -> String:
	if type == "kasa":
		var wc: Customer = main.customer_at_register() if main else null
		if wc and wc.kind == "complainer":
			return "Kasa: Şikâyeti dinle"
		if wc:
			return "Müşteri kasada: tezgâhtaki ürünlere dokunarak okut"
		return "Kasa tezgâhı (bekleyen müşteri yok)"
	return FurnitureDB.item(type).name


func interact(player: Node) -> void:
	if type == "kasa" and main and main.customer_at_register():
		if main.customer_at_register().kind == "complainer":
			player.hud.open_register()
	else:
		player.hud.open_furniture(self)
