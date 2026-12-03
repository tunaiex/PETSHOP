class_name TwitchChat
extends Node
## Yayıncı modu: Twitch sohbetini okur (giriş/şifre gerekmez, sadece okuma).
##
## Twitch'in herkese açık sohbet sunucusuna "justinfan" adıyla anonim bağlanır
## (wss://irc-ws.chat.twitch.tv). Hiçbir şey yazmaz, sadece okur.
## Komutlar:
##   !gel  (!müşteri)   izleyici sıraya girer, dükkâna adıyla müşteri olarak gelir
##   !isim <ad>         sıradaki köpek/kedi yavrusuna isim önerir
##   !tirnak [altin|kara|pamuk]  izleyici köpeğini bakım masasına tırnak kesimine getirir
##   başka her mesaj    izleyici dükkândaysa kafasının üstünde konuşma balonu olur
## Doküman: https://docs.godotengine.org/en/stable/classes/class_websocketpeer.html
##          https://dev.twitch.tv/docs/chat/irc/

signal chat(user: String, display: String, color: Color, text: String)
signal status_changed(state: String)
signal joined_queue(display: String, place: int)

const URL := "wss://irc-ws.chat.twitch.tv:443"
const QUEUE_MAX := 25
const REJOIN_COOLDOWN_MS := 5 * 60 * 1000     ## aynı izleyici 5 dk'da bir müşteri olabilir
const NAME_MAX := 25
## Yayında ekrana çıkmaması gereken kelimeler. Kısa olanlar sadece tam kelime eşleşir
## ("eksik", "götür", "ananas" gibi masum kelimeler takılmasın), uzunlar kelime başında.
const BLOCK_EXACT := ["amk", "aq", "mk", "sg", "oç", "göt", "got", "sik", "piç", "pic", "anan", "anani", "yavşak", "gavat"]
const BLOCK_PREFIX := ["orospu", "yarrak", "yarram", "sikerim", "siktir", "sikim", "amına", "amina", "götveren", "pezevenk",
	"kahpe", "ibne", "fuck", "shit", "bitch", "nigg", "faggot", "cunt", "porn", "whore"]

var channel := ""
var state := "kapalı"            ## kapalı | bağlanıyor | bağlı | koptu
var queue: Array = []            ## [{"user","display","color"}] müşteri olmayı bekleyen izleyiciler
var in_shop: Dictionary = {}     ## user -> Customer (dükkândaki izleyici müşteriler)
var _last_join: Dictionary = {}  ## user -> ms
var _ws := WebSocketPeer.new()
var _logged := false
var _retry := 0.0


func start(ch: String) -> void:
	channel = ch.strip_edges().to_lower().trim_prefix("#").trim_prefix("@")
	if channel == "":
		stop()
		return
	_open()


func stop() -> void:
	channel = ""
	_ws.close()
	_set_state("kapalı")


func _open() -> void:
	_ws = WebSocketPeer.new()
	_logged = false
	_retry = 0.0
	if _ws.connect_to_url(URL) != OK:
		_set_state("koptu")
		return
	_set_state("bağlanıyor")


func _set_state(s: String) -> void:
	if s != state:
		state = s
		status_changed.emit(s)


func _process(delta: float) -> void:
	if channel == "":
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _logged:
				_logged = true
				_ws.send_text("CAP REQ :twitch.tv/tags twitch.tv/commands")
				_ws.send_text("PASS SCHMOOPIIE")
				_ws.send_text("NICK justinfan%d" % (10000 + randi() % 89999))
				_ws.send_text("JOIN #" + channel)
			while _ws.get_available_packet_count() > 0:
				var pkt := _ws.get_packet().get_string_from_utf8()
				for line in pkt.split("\r\n", false):
					_handle(line)
		WebSocketPeer.STATE_CLOSED:
			_set_state("koptu")
			_retry += delta
			if _retry > 5.0:
				_open()


