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
var _pending_snapshot: Dictionary = {}
var remote_register := false     ## client: ev sahibinin kasasında satış bekleyen müşteri var
var remote_groom := {}           ## client: bakım masası uid -> köpek anahtarı (bekleyen müşteri)
var remote_talk := {}            ## client: kukla anahtarı -> konuşma (soru / sahiplendirme)
var remote_complaint := {}       ## client: kasadaki şikâyetçi (varsa)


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
	_base = {}
	_last_hash = 0
	_clear_puppets()


func local_addresses() -> Array:
	var out: Array = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254"):
			out.append(a)
	return out if not out.is_empty() else ["127.0.0.1"]


func _ready() -> void:
	Game.day_ended.connect(func(report: Dictionary):
		if is_host() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
			_receive_report.rpc(report))


@rpc("authority", "call_remote", "reliable")
func _receive_report(report: Dictionary) -> void:
	var main := _main()
	if main and main.hud:
		main.hud.show_report(report)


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
		_receive_snapshot.rpc_id(id, _shared_dict(), _extra())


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


# ------------------------------------------------------------------ dükkân durumu: iki yönlü eşitleme
## Arkadaş kendi oyununda her şeyi normal yapar (mobilya, sipariş, besleme, fiyat, bakım...). Oyunu
## saniyede birkaç kez "son eşitlemeden beri ne değişti" diye bakar ve (taban, benim) çiftini
## ev sahibine yollar. Ev sahibi bunu kendi durumuyla ÜÇ YÖNLÜ BİRLEŞTİRİR (merge) ve sonucu
## herkese gönderir. Böylece iki kişi aynı anda iş yapsa da ikisinin değişikliği de kalır.

var _base: Dictionary = {}       ## client: ev sahibinden gelen son kayıt (değişiklik bunun üstüne)
var _push_t := 0.0
var _last_hash := 0
const PUSH_HZ := 4.0
const COUNTER_KEYS := ["fuid", "buid", "auid", "kuid"]


@rpc("authority", "call_remote", "reliable")
func _receive_snapshot(d: Dictionary, extra: Dictionary) -> void:
	var first := _base.is_empty()
	var target := d
	if not first:
		# Henüz gönderilmemiş yerel değişiklik varsa kaybolmasın: gelen kaydın üstüne birleştir
		var cur := _shared_dict()
		if cur != _base:
			target = merge(_base, cur, d) as Dictionary
	_base = d.duplicate(true)
	_apply_full(target, extra)
	if first:
		_claim_id_range()
		var scene := get_tree().current_scene
		if scene == null or scene.scene_file_path != GAME_SCENE:
			get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
		status_changed.emit("Bağlandın!")
	print("net: snapshot alındı, para=", Game.money)


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_time(minute: float, ph: String, ts: float, nm: Dictionary) -> void:
	Game.minute = minute
	Game.time_scale = ts
	names = nm
	if ph != Game.phase:
		Game.phase = ph
		Game.phase_changed.emit(ph)
	Game.time_changed.emit(int(minute))


@rpc("any_peer", "call_remote", "reliable")
func _push_changes(base: Dictionary, mine: Dictionary) -> void:
	if not is_host():
		return
	var merged: Dictionary = merge(base, mine, _shared_dict())
	_apply_full(merged, {})
	_last_hash = 0   # bir sonraki adımda herkese yeni durum gitsin
	_send_state()


func _send_state() -> void:
	var d := _shared_dict()
	var h := var_to_str(d).hash()
	if h != _last_hash:
		_last_hash = h
		_receive_snapshot.rpc(d, _extra())
	else:
		_receive_time.rpc(Game.minute, Game.phase, Game.time_scale, names)


func _push_if_changed() -> void:
	if _base.is_empty():
		return
	var cur := _shared_dict()
	if cur != _base:
		_push_changes.rpc_id(1, _base, cur)
		_base = cur.duplicate(true)


## Paylaşılan kayıt: bu oyuncunun kucağındaki koli "kapıdaki koliler"den çıkarılır; böylece
## öbür oyuncu aynı koliyi alamaz (ikilenmez). Koli bırakılınca ya da depoya konunca normal akar.
func _shared_dict() -> Dictionary:
	var d := Game.to_dict()
	if not Game.carrying.is_empty():
		var uid = Game.carrying.get("uid", null)
		d.boxes = (d.boxes as Array).filter(func(b): return b.get("uid", -1) != uid)
	return d


