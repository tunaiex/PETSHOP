extends Node3D
## Oyunun kök sahnesi: dükkânı, oyuncuyu ve arayüzü kurar; müşteri akışını ve satışları yönetir.

const MAX_CUSTOMERS := 6

var shop: Shop
var player: Player
var hud: HUD
var builder: Builder
var customers: Array = []
var queue: Array = []
var _spawn_timer: float = 4.0
var _seed: int = 1
var _report_shown := false
var employees: Dictionary = {}  ## rol -> Employee
var _inspector_spawned := false


func _ready() -> void:
	GameSettings.apply(get_tree())
	GameSettings.apply.call_deferred(get_tree())   # ortam ve son işleme kurulduktan sonra tekrar
	Game.session_active = true      # oyun sahnesi açıldı: otomatik kayıt devrede
	if Game.loaded_from_backup:
		Game.loaded_from_backup = false
		Game.notify.emit.call_deferred("Son kayıt bozulmuştu, yedekten açıldı.", "warn")
	shop = Shop.new()
	shop.main = self
	add_child(shop)
	shop.build()
	# Sinema son işlemesi (renk ayarı, vinyet, gren): 3B sahnenin üstünde, arayüzün altında
	var post := CanvasLayer.new()
	post.layer = -1
	post.add_to_group("sinema")
	var pr := ColorRect.new()
	pr.set_anchors_preset(Control.PRESET_FULL_RECT)
	pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pr.material = MeshKit.shader_mat("res://shaders/sinema.gdshader", {})
	post.add_child(pr)
	add_child(post)
	hud = HUD.new()
	hud.main = self
	add_child(hud)
	twitch = TwitchChat.new()
	twitch.name = "Twitch"
	add_child(twitch)
	twitch.joined_queue.connect(func(display: String, place: int):
		hud.toast("%s müşteri sırasına girdi (%d. sırada)" % [display, place], "info"))
	twitch.status_changed.connect(func(st: String):
		if st == "bağlı":
			hud.toast("Twitch sohbetine bağlandı: #%s · izleyiciler !gel yazsın" % twitch.channel, "good")
		elif st == "koptu":
			hud.toast("Twitch bağlantısı koptu, yeniden deneniyor...", "warn"))
	if str(Game.settings.get("twitch_channel", "")) != "":
		twitch.start(str(Game.settings.twitch_channel))
	shop.hud = hud
	# Oyuna dışarıda, kaldırımda, dükkâna bakarak başlanır.
	player = Player.new()
	player.position = Shop.PLAYER_START
	player.rotation.y = 0.0
	player.hud = hud
	add_child(player)
	hud.player = player
	builder = Builder.new()
	builder.player = player
	builder.shop = shop
	add_child(builder)
	hud.builder = builder
	var evening := preload("res://scripts/world/evening_drive.gd").new()
	add_child(evening)
	evening.setup(shop, player, hud)
	builder.state_changed.connect(hud.on_build_state)
	Game.furniture_changed.connect(func(): _update_queue.call_deferred())
	Game.furniture_changed.connect(sync_employees)
	sync_employees()
	Game.phase_changed.connect(_on_phase)
	if Game.day == 1 and Game.phase == "prep":
		hud.show_help.call_deferred()
	_morning_news.call_deferred()


func _on_phase(p: String) -> void:
	if p == "open":
		_spawn_timer = 3.0
		_report_shown = false
	elif p == "prep":
		_report_shown = false
		_inspector_spawned = false
		_morning_news()


var checkout: Checkout     ## kasadaki aktif satış (pazarlıksız)
var twitch: TwitchChat     ## yayıncı modu (Twitch sohbeti)


## Kaos modunda dükkân daha kalabalık olabilir
func max_customers() -> int:
	return MAX_CUSTOMERS + (4 if Game.mode == "kaos" else 0)
var _viewer_t: float = 3.0


