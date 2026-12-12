extends SceneTree
## Otomatik testler. Çalıştırma:
##   godot --headless --path . --fixed-fps 60 -s res://tests/run_tests.gd
## Çıkış kodu 0 = tüm testler geçti.

var failures: int = 0
var passed: int = 0
var _frame: int = 0
var _main: Node
var _stage: String = "unit"
var _sales: int = 0
var _start_money: int = 0
var _report: Dictionary = {}


func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
		print("  ✓ ", name)
	else:
		failures += 1
		printerr("  ✗ ", name)


func _initialize() -> void:
	print("== Mantık testleri ==")
	_test_fishdb()
	_test_furniture()
	_test_haggle()
	_test_tank_sim()
	_test_meshes()


func _process(_delta: float) -> bool:
	_frame += 1
	var game: Node = root.get_node_or_null("Game")
	match _stage:
		"unit":
			if _frame < 2:
				return false
			print("== Kayıt testi ==")
			_test_save(game)
			_test_safe_save(game)
			_test_licenses(game)
			_test_twitch(game)
			_test_match(game)
			_test_goals(game)
			_test_achievements(game)
			_test_mishaps(game)
			_test_calendar()
			_test_modes(game)
			_test_new_items(game)
			_test_renovation(game)
			if game.ADOPTION_ENABLED:
				_test_adoption(game)
			_test_markup(game)
			_test_vet(game)
			_test_delivery(game)
			_test_staff(game)
			print("== Dükkân sistemleri ==")
			_test_shop_systems(game)
			print("== Balık sistemleri ==")
			_test_fish_systems(game)
			print("== Entegrasyon testi (tam bir iş günü) ==")
			game.delete_save()
			game.new_game()
			_main = load("res://scenes/main.tscn").instantiate()
			root.add_child(_main)
			_stage = "boot"
		"boot":
			if _frame < 6:
				return false
			check(game.furniture.is_empty() and _main.shop.counter == null, "Yeni dükkânda hazır eşya ve kasa yok")
			check(_main.shop.shelves.is_empty() and _main.shop.aquariums.is_empty() and game.tanks.is_empty(), "Yeni dükkânda raf ve tank yok")
			check(game.stock.is_empty() and game.boxes.is_empty() and game.money == game.START_MONEY, "Depo ve teslimatlar boş, başlangıç bütçesi hazır")
			check(_main.player.global_position.z > 5.0, "Oyuncu dışarıda başlar")
			_main.hud.close_panel()
			_build_shop(game)
			_stage = "built"
		"built":
			if _frame < 12:
				return false
			check(_main.shop.aquariums.size() == 3, "2 akvaryum + 1 raf akvaryumu yerleştirildi (%d)" % _main.shop.aquariums.size())
			var rack_aq: Array = _main.shop.aquariums.filter(func(a): return a.rack_level >= 0)
			check(rack_aq.size() == 1 and rack_aq[0].rack_level == 1, "Raf akvaryumu doğru katta")
			check(rack_aq.size() == 1 and rack_aq[0].look_target().y > 1.0, "Orta kat akvaryumu yerden yüksekte")
			check(_main.shop.counter != null, "Kasa yerleştirildi")
			check(_main.shop.shelves.size() == 1, "Raf yerleştirildi")
			var fish_nodes: int = 0
			for aq in _main.shop.aquariums:
				fish_nodes += aq.fish_nodes().size()
			check(fish_nodes == 16, "Balıklar sahnede (%d)" % fish_nodes)
			var p: Array = _main.shop.path(Vector3(0, 0, 8), _main.shop.counter.register_point())
			print("  yol: ", p)
			check(p.size() >= 2 and p[-1].distance_to(_main.shop.counter.register_point()) < 0.5, "Dışarıdan kasaya yol bulunur (%d nokta)" % p.size())
			_test_build_mode(game)
			_start_money = game.money
			game.day_ended.connect(func(r): _report = r)
			_test_customer_kinds(game)
			_start_money = game.money
			game.open_shop()
			check(game.phase == "open", "Dükkân açıldı")
			game.time_scale = 12.0
			_stage = "day"
		"day":
			# Kasaya gelen müşteriyle otomatik pazarlık: değerinin %110'u ile başla, karşı teklifte kabul et
			var c = _main.customer_at_register()
			if c:
				var h: Haggle = c.haggle if c.haggle else c.start_haggle()
				if h:
					var r: Dictionary = h.respond(int(h.value * 1.1))
					if r.result == Haggle.Result.ACCEPT:
						_main.complete_sale(c, r.price)
						_sales += 1
					elif r.result == Haggle.Result.COUNTER:
						_main.complete_sale(c, h.accept_offer())
						_sales += 1
				else:
					c.walk_out_angry()
			# Bakım: tokluk düşükse yem ver
			for t in game.tanks:
				if t.unlocked and t.food < 30.0 and game.stock.get("yem", 0) > 0:
					game.use_stock("yem")
					TankSim.feed(t)
			if not _report.is_empty():
				_stage = "report"
			elif _frame > 60 * 60 * 3:
				check(false, "Gün zaman aşımına uğramadan bitmeli")
				_stage = "done"
		"report":
			print("  Rapor: ", _report)
			check(_sales > 0, "En az bir satış yapıldı (%d)" % _sales)
			check(int(_report.revenue) > 0, "Ciro pozitif")
			check(_main.customers.is_empty(), "Gün sonunda dükkân boş")
			check(game.phase == "report" or game.phase == "over", "Gün raporu aşamasına geçildi")
			game.next_day()
			check(game.day == 2 and game.phase == "prep", "Ertesi güne geçildi")
			game.delete_save()
			_stage = "done"
		"done":
			print("\nSONUÇ: %d geçti, %d başarısız" % [passed, failures])
			quit(1 if failures > 0 else 0)
			return true
	return false


func _test_staff(game: Node) -> void:
	game.new_game("orta")
	check(game.applicants.size() == 10, "Her gün 10 iş başvurusu gelir")
	var models := {}
	for a in game.applicants:
		models[a.model] = true
	check(models.size() == 10 and ResourceLoader.exists(StaffDB.portrait(game.applicants[0].model)), "Adaylar farklı kişiler, portreleri var")
	var base: int = int(game.daily_expenses().salary)
	var a: Dictionary = game.applicants[0]
	check(game.hire(int(a.id), "kasiyer") == "", "Aday kasiyer olarak işe alınır")
	check(game.employees.kasiyer and game.staff_profile("kasiyer").name == a.name and game.applicants.size() == 9, "İşe alınan aday listeden çıkar")
	check(int(game.daily_expenses().salary) == base + int(a.wage), "Maaş adayın kendi günlük ücreti kadar (%d ₺)" % int(a.wage))
	check(game.hire(int(a.id), "bakimci") != "", "Aynı kişi iki işe birden alınamaz")
	a.skills.kasa = 10
	var e = load("res://scripts/world/employee.gd").new()
	e.role = "kasiyer"
	check(absf(e.cashier_delay() - 3.0) < 0.01, "Kasiyerlik 10 olan kasiyer 3 sn'de okutur")
	a.skills.kasa = 1
	check(e.cashier_delay() > 8.0, "Kasiyerlik 1 olan kasiyer yavaştır")
	a.skills.hiz = 10
	check(e.speed_mult() > 1.25, "Hızlı çalışan daha hızlı yürür")
	e.free()
	var b: Dictionary = game.applicants[0]
	game.hire(int(b.id), "kasiyer")
	check(game.staff_profile("kasiyer").name == b.name and game.applicants.has(a), "Yerine biri alınca eski kasiyer adaylara döner")
	game.save_game()
	game.staff = {}
	game.applicants = []
	game.load_game()
	var p: Dictionary = game.staff_profile("kasiyer")
	check(p.name == b.name and typeof(p.id) == TYPE_INT and typeof(p.skills.kasa) == TYPE_INT and game.applicants.size() == 9, "Personel ve başvurular kaydedilir")
	game.fire("kasiyer")
	check(not game.employees.kasiyer and int(game.daily_expenses().salary) == base, "İşten çıkarılınca maaş biter")
	var first: int = int(game.applicants[0].id)
	game.next_day()
	check(game.applicants.size() == 10 and int(game.applicants[0].id) != first, "Ertesi sabah yeni adaylar gelir")
	game.delete_save()
	game.new_game()