## Bir IRC satırını işler. Örnek:
## @color=#FF0000;display-name=Ahmet;... :ahmet!ahmet@ahmet.tmi.twitch.tv PRIVMSG #kanal :!gel
func _handle(line: String) -> void:
	if line.begins_with("PING"):
		_ws.send_text("PONG :tmi.twitch.tv")
		return
	var tags := {}
	var rest := line
	if rest.begins_with("@"):
		var sp := rest.find(" ")
		for kv in rest.substr(1, sp - 1).split(";"):
			var eq := kv.find("=")
			if eq > 0:
				tags[kv.substr(0, eq)] = kv.substr(eq + 1)
		rest = rest.substr(sp + 1)
	if " 366 " in rest or "ROOMSTATE" in rest:
		_set_state("bağlı")
	var pm := rest.find(" PRIVMSG #")
	if pm < 0 or not rest.begins_with(":"):
		return
	var user := rest.substr(1, rest.find("!") - 1).to_lower()
	var colon := rest.find(" :", pm)
	if colon < 0:
		return
	var text := rest.substr(colon + 2).strip_edges()
	var display: String = str(tags.get("display-name", user))
	if display == "":
		display = user
	var col := Color.from_string(str(tags.get("color", "")), Color(0.75, 0.6, 1.0))
	receive(user, display, col, text)


## Bir sohbet mesajını işler (testlerden de çağrılır)
func receive(user: String, display: String, col: Color, text: String) -> void:
	var low := text.to_lower()
	if low.begins_with("!gel") or low.begins_with("!müşteri") or low.begins_with("!musteri"):
		_enqueue(user, display, col)
	elif low.begins_with("!tirnak") or low.begins_with("!tırnak") or low.begins_with("!bakim") or low.begins_with("!bakım"):
		var dog := ""
		for k in ["altin", "kara", "pamuk"]:
			if k in low.replace("ı", "i"):
				dog = k
		_enqueue(user, display, col, true, dog)
	elif low.begins_with("!isim ") or low.begins_with("!ad "):
		var nm := clean(text.substr(text.find(" ") + 1)).substr(0, 14).strip_edges()
		if nm != "" and Game.pet_name_queue.size() < 30 and not "***" in nm:
			Game.pet_name_queue.append({"name": nm.capitalize(), "by": display})
	elif not low.begins_with("!"):
		var c = in_shop.get(user)
		if c != null and is_instance_valid(c):
			c.chat_bubble(clean(text).substr(0, 70))
	chat.emit(user, display, col, text)


func _enqueue(user: String, display: String, col: Color, groom: bool = false, dog: String = "") -> void:
	if queue.any(func(q): return q.user == user) or (in_shop.has(user) and is_instance_valid(in_shop[user])):
		return
	if Time.get_ticks_msec() - int(_last_join.get(user, -REJOIN_COOLDOWN_MS)) < REJOIN_COOLDOWN_MS:
		return
	if queue.size() >= QUEUE_MAX:
		return
	queue.append({"user": user, "display": clean(display).substr(0, NAME_MAX), "color": col, "groom": groom, "dog": dog})
	joined_queue.emit(display, queue.size())


## Sıradaki izleyiciyi müşteriye bağlar
func take_viewer() -> Dictionary:
	if queue.is_empty():
		return {}
	var v: Dictionary = queue.pop_front()
	_last_join[v.user] = Time.get_ticks_msec()
	return v


## Küfür/hakaret süzgeci: yasaklı parça geçen kelimeler *** olur
static func clean(t: String) -> String:
	var words := t.replace("\n", " ").split(" ", false)
	var out: PackedStringArray = []
	for w in words:
		var lw := w.to_lower().replace("ı", "i").replace("İ", "i")
		var core := ""
		for ch in lw:
			if ch.unicode_at(0) > 127 or (ch >= "a" and ch <= "z"):
				core += ch
		var bad: bool = core in BLOCK_EXACT
		if not bad:
			for b in BLOCK_PREFIX:
				if core.begins_with(b):
					bad = true
					break
		out.append("***" if bad else w)
	return " ".join(out)