## Sırada izleyici varsa ~10 sn'de bir onu adıyla müşteri olarak getirir
func _spawn_viewers(delta: float) -> void:
	if twitch == null or twitch.queue.is_empty() or Game.phase != "open":
		return
	_viewer_t -= delta
	if _viewer_t > 0.0 or customers.size() >= max_customers():
		return
	_viewer_t = Game.rng.randf_range(8.0, 14.0)
	var v: Dictionary = twitch.take_viewer()
	var c := spawn_customer()
	c.make_viewer(str(v.user), str(v.display), v.color)
	twitch.in_shop[str(v.user)] = c
	# !tirnak: izleyici köpeğini bakım masasına getirir (masa boşsa)
	if bool(v.get("groom", false)):
		for node in shop.nodes.values():
			if is_instance_valid(node) and node.has_method("groom_free") and node.groom_free():
				c.make_groomer(node)
				if str(v.get("dog", "")) != "":
					c.groom_dog = str(v.dog)
				break


## Müşteri sepetini tezgâha bırakınca ürünler dizilir; oyuncu dokunarak okutur
func _update_checkout() -> void:
	if is_instance_valid(checkout) or shop == null or shop.counter == null:
		return
	var c: Customer = customer_at_register()
	if c == null or c.kind == "complainer" or c.carry.paid:
		return
	c.validate_basket()
	if c.basket.is_empty():
		c.say("Aldıklarım kalmamış...")
		c.walk_out_angry()
		return
	checkout = Checkout.new()
	shop.counter.add_child(checkout)
	checkout.setup(shop.counter, c)
	var wc: WeakRef = weakref(c)
	checkout.finished.connect(func(price: int):
		var cc := wc.get_ref() as Customer
		if cc:
			complete_sale(cc, price)
			if hud:
				hud.toast("Satış: +%d ₺" % price, "good"))


func _process(delta: float) -> void:
	if Net.is_client():
		return   # co-op: müşteri, kasa ve gün sonu ev sahibinde
	_update_checkout()
	_spawn_viewers(delta)
	if Game.phase == "open" and not _inspector_spawned and Game.events_today.has("inspector_at") and Game.minute >= int(Game.events_today.inspector_at):
		_inspector_spawned = true
		var ins := spawn_customer()
		ins.make_inspector()
		Game.notify.emit("Belediye müfettişi geldi! Tanklarını inceleyecek.", "warn")
	_chat_timer -= delta
	if _chat_timer <= 0.0:
		_chat_timer = 2.0
		_try_chat()
		Sfx.set_crowd(customers.size())
	if Game.phase == "open":
		_spawn_timer -= delta * Game.time_scale
		if _spawn_timer <= 0.0:
			_spawn_timer = _next_spawn_delay()
			if customers.size() < max_customers():
				_spawn_varied()
	elif Game.phase == "closing" and not customers.is_empty() and Game.minute >= Game.CLOSE_MINUTE + 45:
		# Kapanıştan 45 dk sonra kalan herkes çıkar.
		for c in customers.duplicate():
			if c.state != Customer.State.LEAVE:
				c.say("Kapanmışsınız zaten...")
				c.walk_out_angry()
	elif Game.phase == "closing" and customers.is_empty() and not _report_shown:
		_report_shown = true
		var report := Game.end_day()
		hud.show_report(report)


