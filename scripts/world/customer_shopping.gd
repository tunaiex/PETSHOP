extends Node3D
## Müşterinin market sepeti ve poşeti.
## Sepet sol elin avucuna (Rocketbox "Bip01 L Finger2" kemiği) asılı durur,
## raftan alınan ürün sağ elde sepete taşınır, kasada sepet tezgâha bırakılır,
## ödeme sonrası poşet tezgâhtan alınıp sağ elde taşınır.
## Zamanlamalar RocketboxAnim'deki tek seferlik animasyonlarla eşleşir.
const CRATE = preload("res://assets/models/props/kirmizi_sepet.glb")
const CartGrip := preload("res://scripts/world/cart_grip.gd")
var _cart_grip: SkeletonModifier3D
var cart_mode := false       ## çok alışveriş yapan müşteri arabayı önünde iter
var tote := false            ## dükkânda sepet standı yok: müşteri evden getirdiği bez çantayı kullanır
var parked := false          ## müşteri durdu (raf/akvaryum önü): araba yanına, rafa paralel çekilir
var _park_on := false
var _park_side := Vector3.RIGHT
var _grip_w := 0.0           ## ellerin sapa yapışma ağırlığı (yumuşak geçiş)
const HANDLE := 0.35        ## Sepet sapının tepesi ile dibi arası (kirmizi_sepet.glb)
const BAG_HANDLE := 0.33    ## Poşet sapının tepesi
## Sepet/poşet merkezinin vücut ekseninden en az uzaklığı (yarım genişlik + kalça), içine girmesin
const BASKET_CLEAR := 0.36
const BAG_CLEAR := 0.29
## Animasyon zamanları (sn): el hedefe bu anlarda varıyor
const REACH_AT := 0.30      ## al_*: el rafta
const REACH_BASKET := 1.10  ## al_*: el sepetin üstünde
const REACH_LEN := 1.70     ## al_* uzunluğu
const STAND_AT := 0.50      ## sepet_al: el stanttaki sepette
const DESK_AT := 0.90       ## sepet_birak: sepet tezgâhta, el bırakıyor
const BAG_AT := 0.75        ## poset_al: el tezgâhtaki poşette

var holder: Node3D
var skeleton: Skeleton3D
var left := -1
var right := -1
var crate: Node3D
var contents := Node3D.new()
var packages: Array[Node3D] = []
var ages: Array[float] = []
var heights: Array[float] = []
var desk := false
var paid := false
var paper: Node3D

var _crate_wait := 0.0      ## sepet bu kadar süre yerinde bekler, sonra ele geçer
var _crate_blend := 0.0     ## ele geçişte yumuşatma
var _desk_wait := 0.0
var _paper_wait := 0.0
var _paper_at := Vector3.ZERO


func bind_model(model: Node3D) -> void:
	if is_instance_valid(_cart_grip):
		_cart_grip.queue_free()
	_cart_grip = null
	skeleton = null
	if model == null:
		return
	var bones := model.find_children("*", "Skeleton3D", true, false)
	if bones.is_empty():
		return
	skeleton = bones[0]
	left = _grip_bone("L")
	right = _grip_bone("R")
	_cart_grip = CartGrip.new()
	_cart_grip.active = false
	_cart_grip.cart = crate if cart_mode else null
	skeleton.add_child(_cart_grip)


func set_cart_grip(enabled: bool, both_hands: bool, dt: float = 0.016) -> void:
	if not is_instance_valid(_cart_grip):
		return
	# Eller yalnızca araba önündeyken (iterken) sapta; park edince bırakır. Geçiş yumuşak.
	var want := enabled and cart_mode and is_instance_valid(crate) and crate.visible and _crate_wait <= 0.0 and not _park_on and not desk
	_grip_w = move_toward(_grip_w, 1.0 if want else 0.0, dt * 4.0)
	_cart_grip.influence = _grip_w
	_cart_grip.active = _grip_w > 0.01
	_cart_grip.use_right_hand = both_hands


func _grip_bone(side: String) -> int:
	var palm := skeleton.find_bone("Bip01 %s Finger2" % side)
	return palm if palm >= 0 else skeleton.find_bone("Bip01 %s Hand" % side)


func hand(index: int, fallback: Vector3) -> Vector3:
	if is_instance_valid(skeleton) and index >= 0:
		return skeleton.global_transform * skeleton.get_bone_global_pose(index).origin
	return holder.to_global(fallback)


