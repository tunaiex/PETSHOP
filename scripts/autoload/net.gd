extends Node
## Co-op (2-4 kişi, aynı dükkân). Ev sahibi (host) her şeyin sahibidir: müşterileri, zamanı, parayı,
## stoğu ve tankları o yürütür. Arkadaş (client) bağlanınca:
##   1) host ona dükkânın tam kaydını gönderir (Game.to_dict) -> client oyunu bu kayıtla açar
##   2) host saniyede 2 kez durum (saat, para, stok, tank değerleri) ve mobilya/tank yapısı
##      değişirse tam kaydı gönderir
##   3) saniyede 10 kez oyuncu, müşteri ve çalışan konumlarını gönderir; client bunları kukla
##      (puppet) olarak gösterir. Client kendi simülasyonunu çalıştırmaz.
##   4) client tank besleme/su değişimi gibi işleri "istek" olarak host'a yollar; host doğrular, uygular.
## Kullanılan Godot sayfası:
##   https://docs.godotengine.org/en/stable/tutorials/networking/high_level_multiplayer.html

signal status_changed(text: String)

const PORT := 7777
const MAX_FRIENDS := 3
const GAME_SCENE := "res://scenes/main.tscn"
const TITLE_SCENE := "res://scenes/baslangic.tscn"
const PUPPET_HZ := 10.0
const STATE_HZ := 2.0

var role := ""                 ## "", "host", "client"
var my_name := "Oyuncu"
var names := {}                ## peer id -> ad
var _players := {}             ## peer id -> [konum, yön] (host'ta toplanır)
var _puppet_t := 0.0
var _state_t := 0.0
var _struct_sig := ""
var _pending_snapshot: Dictionary = {}


func is_online() -> bool:
	return role != ""


func is_host() -> bool:
	return role == "host"


func is_client() -> bool:
	return role == "client"


# ------------------------------------------------------------------ bağlantı
func host(port: int = PORT) -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_FRIENDS)
	if err != OK:
		return "Dükkân açılamadı: %s" % error_string(err)
	multiplayer.multiplayer_peer = peer
	role = "host"
	names = {1: my_name}
	_connect_signals()
	print("net: host açıldı, port ", port)
	status_changed.emit("Dükkân arkadaşlara açık. Adres: %s" % ", ".join(local_addresses()))
	return ""


func join(address: String, port: int = PORT) -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address.strip_edges(), port)
	if err != OK:
		return "Bağlanılamadı: %s" % error_string(err)
	multiplayer.multiplayer_peer = peer
	role = "client"
	_connect_signals()
	print("net: bağlanılıyor ", address)
	status_changed.emit("Bağlanılıyor: %s ..." % address)
	return ""


func leave() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = ""
	names = {}
	_players = {}
	_struct_sig = ""
	_clear_puppets()


func local_addresses() -> Array:
	var out: Array = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254"):
			out.append(a)
	return out if not out.is_empty() else ["127.0.0.1"]


func _connect_signals() -> void:
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(_on_failed)
		multiplayer.server_disconnected.connect(_on_server_lost)


func _on_peer_connected(id: int) -> void:
	print("net: peer_connected ", id)
	_long_timeout(id)
	if is_host():
		_receive_snapshot.rpc_id(id, Game.to_dict(), _extra())
		_struct_sig = ""


func _on_peer_disconnected(id: int) -> void:
	print("net: peer_disconnected ", id)
	var nm: String = str(names.get(id, "Arkadaşın"))
	names.erase(id)
	_players.erase(id)
	var p := get_node_or_null("Kuklalar/oyuncu_%d" % id)
	if p:
		p.queue_free()
	Game.notify.emit("%s dükkândan ayrıldı." % nm, "info")


func _on_connected() -> void:
	print("net: connected_to_server")
	_long_timeout(1)
	_hello.rpc_id(1, my_name)


## Dükkân sahnesi yüklenirken oyun birkaç saniye (zayıf telefonda daha uzun) donabilir; bu sırada
## bağlantı düşmesin diye zaman aşımını uzat (en fazla 90 sn).
func _long_timeout(id: int) -> void:
	var mp := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if mp == null:
		return
	var pp := mp.get_peer(id)
	if pp:
		pp.set_timeout(64, 30000, 90000)


func _on_failed() -> void:
	print("net: connection_failed")
	status_changed.emit("Bağlantı kurulamadı. Adresi ve aynı ağda olduğunuzu kontrol et.")
	leave()


