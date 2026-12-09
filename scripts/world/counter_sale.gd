extends Node3D
## Transaction visuals belong to this session until payment hands the bag to the customer.
enum Step { PICK, SCAN, BAG, PAY }
const BAG = preload("res://assets/models/props/alisveris_poseti.glb")

var counter: Node3D
var customer: Customer
var price: int
var items: Array[Dictionary] = []
var models: Array[Node3D] = []
var bag: Node3D
var camera: Camera3D
var step := Step.PICK
var index := 0
var total := 0
var token: Node3D
var receipt_display: Label3D
var tween: Tween
var busy := false
var handed_off := false
var held: Node3D
var base_aim := Basis.IDENTITY
var angles := Vector2.ZERO
var scan_armed := false


static func make_bag() -> Node3D:
	var bag_root := Node3D.new()
	var mesh: Node3D = BAG.instantiate()
	var box := MeshKit.model_aabb(mesh)
	var scale_factor := .33 / maxf(box.size.y, .001)
	mesh.scale *= scale_factor
	mesh.position -= Vector3(box.get_center().x, box.position.y, box.get_center().z) * scale_factor
	bag_root.add_child(mesh)
	return bag_root


func setup(register: Node3D, shopper: Customer, agreed_price: int) -> void:
	counter = register
	customer = shopper
	price = agreed_price
	bag = make_bag()
	add_child(bag)
	bag.position = Vector3(.57,.923,.07)
	for i in shopper.basket.size():
		var item: Dictionary = shopper.basket[i]
		items.append(item.duplicate())
		var model: Node3D
		if item.type == "fish":
			model = AnimalBag.new().setup(item.species)
		else:
			model = ProductDB.instance_fit(item.id, 0.18)
			if model == null:
				model = Node3D.new()
				MeshKit.box(model,Vector3(.085,.14,.075),Vector3.UP*.07,MeshKit.mat(Color.WHEAT))
		add_child(model)
		model.position = Vector3(-.58 + (.095 * (i%3-1)),.95+.07*floori(i/6.0),.04+.10*(floori(i/3.0)%2))
		models.append(model)
	for prop in shopper.carry.packages:
		prop.hide()
	camera = Camera3D.new()
	add_child(camera)
	camera.position = Vector3(0,1.85,-1.02)
	camera.fov = 68
	camera.look_at(counter.to_global(Vector3(0,1.15,.18)))
	camera.make_current()
	base_aim = camera.basis
	receipt_display = Label3D.new()
	add_child(receipt_display)
	receipt_display.position = Vector3(-.34,1.42,.16)
	receipt_display.rotation.y = PI
	receipt_display.pixel_size = .0016
	receipt_display.font_size = 24
	receipt_display.outline_size = 10
	receipt_display.modulate = Color("b8fbdd")
	_show_display("KASA  ·  0 ₺")


func item_name(i: int) -> String:
	var item := items[i]
	return FishDB.display_name(item.species) if item.type == "fish" else str(ProductDB.get_product(item.id).name)


func target() -> Vector3:
	match step:
		Step.PICK: return models[index].global_position + Vector3.UP*.09
		Step.SCAN: return to_global(Vector3(0,1.04,.02))
		Step.BAG: return bag.global_position + Vector3.UP*.19
		_: return token.global_position if is_instance_valid(token) else to_global(Vector3(-.87,1.04,-.28))


func advance() -> void:
	if busy or step == Step.PAY:
		return
	var model := models[index]
	match step:
		Step.PICK:
			step = Step.SCAN
			held = model
			scan_armed = false
		Step.SCAN:
			step = Step.BAG
			total += customer.item_value(items[index])
			Sfx.play("scan")
			_show_display("%s\n%d / %d ürün\n%d ₺" % [item_name(index),index+1,items.size(),total])
		Step.BAG:
			held = null
			index += 1
			step = Step.PAY if index >= items.size() else Step.PICK
			busy = true
			tween = create_tween()
			tween.tween_property(model,"position",bag.position+Vector3.UP*.31,.22)
			tween.tween_property(model,"position",bag.position+Vector3.UP*.04,.20)
			tween.parallel().tween_property(model,"scale",model.scale*.23,.20)
			tween.tween_callback(model.hide)
			tween.tween_callback(func():
				busy=false
				if step == Step.PAY:
					_show_payment())


func look_motion(relative: Vector2) -> void:
	angles.x = clampf(angles.x-relative.x*.003,-.62,.62)
	angles.y = clampf(angles.y-relative.y*.003,-.45,.40)
	camera.basis = Basis(Vector3.UP,angles.x)*base_aim*Basis(Vector3.RIGHT,angles.y)
	scan_armed = true