## Sepeti 'at' noktasında oluşturur; el ona ulaşınca (delay sn sonra) eline alır.
func pickup(at: Vector3, delay: float = STAND_AT, cart: bool = false, own_bag: bool = false) -> void:
	if crate:
		return
	cart_mode = cart
	tote = own_bag and not cart
	if tote:
		crate = Node3D.new()
		build_tote(crate, _rng_tint())
		add_child(crate)
		crate.top_level = true
		crate.global_position = at
		crate.add_child(contents)
		_crate_wait = delay
		_crate_blend = 0.0
		return
	if cart:
		# Ölçekli modeli bir sarmalayıcıya koy: içindeki ürünler ölçekten etkilenmesin
		crate = Node3D.new()
		crate.add_child(Shop.make_cart_model())
		if is_instance_valid(_cart_grip):
			_cart_grip.cart = crate
		add_child(crate)
		crate.top_level = true
		crate.global_position = at
		crate.add_child(contents)
		contents.position = Vector3(0, .52, .12)
		_crate_wait = delay
		_crate_blend = 0.0
		return
	crate = CRATE.instantiate()
	add_child(crate)
	crate.top_level = true
	crate.global_position = at
	crate.add_child(contents)
	_crate_wait = delay
	_crate_blend = 0.0


var _tint := -1


func _rng_tint() -> int:
	if _tint < 0:
		_tint = randi() % TOTE_COLORS.size()
	return _tint


const TOTE_COLORS := [Color(0.86, 0.8, 0.68), Color(0.2, 0.32, 0.45), Color(0.55, 0.2, 0.18), Color(0.3, 0.42, 0.3), Color(0.12, 0.12, 0.13)]


## Bez alışveriş çantası (kanvas): ağzı açık, iki uzun sap. Yerel X boyunca uzun, taban y=0.
static func build_tote(parent: Node3D, tint: int) -> void:
	var col: Color = TOTE_COLORS[tint % TOTE_COLORS.size()]
	var cloth := MeshKit.mat(col, 0.95)
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var inner := MeshKit.mat(col.darkened(0.35), 0.97)
	var w := 0.36
	var h := 0.27
	var d := 0.11
	for side in [-1.0, 1.0]:
		var panel := MeshKit.box(parent, Vector3(w, h, 0.006), Vector3(0, h * 0.5, side * d * 0.5), cloth)
		panel.rotation_degrees.x = side * 2.5   # kumaş hafif açılır
		MeshKit.box(parent, Vector3(0.006, h * 0.96, d), Vector3(side * w * 0.5, h * 0.48, 0), cloth)
		# Saplar: iki kayış, üstte birleşir
		for x in [-0.085, 0.085]:
			var strap := MeshKit.box(parent, Vector3(0.025, 0.2, 0.004), Vector3(x * 0.72, h + 0.085, side * d * 0.42), cloth)
			strap.rotation_degrees.z = -signf(x) * 24.0
	MeshKit.box(parent, Vector3(w, 0.006, d), Vector3(0, 0.004, 0), inner)
	# Önde basit baskı (pati)
	var ink := MeshKit.mat(col.darkened(0.55) if col.get_luminance() > 0.4 else col.lightened(0.6), 0.9)
	MeshKit.cylinder(parent, 0.032, 0.002, Vector3(0, h * 0.45, d * 0.5 + 0.004), ink, 14).rotation_degrees.x = 90
	for i in 4:
		var a := deg_to_rad(-60.0 + i * 40.0)
		MeshKit.cylinder(parent, 0.012, 0.002, Vector3(sin(a) * 0.05, h * 0.45 + cos(a) * 0.05, d * 0.5 + 0.004), ink, 10).rotation_degrees.x = 90
	for c in parent.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Seçilen ürünler: her biri sırayla raftan sağ elle alınıp sepete konur.
## Balık poşetleri doğrudan sepete eklenir (balığı tezgâhta görevli poşetler).
func collect(items: Array) -> void:
	var groups := {}
	var reach := 0
	for item in items:
		if item.type == "fish":
			groups[item.species] = int(groups.get(item.species, 0)) + 1
		else:
			var obj := ProductDB.instance_fit(item.id, 0.2)
			if obj == null:
				obj = Node3D.new()
				MeshKit.box(obj, Vector3(.10,.16,.06),Vector3.UP*.08,MeshKit.mat(ProductDB.get_product(item.id).get("color",Color.WHEAT)))
			_add_package(obj, .12, -REACH_AT - REACH_LEN * reach)
			reach += 1
	for species in groups:
		var bag := AnimalBag.new().setup(species, groups[species])
		_add_package(bag, bag.height(), 10.0)