func _test_build_mode(game: Node) -> void:
	var hud = _main.hud
	var ts: float = game.time_scale
	hud.open_build_mode()
	check(hud.in_build_mode() and game.time_scale == 0.0, "Kurulum modunda oyun durur")
	var bm = hud.build_mode
	check(bm.cam.current, "Kurulum kamerası açılır")
	var hidden := 0
	for it in bm._cut:
		if (it[0] as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			hidden += 1
	check(hidden > 0, "Tavan ve öndeki duvarlar gizlenir (%d parça)" % hidden)
	var c: Node3D = _main.shop.counter
	var sp: Vector2 = bm.cam.unproject_position(c.global_position + Vector3(0, 0.9, 0))
	var uid: int = bm.pick(sp)
	check(uid == int(c.furniture_uid), "Ekranda tıklanan eşya seçilir")
	_main.builder.start_move(uid)
	check(_main.builder.active and _main.builder.aim_cam == bm.cam, "Seçilen eşya fareyle/parmakla taşınır")
	hud.close_build_mode()
	check(not hud.in_build_mode() and not _main.builder.active and game.time_scale == ts, "Kurulum modundan çıkınca oyun devam eder")
	for it in bm._cut:
		if is_instance_valid(it[0]) and (it[0] as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and it[1] != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			check(false, "Gizlenen parçalar geri gelmeli")
			break
	check(_main.player.camera.current, "Oyuncu kamerasına dönülür")


func _test_fishdb() -> void:
	check(FishDB.conflict_reason("beta", "lepistes") != "", "Beta + lepistes uyumsuz")
	check(FishDB.conflict_reason("japon", "neon") != "", "Japon + neon sıcaklık uyumsuz")
	check(FishDB.conflict_reason("melek", "neon") != "", "Melek neonları avlar")
	check(FishDB.conflict_reason("neon", "lepistes") == "", "Neon + lepistes uyumlu")
	check(FishDB.conflict_reason("beta", "beta") != "", "İki beta kavga eder")
	check(FishDB.market_value("diskus", 100, 1.0) > FishDB.market_value("diskus", 40, 1.0), "Sağlıklı balık daha değerli")
	check(FishDB.market_value("neon", 100, 1.0) > FishDB.market_value("neon", 100, 0.1), "Büyük balık daha değerli")
	for id in FishDB.ids():
		var s: Dictionary = FishDB.get_species(id)
		check(s.value > s.buy, "%s kârlı satılabilir" % s.name)
	check(FishDB.conflict_reason("palyaco", "neon") != "", "Tuzlu ve tatlı su balığı birlikte olmaz")
	check(FishDB.conflict_reason("palyaco", "cerrah") == "", "Palyaço + mavi cerrah uyumlu")
	check(FishDB.conflict_reason("pirana", "japon") != "", "Pirana diğer balıklara saldırır")
	check(FishDB.conflict_reason("aslan", "palyaco") != "", "Aslan balığı palyaçoyu yer")
	check(FishDB.get_species("koi").has("tail"), "Yeni türler varsayılan alanları alır")


func _test_furniture() -> void:
	var a := FurnitureDB.corners("kasa", Vector2.ZERO, 0.0)
	var b := FurnitureDB.corners("kasa", Vector2(0, 0.5), 0.0)
	var c := FurnitureDB.corners("kasa", Vector2(0, 3.0), 0.0)
	var d := FurnitureDB.corners("kasa", Vector2(1.0, 0.0), 90.0)
	check(FurnitureDB.polys_overlap(a, b), "Çakışan eşyalar algılanır")
	check(not FurnitureDB.polys_overlap(a, c), "Uzak eşyalar çakışmaz")
	check(FurnitureDB.polys_overlap(a, d), "Döndürülmüş eşya çakışması algılanır")
	check(TankSim.space_of("arowana") > TankSim.space_of("neon"), "Büyük balık daha çok yer kaplar")


func _test_haggle() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var h := Haggle.new(100, 0.5, 50.0, rng)
	check(h.offer < h.max_pay, "İlk teklif tavanın altında")
	var r: Dictionary = h.respond(h.offer)
	check(r.result == Haggle.Result.ACCEPT, "Teklif fiyatı söylenince kabul")
	# Aşırı fiyat sonunda müşteriyi kaçırır
	rng.seed = 2
	h = Haggle.new(100, 0.9, 50.0, rng)
	var left := false
	for i in 10:
		r = h.respond(400)
		if r.result == Haggle.Result.LEAVE:
			left = true
			break
	check(left, "Fahiş fiyatta müşteri gider")
	# Makul fiyatta çoğunlukla satış olur
	var accepted := 0
	for i in 50:
		rng.seed = 100 + i
		h = Haggle.new(100, 0.5, 50.0, rng)
		for k in 6:
			r = h.respond(105)
			if r.result != Haggle.Result.COUNTER:
				break
		if r.result == Haggle.Result.ACCEPT:
			accepted += 1
	check(accepted >= 35, "Değere yakın fiyatlar çoğunlukla kabul edilir (%d/50)" % accepted)
	# Karşı teklif artar
	rng.seed = 7
	h = Haggle.new(200, 0.6, 50.0, rng)
	var first: int = h.offer
	r = h.respond(400)
	check(r.result != Haggle.Result.COUNTER or h.offer >= first, "Karşı teklif düşmez")


func _test_tank_sim() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var t := TankSim.new_tank(0, true, 25.0)
	for i in 6:
		t.fish.append(TankSim.new_fish("neon", 0.8))
	# Temiz ve tok tank: balıklar sağlıklı kalır
	for m in 120:
		TankSim.step(t, 1.0, rng)
	check(TankSim.average_health(t) > 95.0, "Bakımlı tankta sağlık korunur")
	check(t.dirt > 8.0, "Balıklar suyu zamanla kirletir")
	# Çok kirli su sağlığı düşürür
	t.dirt = 95.0
	var h0: float = TankSim.average_health(t)
	for m in 60:
		TankSim.step(t, 1.0, rng)
	check(TankSim.average_health(t) < h0, "Kirli su sağlığı düşürür")
	TankSim.water_change(t)
	check(t.dirt < 50.0, "Su değişimi kiri azaltır")
	t.food = 90.0
	var extra := TankSim.feed(t)
	check(extra > 0.0, "Fazla yem suyu kirletir")
	# Yem çeşitleri: neonlar tropikal yemle tam, Japon balığı yemiyle yarım doyar
	t.food = 20.0
	TankSim.feed(t, "tropikal")
	check(abs(t.food - 60.0) < 0.01, "Uygun yem tam doyurur")
	t.food = 20.0
	TankSim.feed(t, "soguk")
	check(abs(t.food - 40.0) < 0.01, "Uygun olmayan yem az doyurur")
	check(FishDB.food_type("koi") == "soguk" and FishDB.food_type("palyaco") == "tropikal", "Türlerin yem tercihi")
	check(TankSim.best_food(t, {"yem": 1, "yem_japon": 5}) == "yem", "En uygun yem seçilir")
	check(TankSim.best_food(t, {"yem_japon": 2}) == "yem_japon", "Uygun yem yoksa eldeki verilir")
	check(TankSim.best_food(t, {}) == "", "Depoda yem yoksa boş döner")
	# Soğuk suda tropikal balık zorlanır
	var cold := TankSim.new_tank(1, true, 18.0)
	cold.temp = 18.0
	cold.fish.append(TankSim.new_fish("diskus", 0.8))
	for m in 120:
		TankSim.step(cold, 1.0, rng)
	check(TankSim.average_health(cold) < 80.0 or TankSim.living(cold).is_empty(), "Diskus soğuk suda zayıflar")
	# Kapasite
	var full := TankSim.new_tank(2, true)
	for i in TankSim.CAPACITY:
		full.fish.append(TankSim.new_fish("zebra"))
	check(TankSim.check_add(full, "zebra") != "", "Dolu tanka balık eklenemez")
	# Ölü balık kaldırma
	full.fish[0].alive = false
	check(TankSim.remove_dead(full) == 1, "Ölü balık çıkarılır")
	# Olgunlaşmamış su
	var raw := TankSim.new_tank(5, true, 25.0, false)
	raw.heater_on = true
	raw.fish.append(TankSim.new_fish("neon", 0.8))
	for m in 60:
		TankSim.step(raw, 1.0, rng)
	check(TankSim.average_health(raw) < 100.0, "Olgunlaşmamış suda balık zorlanır")
	check(raw.cycle > 0.0, "Su zamanla olgunlaşır")
	# Tuzlu su
	var sea := TankSim.new_tank(3, true, 26.0)
	check(TankSim.check_add(sea, "palyaco") != "", "Tatlı su tankına deniz balığı konmaz")
	check(TankSim.set_salt(sea, true) == "", "Boş tank tuzlu suya çevrilir")
	check(TankSim.check_add(sea, "palyaco") == "", "Tuzlu tanka palyaço konur")
	check(TankSim.check_add(sea, "neon") != "", "Tuzlu tanka neon konmaz")
	sea.fish.append(TankSim.new_fish("palyaco", 0.8))
	check(TankSim.set_salt(sea, false) != "", "Dolu tankın suyu değiştirilemez")
	var wrong := TankSim.new_tank(4, true, 26.0)
	wrong.fish.append(TankSim.new_fish("cerrah", 0.8))
	for m in 120:
		TankSim.step(wrong, 1.0, rng)
	check(TankSim.living(wrong).is_empty(), "Deniz balığı tatlı suda yaşayamaz")


func _test_meshes() -> void:
	for id in FishDB.ids():
		var m: ArrayMesh = MeshKit.fish_mesh(id)
		check(m != null and m.get_surface_count() == 1 and m.get_aabb().size.z > 0.0, "%s modeli üretildi" % id)
	check(MeshKit.rock(1, Vector3(0.2, 0.1, 0.15)).get_surface_count() == 1, "Kaya modeli üretildi")
	for id in ["beta", "japon", "melek", "koi", "pirana", "arowana", "palyaco", "cerrah", "mandarin", "aslan", "balon", "denizati"]:
		var t: Dictionary = Fish._model_template(id)
		var ok: bool = not t.is_empty() and t.mesh != null
		if ok:
			var size: Vector3 = (t.xf * t.mesh.get_aabb()).size
			ok = abs(size.z - float(FishDB.get_species(id).length)) < 0.02 or id == "denizati"
		check(ok, "%s gerçek modeli yüklendi ve boyu doğru" % id)
	for prop in ["props/akvaryum_dolabi", "props/kasa_tezgahi", "props/duvar_rafi", "props/agave", "decor/resif_kayasi", "decor/amfora"]:
		check(ResourceLoader.exists("res://assets/models/%s.glb" % prop), "%s modeli var" % prop)
	check(MeshKit.grass_clump(1, 6, 0.3).get_surface_count() == 1, "Bitki modeli üretildi")


func _test_adoption(game: Node) -> void:
	game.new_game()
	check(game.adoption.size() == 3, "Yeni oyunda sahiplendirme parkında 3 hayvan var")
	var pet: Dictionary = game.adoption[0]
	var m0: int = game.money
	check(game.care_adoption(int(pet.uid)) and game.money == m0 - game.ADOPT_CARE_COST, "Besleme mama parası düşer")
	check(not game.care_adoption(int(pet.uid)), "Aynı gün ikinci kez beslenmez")
	var fee: int = game.adoption_fee(pet)
	var m1: int = game.money
	check(game.adopt(int(pet.uid)) == fee and game.money == m1 + fee and game.adoption.size() == 2, "Sahiplendirme ücreti kasaya girer")
	var d: Dictionary = JSON.parse_string(JSON.stringify(game.to_dict()))
	game.new_game()
	check(game.from_dict(d) and game.adoption.size() == 2, "Sahiplendirme kayda girer")
	game._adoption_new_day()
	check(game.adoption.size() == 3, "Ertesi gün parka yeni hayvan gelir")
	for sp in ["yengec", "aksolotl", "mamba"]:
		check(FishDB.LAND_MODELS.has(sp) and ResourceLoader.exists(FishDB.LAND_MODELS[sp][0]), "%s modeli var" % sp)
	check(FishDB.habitat("mamba") == "kuru" and FishDB.habitat("aksolotl") == "su", "Mamba kuru, aksolotl sulu teraryumda")
	# Kedi & köpek bölmeleri: getir, fiyat ver, sat, kaydet
	game.new_game()
	game.money = 50000
	check(game.kennels.size() == 6 and game.kennels[0].is_empty(), "6 boş kedi-köpek bölmesi var")
	var m2: int = game.money
	check(game.order_kennel_pet(0, "shiba") and game.money == m2 - int(game.KENNEL_KINDS.shiba.buy), "Bölmeye Shiba getirildi")
	game.set_kennel_price(0, 15000)
	check(int(game.kennels[0].price) == 15000, "Satış fiyatı oyuncu tarafından belirlendi")
	var d2: Dictionary = JSON.parse_string(JSON.stringify(game.to_dict()))
	game.new_game()
	check(game.from_dict(d2) and str(game.kennels[0].kind) == "shiba" and int(game.kennels[0].price) == 15000, "Bölmeler kayda girer")
	var m3: int = game.money
	check(game.sell_kennel_pet(0) == 15000 and game.money == m3 + 15000 and game.kennels[0].is_empty(), "Satışta belirlenen fiyat kasaya girer")
	var sfx: Node = root.get_node("Sfx")
	check(sfx._streams.has("kapi_zili") and sfx._streams.has("akvaryum_fokurtu") and sfx._streams.has("kopek_havlama"), "Ses kayıtları yüklendi")
	var n_voice := 0
	for v in ["kadin_genc", "kadin_orta", "erkek_genc", "erkek_orta", "erkek_yasli"]:
		for i in range(1, 35):
			if ResourceLoader.exists("res://assets/sesler/konusma/%s_%02d.ogg" % [v, i]):
				n_voice += 1
	check(n_voice == 170, "170 Türkçe müşteri cümlesi var (%d)" % n_voice)
	check(sfx._streams.has("kopek_uluma") and sfx._streams.has("kedi_tislama"), "Köpek ve kedi ses çeşitleri yüklendi")


func _test_renovation(game: Node) -> void:
	game.new_game("orta", true)
	check(game.renovation.active and game.tutorial_step == 0 and game.renovation.spots.size() >= 14, "Yeni dükkân harap başlar, ilk görev temizlik")
	for sp in game.renovation.spots:
		game.renovation_clean(int(sp.id))
	game.check_goals()
	check(game.tutorial_step == 1, "Temizlik bitince boya adımı")
	game.renovation_paint()
	game.renovation_lights()
	check(not game.renovation.active and game.tutorial_step == 3, "Boya ve ışıklar bitince dükkân adam oldu")
	var d: Dictionary = game.to_dict()
	game.new_game("orta", true)
	game.from_dict(d)
	check(not game.renovation.get("active", false), "Onarım durumu kayıtla saklanır")
	game.new_game("orta")


func _test_new_items(game: Node) -> void:
	game.new_game("orta")
	game.money = 50000
	for pair in [["dokme_mama", "dokme_mama"], ["foto_kosesi", "foto_kosesi"], ["temizlik_arabasi", "temizlik_seti"]]:
		check(FurnitureDB.item(pair[0]).size() > 0 and ResourceLoader.exists("res://assets/models/props/%s.glb" % pair[1]), "Yeni eşya kayıtlı ve modeli var: " + pair[0])
	game.add_furniture("foto_kosesi", 0.0, 0.0, 0.0)
	game.phase = "open"
	game.minute = 10 * 60 + 59
	var f0: int = game.followers
	for i in 6:
		game.minute = 10 * 60 + 59 + i * 60
		game.advance_minute()
	check(game.followers > f0, "Fotoğraf köşesi takipçi getirir")
	game.phase = "prep"


func _test_modes(game: Node) -> void:
	game.new_game("kaos")
	check(game.mode == "kaos" and game.money == int(game.MODES.kaos.money), "Kaos modu başlangıç parası")
	var x0: int = game.store_xp
	game.add_xp(100)
	check(game.store_xp - x0 == 160, "Kaos modunda XP çarpanı")
	var d: Dictionary = game.to_dict()
	game.new_game("zor")
	check(game.mode == "zor" and game.daily_expenses().rent > game.RENT, "Zor modda kira yüksek")
	game.from_dict(d)
	check(game.mode == "kaos", "Mod kayıtla saklanır")
	game.new_game("orta")


func _test_calendar() -> void:
	check(CalendarDB.event_for({"year": 2027, "month": 4, "day": 23, "weekday": 5}).get("id", "") == "cocuk", "23 Nisan etkinliği")
	check(CalendarDB.event_for({"year": 2026, "month": 10, "day": 4, "weekday": 0}).get("adopt", 1.0) > 1.0, "4 Ekim'de yavru alıcısı artar")
	check(CalendarDB.event_for({"year": 2026, "month": 11, "day": 27, "weekday": 5}).get("id", "") == "efsane", "Kasımın son cuması Efsane Cuma")
	check(CalendarDB.event_for({"year": 2026, "month": 11, "day": 20, "weekday": 5}).is_empty(), "Sıradan gün etkinliksiz")
	check(CalendarDB.event_for({"year": 2026, "month": 3, "day": 21, "weekday": 6}).get("id", "") == "bayram", "Ramazan Bayramı")


func _test_mishaps(game: Node) -> void:
	game.new_game()
	var mis: Node = load("res://scripts/world/mishaps.gd").new()
	root.add_child(mis)
	var mess := Node3D.new()
	root.add_child(mess)
	mis._messes.append({"node": mess, "kind": "spill", "age": 0.0})
	var r0: float = game.reputation
	mis._finish_clean(null, mess)
	check(mis._messes.is_empty() and game.reputation > r0, "Pislik temizlenince itibar artar")
	mis.queue_free()


func _test_achievements(game: Node) -> void:
	game.new_game()
	var got: Array = []
	var cb := func(a): got.append(a.id)
	game.achievement.connect(cb)
	var m0: int = game.money
	game.record_sale(300, 300)
	game.check_achievements()
	check("ilk_satis" in got and game.money > m0 + 300, "İlk satış başarımı açıldı, ödül verildi")
	game.note_sold("neon")
	check(game.album_pct() > 0, "Albüm doluluğu artar")
	game.achievement.disconnect(cb)
	var d: Dictionary = game.to_dict()
	d.erase("achievements")
	d.day = 40
	var m1: int = game.money
	game.from_dict(d)
	check("gun_30" in game.achievements and game.money == int(d.money), "Eski kayıtta hak edilen başarımlar sessizce açılır (para vermez)")


func _test_goals(game: Node) -> void:
	game.new_game()
	check(game.tutorial_step == Goals.RENO_STEPS, "Yeni oyunda rehber başlar (harabesiz: kasa adımından)")
	game.money = 50000
	game.add_furniture("kasa", 5.6, 3.3, -90.0)
	var m0: int = game.money
	game.check_goals()
	check(game.tutorial_step == Goals.RENO_STEPS + 1 and game.money == m0 + Goals.STEP_MONEY, "Kasa koyunca rehber adımı geçti, ödül verildi")
	game.tutorial_step = -1
	game.check_goals()
	check(game.daily_goals.size() == 3 and game.goals_day == game.day, "Rehber bitince 3 günlük hedef")
	game.daily_goals = [{"id": "sales", "text": "2 satış yap", "stat": "sales", "check": "", "target": 2, "end": false, "done": false}]
	game.record_sale(100, 100)
	game.record_sale(100, 100)
	var m1: int = game.money
	game.check_goals()
	check(game.daily_goals[0].done and game.money > m1, "Günlük hedef tamamlandı ve ödül verildi")
	check(int(game.lifetime.sales) >= 2, "Toplam satış sayılır")
	var d: Dictionary = game.to_dict()
	d.erase("tutorial_step")
	game.from_dict(d)
	check(game.tutorial_step == -1, "Eski kayıtta rehber gösterilmez")


func _test_match(game: Node) -> void:
	game.new_game()
	var calm := {"kind": "bulldog", "trait": "sakin", "price": 9000}
	var apt := {"want": "kopek", "home": "daire", "life": "evde", "family": "cocuklu", "wish": "sakin", "budget": 12000, "name": "Test ailesi", "lines": []}
	var good: int = int(PetMatch.score(apt, calm).score)
	var bad: int = int(PetMatch.score(apt, {"kind": "doberman", "trait": "oyuncu", "price": 9000}).score)
	check(good >= 85 and bad < 40, "Uyum puanı: sakin bulldog dairedeki çocuklu aileye uygun (%d), doberman değil (%d)" % [good, bad])
	check(int(PetMatch.score({"want": "kedi", "home": "daire", "life": "evde", "family": "yalniz", "wish": "alerji", "budget": 20000}, {"kind": "sfenks", "price": 8000}).score) >= 85, "Alerjili eve tüysüz sfenks uyar")
	game.money = 50000
	game.licenses = LicenseDB.all_ids()
	game.order_kennel_pet(0, "bulldog")
	game.kennels[0].trait = "sakin"
	var m0: int = game.money
	var res: Dictionary = game.match_sale(0, apt)
	check(res.sold and game.kennels[0].is_empty() and game.money > m0 and int(res.tip) > 0, "İyi eşleşme satıldı ve bahşiş verildi")
	game.order_kennel_pet(1, "doberman")
	game.kennels[1].trait = "oyuncu"
	var res2: Dictionary = game.match_sale(1, apt)
	check(not res2.sold and not game.kennels[1].is_empty(), "Kötü eşleşmede aile vazgeçti")
	game.pet_returns.append({"day": game.day + 1, "pet": {"uid": 99, "kind": "shiba", "name": "Kiri", "age": "3 aylık", "price": 12000, "care": 70.0, "cared_day": 0, "day": 1, "trait": "merakli"}, "family": "X ailesi", "reason": "Dairede zor", "refund": 8400})
	var m1: int = game.money
	game.next_day()
	var back := false
	for k in game.kennels:
		if not k.is_empty() and str(k.name) == "Kiri":
			back = true
	check(back and game.money <= m1 - 8400 + 1000, "İade edilen yavru bölmeye döndü, para geri ödendi")


func _test_twitch(game: Node) -> void:
	var sfx: Node = root.get_node("Sfx")
	var once = sfx._once.get("kopek_nefes")
	check(once != null and not once.loop and sfx._streams["kopek_nefes"].loop, "Döngü sesi tek seferlik çalınınca tekrar etmez")
	game.new_game()
	var tw: Node = load("res://scripts/world/twitch_chat.gd").new()
	root.add_child(tw)
	tw._handle("@badge-info=;color=#1E90FF;display-name=AliVeli;mod=0 :aliveli!aliveli@aliveli.tmi.twitch.tv PRIVMSG #kanal :!gel")
	check(tw.queue.size() == 1 and tw.queue[0].display == "AliVeli", "IRC satırından !gel ile sıraya girdi")
	tw.receive("aliveli", "AliVeli", Color.WHITE, "!gel")
	check(tw.queue.size() == 1, "Aynı izleyici iki kez sıraya girmez")
	var v: Dictionary = tw.take_viewer()
	check(v.user == "aliveli" and tw.queue.is_empty(), "Sıradaki izleyici alındı")
	tw.receive("aliveli", "AliVeli", Color.WHITE, "!gel")
	check(tw.queue.is_empty(), "İzleyici 5 dk dolmadan tekrar gelemez")
	tw.receive("zeynep", "Zeynep", Color.WHITE, "!isim pamuk")
	game.money = 50000
	game.licenses.append("kopek")
	game.order_kennel_pet(0, "shiba")
	check(str(game.kennels[0].name) == "Pamuk", "İzleyicinin önerdiği isim yavruya verildi")
	var cl: String = tw.clean("amk eksik götür ananas siktir")
	check(cl == "*** eksik götür ananas ***", "Küfür süzgeci masum kelimelere dokunmaz (%s)" % cl)
	tw.queue_free()


func _test_licenses(game: Node) -> void:
	game.new_game()
	check(game.store_level() == 1 and game.has_license("tatli_su"), "Yeni oyun seviye 1, tatlı su ruhsatı hazır")
	check(game.is_unlocked("fish", "lepistes") and not game.is_unlocked("fish", "palyaco"), "Tuzlu su başta kilitli")
	check(game.is_unlocked("prod", "kopek_etli"), "Mama her zaman açık")
	check(not game.is_unlocked("kennel", "shiba"), "Köpek ruhsatsız gelmez")
	check(game.buy_license("kucuk_dostlar") != "", "Seviye yetmeden ruhsat alınamaz")
	var ups: Array = []
	var cb := func(lv): ups.append(lv)
	game.level_up.connect(cb)
	game.add_xp(260)
	check(game.store_level() == 2 and ups == [2], "XP ile seviye 2 ve kutlama sinyali")
	game.level_up.disconnect(cb)
	game.money = 10000
	check(game.buy_license("kucuk_dostlar") == "" and game.money == 9600, "Ruhsat parayla alındı")
	check(game.is_unlocked("fish", "hamster") and game.is_unlocked("furn", "hamster_kafesi"), "Ruhsat türü ve kafesi açtı")
	var xp0: int = game.store_xp
	game.record_sale(200, 200)
	check(game.store_xp > xp0, "Satış XP kazandırır")
	var d: Dictionary = game.to_dict()
	game.new_game()
	game.from_dict(d)
	check(game.has_license("kucuk_dostlar") and game.store_xp == d.store_xp, "Ruhsat ve XP kayıtla saklanır")
	d.erase("licenses")
	d.erase("store_xp")
	game.from_dict(d)
	check(game.has_license("nadir") and game.is_unlocked("kennel", "shiba"), "Eski kayıtta her şey açık gelir")


func _test_safe_save(game: Node) -> void:
	game.new_game()
	game.money = 1111
	check(game.save_game(), "Güvenli kayıt yazıldı")
	game.money = 2222
	game.save_game()
	check(FileAccess.file_exists(game.SAVE_BAK), "Önceki kayıt yedeğe alındı")
	check(not FileAccess.file_exists(game.SAVE_TMP), "Geçici kayıt dosyası kalmadı")
	# Asıl kayıt bozulursa (yazarken telefon kapandı) yedekten açılır
	var f := FileAccess.open(game.SAVE_PATH, FileAccess.WRITE)
	f.store_string("{\"money\": 99, \"tan")
	f.close()
	game.money = 0
	check(game.load_game() and game.money == 1111 and game.loaded_from_backup, "Bozuk kayıt yerine yedek yüklendi")
	check(game._read_save(game.SAVE_PATH).get("money", -1) == 1111, "Yedekten açılınca asıl kayıt onarıldı")
	check(game._read_save(game.SAVE_BAK).get("money", -1) == 1111, "Bozuk kayıt yedeğin üstüne yazılmadı")
	game.loaded_from_backup = false
	# Asıl kayıt hiç yoksa (yeniden adlandırma yarıda kaldı) yedek ya da geçici dosya kullanılır
	game.delete_save()
	check(not game.has_save(), "Kayıt silindi")
	game.money = 3333
	game.save_game()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(game.SAVE_PATH), ProjectSettings.globalize_path(game.SAVE_TMP))
	game.money = 0
	check(game.load_game() and game.money == 3333, "Yarım kalan kayıt kurtarıldı")
	game.loaded_from_backup = false


func _test_save(game: Node) -> void:
	game.new_game()
	var e: Dictionary = game.add_furniture("akvaryum_beyaz", 1.0, 1.0, 45.0)
	var tid: int = int(e.tank)
	game.tanks[tid].fish.append(TankSim.new_fish("neon"))
	game.money = 4321
	game.tanks[tid].dirt = 33.0
	var n: int = game.tanks[tid].fish.size()
	game.save_game()
	game.money = 0
	game.tanks[tid].fish.clear()
	check(game.load_game(), "Kayıt yüklendi")
	check(game.money == 4321, "Para kaydedildi")
	check(game.tanks[tid].fish.size() == n, "Balıklar kaydedildi")
	check(abs(float(game.tanks[tid].dirt) - 33.0) < 0.01, "Su durumu kaydedildi")
	check(typeof(game.tanks[tid].fish[0].uid) == TYPE_INT, "UID tam sayı olarak yüklendi")
	check(abs(float(game.furniture_by_uid(int(e.uid)).rot) - 45.0) < 0.01, "Mobilya konumu kaydedildi")
	check(game.sell_furniture(int(e.uid)) != "", "Dolu tank satılamaz")
	game.tanks[tid].fish.clear()
	var m0: int = game.money
	check(game.sell_furniture(int(e.uid)) == "" and game.money == m0 + 450, "Boş tank yarı fiyatına satılır")


## Entegrasyon testi için dükkânı kurar: kasa, 2 akvaryum (tam donanım), raf.
func _build_shop(game: Node) -> void:
	var b = _main.builder
	# Yerleştirme kuralları
	b.start_new("kasa")
	b.pos = Vector2(3.6, 2.4)
	b.rot = 270.0
	b._validate()
	check(b.valid, "Kasa boş alana konabilir")
	b.pos = Vector2(1.2, 4.2)
	b._validate()
	check(not b.valid, "Kapının önüne eşya konamaz")
	b.pos = Vector2(7.6, 0.0)
	b._validate()
	check(not b.valid, "Duvarın dışına eşya konamaz")
	b.cancel()
	var money0: int = game.money
	game.add_furniture("kasa", 3.6, 2.4, 270.0)
	var t1: Dictionary = game.add_furniture("akvaryum_ceviz", -2.6, -1.95, 0.0)
	var t2: Dictionary = game.add_furniture("akvaryum_beyaz", -4.35, 0.6, 90.0)
	var sh: Dictionary = game.add_furniture("duvar_rafi_m", 4.5, -1.0, 270.0)
	b.start_new("akvaryum_beyaz")
	b.pos = Vector2(-2.6, -1.95)
	b._validate()
	check(not b.valid, "Eşyalar üst üste konamaz")
	b.cancel()
	check(game.money == money0, "Doğrudan ekleme para harcamaz (test)")
	b.start_new("saksi_agave")
	b.pos = Vector2(-4.2, 3.0)
	b.rot = 30.0
	b._validate()
	var n0: int = game.furniture.size()
	check(b.confirm() and game.money == money0 - 120 and game.furniture.size() == n0 + 1, "Yerleştirince eşya parası ödenir")
	var plant: Dictionary = game.furniture[-1]
	b.start_move(int(plant.uid))
	b.pos = Vector2(-4.2, 2.0)
	b._validate()
	check(b.confirm() and abs(float(plant.z) - 2.0) < 0.01 and game.money == money0 - 120, "Eşya ücretsiz taşınır")
	b.start_new("kasa")
	b.pos = Vector2(0.0, 0.5)
	b._validate()
	check(not b.confirm(), "İkinci kasa alınamaz")
	b.cancel()
	for e in [t1, t2]:
		var t: Dictionary = game.tanks[int(e.tank)]
		check(t.cycle == 0.0 and str(t.gravel) == "" and not t.light, "Yeni tank çıplak gelir")
		t.gravel = "natural"
		t.heater_on = true
		t.light = true
		t.air = true
		t.filter = 2
		t.cycle = 100.0
		t.decor = ["kaya", "bitki", "bitki", "kok"]
	game.tanks[int(t2.tank)].heater = 21.0
	game.tanks[int(t2.tank)].heater_on = false
	var a: Dictionary = game.tanks[int(t1.tank)]
	for i in 6:
		a.fish.append(TankSim.new_fish("neon", 0.8))
	for i in 4:
		a.fish.append(TankSim.new_fish("lepistes", 0.8))
	for i in 3:
		game.tanks[int(t2.tank)].fish.append(TankSim.new_fish("japon", 0.8))
	game.add_stock("yem", 10)
	game.add_stock("filtre", 4)
	check(game.stock_shelf(int(sh.uid), "yem", 6) == 6, "Depodan rafa ürün dizilir")
	check(game.stock_shelf(int(sh.uid), "filtre", 4) == 4, "Rafa ikinci ürün dizilir")
	check(game.stock_shelf(int(sh.uid), "ilac", 3) == 0, "Depoda olmayan ürün dizilemez")
	# 3 katlı akvaryum rafı: orta kata akvaryum alınır, içine 3 neon
	var rk: Dictionary = game.add_furniture("tank_rafi", 0.6, -1.85, 0.0)
	check(game.buy_rack_tank(int(rk.uid), 1) == "", "Raf katına akvaryum alınır (sahne)")
	var rt: Dictionary = game.tanks[int(rk.tanks[1])]
	rt.gravel = "natural"
	rt.cycle = 100.0
	for i in 3:
		rt.fish.append(TankSim.new_fish("neon", 0.8))
	for t in game.tanks:
		game.tank_changed.emit(t.id)


func _test_shop_systems(game: Node) -> void:
	game.new_game()
	# Koliler
	game.add_delivery("yem", 23)
	check(game.boxes.size() == 3, "23 ürün 3 koli olarak gelir")
	var sh: Dictionary = game.add_furniture("duvar_rafi", 6.5, 0.0, -90.0)
	check(game.pick_box(int(game.boxes[0].uid)), "Koli alınır")
	check(not game.pick_box(int(game.boxes[0].uid)), "Aynı anda iki koli taşınamaz")
	check(game.carry_to_shelf(int(sh.uid)) == 10 and game.carrying.is_empty(), "Koli rafa dizilir")
	game.pick_box(int(game.boxes[0].uid))
	game.carry_to_depot()
	check(int(game.stock.get("yem", 0)) == 10, "Koli depoya konur")
	# Koli önce açılır, sonra tek tek dizilir
	game.add_delivery("yem", 3)
	var sh2: Dictionary = game.add_furniture("duvar_rafi", 6.5, 2.0, -90.0)
	game.pick_box(int(game.boxes[-1].uid))
	check(game.open_carry() and bool(game.carrying.open) and not game.open_carry(), "Koli bir kez açılır")
	var before: int = int(sh2.shelf.get("yem", 0))
	check(game.carry_one_to_shelf(int(sh2.uid)) == 1 and int(sh2.shelf.get("yem", 0)) == before + 1 and int(game.carrying.n) == 2, "Açık koliden rafa tek ürün dizilir")
	game.carry_one_to_shelf(int(sh2.uid))
	game.carry_one_to_shelf(int(sh2.uid))
	check(game.carrying.is_empty(), "Son ürün dizilince koli biter")
	# Koli yere bırakılır ve geri alınır
	game.pick_box(int(game.boxes[0].uid))
	var nb: int = game.boxes.size()
	game.drop_carrying(2.0, 1.0, 0.5)
	check(game.carrying.is_empty() and game.boxes.size() == nb + 1 and game.boxes[-1].has("pos"), "Koli yere bırakılır")
	check(game.pick_box(int(game.boxes[-1].uid)), "Yere bırakılan koli geri alınır")
	game.carry_to_depot()
	# Mağaza rafına akvaryum
	var wsh: Dictionary = game.add_furniture("duvar_rafi_m", -6.88, 2.9, 90.0)
	game.add_stock("kedi_etli", 40)
	game.stock_shelf(int(wsh.uid), "kedi_etli", 40)
	check(game.shelf_total(wsh) == 40, "Duvar rafı 40 ürün alır")
	check(game.place_shelf_tank(int(wsh.uid), 2) == "", "Raf katına akvaryum konur")
	check(game.shelf_capacity(wsh) == 32 and game.shelf_total(wsh) == 32, "Akvaryumlu kat ürün almaz, fazlası depoya döner")
	var stk: Dictionary = game.tanks[int(wsh.shelf_tanks["2"])]
	check(stk.unlocked and stk.light and TankSim.capacity(stk) == game.SHELF_TANK_CAP, "Raf akvaryumu ışıklı ve küçük")
	check(game.place_shelf_tank(int(wsh.uid), 2) != "", "Aynı kata ikinci akvaryum konmaz")
	stk.fish.append(TankSim.new_fish("neon"))
	check(game.remove_shelf_tank(int(wsh.uid), 2) != "", "Balıklı raf akvaryumu kaldırılamaz")
	stk.fish.clear()
	check(game.remove_shelf_tank(int(wsh.uid), 2) == "" and game.shelf_capacity(wsh) == 40, "Raf akvaryumu kaldırılır")
	# 18 bölmeli akvaryum duvarı hazır dolu gelir
	var tw: Dictionary = game.add_furniture("turk_akvaryum_rafi", 0.0, 1.0, 0.0)
	var all_ready: bool = tw.tanks.size() == 18
	for id in tw.tanks:
		var tt: Dictionary = game.tanks[int(id)]
		all_ready = all_ready and tt.unlocked and tt.light and str(tt.gravel) != "" and float(tt.cycle) >= 100.0
	check(all_ready, "18 bölmeli akvaryum duvarı suyla dolu gelir")
	check(TankSim.check_add(game.tanks[int(tw.tanks[0])], "neon") == "", "Dolu bölmeye hemen balık konabilir")
	# Akvaryum rafı
	var rk: Dictionary = game.add_furniture("tank_rafi", 0.0, -4.4, 0.0)
	check(rk.tanks.size() == 3, "Raf 3 kat tank kaydı açar")
	check(not game.tanks[int(rk.tanks[0])].unlocked, "Raf katları boş gelir")
	var rack_m0: int = game.money
	check(game.buy_rack_tank(int(rk.uid), 0) == "" and game.money == rack_m0 - game.RACK_TANK_PRICE, "Raf katına akvaryum alınır")
	var rt: Dictionary = game.tanks[int(rk.tanks[0])]
	check(rt.unlocked and rt.light and TankSim.capacity(rt) == game.RACK_TANK_CAP, "Raf akvaryumu ışıklı ve küçük")
	check(game.buy_rack_tank(int(rk.uid), 0) != "", "Dolu kata ikinci akvaryum konamaz")
	rt.fish.append(TankSim.new_fish("neon", 0.8))
	check(game.remove_rack_tank(int(rk.uid), 0) != "", "Balıklı raf akvaryumu kaldırılamaz")
	check(game.sell_furniture(int(rk.uid)) != "", "Balıklı raf satılamaz")
	rt.fish.clear()
	var saved: Dictionary = game.to_dict()
	check(game.from_dict(JSON.parse_string(JSON.stringify(saved))), "Raflı kayıt yüklenir")
	var rk2: Dictionary = game.furniture_by_uid(int(rk.uid))
	check(rk2.tanks.size() == 3 and typeof(rk2.tanks[0]) == TYPE_INT and game.tanks[int(rk2.tanks[0])].unlocked, "Raf katları kayıttan döner")
	rack_m0 = game.money
	check(game.sell_furniture(int(rk.uid)) == "" and game.money == rack_m0 + 450 / 2 + game.RACK_TANK_PRICE / 2, "Raf, üstündeki akvaryumla birlikte satılır")
	# Elektrik kesintisi
	var t: Dictionary = TankSim.new_tank(0, true, 28.0)
	t.temp = 28.0
	TankSim.power_on = false
	for m in 60:
		TankSim.step(t, 1.0, game.rng)
	TankSim.power_on = true
	check(t.temp < 28.0, "Elektrik kesilince su soğur")
	# Maaş ve genişleme
	var base: int = game.daily_expenses().total
	game.employees.kasiyer = true
	check(game.daily_expenses().total == base + game.SALARY.kasiyer, "Maaş giderlere eklenir")
	check(game.MAX_LEVEL == 0 and game.room_min_x() < -4.0, "Mağaza binası sabit (genişletme yok)")
	# Fiyatlar ve hava
	check(game.buy_price("neon") > 0 and game.price_mult.size() > 10, "Günlük fiyatlar hesaplanır")
	check(["gunesli", "bulutlu", "yagmurlu"].has(game.weather), "Hava durumu belirlenir")
	# Yarışma
	var tank: Dictionary = game.add_furniture("akvaryum_ceviz", 0, -4.4, 0)
	var tk: Dictionary = game.tanks[int(tank.tank)]
	tk.light = true
	tk.gravel = "natural"
	tk.decor = ["kaya", "bitki", "bitki", "kok", "amfora", "kilic_bitki"]
	tk.cycle = 100.0
	for sp in ["neon", "lepistes", "moli"]:
		tk.fish.append(TankSim.new_fish(sp, 0.9))
	var res: Dictionary = game.run_contest()
	check(res.score > 50 and res.place >= 1 and res.place <= 4, "Yarışma puanlanır (%d puan, %d.)" % [res.score, res.place])
	# Kredi ve şube
	var m0: int = game.money
	game.loan = {"days_left": 2, "daily": 600}
	game.branches = 1
	game.reputation = 70.0
	var exp_total: int = game.daily_expenses().total
	check(exp_total >= 600, "Kredi taksiti giderlere eklenir")
	game.end_day()
	check(int(game.loan.days_left) == 1, "Her akşam bir taksit ödenir")
	game.next_day()
	game.end_day()
	check(game.loan.is_empty(), "Taksitler bitince kredi kapanır")
	game.loan = {}
	game.branches = 0
	# Kampanya müşteri bekleme süresini kısaltır (daha çok müşteri)
	game.campaign = {}
	game.followers = 0
	# Kayıt
	game.settings.name = "NEMO PETSHOP"
	game.save_game()
	game.settings.name = "x"
	game.load_game()
	check(game.settings.name == "NEMO PETSHOP" and game.employees.kasiyer, "Dükkân ayarları kaydedilir")
	game.delete_save()


func _test_fish_systems(game: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# Üreme ve nadir yavru
	var t := TankSim.new_tank(0, true, 25.0)
	t.decor = ["kaya", "bitki", "bitki", "kok"]
	for i in 2:
		t.fish.append(TankSim.new_fish("lepistes", 0.9))
	var births := 0
	var rares := 0
	for day in 30:
		for m in 600:
			TankSim.step(t, 1.0, rng)
			t.food = 80.0
			t.dirt = 5.0
		births = t.fish.size() - 2
		if births >= 8:
			break
	for f in t.fish:
		if f.get("rare", false):
			rares += 1
	check(births > 0, "Bakımlı tankta balıklar yavrular (%d yavru)" % births)
	var rf := TankSim.new_fish("neon", 1.0)
	rf["rare"] = true
	check(FishDB.fish_value(rf) >= FishDB.market_value("neon", 100, 1.0) * 5, "Nadir balık çok daha değerli")
	# Karantina
	var shop_tank := TankSim.new_tank(1, true, 25.0)
	var carrier := TankSim.new_fish("neon", 0.8)
	carrier["carrier"] = true
	carrier["new"] = true
	shop_tank.fish.append(carrier)
	for m in 600:
		TankSim.step(shop_tank, 1.0, rng)
	check(shop_tank.sick, "Karantinasız taşıyıcı balık hastalık yayar")
	var q := TankSim.new_tank(2, true, 25.0)
	q.quarantine = true
	var c2 := TankSim.new_fish("neon", 0.8)
	c2["carrier"] = true
	c2["new"] = true
	q.fish.append(c2)
	for m in 200:
		TankSim.step(q, 1.0, rng)
	check(not q.sick and not c2.has("carrier") and not c2.has("new"), "Karantinada taşıyıcı tedavi edilir")
	# Taşıma
	var dst := TankSim.new_tank(3, true, 25.0)
	check(TankSim.move_fish(q, dst, "neon", 5) == 1 and dst.fish.size() == 1 and q.fish.is_empty(), "Balık tanklar arası taşınır")
	# Tedarikçi riskleri
	var carriers := 0
	for i in 400:
		if TankSim.supplier_fish("neon", rng).get("carrier", false):
			carriers += 1
	check(carriers > 20 and carriers < 120, "Tedarikçi balıklarının bir kısmı hastalık taşır (%d/400)" % carriers)
	# Teraryum
	var terra := TankSim.new_tank(5, true, 25.0)
	terra["kind"] = "teraryum"
	check(TankSim.check_add(terra, "kaplumbaga") == "", "Kaplumbağa teraryuma konur")
	check(TankSim.check_add(terra, "neon") != "", "Teraryuma balık konmaz")
	check(TankSim.check_add(TankSim.new_tank(6, true), "kaplumbaga") != "", "Akvaryuma kaplumbağa konmaz")
	# Kepçe oyunu: hedeflere tıklayınca başarı
	var tank := TankSim.new_tank(4, true, 25.0)
	for i in 3:
		tank.fish.append(TankSim.new_fish("neon", 0.8))
	for i in 3:
		tank.fish.append(TankSim.new_fish("lepistes", 0.8))
	var cg = ResourceLoader.load("res://scripts/ui/catch_game.gd", "", ResourceLoader.CACHE_MODE_IGNORE).new()
	root.add_child(cg)
	cg.size = Vector2(800, 360)
	cg.setup(tank, {"neon": 2})
	var result := [null]
	cg.finished.connect(func(ok): result[0] = ok)
	var wrong_time: float = cg.time_left
	for sp in cg._sprites:
		if sp.species == "lepistes":
			cg._try_catch(sp.pos)
			break
	check(cg.time_left < wrong_time, "Yanlış balık süre kaybettirir")
	for k in 2:
		for sp in cg._sprites:
			if sp.species == "neon":
				cg._try_catch(sp.pos)
				break
	check(result[0] == true, "Doğru balıkları yakalayınca kepçe oyunu kazanılır")
	cg.queue_free()


func _test_customer_kinds(game: Node) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Sorular doğru cevaplanabilir
	var ok_all := true
	for i in 30:
		var q: Dictionary = Quiz.make(rng, ["neon", "japon"])
		if q.answer < 0 or q.answer >= q.options.size():
			ok_all = false
	check(ok_all, "Bilgi sorularının doğru cevabı seçenekler içinde")
	var c = _main.spawn_customer()
	c.question = {"text": "x", "options": ["a", "b"], "answer": 1, "explain": ""}
	var m0: int = game.money
	check(c.answer_question(1) and game.money > m0, "Doğru cevap bahşiş kazandırır")
	# Hırsız: kamera yokken ürün kaybolur
	var sh = _main.shop.shelves[0]
	var before: int = game.shelf_total(sh.entry())
	var th = _main.spawn_customer()
	th.make_thief()
	th._evaluate_shelf(sh)
	check(game.shelf_total(sh.entry()) < before and game.stats.stolen > 0, "Kamerasız dükkânda hırsız ürün çalar")
	# Şikâyet: iade para düşürür
	var cm = _main.spawn_customer()
	cm.make_complainer({"name": "Mert", "amount": 50, "species": "neon"})
	var m1: int = game.money
	_main.resolve_complaint(cm, true)
	check(game.money == m1 - 50, "Şikâyette iade parası ödenir")
	# Müdavim ziyaret sayısı artar
	var reg: Dictionary = game.regulars[0]
	var v0: int = int(reg.visits)
	var rc = _main.spawn_customer()
	rc.make_regular(reg)
	check(int(reg.visits) == v0 + 1 and rc.profile.title == reg.name, "Müdavim tanınır")
	# Çocuk tanka vurunca balıklar strese girer
	var kid = _main.spawn_customer()
	kid.make_child()
	var aq = _main.shop.aquariums[0]
	var t: Dictionary = game.tanks[aq.tank_id]
	var h0: float = TankSim.average_health(t)
	kid._evaluate_tank(aq)
	kid.state = 2  # LOOK
	for i in 30:
		kid._process(0.1)
	check(TankSim.average_health(t) < h0, "Çocuk cama vurunca balıklar strese girer")
	kid.interact(_main.player)
	check(kid._tapping <= 0.0, "Çocuk uyarılınca durur")
	for cc in [c, th, cm, rc, kid]:
		if is_instance_valid(cc):
			_main.customers.erase(cc)
			_main.queue.erase(cc)
			cc.queue_free()
	for tk in game.tanks:
		for f in tk.fish:
			f.health = 100.0


func _test_markup(game: Node) -> void:
	game.new_game()
	check(is_equal_approx(game.get_markup("neon"), 1.0), "Varsayılan satış çarpanı 1")
	game.set_markup("neon", 1.5)
	check(is_equal_approx(game.get_markup("neon"), 1.5) and game.price_reject_chance("neon") > 0.4, "Pahalı fiyat vazgeçme olasılığını artırır")
	game.set_markup("neon", 9.0)
	check(is_equal_approx(game.get_markup("neon"), 3.0), "Çarpan en fazla 3")
	game.set_markup("mama", 0.8)
	check(game.price_reject_chance("mama") < 0.0, "İndirim alımı kolaylaştırır")
	var d: Dictionary = JSON.parse_string(JSON.stringify(game.to_dict()))
	game.new_game()
	game.from_dict(d)
	check(is_equal_approx(game.get_markup("neon"), 3.0) and is_equal_approx(game.get_markup("mama"), 0.8), "Fiyatlar kayıtla saklanır")
	game.new_game()


func _test_vet(game: Node) -> void:
	game.new_game()
	game.money = 99999
	check(game.order_kennel_pet(0, "shiba"), "Bölmeye hayvan gelir")
	var v0: int = game.kennel_value(game.kennels[0])
	var cost: int = game.vet_cost()
	var m0: int = game.money
	check(game.call_vet() and game.money == m0 - cost, "Veteriner ücreti ödenir")
	check(game.kennels[0].asi and float(game.kennels[0].care) == 100.0, "Bölmedeki hayvan aşılanır, bakımı tamamlanır")
	check(game.kennel_value(game.kennels[0]) > v0, "Aşılı hayvanın değeri artar")
	check(not game.call_vet(), "Veteriner günde bir kez gelir")
	game.new_game()


func _test_delivery(game: Node) -> void:
	game.new_game()
	game.add_delivery("kedi_etli", 5)
	check(game.boxes.size() == 1 and game.incoming.is_empty(), "İlk gün sipariş anında gelir")
	game.boxes.clear()
	game.day = 2
	game.minute = 8 * 60 + 40
	game.add_delivery("kedi_etli", 5)
	check(game.boxes.is_empty() and game.incoming.size() == 1 and int(game.incoming[0].minute) == 600, "Sabah siparişi 10:00 kargosuyla gelir")
	game.phase = "open"
	game.minute = 599
	game.advance_minute()
	check(game.boxes.size() == 1 and game.incoming.is_empty(), "Saat 10:00'da koli kapıya gelir")
	game.minute = 16 * 60
	game.add_delivery("kopek_etli", 3)
	check(int(game.incoming[0].minute) == -1, "Öğleden sonra siparişi ertesi sabah gelir")
	var d: Dictionary = JSON.parse_string(JSON.stringify(game.to_dict()))
	game.new_game()
	game.from_dict(d)
	check(game.incoming.size() == 1, "Yoldaki kargo kayıtla saklanır")
	game.next_day()
	check(game.incoming.is_empty() and game.boxes.size() >= 1, "Ertesi sabah kargo kapıda")
	game.new_game()