func _next_spawn_delay() -> float:
	var minutes: float = lerp(55.0, 18.0, Game.reputation / 100.0) * Game.rng.randf_range(0.6, 1.4)
	if Game.weather == "yagmurlu":
		minutes *= 1.4
	elif Game.weather == "bulutlu":
		minutes *= 1.1
	if not Game.campaign.is_empty():
		minutes *= 1.0 - float(Game.campaign.pct) / 100.0 * 1.5
	minutes *= 1.0 - min(Game.followers / 2500.0, 0.4)
	minutes /= float(Game.event_today.get("spawn", 1.0))
	minutes /= float(Game.mode_cfg().spawn)
	var dusk: float = smoothstep(17.5 * 60.0, 19.0 * 60.0, Game.minute)
	minutes *= 1.0 + dusk * 0.5
	# Gün içi yoğunluk: sabah sakin, öğlen (12-15) kalabalık
	var noon: float = 1.0 - clamp(abs(Game.minute - 13.5 * 60.0) / 150.0, 0.0, 1.0)
	minutes *= lerp(1.25, 0.7, noon)
	return minutes * Game.SECONDS_PER_MINUTE


## Sabah haberleri: hava, yarışma, fiyatlar
func _morning_news() -> void:
	var w: String = {"gunesli": "Güneşli bir gün, müşteri bol olabilir.", "bulutlu": "Hava bulutlu.", "yagmurlu": "Yağmur yağıyor, bugün az müşteri gelir."}.get(Game.weather, "")
	Game.notify.emit("Gün %d: %s" % [Game.day, w], "info")
	if not Game.event_today.is_empty():
		Game.notify.emit("BUGÜN %s! %s" % [str(Game.event_today.name).to_upper(), Game.event_today.desc], "good")
		Game.social_post(Game.SOCIAL_USERS[Game.rng.randi_range(0, Game.SOCIAL_USERS.size() - 1)],
			"%s kutlu olsun! Bugün mahalledeki pet shop'a uğramadan olmaz." % Game.event_today.name, "", Game.rng.randi_range(40, 300))
	if Game.events_today.get("contest", false):
		Game.notify.emit("BUGÜN AKVARYUM YARIŞMASI! Kapanışta en güzel tankın puanlanacak.", "warn")
	var cheap: Array = []
	for id in FishDB.ids():
		if float(Game.price_mult.get(id, 1.0)) <= 0.8 and Game.is_unlocked("fish", id):
			cheap.append(FishDB.display_name(id))
	if not cheap.is_empty():
		Game.notify.emit("Toptancıda indirim: " + ", ".join(cheap.slice(0, 3)), "good")


## Çalışanları işe alım durumuna göre sahneye koyar ya da çıkarır.
func sync_employees() -> void:
	if Net.is_client():
		return
	for role in ["kasiyer", "bakimci"]:
		var want: bool = Game.employees.get(role, false) and (role != "kasiyer" or shop.counter != null)
		var have: bool = employees.has(role) and is_instance_valid(employees[role])
		if want and not have:
			var e := Employee.new()
			add_child(e)
			e.setup(role, self, shop)
			e.global_position = shop.counter.cashier_point() if (role == "kasiyer" and shop.counter) else Vector3(-1.2, 0, 2.6)
			employees[role] = e
		elif not want and have:
			employees[role].queue_free()
			employees.erase(role)


var _special_spawned := {}

## Bugün gelmesi gereken şikâyetçi/özel siparişçi varsa önce onlar, yoksa rastgele bir tür.
func _spawn_varied() -> void:
	if not Game.complaints.is_empty():
		var comp: Dictionary = Game.complaints.pop_front()
		spawn_customer().make_complainer(comp)
		return
	for o in Game.special_orders:
		if Game.day >= int(o.get("ready", 0)) and not _special_spawned.has(str(o.id) + "_" + str(Game.day)):
			_special_spawned[str(o.id) + "_" + str(Game.day)] = true
			spawn_customer().make_special(o)
			return
	# Bakım masası boşsa bazen köpeğini tırnak kesimine getiren müşteri gelir
	if Game.rng.randf() < 0.18:
		for node in shop.nodes.values():
			if is_instance_valid(node) and node.has_method("groom_free") and node.groom_free():
				spawn_customer().make_groomer(node)
				return
	var c := spawn_customer()
	# Bazen çift, anne-çocuk ya da arkadaş grubu gelir: biri hemen arkasından girer
	if Game.rng.randf() < 0.28 and customers.size() < max_customers() - 1:
		var n: int = 1 if Game.rng.randf() < 0.75 else 2
		for i in n:
			get_tree().create_timer(1.2 + i * 1.1).timeout.connect(func():
				if Game.phase == "open" and customers.size() < max_customers():
					spawn_customer(false))
	var r: float = Game.rng.randf()
	if r < 0.06 * float(Game.mode_cfg().thief) and not shop.shelves.is_empty():
		c.make_thief()
	elif r < 0.16 + float(Game.event_today.get("child", 0.0)):
		c.make_child()
	elif r < 0.45:
		var reg: Dictionary = Game.regulars[Game.rng.randi_range(0, Game.regulars.size() - 1)]
		# Sadakati çok düşük müdavim gelmez
		if float(reg.loyalty) > 10.0:
			c.make_regular(reg)