## Raftan alınacak ürün sayısı (müşteri bu kadar kez uzanır).
func reach_count(items: Array) -> int:
	return items.filter(func(i): return i.type != "fish").size()


func _add_package(obj: Node3D, grip: float, age: float) -> void:
	contents.add_child(obj)
	obj.top_level = true
	obj.visible = false
	packages.append(obj)
	heights.append(grip)
	ages.append(age)


## Kasaya varınca: sepet elde kalır, bırakma animasyonuyla tezgâha iner.
func put_on_desk() -> void:
	if desk:
		return
	desk = true
	_desk_wait = DESK_AT


func _desk_point(counter: Node3D) -> Vector3:
	return counter.to_global(Vector3(-.58,.923,.02))


func tick(dt: float, counter: Node3D, return_point: Vector3 = Vector3.INF) -> void:
	if not crate:
		return
	var in_hand := hand(left, Vector3(-.32,1,-.1)) - Vector3.UP * HANDLE
	var target := in_hand
	var turn := holder.global_rotation.y + PI * .5
	var snap := true
	if not crate.visible:
		_tick_paper(dt)
		return
	if cart_mode:
		_tick_cart(dt, return_point)
		_tick_packages(dt)
		_tick_paper(dt)
		return
	if _crate_wait > 0.0:
		_crate_wait -= dt
		target = crate.global_position
		turn = crate.rotation.y
		snap = false
	elif desk and is_instance_valid(counter):
		if _desk_wait > 0.0:
			_desk_wait -= dt
		else:
			target = _desk_point(counter)
			turn = counter.global_rotation.y
			snap = false
	if return_point != Vector3.INF:
		target = return_point
		snap = false
	target.y = maxf(target.y, holder.global_position.y)  # yere gömülmesin (çömelirken)
	if snap:
		target = _clear_of_body(target, BASKET_CLEAR)
	if snap:
		# Elde: kısa bir geçişten sonra ele tam yapışır (yürürken geride kalmasın)
		_crate_blend = minf(1.0, _crate_blend + dt * 5.0)
		crate.global_position = crate.global_position.lerp(target, _crate_blend)
	else:
		_crate_blend = 0.0
		crate.global_position = crate.global_position.lerp(target, 1.0 - exp(-dt * 10))
	crate.rotation.y = lerp_angle(crate.rotation.y, turn, 1.0 - exp(-dt * 12))
	_tick_packages(dt)
	_tick_paper(dt)


## Araba: müşterinin önünde, sapı müşteriye dönük, yerde yuvarlanır. Kasada ve beklerken yerinde kalır.
func _tick_cart(dt: float, return_point: Vector3) -> void:
	if _crate_wait > 0.0:
		_crate_wait -= dt
		return
	if desk:
		return
	var f := -holder.global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.01:
		return
	f = f.normalized()
	var target := return_point if return_point != Vector3.INF else holder.global_position + f * 0.89
	var yaw := atan2(f.x, f.z)
	if return_point == Vector3.INF and parked:
		# Durunca araba rafın içine girmesin: müşterinin yanına, baktığı yöne dik (rafa paralel)
		if not _park_on:
			_park_on = true
			var side := holder.global_transform.basis.x
			side.y = 0.0
			side = side.normalized()
			if _blocked(holder.global_position, side, 1.5):
				side = -side
			_park_side = side
		target = holder.global_position + _park_side * 0.92 - f * 0.12
		yaw = atan2(_park_side.x, _park_side.z)
	else:
		_park_on = false
	target.y = holder.global_position.y
	crate.global_position = crate.global_position.lerp(target, 1.0 - exp(-dt * 8.0))
	crate.rotation.y = lerp_angle(crate.rotation.y, yaw, 1.0 - exp(-dt * 8.0))


## Müşterinin yanında (arabanın gideceği tarafta) duvar/raf var mı (diz hizasında ışın)
func _blocked(from: Vector3, dir: Vector3, dist: float) -> bool:
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	if space == null:
		return false
	var o := from + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(o, o + dir * dist)
	var ex: Array[RID] = []
	for c in crate.find_children("*", "CollisionObject3D", true, false):
		ex.append((c as CollisionObject3D).get_rid())
	for c in holder.find_children("*", "CollisionObject3D", true, false):
		ex.append((c as CollisionObject3D).get_rid())
	if holder is CollisionObject3D:
		ex.append((holder as CollisionObject3D).get_rid())
	q.exclude = ex
	return not space.intersect_ray(q).is_empty()