## Kaydı oyuna uygula; yalnızca değişen kısımlar için sinyal yay (akvaryumlar boşuna yeniden kurulmasın).
## Bu oyuncunun kimlik sayaçları ve kucağındaki koli korunur.
func _apply_full(d: Dictionary, extra: Dictionary) -> void:
	var old_furn := var_to_str(Game.furniture)
	var old_boxes := var_to_str(Game.boxes)
	var old_money := Game.money
	var old_kennels := var_to_str(Game.kennels)
	var old_tanks := {}
	for t in Game.tanks:
		old_tanks[int(t.id)] = _tank_sig(t)
	var counters := {"fuid": Game._fuid, "buid": Game._buid, "auid": Game._auid, "kuid": Game._kuid, "fish": TankSim._uid_counter}
	var carry: Dictionary = Game.carrying.duplicate(true)
	Game.from_dict(d)
	Game._fuid = counters.fuid
	Game._buid = counters.buid
	Game._auid = counters.auid
	Game._kuid = counters.kuid
	TankSim._uid_counter = counters.fish
	if not carry.is_empty():
		for b in Game.boxes.duplicate():
			if int(b.get("uid", -1)) == int(carry.get("uid", -2)):
				Game.boxes.erase(b)
		Game.carrying = carry
	if extra.has("minute"):
		Game.minute = float(extra.minute)
		Game.time_scale = float(extra.get("time_scale", Game.time_scale))
		names = extra.get("names", names)
		if str(extra.get("phase", Game.phase)) != Game.phase:
			Game.phase = str(extra.phase)
			Game.phase_changed.emit(Game.phase)
	if var_to_str(Game.furniture) != old_furn:
		Game.furniture_changed.emit()
	if var_to_str(Game.boxes) != old_boxes:
		Game.boxes_changed.emit()
	if var_to_str(Game.kennels) != old_kennels:
		Game.kennels_changed.emit()
	for t in Game.tanks:
		if old_tanks.get(int(t.id), "") != _tank_sig(t):
			Game.tank_changed.emit(int(t.id))
	if Game.money != old_money:
		Game.money_changed.emit(Game.money)
	Game.stock_changed.emit()


func _tank_sig(t: Dictionary) -> String:
	var fish: Array = []
	for f in t.get("fish", []):
		fish.append([f.get("uid"), f.get("alive"), f.get("species")])
	return var_to_str([fish, t.get("decor"), t.get("gravel"), t.get("kind"), t.get("salt"), t.get("light"), t.get("filter"), t.get("heater_on"), t.get("air")])


## Arkadaşın yeni ekledikleri ev sahibininkilerle aynı numarayı almasın: her oyuncuya ayrı aralık
func _claim_id_range() -> void:
	var base := (multiplayer.get_unique_id() % 89 + 1) * 10_000_000
	Game._fuid = maxi(Game._fuid, base)
	Game._buid = maxi(Game._buid, base)
	Game._auid = maxi(Game._auid, base)
	Game._kuid = maxi(Game._kuid, base)
	TankSim._uid_counter = maxi(TankSim._uid_counter, base)


# ------------------------------------------------------------------ üç yönlü birleştirme
## base: iki tarafın da bildiği son durum, mine: arkadaşın şimdiki durumu, theirs: ev sahibininki.
##  - yalnız bir taraf değiştirdiyse o değişiklik
##  - sayılar: ev sahibininkine arkadaşın farkı eklenir (ikisi de para harcarsa ikisi de düşer)
##  - sözlükler: anahtar anahtar
##  - kimlikli listeler (uid/id): ekleme, silme ve değişiklik kimliğe göre
##  - aynı uzunlukta kimliksiz listeler: eleman eleman; diğerleri: arkadaşın değiştirdiği
static func merge(base, mine, theirs):
	if typeof(mine) == typeof(base) and mine == base:
		return theirs
	if typeof(theirs) == typeof(base) and theirs == base:
		return mine
	if (mine is int or mine is float) and (base is int or base is float) and (theirs is int or theirs is float):
		var v = theirs + (mine - base)
		return int(v) if mine is int and theirs is int and base is int else v
	if mine is Dictionary and base is Dictionary and theirs is Dictionary:
		var out: Dictionary = theirs.duplicate()
		for k in mine:
			if COUNTER_KEYS.has(k):
				continue
			if not base.has(k):
				out[k] = mine[k]
			elif theirs.has(k):
				out[k] = merge(base[k], mine[k], theirs[k])
		for k in base:
			if not mine.has(k) and theirs.has(k) and theirs[k] == base[k]:
				out.erase(k)
		return out
	if mine is Array and base is Array and theirs is Array:
		var key := _id_key(mine, base, theirs)
		if key != "":
			return _merge_by_id(base, mine, theirs, key)
		if mine.size() == base.size() and theirs.size() == base.size():
			var arr: Array = []
			for i in base.size():
				arr.append(merge(base[i], mine[i], theirs[i]))
			return arr
		return mine
	return mine


