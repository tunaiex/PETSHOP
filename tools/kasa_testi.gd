extends SceneTree
## Geliştirici testi: müşteriler alışveriş yapar, kasaya gelir; tezgâhtaki satış (Checkout)
## kasiyer tarafından okutulup tamamlanır. Satış sayısını ve POS adımlarını yazar.
##   godot --headless --path . -s res://tools/kasa_testi.gd

var _main: Node
var _game: Node
var _t := 0.0
var _seen := {}


func _initialize() -> void:
	_game = root.get_node("Game")
	_game.new_game()
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)


func _process(delta: float) -> bool:
	_t += delta
	if _t < 0.5:
		return false
	if not _seen.has("build"):
		_seen.build = true
		var g := _game
		g.money = 50000
		g.add_furniture("kasa", 5.6, 3.3, -90.0)
		var r: Dictionary = g.add_furniture("duvar_rafi_m", 1.95, -3.27, 0.0)
		g.add_furniture("reyon", 0.6, -0.2, 0.0)
		for pid in ProductDB.ids():
			g.add_stock(pid, 50)
		for f in g.furniture:
			if f.has("shelf"):
				for pid in ProductDB.ids():
					g.stock_shelf(int(f.uid), pid, 4)
		g.employees = {"kasiyer": true, "bakimci": false}
		g.furniture_changed.emit()
		g.open_shop()
		_main.sync_employees()
		g.time_scale = 3.0
		for n in 4:
			_main.spawn_customer(false)
	if _t > 2.0 and not _seen.has("emp"):
		_seen.emp = true
		_main.hud.close_panel()
		_main.sync_employees()
		print("ÇALIŞANLAR: ", _main.employees.keys(), " kasa=", _main.shop.counter != null)
	if is_instance_valid(_main.checkout) and not _seen.has(_main.checkout.get_instance_id()):
		_seen[_main.checkout.get_instance_id()] = true
		print("CHECKOUT başladı t=%.1f: " % _t, _main.checkout.items.size(), " ürün")
	if is_instance_valid(_main.checkout) and int(_t * 2) % 10 == 0 and not _seen.has("d%d" % int(_t)):
		_seen["d%d" % int(_t)] = true
		print("  t=%d step=%s scanned=%d auto=%s busy=%s" % [int(_t), _main.checkout.step, _main.checkout.scanned, _main.checkout.autoplay, _main.checkout.busy])
	if is_instance_valid(_main.checkout) and _main.checkout.step != "scan" and not _seen.has("pay"):
		_seen.pay = true
		print("ÖDEME: toplam=", _main.checkout.total, " verilen=", _main.checkout.paid, " kart=", _main.checkout.card)
	if _t > 150.0:
		print("SATIŞ SAYISI: ", _game.stats.sales, "  ciro: ", _game.stats.revenue)
		quit()
	return false
