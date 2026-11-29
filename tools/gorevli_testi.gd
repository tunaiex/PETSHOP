extends SceneTree
## Geliştirici testi: dükkân görevlisi kolileri taşır, rafları doldurur, bölmedekileri besler,
## biten ürünü sipariş eder.   godot --headless --path . -s res://tools/gorevli_testi.gd

var _main: Node
var _game: Node
var _t := 0.0
var _done := false


func _initialize() -> void:
	_game = root.get_node("Game")
	_game.new_game()
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_game.notify.connect(func(m, _k): if str(m).begins_with("Görevli"): print("  > ", m))


func _process(delta: float) -> bool:
	_t += delta
	if _t > 1.0 and not _done:
		_done = true
		_main.hud.close_panel()
		var g := _game
		g.money = 50000
		g.add_furniture("duvar_rafi_m", 1.95, -3.27, 0.0)
		g.add_stock("kedi_etli", 2)
		g.add_delivery("kopek_etli", 12)
		g.order_kennel_pet(0, "labrador")
		g.order_kennel_pet(1, "munchkin")
		g.employees = {"kasiyer": false, "bakimci": true}
		g.furniture_changed.emit()
		_main.sync_employees()
		g.time_scale = 3.0
	if _t > 90.0:
		var sh := 0
		for f in _game.furniture:
			if f.has("shelf"):
				sh += _game.shelf_total(f)
		print("SONUÇ: kapıda koli=", _game.boxes.size(), " rafta=", sh, " bölme bakımı=", _game.kennels[0].get("care", 0), " harcanan=", _game.staff_spent)
		quit()
	return false