static func _id_key(a: Array, b: Array, c: Array) -> String:
	for arr in [a, b, c]:
		for e in arr:
			if e is Dictionary:
				if e.has("uid"):
					return "uid"
				if e.has("id"):
					return "id"
			return ""
	return ""


static func _merge_by_id(base: Array, mine: Array, theirs: Array, key: String) -> Array:
	var bm := {}
	for e in base:
		bm[e.get(key)] = e
	var mm := {}
	for e in mine:
		mm[e.get(key)] = e
	var out: Array = []
	var seen := {}
	for e in theirs:
		var id = e.get(key)
		seen[id] = true
		if bm.has(id) and not mm.has(id):
			if e == bm[id]:
				continue       # arkadaş sildi (ev sahibi dokunmamış)
			out.append(e)      # ev sahibi değiştirdiyse onunki kalır
		elif bm.has(id) and mm.has(id):
			out.append(merge(bm[id], mm[id], e))
		else:
			out.append(e)
	for e in mine:
		var id = e.get(key)
		if not bm.has(id) and not seen.has(id):
			out.append(e)          # arkadaşın yeni ekledikleri
	return out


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
				_receive_tasks.rpc(_register_waiting(main), _groom_waiting(main), _talk_payload(main), _complaint_payload(main))
			else:
				_send_player.rpc_id(1, me, main.player.rotation.y)
	if is_host():
		_state_t += delta
		if _state_t >= 1.0 / STATE_HZ:
			_state_t = 0.0
			_send_state()
	else:
		_push_t += delta
		if _push_t >= 1.0 / PUSH_HZ:
			_push_t = 0.0
			_push_if_changed()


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
			var chat_tag = c.get("_chat_tag")
			var chat: String = str(chat_tag.text) if chat_tag is Label3D and chat_tag.visible else ""
			out.append(["m_%d" % c.get_instance_id(), str(c.appearance_path), c.global_position, c.rotation.y, _anim_of(c), _prop_xf(c.carry.crate), _prop_xf(c.carry.paper), null, str(c.profile.title) if str(c.twitch_user) != "" else "", chat])
	for b in _buyers(main):
		if is_instance_valid(b) and str(b.model_path) != "":
			out.append(["a_%d" % b.get_instance_id(), str(b.model_path), b.global_position, b.rotation.y, _anim_of_ap(b.get("_ap"))])
	for role_name in main.employees:
		var e: Node3D = main.employees[role_name]
		if is_instance_valid(e):
			out.append(["c_%s" % role_name, "res://assets/models/characters/%s.glb" % ("kasiyer_kadin_onluk" if role_name == "kasiyer" else "bakimci_erkek_onluk"), e.global_position, e.rotation.y, _anim_of(e), null, null, _prop_xf(e.get("_carried"))])
	return out


func _register_waiting(main: Node) -> bool:
	var c: Node = main.customer_at_register()
	return c != null and c.kind != "complainer" and not c.carry.paid


func _groom_waiting(main: Node) -> Dictionary:
	var out := {}
	for node in main.shop.nodes.values():
		if is_instance_valid(node) and node.get("groom_client") != null and is_instance_valid(node.groom_client) and node.groom_client.groom_ready():
			out[int(node.furniture_uid)] = str(node.groom_client.groom_dog)
	return out


@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_tasks(register: bool, groom: Dictionary, talk: Dictionary, complaint: Dictionary) -> void:
	remote_register = register
	remote_groom = groom
	remote_talk = talk
	remote_complaint = complaint


## Arkadaşın konuşabileceği kişiler: soru soran müşteriler ve başvurusu bekleyen aileler
func _talk_payload(main: Node) -> Dictionary:
	var out := {}
	for c in main.customers:
		if is_instance_valid(c) and not (c.question as Dictionary).is_empty():
			out["m_%d" % c.get_instance_id()] = {"kind": "question", "title": str(c.profile.title), "text": str(c.question.text), "options": c.question.options}
	for c in main.customers:
		if is_instance_valid(c) and c.kind == "child" and float(c.get("_tapping")) > 0.0:
			out["m_%d" % c.get_instance_id()] = {"kind": "child", "title": "Çocuk"}
	for b in _buyers(main):
		if b.talk_ready():
			out["a_%d" % b.get_instance_id()] = {"kind": "adoption", "title": str(b.applicant.get("name", "Aile")), "applicant": b.applicant}
	return out


func _complaint_payload(main: Node) -> Dictionary:
	var c: Node = main.customer_at_register()
	if c == null or c.kind != "complainer":
		return {}
	return {"title": str(c.profile.title), "species": str(c.complaint.get("species", "")), "amount": int(c.complaint.get("amount", 0))}