func spawn_customer(bell: bool = true) -> Customer:
	if bell:
		Sfx.play("chime", -12.0)
	var c := Customer.new()
	add_child(c)
	_seed += 1
	c.setup(self, shop, Game.rng.randi() + _seed)
	c.left_shop.connect(_on_customer_left)
	customers.append(c)
	# İçeri girerken bazıları selam verir
	if Game.rng.randf() < 0.2:
		var wr: WeakRef = weakref(c)
		get_tree().create_timer(Game.rng.randf_range(3.0, 5.0)).timeout.connect(func():
			var cc := wr.get_ref() as Customer
			if cc and cc.state != Customer.State.LEAVE:
				cc.voice_line(1))
	return c


# ------------------------------------------------------------------ Müşteri sohbetleri
## İki müşteri birbirine yakın dolaşıyorsa kısa bir sohbet eder (kayıtlı cümle çiftleri).
const CHATS := [[12, 13], [14, 15], [16, 17], [18, 19], [20, 3], [9, 3], [8, 7]]
var _chat_timer: float = 2.0
var _last_chat: Dictionary = {}
var _last_any_chat: int = -999999   ## dükkânda en son sohbet (45 sn'de en fazla bir sohbet)   ## müşteri id -> son sohbet zamanı (ms)


func _try_chat() -> void:
	if customers.size() < 2:
		return
	var now: int = Time.get_ticks_msec()
	var free: Array = customers.filter(func(c): return is_instance_valid(c) \
		and c.state in [Customer.State.BROWSE, Customer.State.LOOK, Customer.State.SHELF] \
		and now - int(_last_chat.get(c.get_instance_id(), -999999)) > 150000)
	if now - _last_any_chat < 45000:
		return
	for i in free.size():
		for j in range(i + 1, free.size()):
			var a: Customer = free[i]
			var b: Customer = free[j]
			if a.global_position.distance_to(b.global_position) > 2.4 or Game.rng.randf() > 0.15:
				continue
			_last_any_chat = now
			_last_chat[a.get_instance_id()] = now
			_last_chat[b.get_instance_id()] = now
			var pair: Array = CHATS[Game.rng.randi_range(0, CHATS.size() - 1)]
			var d: float = a.voice_line(pair[0])
			if d > 0.0:
				var wb: WeakRef = weakref(b)
				var line2: int = pair[1]
				get_tree().create_timer(d + 0.35).timeout.connect(func():
					var bb := wb.get_ref() as Customer
					if bb:
						bb.voice_line(line2, true))   # sohbetin cevabı yarım kalmasın
			return


func _on_customer_left(c: Customer) -> void:
	customers.erase(c)
	queue.erase(c)


# ------------------------------------------------------------------ Sıra

func join_queue(c: Customer) -> void:
	if not queue.has(c):
		queue.append(c)
	_update_queue()


func leave_queue(c: Customer) -> void:
	queue.erase(c)
	_update_queue()


func _update_queue() -> void:
	for i in queue.size():
		queue[i].set_queue_slot(i)