func _on_server_lost() -> void:
	print("net: server_disconnected")
	leave()
	Game.notify.emit("Ev sahibi oyunu kapattı.", "warn")
	get_tree().change_scene_to_file.call_deferred(TITLE_SCENE)


@rpc("any_peer", "call_remote", "reliable")
func _hello(nm: String) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	names[id] = nm.substr(0, 16)
	Game.notify.emit("%s dükkâna geldi!" % names[id], "good")


func _extra() -> Dictionary:
	return {"minute": Game.minute, "phase": Game.phase, "time_scale": Game.time_scale, "names": names}


# ------------------------------------------------------------------ host -> client: kayıt ve durum
@rpc("authority", "call_remote", "reliable")
func _receive_snapshot(d: Dictionary, extra: Dictionary) -> void:
	_apply_full(d, extra)
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path != GAME_SCENE:
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
	status_changed.emit("Bağlandın!")
	print("net: snapshot alındı, para=", Game.money)


func _apply_full(d: Dictionary, extra: Dictionary) -> void:
	Game.from_dict(d)
	Game.minute = float(extra.get("minute", Game.minute))
	Game.phase = str(extra.get("phase", Game.phase))
	Game.time_scale = float(extra.get("time_scale", 1.0))
	names = extra.get("names", names)
	Game.furniture_changed.emit()
	Game.boxes_changed.emit()
	for t in Game.tanks:
		Game.tank_changed.emit(t.id)
	Game.money_changed.emit(Game.money)


## Yapı imzası: mobilya, tanklardaki canlı sayısı ve dekor, kolilerin sayısı değişince tam kayıt gider
func _structure_sig() -> String:
	var parts: Array = [str(Game.furniture).hash(), Game.boxes.size(), Game.kennels.size()]
	for t in Game.tanks:
		parts.append("%d:%d:%s:%s" % [int(t.id), TankSim.living(t).size(), str(t.get("decor", [])), str(t.get("gravel", ""))])
	return str(parts).md5_text()


func _send_state() -> void:
	var sig := _structure_sig()
	if sig != _struct_sig:
		_struct_sig = sig
		_receive_snapshot.rpc(Game.to_dict(), _extra())
		return
	var tanks: Array = []
	for t in Game.tanks:
		tanks.append([int(t.id), float(t.get("food", 0.0)), float(t.get("dirt", 0.0)), float(t.get("cycle", 0.0))])
	_receive_state.rpc({"money": Game.money, "minute": Game.minute, "phase": Game.phase, "day": Game.day,
		"reputation": Game.reputation, "stock": Game.stock, "time_scale": Game.time_scale, "tanks": tanks, "names": names})


@rpc("authority", "call_remote", "reliable")
func _receive_state(s: Dictionary) -> void:
	var money_changed: bool = int(s.money) != Game.money
	Game.money = int(s.money)
	Game.minute = float(s.minute)
	Game.day = int(s.day)
	Game.reputation = float(s.reputation)
	Game.stock = s.stock
	Game.time_scale = float(s.time_scale)
	names = s.get("names", names)
	if str(s.phase) != Game.phase:
		Game.phase = str(s.phase)
		Game.phase_changed.emit(Game.phase)
	for row in s.tanks:
		for t in Game.tanks:
			if int(t.id) == int(row[0]):
				t.food = row[1]
				t.dirt = row[2]
				t.cycle = row[3]
	if money_changed:
		Game.money_changed.emit(Game.money)
	Game.time_changed.emit(int(Game.minute))


# ------------------------------------------------------------------ kuklalar (oyuncular, müşteriler, çalışanlar)
func _process(delta: float) -> void:
	if not is_online() or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	var main := _main()
	_puppet_t += delta
	if _puppet_t >= 1.0 / PUPPET_HZ:
		_puppet_t = 0.0
		if main and main.player:
			var me: Vector3 = main.player.global_position
			if is_host():
				_players[1] = [me, main.player.rotation.y]
				_receive_puppets.rpc(_players_payload(), _npc_payload(main))
			else:
				_send_player.rpc_id(1, me, main.player.rotation.y)
	if is_host():
		_state_t += delta
		if _state_t >= 1.0 / STATE_HZ:
			_state_t = 0.0
			_send_state()