func _process(delta: float) -> void:
	if not is_instance_valid(held) or busy:
		return
	var ray := -camera.basis.z
	var desired := camera.position+ray*1.10
	if ray.y < -.1:
		var distance := clampf((1.06-camera.position.y)/ray.y,.64,1.56)
		desired = camera.position + ray*distance
	desired.x = clampf(desired.x,-1.04,1.04)
	desired.y = clampf(desired.y,1.045,1.38)
	desired.z = clampf(desired.z,-.62,.26)
	held.position = held.position.lerp(desired,1-exp(-delta*15))
	if step == Step.SCAN and scan_armed and held.position.distance_to(Vector3(0,1.06,.02)) < .15:
		advance()


func _show_display(message: String) -> void:
	receipt_display.text = message
	counter.set_sale_display(message)


## Türk lirası modelleri (assets/models/props/para/): müşteri tutarı banknot ve bozuk para olarak tezgâha bırakır
const MONEY_DIR := "res://assets/models/props/para/"
const BILLS := [[200, "Banknote_200TL"], [100, "Banknote_100TL"], [50, "Banknote_50TL"], [20, "Banknote_20TL"], [10, "Banknote_10TL"], [5, "Banknote_5TL"]]


func _show_payment() -> void:
	token = _money_stack(price)
	add_child(token)
	token.position = Vector3(-.82, .926, -.22)
	_show_display("NAKİT\n%d ₺" % price)


## Tutarı en büyük banknottan başlayarak böler; kalan 1-4 lira madeni para olur.
static func _money_stack(amount: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = amount
	var rem: int = amount
	var n := 0
	for b in BILLS:
		var path: String = MONEY_DIR + b[1] + ".glb"
		while rem >= int(b[0]) and n < 14 and ResourceLoader.exists(path):
			var bill: Node3D = (load(path) as PackedScene).instantiate()
			bill.position = Vector3(rng.randf_range(-.008, .008), .0006 + n * .0009, rng.randf_range(-.006, .006))
			bill.rotation.y = PI * 0.5 + rng.randf_range(-.18, .18)
			_double_sided(bill, NOTE_TEX % int(b[0]))
			root.add_child(bill)
			rem -= int(b[0])
			n += 1
	if n == 0 and rem >= 5:
		rem = 0   # model yoksa aşağıdaki yedek jetona düşer
	var coin_path: String = MONEY_DIR + "Coin_1TL.glb"
	var c := 0
	while rem > 0 and c < 6 and ResourceLoader.exists(coin_path):
		var coin: Node3D = (load(coin_path) as PackedScene).instantiate()
		coin.position = Vector3(.11 + (c % 3) * .03, .001 + (c / 3) * .002, -.04 + (c / 3) * .02)
		root.add_child(coin)
		rem -= 1
		c += 1
	if root.get_child_count() == 0:
		MeshKit.cylinder(root, .055, .012, Vector3(0, .018, 0), MeshKit.mat(Color(.82, .62, .30), .31, .58), 24)
	return root


## Canlı renkli banknot dokuları (tools/banknot.py): modeldeki soluk doku ışıkta beyaz görünüyordu
const NOTE_TEX := "res://assets/textures/para/banknot_%d.jpg"


## Banknot ince bir düzlem: iki yüzü de görünsün; yeni doku verilmişse onu kullanır
static func _double_sided(n: Node, tex_path: String = "") -> void:
	var tex: Texture2D = load(tex_path) if tex_path != "" and ResourceLoader.exists(tex_path) else null
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.get_surface_override_material_count():
			var mat := m.get_active_material(s)
			if mat is BaseMaterial3D:
				var d := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				d.cull_mode = BaseMaterial3D.CULL_DISABLED
				if tex:
					d.albedo_texture = tex
					d.albedo_color = Color.WHITE
					d.roughness = 0.75
					d.metallic_specular = 0.25
				m.set_surface_override_material(s, d)


func hand_off() -> void:
	bag.reparent(customer.carry,true)
	customer.carry.accept_counter_bag(bag)
	handed_off = true


func restore() -> void:
	if not handed_off and is_instance_valid(customer):
		for prop in customer.carry.packages:
			if is_instance_valid(prop):
				prop.show()
	if is_instance_valid(counter):
		counter.set_sale_display("MY LITTLE PETSHOP\nKasa hazır")
