extends SceneTree
## Geliştirici testi: akşam arabayla eve git, yatakta uyu, sabah dükkâna dön.
##   godot --headless --path . -s res://tools/ev_dongusu_testi.gd

var _main: Node
var _game: Node
var _ev: Node
var _t := 0.0
var _step := 0


func _initialize() -> void:
	_game = root.get_node("Game")
	_game.new_game()
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(delta: float) -> bool:
	_t += delta
	match _step:
		0:
			if _t > 1.0:
				for c in _main.get_children():
					if c.get("home") != null:
						_ev = c
				_game.money = 99999
				_game.order_kennel_pet(0, "labrador")
				_game.order_kennel_pet(2, "munchkin")
				print("VET: ", _game.call_vet())
				_main.shop.kennels.spawn_vet()
				_game.set_phase("report")
				_ev.depart()
				_step = 1
				_t = 0.0
		1:
			if _t > 8.0:
				print("EVDE: ", _ev.at_home, " oyuncu x=", _main.player.global_position.x)
				_ev.sleep()
				_step = 2
				_t = 0.0
		2:
			if _t > 20.0:
				print("GÜN: ", _game.day, " faz=", _game.phase, " evde=", _ev.at_home, " oyuncu=", _main.player.global_position, " kilit=", not _main.player.is_physics_processing())
				quit()
	return false