func _main() -> Node:
	var s := get_tree().current_scene
	return s if s and s.has_method("spawn_customer") else null


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _send_player(pos: Vector3, yaw: float) -> void:
	if not is_host():
		return
	var id := multiplayer.get_remote_sender_id()
	_players[id] = [pos, yaw]
	_show_puppet("oyuncu_%d" % id, "res://assets/models/characters/bakimci_erkek.glb", pos, yaw, "", str(names.get(id, "Arkadaş")))


func _players_payload() -> Array:
	var out: Array = []
	for id in _players:
		out.append([int(id), _players[id][0], _players[id][1]])
	return out


func _npc_payload(main: Node) -> Array:
	var out: Array = []
	for c in main.customers:
		if is_instance_valid(c) and c.is_inside_tree():
			out.append(["m_%d" % c.get_instance_id(), str(c.appearance_path), c.global_position, c.rotation.y, _anim_of(c)])
	for role_name in main.employees:
		var e: Node3D = main.employees[role_name]
		if is_instance_valid(e):
			out.append(["c_%s" % role_name, "res://assets/models/characters/%s.glb" % ("kasiyer_kadin_onluk" if role_name == "kasiyer" else "bakimci_erkek_onluk"), e.global_position, e.rotation.y, _anim_of(e)])
	return out


func _anim_of(n: Node) -> String:
	var ap = n.get("_anim")
	return str(ap.current_animation) if ap is AnimationPlayer else ""


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_puppets(players: Array, npcs: Array) -> void:
	var seen := {}
	for p in players:
		var id: int = int(p[0])
		if id == multiplayer.get_unique_id():
			continue
		var key := "oyuncu_%d" % id
		seen[key] = true
		_show_puppet(key, "res://assets/models/characters/bakimci_erkek.glb", p[1], p[2], "", str(names.get(id, "Ev sahibi" if id == 1 else "Arkadaş")))
	for n in npcs:
		seen[n[0]] = true
		_show_puppet(n[0], n[1], n[2], n[3], n[4], "")
	var root := get_node_or_null("Kuklalar")
	if root:
		for c in root.get_children():
			if not seen.has(str(c.name)):
				c.queue_free()


func _show_puppet(key: String, model: String, pos: Vector3, yaw: float, anim: String, label: String) -> void:
	var main := _main()
	if main == null:
		return
	var root := get_node_or_null("Kuklalar")
	if root == null:
		root = Node3D.new()
		root.name = "Kuklalar"
		add_child(root)
	var p: NetPuppet = root.get_node_or_null(key)
	if p == null:
		p = NetPuppet.new()
		p.name = key
		root.add_child(p)
		p.setup(model, label)
	p.target(pos, yaw, anim)


func _clear_puppets() -> void:
	var root := get_node_or_null("Kuklalar")
	if root:
		root.queue_free()


# ------------------------------------------------------------------ client -> host: işler (istek)
## İzin verilen istekler. Host doğrular ve uygular; sonuç durum eşitlemesiyle herkese gider.
func request(action: String, args: Dictionary) -> void:
	if is_client():
		_request.rpc_id(1, action, args)


@rpc("any_peer", "call_remote", "reliable")
func _request(action: String, args: Dictionary) -> void:
	if not is_host():
		return
	var who: String = str(names.get(multiplayer.get_remote_sender_id(), "Arkadaşın"))
	match action:
		"feed":
			var tid: int = int(args.get("tank", -1))
			var pid: String = str(args.get("pid", ""))
			if tid < 0 or tid >= Game.tanks.size() or not Game.use_stock(pid):
				return
			TankSim.feed(Game.tanks[tid], ProductDB.get_product(pid).food)
			_fx_feed.rpc(tid)
			_fx_feed_local(tid)
			Game.notify.emit("%s Tank %d'i besledi." % [who, tid + 1], "info")
		"water":
			var tid2: int = int(args.get("tank", -1))
			if tid2 < 0 or tid2 >= Game.tanks.size() or not Game.use_stock("su_duzenleyici"):
				return
			TankSim.water_change(Game.tanks[tid2])
			Game.tank_changed.emit(tid2)
			Game.notify.emit("%s Tank %d'in suyunu değiştirdi." % [who, tid2 + 1], "info")


@rpc("authority", "call_remote", "reliable")
func _fx_feed(tid: int) -> void:
	_fx_feed_local(tid)


func _fx_feed_local(tid: int) -> void:
	var main := _main()
	if main == null or main.shop == null:
		return
	for aq in main.shop.aquariums:
		if is_instance_valid(aq) and aq.tank_id == tid:
			aq.play_feed()