func _tick_packages(dt: float) -> void:
	for i in packages.size():
		var obj := packages[i]
		if not obj.top_level:
			continue
		ages[i] += dt
		if ages[i] < 0:
			continue
		obj.visible = true
		var slot := Vector3((i%3-1)*.102, .018+floori(i/6.0)*.08, (floori(i/3.0)%2-.5)*.10)
		var into := contents.to_global(slot)
		var wrist := hand(right, Vector3(.30,1,-.15)) - Vector3.UP * heights[i]
		# 0..REACH_BASKET-REACH_AT: sağ elde; sonra sepete iner
		var held := REACH_BASKET - REACH_AT
		var blend := smoothstep(held, held + .25, ages[i])
		obj.global_position = wrist.lerp(into, blend)
		if blend >= 1:
			obj.top_level = false
			obj.position = slot


func _tick_paper(dt: float) -> void:
	if not paper:
		return
	if _paper_wait > 0.0:
		_paper_wait -= dt
		paper.global_position = _paper_at
		return
	paper.global_position = _clear_of_body(hand(right, Vector3(.30,1,-.15)) - Vector3.UP * BAG_HANDLE, BAG_CLEAR)
	# Poşetin dar yüzü vücuda dönük (yürüme yönünde uzun)
	paper.global_rotation.y = holder.global_rotation.y + PI * .5


## Elde taşınan sepet/poşet müşterinin vücuduna girmesin: yanlara doğru en az 'clear' uzakta tut.
func _clear_of_body(p: Vector3, clear: float) -> Vector3:
	var side := holder.global_transform.basis.x.normalized()
	var lateral := (p - holder.global_position).dot(side)
	if absf(lateral) < clear:
		var dir := signf(lateral) if absf(lateral) > 0.001 else -1.0
		p += side * (dir * clear - lateral)
	return p


func empty_unpaid() -> void:
	for obj in packages:
		obj.queue_free()
	packages.clear()
	ages.clear()
	heights.clear()


## Ödeme sonrası: ürünler kraft poşete girer, poşet tezgâhta durur,
## müşteri uzanınca (poset_al) sağ eline geçer. Sepet tezgâhta kalır.
func pack_to_go(counter: Node3D = null) -> void:
	if packages.is_empty() or paper:
		return
	paper = Node3D.new()
	add_child(paper)
	paper.top_level = true
	if tote:
		# Kendi bez çantası: ürünler yine ona girer, tezgâhtan geri alır
		build_tote(paper, _rng_tint())
		contents.reparent(paper, false)
		contents.position = Vector3.ZERO
		contents.rotation = Vector3.ZERO
		_paper_at = crate.global_position if is_instance_valid(crate) else hand(right, Vector3(.3,1,-.15)) - Vector3.UP * BAG_HANDLE
		paper.global_position = _paper_at
		paper.global_rotation.y = crate.global_rotation.y if is_instance_valid(crate) else 0.0
		_paper_wait = BAG_AT
		return
	var kraft := MeshKit.mat(Color(.61,.43,.24),.93)
	for side in [-1,1]:
		MeshKit.box(paper,Vector3(.34,.20,.008),Vector3(0,.10,side*.10),kraft)
		MeshKit.box(paper,Vector3(.008,.20,.20),Vector3(side*.166,.10,0),kraft)
		for x in [-.06,.06]:
			MeshKit.box(paper,Vector3(.009,.13,.009),Vector3(x,.265,side*.082),kraft)
		MeshKit.box(paper,Vector3(.13,.009,.009),Vector3(0,.33,side*.082),kraft)
	contents.reparent(paper,false)
	contents.position = Vector3.ZERO
	contents.rotation = Vector3.ZERO
	_paper_at = counter.to_global(Vector3(.57,.923,.07)) if is_instance_valid(counter) else hand(right, Vector3(.3,1,-.15)) - Vector3.UP * BAG_HANDLE
	paper.global_position = _paper_at
	if is_instance_valid(counter):
		paper.global_rotation.y = counter.global_rotation.y
	_paper_wait = BAG_AT


func accept_counter_bag(bag: Node3D) -> void:
	paper = bag
	paper.top_level = true
	_paper_at = bag.global_position
	_paper_wait = BAG_AT


func return_basket(at: Vector3) -> void:
	if crate:
		crate.global_position = at
		crate.hide()
		desk = false


func _exit_tree() -> void:
	if not is_instance_valid(crate) and is_instance_valid(contents) and not contents.get_parent():
		contents.free()