func _buyers(main: Node) -> Array:
	var out: Array = []
	for n in main.shop.get_children():
		if n.has_method("talk_ready") and n.has_method("propose"):
			out.append(n)
	return out


## Sepet / poşetin dünya dönüşümü (görünmüyorsa null)
func _prop_xf(n) -> Variant:
	if n is Node3D and is_instance_valid(n) and n.is_inside_tree() and n.is_visible_in_tree():
		return n.global_transform
	return null


func _anim_of_ap(ap) -> String:
	return str(ap.current_animation) if ap is AnimationPlayer else ""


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
		var p := _show_puppet(n[0], n[1], n[2], n[3], n[4], "")
		if p and n.size() > 6:
			p.props(n[5], n[6], n[7] if n.size() > 7 else null)
		if p and n.size() > 9:
			p.tags(str(n[8]), str(n[9]))
	var root := get_node_or_null("Kuklalar")
	if root:
		for c in root.get_children():
			if not seen.has(str(c.name)):
				c.queue_free()


func _show_puppet(key: String, model: String, pos: Vector3, yaw: float, anim: String, label: String) -> NetPuppet:
	var main := _main()
	if main == null:
		return null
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
	return p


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
	var main := _main()
	match action:
		"sell":
			if main == null:
				return
			var c: Node = main.customer_at_register()
			if c == null or c.kind == "complainer" or c.carry.paid:
				return
			c.validate_basket()
			if c.basket.is_empty():
				c.walk_out_angry()
				return
			var price: int = c.basket_value()
			main.complete_sale(c, price)
			Game.notify.emit("%s sattı: +%d ₺" % [who, price], "good")
		"answer":
			var c = instance_from_id(int(str(args.get("key", "m_0")).substr(2)))
			if c == null or not is_instance_valid(c) or (c.get("question") as Dictionary).is_empty():
				return
			var q: Dictionary = c.question
			var ok: bool = c.answer_question(int(args.get("idx", -1)))
			_talk_result.rpc_id(multiplayer.get_remote_sender_id(), {"toast": ("Doğru! " if ok else "Yanlış. ") + str(q.get("explain", "")), "ok": ok})
		"child":
			var ch = instance_from_id(int(str(args.get("key", "m_0")).substr(2)))
			if ch != null and is_instance_valid(ch) and ch.kind == "child":
				ch.interact(main.player if main else null)
				Game.notify.emit("%s çocuğu uyardı." % who, "info")
		"adopt":
			var b = instance_from_id(int(str(args.get("key", "a_0")).substr(2)))
			if b == null or not is_instance_valid(b) or not b.talk_ready():
				return
			var applicant: Dictionary = b.applicant
			var res: Dictionary = b.propose(int(args.get("slot", -1)))
			_talk_result.rpc_id(multiplayer.get_remote_sender_id(), {"match": res, "applicant": applicant})
		"complaint":
			if main == null:
				return
			var cc: Node = main.customer_at_register()
			if cc and cc.kind == "complainer":
				main.resolve_complaint(cc, bool(args.get("refund", true)))
		"groom":
			if main == null:
				return
			for node in main.shop.nodes.values():
				if is_instance_valid(node) and int(node.get("furniture_uid")) == int(args.get("uid", -1)):
					var gc = node.get("groom_client")
					if gc != null and is_instance_valid(gc) and gc.groom_ready():
						gc.groom_finished(args.get("result", {}))
						Game.notify.emit("%s tırnak kesimini bitirdi." % who, "info")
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


## Ev sahibinden konuşma sonucu (yalnız isteyen arkadaşa)
@rpc("authority", "call_remote", "reliable")
func _talk_result(r: Dictionary) -> void:
	var main := _main()
	if main == null or main.hud == null:
		return
	if r.has("match"):
		if not (r.match as Dictionary).is_empty():
			main.hud._show_match_result(r.match, r.applicant)
	elif r.has("toast"):
		main.hud.toast(str(r.toast), "good" if bool(r.get("ok", false)) else "bad")


## Arkadaş bir kuklayla konuşmak isteyince (soru / başvuru) ilgili ekranı aç
func open_talk(key: String) -> void:
	var main := _main()
	if main == null or not remote_talk.has(key):
		return
	var t: Dictionary = remote_talk[key]
	if str(t.kind) == "question":
		main.hud.open_remote_question(key, t)
	elif str(t.kind) == "adoption":
		main.hud.open_remote_adoption(key, t)
	elif str(t.kind) == "child":
		request("child", {"key": key})
		main.hud.toast("Çocuğu uyardın.", "info")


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
