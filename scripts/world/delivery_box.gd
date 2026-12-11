class_name DeliveryBox
extends Node3D
## Kapıya gelen sipariş kolisi. Oyuncu alıp rafa dizer ya da depoya bırakır.

var data: Dictionary


func setup(d: Dictionary) -> void:
	data = d
	build_mesh(self, d)
	var body := StaticBody3D.new()
	body.collision_layer = 2  # yürümeyi engellemez, sadece bakış ışını görür
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.46, 0.35, 0.4)
	cs.shape = sh
	cs.position = Vector3(0, 0.17, 0)
	body.add_child(cs)
	body.set_meta("interact", self)
	add_child(body)


## Koli görünümü (yerdeki ve eldeki için ortak)
static func build_mesh(parent: Node3D, d: Dictionary) -> void:
	if d.has("species"):
		parent.add_child(AnimalBag.new().setup(str(d.species), int(d.get("n", 1))))
		return
	var c := Carton.new()
	parent.add_child(c)
	c.setup(str(d.get("pid", "")), int(d.get("n", 1)), bool(d.get("open", false)))
	if bool(d.get("open", false)):
		c.set_count(int(d.get("n", 1)))


func get_prompt() -> String:
	if data.has("species"):
		return "Kargo: %s ×%d (%s) — al" % [FishDB.display_name(data.species), int(data.n), "poşet" if AnimalBag.is_bag_species(data.species) else "taşıma kutusu"]
	var p: Dictionary = ProductDB.get_product(data.pid)
	return "%s: %s ×%d (al)" % ["Açık koli" if data.get("open", false) else "Koli", p.get("name", "?"), int(data.n)]


func interact(_player: Node) -> void:
	if data.has("species") and Game.pick_box(int(data.uid)):
		Game.notify.emit("Canlıları aldın. Uygun bir %s bakıp ETKİLEŞ: içine bırak." % FishDB.habitat_name(FishDB.habitat(data.species)), "info")
	elif Game.pick_box(int(data.uid)):
		Game.notify.emit("Koliyi aldın. Bir rafa bakıp ETKİLEŞ: rafa diz. Ya da DEPOYA KOY.", "info")