func customer_at_register() -> Customer:
	if queue.is_empty():
		return null
	var c: Customer = queue[0]
	if c.is_waiting_at_register():
		return c
	return null


func reserved_uids() -> Array:
	var out: Array = []
	for c in customers:
		for item in c.basket:
			if item.type == "fish":
				out.append(int(item.uid))
	return out


func find_fish(tank: int, uid: int) -> Dictionary:
	if tank < 0 or tank >= Game.tanks.size():
		return {}
	for f in Game.tanks[tank].fish:
		if int(f.uid) == uid:
			return f
	return {}


## Satışı tamamlar: balıkları tanktan çıkarır, ürünleri stoktan düşer, parayı ekler.
func complete_sale(c: Customer, price: int) -> void:
	if not is_instance_valid(c) or c.carry.paid or not c.is_waiting_at_register():
		return
	c.validate_basket()
	if c.twitch_user != "":
		Game.lifetime.viewer_sales = int(Game.lifetime.get("viewer_sales", 0)) + 1
		Game.notify.emit("%s alışverişini bitirdi: %d ₺. Teşekkürler!" % [c.profile.title, price], "good")
	var fair: int = c.basket_value()
	var sick_sold := false
	var touched := {}
	for item in c.basket:
		Game.note_sold(str(item.get("species", item.get("pid", item.get("id", "")))))
		if item.type == "fish":
			var t: Dictionary = Game.tanks[int(item.tank)]
			var f: Dictionary = find_fish(int(item.tank), int(item.uid))
			if not f.is_empty() and f.get("rare", false):
				Game.lifetime.rare_sold = int(Game.lifetime.get("rare_sold", 0)) + 1
			if not f.is_empty() and f.health < 60.0:
				sick_sold = true
				if Game.rng.randf() < 0.7:
					Game.complaints.append({"name": c.profile.title, "amount": c.item_value(item), "species": item.species})
			t.fish = t.fish.filter(func(x): return int(x.uid) != int(item.uid))
			touched[int(item.tank)] = true
		# Ürünler müşteri raftan alırken zaten raftan düşüldü.
	Game.stock_changed.emit()
	for id in touched:
		Game.tank_changed.emit(id)
	# Dökme mama standı: kasadaki müşterilerin bir kısmı tartılı mama da alır
	if Game.has_furniture("dokme_mama") and Game.rng.randf() < 0.28:
		var extra: int = [45, 52, 58, 48][Game.rng.randi_range(0, 3)]
		price += extra
		fair += extra
		if hud:
			hud.toast("%s yanına 500 g dökme mama da aldı (+%d ₺)" % [c.profile.title, extra], "good")
	Game.record_sale(price, fair)
	Sfx.play("kaching")
	if sick_sold:
		Game.change_reputation(-3.0)
		Game.notify.emit("Halsiz balık sattın. Müşteri memnun kalmayabilir, itibar düştü.", "warn")
	c.finish_sale()


## Şikâyet: iade edersen para gider ama itibar korunur; reddedersen itibar düşer.
func resolve_complaint(c: Customer, refund: bool) -> void:
	var amt: int = int(c.complaint.get("amount", 0))
	if refund:
		Game.add_money(-amt)
		Game.stats.refunds += amt
		Game.change_reputation(1.0)
		c.say("Teşekkürler, anlayışlısınız.", 3.0)
	else:
		Game.change_reputation(-4.0)
		Game.change_loyalty(c.complaint.get("name", ""), -20.0)
		c.say("Bir daha buradan alışveriş yapmam! Herkese anlatacağım!", 4.0)
	c.complaint = {}
	c.walk_out_calm()


func someone_near_door() -> bool:
	var door := Shop.DOOR
	if player and player.global_position.distance_to(door) < 2.6:
		return true
	for c in customers:
		if c.global_position.distance_to(door) < 2.6:
			return true
	return false
