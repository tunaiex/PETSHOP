extends Node
## Oyunun genel durumu: para, zaman, itibar, stok, tanklar, kayıt.

signal money_changed(value: int)
signal time_changed(minute: int)
signal phase_changed(phase: String)
signal notify(text: String, kind: String)
signal tank_changed(id: int)
signal stock_changed()
signal day_ended(report: Dictionary)
signal furniture_changed()
signal boxes_changed()
signal carry_changed()
signal carry_opened()              ## eldeki kolinin kapağı açıldı
signal carry_item_placed(shelf_uid: int, pid: String)   ## koliden rafa bir ürün kondu
signal settings_changed()
signal power_changed(on: bool)
signal adoption_changed()
signal kennels_changed()
signal xp_changed(xp: int)
signal level_up(level: int)
signal licenses_changed()
signal goals_changed()
signal achievement(info: Dictionary)

const SAVE_PATH := "user://kayit.json"
const OPEN_MINUTE := 9 * 60
const CLOSE_MINUTE := 19 * 60
const PREP_MINUTE := 8 * 60 + 30
const SECONDS_PER_MINUTE := 1.0
const RENT := 300
const RENT_GROWTH := 25 ## Kira her gün artar (enflasyon!)
const START_MONEY := 4000
const SALARY := {"kasiyer": 180, "bakimci": 140}
const EXPAND_COST := [6000, 9000]
const MAX_LEVEL := 0 ## Mağaza binası sabit: genişletme yok
const BOX_SIZE := 10
const BRANCH_COST := 25000
const LOANS := [[5000, 10, 600], [15000, 10, 1750]] ## tutar, gün, günlük taksit
const WALL_COLORS := [
	["Kırık beyaz", Color(0.86, 0.88, 0.84), Color(0.50, 0.36, 0.24)],
	["Okyanus mavisi", Color(0.62, 0.78, 0.86), Color(0.22, 0.32, 0.42)],
	["Nane yeşili", Color(0.72, 0.86, 0.76), Color(0.42, 0.33, 0.24)],
	["Kum beji", Color(0.9, 0.83, 0.7), Color(0.45, 0.3, 0.2)],
	["Antrasit", Color(0.32, 0.34, 0.37), Color(0.18, 0.18, 0.2)],
]
## Zemin seçenekleri: tex = dokulu PBR malzeme, yoksa prosedürel ahşap (a/b renkleri)
const FLOOR_TYPES := [
	["Terrazzo karo", Color(1, 1, 1), Color(1, 1, 1), "terrazzo"],
	["Beyaz mermer", Color(1, 1, 1), Color(1, 1, 1), "marble"],
	["Meşe parke", Color(0.62, 0.45, 0.30), Color(0.48, 0.33, 0.21), ""],
	["Koyu ceviz", Color(0.36, 0.24, 0.16), Color(0.26, 0.17, 0.11), ""],
	["Endüstriyel beton", Color(1, 1, 1), Color(1, 1, 1), "concrete"],
]
const REGULAR_NAMES := ["Hüseyin Amca", "Ayşe Hanım", "Mert", "Zeynep", "Kemal Usta", "Elif Teyze"]

var money: int = START_MONEY
var day: int = 1
var minute: float = PREP_MINUTE
var phase: String = "prep" ## prep | open | closing | report | over
var reputation: float = 50.0
var debt_days: int = 0
var stock: Dictionary = {}   ## Depo (arka oda). Raftaki ürünler mobilya kaydında durur.
const RACK_TANK_PRICE := 420 ## Raf katına konan ışıklı akvaryum
const RACK_TANK_CAP := 8      ## Raf akvaryumunun yer kapasitesi
const SHELF_TANK_PRICE := 260 ## Mağaza rafının bir katına konan küçük ışıklı akvaryum
const SHELF_TANK_CAP := 5
var tanks: Array = []        ## Satılan tanklar silinmez, "unlocked=false" olur (id'ler sabit kalsın)
var furniture: Array = []    ## {"uid","type","x","z","rot", "tank"?, "shelf"?}
var _fuid: int = 1

# --- Dükkân
var settings: Dictionary = {"wall": 0, "floor": 0, "name": "AEGEAN PET SHOP", "catch_game": true}
var shop_level: int = 0
var employees: Dictionary = {"kasiyer": false, "bakimci": false}
var staff_spent: Dictionary = {}   ## gün -> görevlinin otomatik siparişe harcadığı para
var staff: Dictionary = {}         ## rol -> işe alınan kişinin profili (StaffDB.make)
var applicants: Array = []         ## bugünkü iş başvuruları
var _cand_id := 1
signal staff_changed()
var boxes: Array = []        ## Kapıya gelen koliler {"uid","pid","n"}
var carrying: Dictionary = {}## Oyuncunun elindeki koli
var _buid: int = 1
# --- Günlük durum
var weather: String = "gunesli" ## gunesli | bulutlu | yagmurlu
var power_out: bool = false
var events_today: Dictionary = {}
var price_mult: Dictionary = {}
## PatiGram (oyun içi sosyal medya) akışı: en yeni başta.
## {"user","text","img","likes","day","mine","comments":[[user, text], ...]}
var social: Array = []
signal social_changed()
const SOCIAL_MAX := 40
const SOCIAL_USERS := ["ayse.kaya", "mert_34", "zeynep.pati", "can.akvaryum", "elif_ve_pamuk", "burak.dogsofizmir",
	"selin.kedileri", "emre.balikci", "deniz_ve_karabas", "gizem.meow", "onur.aquascape", "ipek_bulut", "kaan.retriever", "melis.minnos"]
const PORTRAITS := {"alman_kurdu": "kopek_alman_kurdu", "shiba": "kopek_shiba", "labrador": "labrador", "yavru": "labrador",
	"munchkin": "kedi_munchkin", "sfenks": "kedi_sfenks", "kedi": "kedi_sfenks", "kopek": "kopek_melez",
	"cennet_papagani": "cennet_papagani", "hamster": "hamster",
	"corgi": "kopek_corgi", "bulldog": "kopek_bulldog", "doberman": "kopek_doberman", "chihuahua": "kopek_chihuahua", "tavsan": "tavsan"}

## Oyuncunun belirlediği satış fiyatı çarpanı: tür/ürün id -> 0.5..3.0 (1.0 = piyasa fiyatı)
var markup: Dictionary = {}
var campaign: Dictionary = {}    ## {"target": "fish"|"products", "pct": 20}
var photos_today: Array = []
# --- Müşteriler
var regulars: Array = []         ## {"name","loyalty","visits"}
var complaints: Array = []       ## {"name","amount","species"}
var special_orders: Array = []   ## {"id","name","species","qty","due","done"}
# --- Ekonomi
var followers: int = 0
var loan: Dictionary = {}        ## {"days_left","daily"}
var branches: int = 0
var stats: Dictionary = {}
var time_scale: float = 1.0
var rng := RandomNumberGenerator.new()

var _accum: float = 0.0
## Zorluk modu: yeni oyunda seçilir, kayıtla saklanır
const MODES := {
	"orta": {"name": "Orta", "desc": "Dengeli: rahat başlangıç, normal kira ve müşteri.", "money": 4000, "rent": 1.0, "spawn": 1.0,
		"thief": 1.0, "mishap": 1.0, "rep_loss": 1.0, "xp": 1.0, "power": 0.18, "rain": 0.12, "picky": 1.0},
	"zor": {"name": "Zor", "desc": "Az para, yüksek kira, titiz müşteriler. Her hata pahalı.", "money": 2500, "rent": 1.35, "spawn": 0.9,
		"thief": 1.6, "mishap": 1.4, "rep_loss": 1.4, "xp": 1.25, "power": 0.25, "rain": 0.18, "picky": 1.35},
	"kaos": {"name": "Kaos", "desc": "Kalabalık, hırsızlar, kaçan hamsterler, çamur, taşan akvaryumlar, elektrik kesintisi. Yayın için!",
		"money": 5000, "rent": 1.1, "spawn": 1.8, "thief": 3.0, "mishap": 3.5, "rep_loss": 1.0, "xp": 1.6, "power": 0.45, "rain": 0.4, "picky": 1.0},
}
var mode: String = "orta"
## Harap başlangıç: {"active", "spots": [{id, kind, x, z, rot, y?, w?, l?}], "cleaned": [id], "painted", "lights"}
var renovation: Dictionary = {}
var store_xp: int = 0            ## dükkân deneyimi (LicenseDB.LEVEL_XP)
var tutorial_step: int = -1      ## ilk gün rehberinin adımı (-1: bitti)
var daily_goals: Array = []      ## bugünün hedefleri (Goals.make_daily)
var goals_day: int = 0
var lifetime: Dictionary = {}    ## toplam: sales, revenue, kennel_sales, species {id: adet}
var achievements: Array = []     ## açılan başarım id'leri
var _goal_t: float = 0.0
var licenses: Array = []         ## sahip olunan ruhsat id'leri


func _ready() -> void:
	rng.randomize()
	if not load_game():
		new_game()


# ---------------------------------------------------------------- Sahiplendirme köşesi
## Dükkânın önündeki oyun parkında yuva bekleyen hayvanlar.
## Her biri: {"uid", "kind" (kopek|yavru|kedi), "name", "age", "care" (0-100), "cared_day"}
var adoption: Array = []
var _auid: int = 1
const ADOPT_MAX := 3
const ADOPT_KINDS := {
	"kopek": {"title": "Köpek", "fee": 600, "names": ["Karabaş", "Zeytin", "Paşa", "Duman", "Fındık", "Boncuk"], "ages": ["1 yaşında", "2 yaşında", "3 yaşında"]},
	"yavru": {"title": "Köpek yavrusu", "fee": 900, "names": ["Bal", "Pofuduk", "Tarçın", "Kurabiye", "Cookie"], "ages": ["2 aylık", "3 aylık", "4 aylık"]},
	"kedi": {"title": "Kedi", "fee": 750, "names": ["Pamuk", "Sütlaç", "Mırmır", "Lokum", "Pembe"], "ages": ["6 aylık", "1 yaşında", "2 yaşında"]},
}
const ADOPT_CARE_COST := 15   ## Günlük mama ve bakım


# ---------------------------------------------------------------- Kedi & köpek bölmeleri (eski depo)
## Satılık köpek ve kediler. Fiyatı oyuncu belirler; müşteri fiyat değerine yakınsa alır.
## Her bölme: {} (boş) ya da {"uid","kind","name","age","price","care","cared_day","day"}
const KENNEL_COUNT := 6
const KENNEL_KINDS := {
	"alman_kurdu": {"title": "Alman Kurdu yavrusu", "buy": 4500, "value": 9000, "dog": true, "names": ["Kurt", "Rex", "Duman", "Asi"], "ages": ["3 aylık", "4 aylık"]},
	"shiba": {"title": "Shiba Inu yavrusu", "buy": 6000, "value": 12000, "dog": true, "names": ["Hachi", "Mochi", "Kiri", "Tofu"], "ages": ["3 aylık", "5 aylık"]},
	"labrador": {"title": "Labrador yavrusu", "buy": 3500, "value": 7000, "dog": true, "names": ["Bal", "Cookie", "Fındık", "Max"], "ages": ["2 aylık", "3 aylık"]},
	"corgi": {"title": "Corgi yavrusu", "buy": 5200, "value": 10500, "dog": true, "names": ["Waffle", "Kurabiye", "Sosis", "Kraliçe"], "ages": ["3 aylık", "4 aylık"]},
	"bulldog": {"title": "İngiliz Bulldog yavrusu", "buy": 5500, "value": 11000, "dog": true, "names": ["Tosun", "Patates", "Gofret", "Churchill"], "ages": ["2 aylık", "3 aylık"]},
	"doberman": {"title": "Doberman yavrusu", "buy": 5000, "value": 10000, "dog": true, "names": ["Zeus", "Kara", "Rocky", "Tyson"], "ages": ["3 aylık", "4 aylık"]},
	"chihuahua": {"title": "Chihuahua (kostümlü)", "buy": 2500, "value": 5800, "dog": true, "names": ["Pıtırcık", "Lokum", "Biber", "Prenses"], "ages": ["3 aylık", "5 aylık"]},
	"munchkin": {"title": "Munchkin kedi", "buy": 3000, "value": 6500, "dog": false, "names": ["Minnoş", "Tekir", "Boncuk", "Kısa"], "ages": ["3 aylık", "4 aylık"]},
	"sfenks": {"title": "Sfenks (tüysüz) kedi", "buy": 4000, "value": 8500, "dog": false, "names": ["Kel", "Pembe", "Gizem", "Nil"], "ages": ["4 aylık", "6 aylık"]},
}
var kennels: Array = []
var _kuid: int = 1
var pet_name_queue: Array = []
var pet_returns: Array = []      ## kötü eşleşen satışlar: {"day", "pet", "reason", "refund", "family"}   ## yayıncı modu: izleyicilerin önerdiği isimler {"name","by"}


func kennel_reset() -> void:
	kennels = []
	for i in KENNEL_COUNT:
		kennels.append({})


## Bölmeye yeni hayvan getirir (toptancıdan); satış fiyatı varsayılan olarak piyasa değeri.
func order_kennel_pet(slot: int, kind: String) -> bool:
	if slot < 0 or slot >= kennels.size() or not (kennels[slot] as Dictionary).is_empty():
		return false
	var info: Dictionary = KENNEL_KINDS[kind]
	if not spend(int(info.buy)):
		return false
	var names: Array = info.names
	var pet_name: String = names[randi() % names.size()]
	if not pet_name_queue.is_empty():
		var v: Dictionary = pet_name_queue.pop_front()
		pet_name = str(v.name)
		notify.emit("Yeni yavrunun adını %s koydu: %s!" % [v.by, pet_name], "good")
	kennels[slot] = {"uid": _kuid, "kind": kind, "name": pet_name, "age": info.ages[randi() % info.ages.size()],
		"price": int(info.value), "care": 70.0, "cared_day": 0, "day": day, "trait": PetMatch.random_trait(rng)}
	_kuid += 1
	kennels_changed.emit()
	notify.emit("%s bölmesine yerleşti. Satış fiyatını bölmeye bakarak ayarlayabilirsin." % info.title, "good")
	return true


func social_post(user: String, text: String, img: String, likes: int, mine: bool = false, comments: Array = []) -> void:
	social.push_front({"user": user, "text": text, "img": img, "likes": likes, "day": day, "mine": mine, "comments": comments})
	while social.size() > SOCIAL_MAX:
		social.pop_back()
	social_changed.emit()


static func portrait(kind: String) -> String:
	var p := "res://assets/ui/sosyal/%s.jpg" % str(PORTRAITS.get(kind, kind))
	return p if ResourceLoader.exists(p) else ""


func _social_user() -> String:
	return SOCIAL_USERS[rng.randi_range(0, SOCIAL_USERS.size() - 1)]


## Her sabah: dünkü güne göre müşterilerin paylaşımları, oyuncunun gönderilerine yeni beğeniler
func _social_new_day() -> void:
	for p in social:
		if p.get("mine", false) and int(p.day) >= day - 3:
			p.likes = int(p.likes) + rng.randi_range(3, 25) + followers / 200
	var shop: String = str(settings.get("name", "AEGEAN PET SHOP"))
	var tag := "@" + shop.to_lower().replace(" ", "")
	var good: bool = reputation >= 45.0
	var pool: Array = []
	if good:
		pool += [["%s'tan aldığım balıklar bir haftadır çok sağlıklı. Akvaryum pırıl pırıl!" % tag, "neon"],
			["Mahallenin en temiz pet shop'u %s. Personel çok ilgili." % tag, "hamster"],
			["Kızım hamsterına bayıldı! Teşekkürler %s" % tag, "hamster"],
			["Papağanımız konuşmaya başladı galiba :) %s" % tag, "cennet_papagani"]]
	else:
		pool += [["%s'ta tanklar biraz bakımsızdı, umarım düzelir." % tag, ""],
			["Kasada çok bekledik. %s daha hızlı olmalı." % tag, ""]]
	pool += [["Sabah yürüyüşü tamam, şimdi mama vakti!", "kopek"], ["Pazar keyfi: koltuk bizim.", "kedi"],
		["Yeni tasmasıyla parkın yıldızı oldu.", "shiba"], ["Uykucu prensesimiz.", "munchkin"]]
	pool.shuffle()
	for i in rng.randi_range(1, 2):
		var it: Array = pool[i]
		var img: String = portrait(it[1]) if it[1] != "" else ""
		if it[1] in FishDB.ids() and img == "":
			img = "res://assets/ui/icons/fish_%s.png" % it[1]
		social_post(_social_user(), it[0], img, rng.randi_range(12, 240), false,
			[[_social_user(), ["Çok tatlı!", "Maşallah", "Ben de oradan aldım", "Adres neresi?", "Bayıldım"][rng.randi_range(0, 4)]]])


## Yeni oyunda akış boş kalmasın: açılış duyurusu ve mahalleden birkaç gönderi
func _social_seed() -> void:
	social_post(_social_user(), "Sabah parkta yeni arkadaşlar edindik.", portrait("labrador"), rng.randi_range(40, 140), false, [[_social_user(), "Çok tatlı!"]])
	social_post(_social_user(), "Bizim hanım yine koltuğu kaptı.", portrait("munchkin"), rng.randi_range(60, 220), false, [[_social_user(), "Bacaklarına bayıldım"]])
	social_post("", "Kapılarımızı açtık! Akvaryum, kedi, köpek, kuş... Hepsi mahallenin yeni pet shop'unda. Bekleriz!",
		"res://assets/ui/baslangic_poster.jpg", rng.randi_range(20, 60), true, [[_social_user(), "Hayırlı olsun!"], [_social_user(), "Yarın uğrarım"]])


func get_markup(id: String) -> float:
	return float(markup.get(id, 1.0))


func set_markup(id: String, m: float) -> void:
	m = snappedf(clampf(m, 0.5, 3.0), 0.05)
	if is_equal_approx(m, 1.0):
		markup.erase(id)
	else:
		markup[id] = m
	stock_changed.emit()


## Pahalı fiyata müşterinin vazgeçme olasılığı (ucuzsa negatif: daha kolay alır)
func price_reject_chance(id: String) -> float:
	var m := get_markup(id)
	if m <= 1.0:
		return -(1.0 - m) * 0.8
	return clampf((m - 1.0) * 0.9 * float(mode_cfg().picky), 0.0, 0.95)


func set_kennel_price(slot: int, price: int) -> void:
	if slot >= 0 and slot < kennels.size() and not (kennels[slot] as Dictionary).is_empty():
		kennels[slot].price = clampi(price, 100, 99999)
		kennels_changed.emit()


func care_kennel(slot: int) -> bool:
	var k: Dictionary = kennels[slot]
	if k.is_empty():
		return false
	if int(k.cared_day) == day:
		notify.emit("%s bugün zaten beslendi." % k.name, "info")
		return false
	if not spend(ADOPT_CARE_COST * 2):
		return false
	k.care = min(100.0, float(k.care) + 35.0)
	k.cared_day = day
	kennels_changed.emit()
	return true


## Müşterinin gözünde hayvanın değeri (bakım düşükse değer düşer)
func kennel_value(k: Dictionary) -> int:
	var v: float = float(KENNEL_KINDS[k.kind].value) * (0.7 + float(k.care) / 100.0 * 0.4)
	if k.get("asi", false):
		v *= 1.12     # aşılı, karnesi hazır hayvan daha değerli
	return int(v)


# ---------------------------------------------------------------- Veteriner
## Veteriner günde bir kez çağrılır: bölme ve parktaki hayvanları muayene eder, aşılar (karne),
## hasta tankları ilaçlar, halsiz balıkları toparlar. Ücret hasta sayısına göre.
const VET_BASE := 250
var vet_day: int = 0


func vet_patients() -> Dictionary:
	var pets := 0
	for k in kennels:
		if not k.is_empty() and (float(k.care) < 90.0 or not k.get("asi", false)):
			pets += 1
	for a in adoption:
		if float(a.care) < 90.0:
			pets += 1
	var tanks_sick := 0
	var weak := 0
	for t in tanks:
		if t.get("sick", false):
			tanks_sick += 1
		for f in t.get("fish", []):
			if f.get("alive", true) and float(f.get("health", 100.0)) < 60.0:
				weak += 1
	return {"pets": pets, "tanks": tanks_sick, "fish": weak}


func vet_cost() -> int:
	var p := vet_patients()
	return VET_BASE + int(p.pets) * 120 + int(p.tanks) * 150 + int(p.fish) * 15


func call_vet() -> bool:
	if vet_day == day:
		notify.emit("Veteriner bugün zaten geldi.", "info")
		return false
	var p := vet_patients()
	if int(p.pets) + int(p.tanks) + int(p.fish) == 0:
		notify.emit("Herkes sağlıklı, veterinere gerek yok.", "info")
		return false
	if not spend(vet_cost()):
		return false
	vet_day = day
	for k in kennels:
		if not k.is_empty():
			k.care = 100.0
			k.asi = true
	for a in adoption:
		a.care = max(float(a.care), 95.0)
	for t in tanks:
		t.sick = false
		t.sick_level = 0.0
		for f in t.get("fish", []):
			if f.get("alive", true):
				f.health = max(float(f.get("health", 100.0)), 85.0)
	kennels_changed.emit()
	adoption_changed.emit()
	change_reputation(1.0)
	notify.emit("Veteriner muayeneyi bitirdi: %d hayvan aşılandı, %d tank ilaçlandı." % [int(p.pets), int(p.tanks)], "good")
	return true


## Satış: para kasaya, bölme boşalır
## Eşleştirmeli satış: oyuncunun önerdiği yavruyu başvuru sahibi alır mı?
## Döner: {"sold": bool, "score": int, "tip": int, "price": int, "result": PetMatch.score(..)}
func match_sale(slot: int, applicant: Dictionary) -> Dictionary:
	var k: Dictionary = kennels[slot]
	if k.is_empty():
		return {"sold": false, "score": 0}
	var r: Dictionary = PetMatch.score(applicant, k)
	var sc: int = int(r.score)
	lifetime.best_match = maxi(int(lifetime.get("best_match", 0)), sc)
	var buys: bool = sc >= 65 or (sc >= 45 and rng.randf() < 0.5)
	var out := {"sold": buys, "score": sc, "tip": 0, "price": int(k.price), "result": r, "pet": k.duplicate()}
	if not buys:
		change_reputation(-0.5 if sc >= 30 else -1.5)
		return out
	var tip: int = int(round(int(k.price) * (0.1 if sc >= 90 else (0.05 if sc >= 80 else 0.0))))
	out.tip = tip
	sell_kennel_pet(slot)
	if tip > 0:
		add_money(tip)
	add_xp(40 + sc, "eşleşme")
	change_reputation(2.0 if sc >= 80 else 0.5)
	# Kötü eşleşme: birkaç gün sonra gerekçesiyle iade
	if sc < 60 and rng.randf() < 0.55:
		var bad: Array = r.bad
		pet_returns.append({"day": day + rng.randi_range(1, 3), "pet": k.duplicate(), "family": applicant.name,
			"reason": bad[0] if not bad.is_empty() else "Uyum sağlayamadık", "refund": int(int(k.price) * 0.7)})
	return out


func _process_returns() -> void:
	for rt in pet_returns.duplicate():
		if int(rt.day) > day:
			continue
		pet_returns.erase(rt)
		var slot := -1
		for i in kennels.size():
			if (kennels[i] as Dictionary).is_empty():
				slot = i
				break
		var pet: Dictionary = rt.pet
		money -= int(rt.refund)
		money_changed.emit(money)
		change_reputation(-3.0)
		if slot >= 0:
			pet.care = 50.0
			pet.cared_day = day
			kennels[slot] = pet
			kennels_changed.emit()
		notify.emit("%s, %s'i iade etti: \"%s\". %d ₺ geri ödendi, itibar düştü." % [rt.family, pet.name, rt.reason, int(rt.refund)], "bad")
		social_post(_social_user(), "%s'i aldığımız pet shop bize uygun olmayan bir dost önerdi... Geri verdik." % pet.name, portrait(str(pet.kind)), rng.randi_range(5, 40))


func sell_kennel_pet(slot: int) -> int:
	var k: Dictionary = kennels[slot]
	if k.is_empty():
		return 0
	var price: int = int(k.price)
	social_post(_social_user(), "Ailemizin yeni üyesi %s! İlk günden evi sahiplendi." % k.name, portrait(str(k.kind)), rng.randi_range(60, 320), false,
		[[_social_user(), "Ne kadar güzel!"]])
	kennels[slot] = {}
	add_money(price)
	stats.sales += 1
	stats.revenue += price
	stats.happy += 1
	stats.kennel_sales = int(stats.get("kennel_sales", 0)) + 1
	lifetime.sales = int(lifetime.get("sales", 0)) + 1
	lifetime.kennel_sales = int(lifetime.get("kennel_sales", 0)) + 1
	note_sold(str(k.kind))
	change_reputation(1.0)
	kennels_changed.emit()
	notify.emit("%s satıldı! +%d ₺" % [k.name, price], "good")
	return price


func _kennels_new_day() -> void:
	for k in kennels:
		if not (k as Dictionary).is_empty() and int(k.cared_day) < day - 1:
			k.care = max(0.0, float(k.care) - 20.0)


func new_adoption_pet(kind: String = "") -> Dictionary:
	var kinds: Array = ADOPT_KINDS.keys()
	if kind == "":
		kind = kinds[randi() % kinds.size()]
	var info: Dictionary = ADOPT_KINDS[kind]
	var used: Array = adoption.map(func(a): return a.name)
	var names: Array = (info.names as Array).filter(func(n): return not used.has(n))
	if names.is_empty():
		names = info.names
	var pet := {"uid": _auid, "kind": kind, "name": names[randi() % names.size()],
		"age": info.ages[randi() % info.ages.size()], "care": 60.0, "cared_day": 0}
	_auid += 1
	return pet


## Sahiplendirme parkı kapatıldı (kullanıcı isteği: sadece bölmelerde satış). Veri ve kod duruyor.
const ADOPTION_ENABLED := false

## Park eksikse yeni hayvan gelir (yeni oyunda 3'ü birden, sonra günde en fazla 1).
func refill_adoption(all: bool = false) -> void:
	if not ADOPTION_ENABLED:
		adoption.clear()
		return
	var start: Array = ["yavru", "kopek", "kedi"]
	while adoption.size() < ADOPT_MAX:
		var k: String = start[adoption.size()] if all else ""
		adoption.append(new_adoption_pet(k))
		if not all:
			notify.emit("Barınaktan yeni bir dost geldi: %s. Sahiplendirme köşesinde yuva bekliyor." % adoption[-1].name, "good")
			break
	adoption_changed.emit()


func adoption_pet(uid: int) -> Dictionary:
	for a in adoption:
		if int(a.uid) == uid:
			return a
	return {}


## Sahiplendirme ücreti: bakımlı hayvan daha değerli.
func adoption_fee(pet: Dictionary) -> int:
	var base: int = int(ADOPT_KINDS[pet.kind].fee)
	return int(round(base * (0.6 + float(pet.care) / 100.0 * 0.6) / 10.0)) * 10


## Besle, sev, tımarla: günde bir kez, küçük bir mama masrafı.
func care_adoption(uid: int) -> bool:
	var pet: Dictionary = adoption_pet(uid)
	if pet.is_empty():
		return false
	if int(pet.cared_day) == day:
		notify.emit("%s bugün zaten beslendi ve sevildi. Yarın yine gel." % pet.name, "info")
		return false
	if not spend(ADOPT_CARE_COST):
		return false
	pet.care = min(100.0, float(pet.care) + 35.0)
	pet.cared_day = day
	adoption_changed.emit()
	notify.emit("%s karnını doyurdu, kuyruğunu sallıyor! (bakım %%%d)" % [pet.name, int(pet.care)], "good")
	return true


## Müşteri hayvanı sahiplenir: ücret kasaya, itibar artar.
func adopt(uid: int) -> int:
	var pet: Dictionary = adoption_pet(uid)
	if pet.is_empty():
		return 0
	var fee: int = adoption_fee(pet)
	adoption.erase(pet)
	social_post(_social_user(), "Bugün %s'yi sahiplendik! Yeni ailemize hoş geldin. %s sayesinde." % [pet.name, "@" + str(settings.get("name", "")).to_lower().replace(" ", "")],
		portrait(str(pet.kind)), rng.randi_range(80, 400), false, [[_social_user(), "Çok şanslı bir hayvan!"], [_social_user(), "Sahiplenmek en güzeli"]])
	add_money(fee)
	stats.sales += 1
	stats.revenue += fee
	stats.happy += 1
	change_reputation(2.0)
	adoption_changed.emit()
	notify.emit("%s yeni yuvasına gitti! +%d ₺, itibar arttı." % [pet.name, fee], "good")
	return fee


func _adoption_new_day() -> void:
	for a in adoption:
		if int(a.cared_day) < day - 1:
			a.care = max(0.0, float(a.care) - 20.0)
	if adoption.size() < ADOPT_MAX:
		refill_adoption()


func mode_cfg() -> Dictionary:
	return MODES.get(mode, MODES.orta)


func new_game(new_mode: String = "", ruined: bool = false) -> void:
	if new_mode != "" and MODES.has(new_mode):
		mode = new_mode
	renovation = _make_ruin() if ruined else {}
	_accum = 0.0
	time_scale = 1.0
	staff_spent.clear()
	weather = "gunesli"
	money = int(mode_cfg().money)
	vet_day = 0
	markup = {}
	social = []
	day = 1
	minute = PREP_MINUTE
	phase = "prep"
	reputation = 50.0
	debt_days = 0
	stock = {}
	tanks.clear()
	furniture.clear()
	_fuid = 1
	settings = {"wall": 0, "floor": 0, "name": "AEGEAN PET SHOP", "catch_game": true}
	shop_level = 0
	employees = {"kasiyer": false, "bakimci": false}
	staff = {}
	_cand_id = 1
	refresh_applicants()
	boxes = []
	incoming = []
	carrying = {}
	_buid = 1
	regulars = []
	for n in REGULAR_NAMES:
		regulars.append({"name": n, "loyalty": 30, "visits": 0})
	complaints = []
	special_orders = []
	followers = 0
	loan = {}
	branches = 0
	adoption = []
	_auid = 1
	refill_adoption(true)
	kennel_reset()
	_kuid = 1
	pet_returns = []
	store_xp = 0
	licenses = _free_licenses()
	tutorial_step = 0 if ruined else Goals.RENO_STEPS
	daily_goals = []
	goals_day = 0
	lifetime = {"sales": 0, "revenue": 0, "kennel_sales": 0, "species": {}}
	achievements = []
	_reset_stats()
	roll_day()
	_social_seed()


# ---------------------------------------------------------------- Rehber ve günlük hedefler

## Saniyede bir çağrılır: rehber adımı ya da günlük hedef tamamlandı mı
func check_goals() -> void:
	var changed := false
	while tutorial_step >= 0 and tutorial_step < Goals.TUTORIAL.size() and Goals.tutorial_done(self, tutorial_step):
		add_money(Goals.STEP_MONEY)
		add_xp(Goals.STEP_XP, "rehber")
		notify.emit("Görev tamam: %s (+%d ₺)" % [Goals.TUTORIAL[tutorial_step].text, Goals.STEP_MONEY], "good")
		tutorial_step += 1
		changed = true
		if tutorial_step >= Goals.TUTORIAL.size():
			tutorial_step = -1
			add_money(Goals.TUTORIAL_BONUS)
			notify.emit("İlk gün rehberi bitti! Bonus +%d ₺. Artık her sabah günlük hedeflerin var." % Goals.TUTORIAL_BONUS, "good")
			roll_daily_goals()
			break
	if tutorial_step < 0 and goals_day != day:
		roll_daily_goals()
		changed = true
	for gl in daily_goals:
		if gl.done or gl.get("end", false):
			continue
		var p: Array = Goals.progress(self, gl)
		if p[0] >= p[1]:
			_goal_reward(gl)
			changed = true
	if changed:
		goals_changed.emit()
	check_achievements()


## Albüm doluluk yüzdesi (satılmış tür sayısı / toplam)
func album_pct() -> int:
	var ids: Array = AchievementDB.album_ids(FishDB.ids(), KENNEL_KINDS.keys())
	var sp: Dictionary = lifetime.get("species", {})
	var n := 0
	for id in ids:
		if int(sp.get(id, 0)) > 0:
			n += 1
	return int(floor(100.0 * n / max(1, ids.size())))


func check_achievements(silent: bool = false) -> void:
	var s := {"sales": lifetime.get("sales", 0), "revenue": lifetime.get("revenue", 0), "kennel_sales": lifetime.get("kennel_sales", 0),
		"best_match": lifetime.get("best_match", 0), "rare_sold": lifetime.get("rare_sold", 0), "viewer_sales": lifetime.get("viewer_sales", 0),
		"day": day, "level": store_level(), "licenses": licenses.size(), "album_pct": album_pct()}
	for a in AchievementDB.LIST:
		if a.id in achievements:
			continue
		if AchievementDB.value(a.stat, s) >= int(a.goal):
			achievements.append(a.id)
			if silent:
				continue
			add_money(int(a.reward))
			add_xp(50, "başarım")
			achievement.emit(a)


func _goal_reward(gl: Dictionary) -> void:
	gl.done = true
	var r: int = Goals.reward(store_level())
	add_money(r)
	add_xp(40, "hedef")
	Sfx.play("good")
	notify.emit("Günlük hedef: %s ✓ (+%d ₺)" % [gl.text, r], "good")


func roll_daily_goals() -> void:
	goals_day = day
	var has_k: bool = has_license("kedi") or has_license("kopek")
	daily_goals = Goals.make_daily(rng, store_level(), has_k, not special_orders.is_empty())
	goals_changed.emit()


## Satılan tür/ürün: koleksiyon ve istatistik
func note_sold(id: String, n: int = 1) -> void:
	var sp: Dictionary = lifetime.get("species", {})
	sp[id] = int(sp.get(id, 0)) + n
	lifetime.species = sp


# ---------------------------------------------------------------- Seviye ve ruhsatlar

## Harap dükkânın pislik noktaları: çöp, koli, toz, örümcek ağı, duvar lekesi
func _make_ruin() -> Dictionary:
	var r := Shop.ROOM
	var spots: Array = []
	var pts: Array = []
	var id := 0
	var kinds := ["cop", "cop", "cop", "koli", "koli", "koli", "toz", "toz", "toz", "toz", "toz"]
	for k in kinds:
		var p := Vector2.ZERO
		for attempt in 40:
			p = Vector2(rng.randf_range(r.position.x + 0.9, r.end.x - 0.9), rng.randf_range(r.position.y + 0.8, r.end.y - 1.6))
			if pts.all(func(q): return q.distance_to(p) > 1.6):
				break
		pts.append(p)
		spots.append({"id": id, "kind": k, "x": p.x, "z": p.y, "rot": rng.randf() * TAU, "w": rng.randf_range(1.4, 2.2), "l": rng.randf_range(1.1, 1.8)})
		id += 1
	# tavan köşelerinde örümcek ağı (arka köşeler ve arka duvarın ortası)
	for c in [Vector3(r.position.x + 0.05, 2.62, r.position.y + 0.05), Vector3(r.end.x - 0.05, 2.62, r.position.y + 0.05)]:
		spots.append({"id": id, "kind": "ag", "x": c.x, "z": c.z, "y": c.y, "rot": 0.0 if c.x < 0 else -PI * 0.5})
		id += 1
	# arka duvarda rutubet lekeleri
	for i in 2:
		spots.append({"id": id, "kind": "leke", "x": rng.randf_range(r.position.x + 1.5, r.end.x - 1.5), "z": r.position.y + 0.02, "y": 1.75, "rot": 0.0})
		id += 1
	return {"active": true, "spots": spots, "cleaned": [], "painted": false, "lights": false}


func renovation_progress() -> Array:
	if not bool(renovation.get("active", false)):
		return [1, 1]
	return [(renovation.cleaned as Array).size(), (renovation.spots as Array).size()]


func renovation_clean(id: int) -> void:
	if not bool(renovation.get("active", false)) or id in renovation.cleaned:
		return
	renovation.cleaned.append(id)
	add_xp(8, "temizlik")
	var p := renovation_progress()
	if p[0] >= p[1]:
		notify.emit("Dükkân tertemiz! Şimdi boya setiyle duvarları boya.", "good")
	_check_renovation()


func renovation_paint() -> void:
	renovation.painted = true
	notify.emit("Duvarlar pırıl pırıl krem rengi oldu!", "good")
	_check_renovation()


func renovation_lights() -> void:
	renovation.lights = true
	_check_renovation()


func _check_renovation() -> void:
	var p := renovation_progress()
	if p[0] >= p[1] and bool(renovation.get("painted", false)) and bool(renovation.get("lights", false)):
		renovation.active = false
		add_money(500)
		notify.emit("Dükkân adam oldu! Belediyeden esnafa destek: +500 ₺. Şimdi kasayı kur.", "good")
	check_goals()


func store_level() -> int:
	return LicenseDB.level_for_xp(store_xp)


## XP ekler; seviye atlanırsa level_up sinyali (HUD kutlama gösterir)
func add_xp(n: int, _reason: String = "") -> void:
	if n <= 0:
		return
	var before := store_level()
	store_xp += int(round(n * float(mode_cfg().xp)))
	xp_changed.emit(store_xp)
	var after := store_level()
	for lv in range(before + 1, after + 1):
		level_up.emit(lv)


func has_license(id: String) -> bool:
	return id in licenses


## kind: "fish" | "prod" | "furn" | "kennel". Hiçbir ruhsata bağlı değilse her zaman açık.
func is_unlocked(kind: String, id: String) -> bool:
	var l: Dictionary = LicenseDB.license_for(kind, id)
	return l.is_empty() or has_license(str(l.id))


## "" = alındı; yoksa neden alınamadığı
func buy_license(id: String) -> String:
	var l: Dictionary = LicenseDB.get_license(id)
	if l.is_empty():
		return "Böyle bir ruhsat yok."
	if has_license(id):
		return "Bu ruhsat zaten sende."
	if store_level() < int(l.lv):
		return "Dükkân seviyesi %d gerekli." % int(l.lv)
	if not spend(int(l.price)):
		return "Paran yetmiyor."
	licenses.append(id)
	licenses_changed.emit()
	notify.emit("Ruhsat alındı: %s! AkvaPazar'da yeni ürünler açıldı." % l.name, "good")
	return ""


func _free_licenses() -> Array:
	return LicenseDB.LICENSES.filter(func(l): return int(l.price) == 0).map(func(l): return str(l.id))


# ---------------------------------------------------------------- Mobilya

func furniture_by_uid(uid: int) -> Dictionary:
	for f in furniture:
		if int(f.uid) == uid:
			return f
	return {}


func count_furniture(type: String) -> int:
	return furniture.filter(func(f): return f.type == type).size()


## Satın alınmış bir eşyayı kaydeder. Akvaryumsa yeni (çıplak) bir tank oluşturur.
func add_furniture(type: String, x: float, z: float, rot: float, y: float = 0.0, support: int = -1) -> Dictionary:
	var e := {"uid": _fuid, "type": type, "x": x, "z": z, "rot": rot, "y": y, "support": support}
	_fuid += 1
	if FurnitureDB.is_pen(type):
		var info: Dictionary = FurnitureDB.item(type)
		var pen := TankSim.new_pen(tanks.size(), str(info.pen), int(info.pen_cap))
		tanks.append(pen)
		e["tank"] = pen.id
	elif FurnitureDB.is_tank(type):
		var t := TankSim.new_tank(tanks.size(), true, 25.0, false)
		if type == "teraryum":
			t["kind"] = "teraryum"
		tanks.append(t)
		e["tank"] = t.id
	if FurnitureDB.is_shelf(type):
		e["shelf"] = {}
	if FurnitureDB.is_rack(type):
		# Raf katları boş gelir: tanklar kilitli açılır, oyuncu katlara akvaryum alır.
		var ids: Array = []
		var filled: bool = bool(FurnitureDB.item(type).get("rack", {}).get("prefilled", false))
		for i in rack_slots(type):
			var t := TankSim.new_tank(tanks.size(), filled, 25.0, false)
			t["cap"] = rack_cap(type)
			if filled:
				# Hazır dolu bölme: kum, ışık, filtre ve olgun su
				t.light = true
				t.gravel = "natural"
				t.filter = 1
				t.cycle = 100.0
				t.air = true
				var fill: Dictionary = FurnitureDB.item(type).get("rack", {}).get("fill", {})
				if fill.has("gravel"):
					t.gravel = fill.gravel
				if fill.has("decor"):
					t.decor = fill.decor.duplicate()
			tanks.append(t)
			ids.append(t.id)
		e["tanks"] = ids
	furniture.append(e)
	furniture_changed.emit()
	return e


func move_furniture(uid: int, x: float, z: float, rot: float, y: float = 0.0, support: int = -1) -> void:
	var e := furniture_by_uid(uid)
	if e.is_empty():
		return
	var change := deg_to_rad(float(e.rot)-rot)
	for item in furniture:
		if int(item.get("support",-1)) != uid:
			continue
		var offset := Vector2(float(item.x)-float(e.x),float(item.z)-float(e.z)).rotated(change)
		item.x = x + offset.x
		item.z = z + offset.y
		item.rot = fposmod(float(item.rot)+rot-float(e.rot),360)
		item.y = float(item.get("y",0)) + y - float(e.get("y",0))
	e.y = y
	e.support = support
	e.x = x
	e.z = z
	e.rot = rot
	furniture_changed.emit()


## Mağaza rafının bir katına küçük akvaryum koyar. O katın ürünleri depoya döner.
func place_shelf_tank(uid: int, lvl: int) -> String:
	var e := furniture_by_uid(uid)
	if e.is_empty() or not FurnitureDB.item(e.type).get("shelf", {}).get("tanks", false):
		return "Bu rafa akvaryum konmaz."
	var st: Dictionary = e.get("shelf_tanks", {})
	if st.has(str(lvl)):
		return "Bu katta zaten akvaryum var."
	if not spend(SHELF_TANK_PRICE):
		return "Yeterli paran yok (%d ₺)." % SHELF_TANK_PRICE
	var t := TankSim.new_tank(tanks.size(), true, 25.0, false)
	t["cap"] = SHELF_TANK_CAP
	t.light = true
	tanks.append(t)
	st[str(lvl)] = t.id
	e["shelf_tanks"] = st
	# Kapasite azaldı: sığmayan ürünler depoya
	var cap: int = shelf_capacity(e)
	for pid in e.shelf.keys():
		while shelf_total(e) > cap and int(e.shelf[pid]) > 0:
			e.shelf[pid] = int(e.shelf[pid]) - 1
			add_stock(pid, 1)
		if int(e.shelf.get(pid, 0)) <= 0:
			e.shelf.erase(pid)
	furniture_changed.emit()
	stock_changed.emit()
	tank_changed.emit(t.id)
	return ""


func remove_shelf_tank(uid: int, lvl: int) -> String:
	var e := furniture_by_uid(uid)
	var st: Dictionary = e.get("shelf_tanks", {})
	if not st.has(str(lvl)):
		return "Bu katta akvaryum yok."
	var t: Dictionary = tanks[int(st[str(lvl)])]
	if not t.fish.is_empty():
		return "Önce içindeki balıkları sat ya da taşı."
	t.unlocked = false
	st.erase(str(lvl))
	add_money(SHELF_TANK_PRICE / 2)
	furniture_changed.emit()
	return ""


## Raf kapasitesi: akvaryum konan katlar ürün almaz.
func shelf_capacity(e: Dictionary) -> int:
	var info: Dictionary = FurnitureDB.item(e.type)
	var cap: int = int(info.get("capacity", 20))
	var cfg: Dictionary = info.get("shelf", {})
	var rows: int = cfg.get("levels", []).size() * int(cfg.get("sides", 1))
	var used: int = e.get("shelf_tanks", {}).size()
	if rows <= 0 or used == 0:
		return cap
	return int(floor(float(cap) * float(rows - used) / float(rows)))


## Akvaryum rafının bölme sayısı, bölme fiyatı ve bölme akvaryumunun kapasitesi
func rack_slots(type: String) -> int:
	var r: Dictionary = FurnitureDB.item(type).get("rack", {})
	return r.get("levels", [0, 0, 0]).size() * r.get("bays", [0]).size()


func rack_price(type: String) -> int:
	return int(FurnitureDB.item(type).get("rack", {}).get("slot_price", RACK_TANK_PRICE))


func rack_cap(type: String) -> int:
	return int(FurnitureDB.item(type).get("rack", {}).get("slot_cap", RACK_TANK_CAP))


## Raf katına ışıklı akvaryum koyar. Başarılıysa "" döner.
func buy_rack_tank(uid: int, level: int) -> String:
	var e := furniture_by_uid(uid)
	if e.is_empty() or not e.has("tanks") or level < 0 or level >= e.tanks.size():
		return "Raf bulunamadı."
	var id: int = int(e.tanks[level])
	if tanks[id].unlocked:
		return "Bu katta zaten akvaryum var."
	if not spend(rack_price(e.type)):
		return "Yeterli paran yok (%d ₺)." % rack_price(e.type)
	var t := TankSim.new_tank(id, true, 25.0, false)
	t["cap"] = rack_cap(e.type)
	t.light = true
	tanks[id] = t
	furniture_changed.emit()
	tank_changed.emit(id)
	return ""


## Raf katındaki boş akvaryumu kaldırır (%50 iade).
func remove_rack_tank(uid: int, level: int) -> String:
	var e := furniture_by_uid(uid)
	if e.is_empty() or not e.has("tanks") or level < 0 or level >= e.tanks.size():
		return "Raf bulunamadı."
	var t: Dictionary = tanks[int(e.tanks[level])]
	if not t.unlocked:
		return "Bu kat zaten boş."
	if not t.fish.is_empty():
		return "Önce tanktaki balıkları sat ya da taşı."
	t.unlocked = false
	add_money(rack_price(e.type) / 2)
	furniture_changed.emit()
	return ""


## Eşyayı satar (%50 iade). Dolu tank satılamaz, raftaki ürünler depoya döner.
func sell_furniture(uid: int) -> String:
	var e := furniture_by_uid(uid)
	if e.is_empty():
		return "Eşya bulunamadı."
	for item in furniture:
		if int(item.get("support",-1)) == uid:
			return "Önce masanın üstündeki eşyayı taşı."
	if e.has("tank"):
		var t: Dictionary = tanks[int(e.tank)]
		if not t.fish.is_empty():
			return "Önce tanktaki balıkları sat ya da çıkar."
		t.unlocked = false
	var refund: int = int(FurnitureDB.item(e.type).price) / 2
	for k in e.get("shelf_tanks", {}):
		if not tanks[int(e.shelf_tanks[k])].fish.is_empty():
			return "Önce raftaki akvaryumların balıklarını sat ya da taşı."
	for k in e.get("shelf_tanks", {}):
		tanks[int(e.shelf_tanks[k])].unlocked = false
		refund += SHELF_TANK_PRICE / 2
	if e.has("tanks"):
		for id in e.tanks:
			if not tanks[int(id)].fish.is_empty():
				return "Önce raftaki tanklardaki balıkları sat ya da çıkar."
		for id in e.tanks:
			if tanks[int(id)].unlocked:
				tanks[int(id)].unlocked = false
				refund += rack_price(e.type) / 2
	if e.has("shelf"):
		for pid in e.shelf:
			add_stock(pid, int(e.shelf[pid]))
	add_money(refund)
	furniture.erase(e)
	furniture_changed.emit()
	return ""


func shelf_total(e: Dictionary) -> int:
	var n := 0
	for pid in e.get("shelf", {}):
		n += int(e.shelf[pid])
	return n


## Depodan rafa ürün koyar. Gerçekten taşınan adedi döner.
func stock_shelf(uid: int, pid: String, n: int) -> int:
	var e := furniture_by_uid(uid)
	if e.is_empty() or not e.has("shelf") or not FurnitureDB.shelf_accepts(e.type, pid):
		return 0
	for item in furniture:
		if int(item.get("support", -1)) == uid:
			return 0
	var cap: int = shelf_capacity(e)
	var move: int = min(n, int(stock.get(pid, 0)), cap - shelf_total(e))
	if move <= 0:
		return 0
	stock[pid] -= move
	e.shelf[pid] = int(e.shelf.get(pid, 0)) + move
	stock_changed.emit()
	return move


## Raftan depoya geri alır.
func unstock_shelf(uid: int, pid: String, n: int) -> int:
	var e := furniture_by_uid(uid)
	if e.is_empty() or not e.has("shelf"):
		return 0
	var move: int = min(n, int(e.shelf.get(pid, 0)))
	if move <= 0:
		return 0
	e.shelf[pid] -= move
	if e.shelf[pid] <= 0:
		e.shelf.erase(pid)
	add_stock(pid, move)
	return move


## Dükkân dekorunun itibara katkısı
func decor_appeal() -> float:
	var a := 0.0
	for f in furniture:
		a += float(FurnitureDB.item(f.type).get("appeal", 0))
	return a


func _reset_stats() -> void:
	stats = {"sales": 0, "revenue": 0, "purchases": 0, "deaths": 0, "lost_customers": 0, "happy": 0, "stolen": 0, "fines": 0, "refunds": 0, "tips": 0,
		"kennel_sales": 0, "specials": 0}


# ---------------------------------------------------------------- Günlük olaylar

## Her sabah: hava, fiyatlar, rastgele olaylar.
var event_today: Dictionary = {}   ## gerçek takvimdeki özel gün (CalendarDB), her sabah


func roll_day(keep_weather: bool = false) -> void:
	event_today = CalendarDB.event_for(Time.get_date_dict_from_system())
	if not keep_weather:
		var r: float = rng.randf()
		var can_rain := day > 1 and weather != "yagmurlu"
		if can_rain and r < float(mode_cfg().rain):
			weather = "yagmurlu"
		else:
			weather = "gunesli" if day == 1 or r < 0.76 else "bulutlu"
	price_mult = {}
	for id in FishDB.ids():
		price_mult[id] = snapped(rng.randf_range(0.75, 1.35), 0.05)
	for id in ProductDB.ids():
		price_mult[id] = snapped(rng.randf_range(0.8, 1.25), 0.05)
	events_today = {}
	if rng.randf() < float(mode_cfg().power):
		events_today["power_at"] = rng.randi_range(OPEN_MINUTE + 60, CLOSE_MINUTE - 120)
		events_today["power_len"] = rng.randi_range(40, 90)
	if day > 1 and rng.randf() < 0.15:
		events_today["inspector_at"] = rng.randi_range(OPEN_MINUTE + 60, CLOSE_MINUTE - 120)
	if day % 7 == 0:
		events_today["contest"] = true
	campaign = {}
	photos_today = []
	power_out = false
	for o in special_orders.duplicate():
		if int(o.due) < day:
			special_orders.erase(o)
			change_reputation(-2.0)
			notify.emit("%s'in özel siparişini zamanında getiremedin. İtibar düştü." % o.name, "bad")


func buy_price(id: String) -> int:
	var base: int = int(FishDB.get_species(id).buy) if FishDB.SPECIES.has(id) else int(ProductDB.get_product(id).buy)
	return max(1, int(round(base * float(price_mult.get(id, 1.0)))))


func room_min_x() -> float:
	return Shop.ROOM.position.x


func has_furniture(type: String) -> bool:
	return count_furniture(type) > 0


# ---------------------------------------------------------------- Koliler

# Kargo saatleri: siparişler AegeanEats Lojistik kamyonetiyle günde iki sefer gelir.
# 09:00'a kadar verilen -> 10:00, 14:00'e kadar -> 15:00, sonrası -> ertesi sabah (açılıştan önce).
# İlk gün oyuncu öğrensin diye anında gelir. Kamyonet görseli: scripts/world/delivery_van.gd
const DELIVERY_SLOTS := [[9 * 60, 10 * 60], [14 * 60, 15 * 60]]
var incoming: Array = []      ## [{"box": {...}, "day": int, "minute": int}] (minute -1: ertesi sabah)
signal delivery_due(arrivals: Array)


func delivery_eta() -> Array:
	if day <= 1:
		return [day, int(minute)]
	for sl in DELIVERY_SLOTS:
		if minute <= sl[0]:
			return [day, sl[1]]
	return [day + 1, -1]


func eta_text() -> String:
	var e := delivery_eta()
	if int(e[0]) == day and int(e[1]) <= int(minute):
		return "hemen"
	if int(e[1]) < 0:
		return "yarın sabah"
	return "bugün %02d:00" % (int(e[1]) / 60)


func _schedule_box(b: Dictionary) -> void:
	var e := delivery_eta()
	if int(e[0]) == day and int(e[1]) <= int(minute):
		boxes.append(b)
		return
	incoming.append({"box": b, "day": int(e[0]), "minute": int(e[1])})


## Vakti gelen kolileri kapıya bırakır (kamyonet varsa o geldikten sonra çağrılır)
func receive_boxes(arrivals: Array) -> void:
	for b in arrivals:
		boxes.append(b)
	if not arrivals.is_empty():
		boxes_changed.emit()
		notify.emit("Kargo geldi: %d koli kapının önünde." % arrivals.size(), "good")


func _check_incoming(morning: bool = false) -> void:
	var due: Array = []
	for it in incoming.duplicate():
		var ready: bool = int(it.day) < day or (int(it.day) == day and (int(it.minute) < 0 and morning or int(it.minute) >= 0 and minute >= int(it.minute)))
		if ready:
			due.append(it.box)
			incoming.erase(it)
	if due.is_empty():
		return
	if not morning and delivery_due.get_connections().size() > 0:
		delivery_due.emit(due)
	else:
		receive_boxes(due)


func add_delivery(pid: String, n: int) -> void:
	var was := incoming.size()
	while n > 0:
		var k: int = min(n, BOX_SIZE)
		_schedule_box({"uid": _buid, "pid": pid, "n": k})
		_buid += 1
		n -= k
	boxes_changed.emit()
	if incoming.size() > was:
		notify.emit("Sipariş alındı: %s kargosuyla gelecek." % eta_text(), "info")


## Canlı hayvan siparişi: hepsi tek bir poşet / taşıma kutusu olarak kapıya gelir.
## Oyuncu kutuyu alıp uygun tanka/kafese koyar. Nadir çıkan sayısını döner.
func order_animals(sp: String, qty: int) -> int:
	var fish: Array = []
	var rare := 0
	for i in qty:
		var nf: Dictionary = TankSim.supplier_fish(sp, rng)
		if nf.get("rare", false):
			rare += 1
		fish.append(nf)
	var was := incoming.size()
	_schedule_box({"uid": _buid, "species": sp, "fish": fish, "n": qty})
	_buid += 1
	boxes_changed.emit()
	if incoming.size() > was:
		notify.emit("Canlı sipariş alındı: %s kargosuyla gelecek." % eta_text(), "info")
	return rare


func is_animal_box(b: Dictionary) -> bool:
	return b.has("species")


## Elindeki canlıları tanka/kafese bırakır. Hata metni ya da "" döner.
## Yer yetmezse sığanlar konur, kalanlar elde kalır.
func release_to_tank(tank_id: int) -> String:
	if carrying.is_empty() or not is_animal_box(carrying):
		return "Elinde canlı yok."
	var t: Dictionary = tanks[tank_id]
	var sp: String = carrying.species
	var err: String = TankSim.check_add(t, sp)
	var home_ok: bool = TankSim.accepts_habitat(t, sp) and bool(t.get("salt", false)) == FishDB.is_salt(sp)
	if not home_ok:
		return err
	if err.begins_with("Tankta yer yok"):
		err = ""
	var moved := 0
	for f in carrying.fish.duplicate():
		if TankSim.space_used(t) + TankSim.space_of(sp) > TankSim.capacity(t):
			break
		t.fish.append(f)
		carrying.fish.erase(f)
		moved += 1
	if moved == 0:
		return "Yer yok (%d/%d)." % [TankSim.space_used(t), TankSim.capacity(t)]
	carrying.n = carrying.fish.size()
	if carrying.fish.is_empty():
		carrying = {}
	carry_changed.emit()
	tank_changed.emit(tank_id)
	if err != "":
		notify.emit("Dikkat: " + err, "warn")
	return ""


func pick_box(uid: int) -> bool:
	if not carrying.is_empty():
		notify.emit("Elinde zaten bir koli var.", "bad")
		return false
	for b in boxes:
		if int(b.uid) == uid:
			carrying = b
			boxes.erase(b)
			boxes_changed.emit()
			carry_changed.emit()
			return true
	return false


## Elindeki koliden rafa dizer. Dizilen adet.
func carry_to_shelf(shelf_uid: int) -> int:
	if carrying.is_empty():
		return 0
	if is_animal_box(carrying):
		notify.emit("Canlılar rafa dizilmez, bir tanka/kafese koy.", "bad")
		return 0
	var e := furniture_by_uid(shelf_uid)
	if not FurnitureDB.shelf_accepts(e.type, carrying.pid):
		notify.emit("Bu ürün buraya konmaz (%s)." % ("soğutucuya sadece donuk/soğuk ürün" if FurnitureDB.item(e.type).get("shelf", {}).get("cold", false) else "soğuk ürün soğutucuda durmalı"), "bad")
		return 0
	for item in furniture:
		if int(item.get("support", -1)) == shelf_uid:
			return 0
	var cap: int = shelf_capacity(e)
	var move: int = min(int(carrying.n), cap - shelf_total(e))
	if move <= 0:
		notify.emit("Raf dolu.", "bad")
		return 0
	e.shelf[carrying.pid] = int(e.shelf.get(carrying.pid, 0)) + move
	carrying.n = int(carrying.n) - move
	if carrying.n <= 0:
		carrying = {}
	carry_changed.emit()
	stock_changed.emit()
	return move


## Eldeki kolinin bandını kesip kapaklarını açar (raf başında ilk dokunuş).
func open_carry() -> bool:
	if carrying.is_empty() or is_animal_box(carrying) or bool(carrying.get("open", false)):
		return false
	carrying["open"] = true
	carry_opened.emit()
	return true


## Açık koliden rafa TEK ürün dizer (basılı tutunca art arda). Dizilen adet (0/1).
func carry_one_to_shelf(shelf_uid: int) -> int:
	if carrying.is_empty():
		return 0
	if is_animal_box(carrying):
		notify.emit("Canlılar rafa dizilmez, bir tanka/kafese koy.", "bad")
		return 0
	var e := furniture_by_uid(shelf_uid)
	if e.is_empty():
		return 0
	if not FurnitureDB.shelf_accepts(e.type, carrying.pid):
		notify.emit("Bu ürün buraya konmaz (%s)." % ("soğutucuya sadece donuk/soğuk ürün" if FurnitureDB.item(e.type).get("shelf", {}).get("cold", false) else "soğuk ürün soğutucuda durmalı"), "bad")
		return 0
	for item in furniture:
		if int(item.get("support", -1)) == shelf_uid:
			return 0
	if shelf_total(e) >= shelf_capacity(e):
		notify.emit("Raf dolu.", "bad")
		return 0
	var pid: String = carrying.pid
	e.shelf[pid] = int(e.shelf.get(pid, 0)) + 1
	carrying.n = int(carrying.n) - 1
	stock_changed.emit()
	carry_item_placed.emit(shelf_uid, pid)
	if carrying.n <= 0:
		carrying = {}
		carry_changed.emit()
	return 1


## Elindeki koliyi/poşeti olduğun yere, yere bırakır (sonra tekrar alınabilir).
func drop_carrying(x: float, z: float, rot: float) -> void:
	if carrying.is_empty():
		return
	carrying["pos"] = [x, z, rot]
	boxes.append(carrying)
	carrying = {}
	boxes_changed.emit()
	carry_changed.emit()


func carry_to_depot() -> void:
	if carrying.is_empty():
		return
	if is_animal_box(carrying):
		notify.emit("Canlılar depoya konmaz! Uygun bir tanka/kafese bakıp bırak.", "bad")
		return
	add_stock(carrying.pid, int(carrying.n))
	carrying = {}
	carry_changed.emit()


# ---------------------------------------------------------------- Müşteri kayıtları

func regular(name_: String) -> Dictionary:
	for r in regulars:
		if r.name == name_:
			return r
	return {}


func change_loyalty(name_: String, d: float) -> void:
	var r := regular(name_)
	if not r.is_empty():
		r.loyalty = clamp(float(r.loyalty) + d, 0.0, 100.0)


func _process(delta: float) -> void:
	_goal_t += delta
	if _goal_t >= 1.0 and session_active:
		_goal_t = 0.0
		check_goals()
	# Otomatik kayıt (gerçek zaman; testlerde/sunucu modunda kapalı)
	if session_active and DisplayServer.get_name() != "headless":
		_autosave_t += delta
		if _autosave_t >= AUTOSAVE_SECONDS:
			save_game()
	if phase != "open" and phase != "closing":
		return
	_accum += delta * time_scale
	while _accum >= SECONDS_PER_MINUTE:
		_accum -= SECONDS_PER_MINUTE
		advance_minute()


func advance_minute() -> void:
	minute += 1.0
	# PatiGram fotoğraf köşesi: saatte bir, müşteriler fotoğraf çekip paylaşır
	if phase == "open" and int(minute) % 60 == 0 and has_furniture("foto_kosesi") and rng.randf() < 0.6:
		var gain: int = rng.randi_range(4, 14)
		followers += gain
		change_reputation(0.3)
		var pets: Array = ["kopek_shiba", "labrador", "kedi_sfenks", "kopek_corgi", "kopek_chihuahua", "kedi_munchkin"]
		social_post(_social_user(), "%s'nın fotoğraf köşesinde poz verdik! #PatiGram" % str(settings.get("name", "Pet shop")),
			"res://assets/ui/sosyal/%s.jpg" % pets[rng.randi_range(0, pets.size() - 1)], rng.randi_range(30, 220))
		notify.emit("Bir müşteri fotoğraf köşesinde poz verip paylaştı: +%d takipçi" % gain, "good")
	if events_today.has("power_at") and not has_furniture("jenerator"):
		var start: int = int(events_today.power_at)
		var out: bool = minute >= start and minute < start + int(events_today.power_len)
		if out != power_out:
			power_out = out
			power_changed.emit(not out)
			notify.emit("ELEKTRİK KESİLDİ! Isıtıcılar, filtreler ve lambalar durdu." if out else "Elektrik geldi.", "bad" if out else "good")
	TankSim.power_on = not power_out
	for t in tanks:
		var before: int = TankSim.dead_count(t)
		var events: Array = TankSim.step(t, 1.0, rng)
		var after: int = TankSim.dead_count(t)
		if after > before:
			stats.deaths += after - before
		for e in events:
			notify.emit(e, "warn")
		if not events.is_empty():
			tank_changed.emit(t.id)
	_check_incoming()
	if phase == "open" and minute >= CLOSE_MINUTE:
		set_phase("closing")
		notify.emit("Saat 19:00. Dükkân kapanıyor, içerideki müşterileri hallet.", "info")
	time_changed.emit(int(minute))


func set_phase(p: String) -> void:
	phase = p
	phase_changed.emit(p)


func open_shop() -> void:
	if phase != "prep":
		return
	minute = OPEN_MINUTE
	set_phase("open")
	notify.emit("Dükkân açıldı! Kolay gelsin.", "good")


func clock_text() -> String:
	var m: int = int(minute)
	return "%02d:%02d" % [m / 60, m % 60]


## Gün içinde ne kadar zaman geçti (0..1)
func day_progress() -> float:
	return clamp((minute - OPEN_MINUTE) / float(CLOSE_MINUTE - OPEN_MINUTE), 0.0, 1.0)


func add_money(v: int) -> void:
	money += v
	money_changed.emit(money)


func can_afford(v: int) -> bool:
	return v == 0 or money >= v


func spend(v: int) -> bool:
	if v == 0:
		return true
	if not can_afford(v):
		notify.emit("Yeterli paran yok.", "bad")
		return false
	add_money(-v)
	stats.purchases += v
	return true


func use_stock(id: String, n: int = 1) -> bool:
	if stock.get(id, 0) < n:
		notify.emit("Depoda %s kalmadı. Telefondan sipariş ver." % ProductDB.get_product(id).name, "bad")
		return false
	stock[id] -= n
	stock_changed.emit()
	return true


func add_stock(id: String, n: int) -> void:
	stock[id] = stock.get(id, 0) + n
	stock_changed.emit()


func change_reputation(d: float) -> void:
	if d < 0.0:
		d *= float(mode_cfg().rep_loss)
	reputation = clamp(reputation + d, 0.0, 100.0)


func record_sale(amount: int, fair_value: int) -> void:
	add_money(amount)
	add_xp(maxi(2, amount / 4) + 5, "satış")
	Sfx.play("poset", -14.0)
	stats.sales += 1
	stats.revenue += amount
	stats.happy += 1
	lifetime.sales = int(lifetime.get("sales", 0)) + 1
	lifetime.revenue = int(lifetime.get("revenue", 0)) + amount
	# Değerinin çok üstünde satış itibarı biraz düşürür, makul satış artırır.
	var ratio: float = float(amount) / float(max(1, fair_value))
	if ratio > 1.35:
		change_reputation(-1.5)
	elif ratio < 1.15:
		change_reputation(1.0)
	else:
		change_reputation(0.4)


func record_lost_customer(angry: bool) -> void:
	stats.lost_customers += 1
	change_reputation(-3.0 if angry else -1.0)


func daily_expenses() -> Dictionary:
	var elec := 0
	for t in tanks:
		if t.unlocked:
			elec += 5 + int(t.filter) * 3
			if t.get("light", false):
				elec += 6
			if t.get("air", false):
				elec += 3
			if t.get("heater_on", false):
				elec += int(max(0.0, t.heater - TankSim.ROOM_TEMP) * 4.0)
	var rent: int = int((RENT + RENT_GROWTH * (day - 1) + 150 * shop_level) * float(mode_cfg().rent))
	var salary := 0
	for k in employees:
		if employees[k]:
			salary += int(staff_profile(k).get("wage", SALARY[k]))
	var loan_pay: int = int(loan.get("daily", 0)) if not loan.is_empty() else 0
	return {"rent": rent, "electric": elec, "salary": salary, "loan": loan_pay, "total": rent + elec + salary + loan_pay}


# ---------------------------------------------------------------- Personel

## İşe alınan kişinin profili (yoksa varsayılan). İşe alınmamışsa boş.
func staff_profile(role: String) -> Dictionary:
	if not employees.get(role, false):
		return {}
	var p: Dictionary = staff.get(role, {})
	return p if not p.is_empty() else StaffDB.default_profile(role)


## Çalışanın yeteneği 0..1 (seviye/10). İşe alınmamışsa 0,5.
func skill(role: String, key: String) -> float:
	var p: Dictionary = staff_profile(role)
	if p.is_empty():
		return 0.5
	return clampf(float(p.get("skills", {}).get(key, 5)) / 10.0, 0.1, 1.0)


## Kayıttan gelen kişi kaydı (JSON sayıları float olur)
func _norm_person(p: Dictionary) -> Dictionary:
	var out: Dictionary = p.duplicate(true)
	for k in ["id", "age", "wage", "years"]:
		out[k] = int(out.get(k, 0))
	var sk := {}
	for k in out.get("skills", {}):
		sk[k] = int(out.skills[k])
	out["skills"] = sk
	return out


func refresh_applicants() -> void:
	var taken: Array = []
	for r in staff:
		taken.append(str(staff[r].get("model", "")))
	applicants = StaffDB.generate(10, day * 7919 + _cand_id * 31 + mode.hash() % 1000, _cand_id, taken)
	_cand_id += 10
	staff_changed.emit()


## Adayı role işe alır; o rolde biri varsa onun yerine geçer. Hata metni ya da "".
func hire(cand_id: int, role: String) -> String:
	if not StaffDB.ROLES.has(role):
		return "Böyle bir görev yok"
	var cand: Dictionary = {}
	for a in applicants:
		if int(a.id) == cand_id:
			cand = a
	if cand.is_empty():
		return "Aday bulunamadı"
	var other: String = "bakimci" if role == "kasiyer" else "kasiyer"
	if employees.get(other, false) and int(staff.get(other, {}).get("id", -1)) == cand_id:
		return "Bu kişi zaten çalışıyor"
	applicants.erase(cand)
	var old: Dictionary = staff.get(role, {})
	if employees.get(role, false) and not old.is_empty():
		applicants.append(old)   # eski çalışan yeniden başvurabilir
	staff[role] = cand
	employees[role] = true
	staff_changed.emit()
	notify.emit("%s %s olarak işe başladı (günlük %d ₺)." % [cand.name, StaffDB.ROLES[role], int(cand.wage)], "good")
	return ""


func fire(role: String) -> void:
	if not employees.get(role, false):
		return
	var p: Dictionary = staff_profile(role)
	employees[role] = false
	staff.erase(role)
	staff_changed.emit()
	notify.emit("%s işten ayrıldı." % str(p.get("name", StaffDB.ROLES.get(role, role))), "info")


func end_day() -> Dictionary:
	var costs: Dictionary = daily_expenses()
	add_money(-costs.total)
	if not loan.is_empty():
		loan.days_left = int(loan.days_left) - 1
		if loan.days_left <= 0:
			loan = {}
			notify.emit("Kredi borcu bitti!", "good")
	var branch_income := 0
	for i in branches:
		branch_income += 250 + int(reputation * 7.0) + rng.randi_range(-200, 300) - 250
	if branch_income != 0:
		add_money(branch_income)
	var contest: Dictionary = {}
	if events_today.get("contest", false):
		contest = run_contest()
	if money < 0:
		debt_days += 1
	else:
		debt_days = 0
	var report := stats.duplicate()
	report["day"] = day
	report["rent"] = costs.rent
	report["electric"] = costs.electric
	report["salary"] = costs.salary
	report["loan"] = costs.loan
	report["branch"] = branch_income
	report["contest"] = contest
	report["followers"] = followers
	report["money"] = money
	report["reputation"] = reputation
	report["debt_days"] = debt_days
	# Günlük hedefler: gün-sonu hedefleri burada değerlendirilir
	var gdone: Array = []
	for gl in daily_goals:
		if not gl.done and gl.get("end", false) and Goals.end_ok(self, gl):
			_goal_reward(gl)
		if gl.done:
			gdone.append(gl.text)
	report["goals_done"] = gdone
	report["goals_total"] = daily_goals.size()
	goals_changed.emit()
	if debt_days >= 3:
		set_phase("over")
		report["over"] = true
	else:
		set_phase("report")
		report["over"] = false
	day_ended.emit(report)
	return report


## Yarışma: en iyi tankın puanı rakiplerle karşılaştırılır.
func run_contest() -> Dictionary:
	var best := 0.0
	var best_id := -1
	for t in tanks:
		if not t.unlocked or TankSim.living(t).is_empty():
			continue
		var sc: float = TankSim.appeal(t) * 0.6 + TankSim.species_in(t).size() * 5.0 + TankSim.average_health(t) * 0.2
		for f in TankSim.living(t):
			if f.get("rare", false):
				sc += 10.0
		if sc > best:
			best = sc
			best_id = t.id
	var rivals: Array = [rng.randf_range(45, 70), rng.randf_range(55, 80), rng.randf_range(65, 95)]
	var place: int = 1
	for r in rivals:
		if r > best:
			place += 1
	var prizes := {1: [2500, 8.0], 2: [1000, 4.0], 3: [400, 2.0]}
	var res := {"score": int(best), "tank": best_id, "place": place, "prize": 0}
	if prizes.has(place):
		res.prize = prizes[place][0]
		add_money(prizes[place][0])
		change_reputation(prizes[place][1])
	return res


func next_day() -> void:
	# Gün sonu itibar bonusu: iyi gün geçiren dükkân seviyeye yaklaşır
	add_xp(int(reputation / 2.0), "itibar")
	day += 1
	_process_returns()
	_adoption_new_day()
	_kennels_new_day()
	_social_new_day()
	refresh_applicants()
	minute = PREP_MINUTE
	_reset_stats()
	roll_day()
	set_phase("prep")
	_check_incoming(true)
	save_game()
	time_changed.emit(int(minute))


# ---------------------------------------------------------------- Kayıt

func to_dict() -> Dictionary:
	return {
		"version": 3, "money": money, "day": day, "reputation": reputation, "weather": weather,
		"debt_days": debt_days, "stock": stock, "tanks": tanks,
		"furniture": furniture, "fuid": _fuid,
		"settings": settings, "shop_level": shop_level, "employees": employees,
		"staff": staff, "applicants": applicants, "cand_id": _cand_id,
		"boxes": boxes + ([carrying] if not carrying.is_empty() else []), "buid": _buid, "incoming": incoming,
		"regulars": regulars, "complaints": complaints, "special_orders": special_orders,
		"followers": followers, "loan": loan, "branches": branches,
		"adoption": adoption, "auid": _auid, "kennels": kennels, "kuid": _kuid, "markup": markup, "social": social, "vet_day": vet_day,
		"store_xp": store_xp, "licenses": licenses, "pet_returns": pet_returns, "mode": mode, "renovation": renovation,
		"tutorial_step": tutorial_step, "daily_goals": daily_goals, "goals_day": goals_day, "lifetime": lifetime,
		"achievements": achievements,
	}


func from_dict(d: Dictionary) -> bool:
	if int(d.get("version", 0)) != 3:
		return false
	money = int(d.money)
	day = int(d.day)
	reputation = float(d.reputation)
	debt_days = int(d.debt_days)
	stock = {}
	for k in d.stock:
		stock[k] = int(d.stock[k])
	tanks = []
	var max_uid := 0
	for t in d.tanks:
		var tank: Dictionary = t
		tank.id = int(tank.id)
		TankSim.normalize(tank)
		for f in tank.fish:
			f.uid = int(f.uid)
			max_uid = max(max_uid, f.uid)
		tanks.append(tank)
	TankSim.set_uid_floor(max_uid)
	furniture = []
	for f in d.get("furniture", []):
		var e: Dictionary = f
		e.uid = int(e.uid)
		e.x = float(e.x)
		e.z = float(e.z)
		e.rot = float(e.rot)
		if e.has("tank"):
			e.tank = int(e.tank)
		if e.has("tanks"):
			e.tanks = e.tanks.map(func(v): return int(v))
		if e.has("shelf_tanks"):
			for k in e.shelf_tanks:
				e.shelf_tanks[k] = int(e.shelf_tanks[k])
		if e.has("shelf"):
			for pid in e.shelf:
				e.shelf[pid] = int(e.shelf[pid])
		furniture.append(e)
	_fuid = int(d.get("fuid", furniture.size() + 1))
	var st: Dictionary = d.get("settings", {})
	settings = {"wall": int(st.get("wall", 0)), "floor": int(st.get("floor", 0)), "name": str(st.get("name", "AKVARYUM DÜKKÂNI")), "catch_game": bool(st.get("catch_game", true)),
		"auto_order": bool(st.get("auto_order", true)), "staff_budget": int(st.get("staff_budget", 600))}
	shop_level = int(d.get("shop_level", 0))
	var em: Dictionary = d.get("employees", {})
	employees = {"kasiyer": bool(em.get("kasiyer", false)), "bakimci": bool(em.get("bakimci", false))}
	staff = {}
	var sd: Dictionary = d.get("staff", {})
	for r in sd:
		staff[r] = _norm_person(sd[r])
	_cand_id = int(d.get("cand_id", 1))
	applicants = []
	for a in d.get("applicants", []):
		applicants.append(_norm_person(a))
	if applicants.is_empty():
		refresh_applicants()
	boxes = []
	for b in d.get("boxes", []):
		if b.has("species"):
			var fl: Array = []
			for f in b.fish:
				f.uid = int(f.uid)
				TankSim.set_uid_floor(f.uid)
				fl.append(f)
			boxes.append({"uid": int(b.uid), "species": str(b.species), "fish": fl, "n": fl.size()})
		else:
			boxes.append({"uid": int(b.uid), "pid": str(b.pid), "n": int(b.n)})
		if b.has("pos"):
			boxes[-1]["pos"] = [float(b.pos[0]), float(b.pos[1]), float(b.pos[2])]
	carrying = {}
	incoming = []
	for it in d.get("incoming", []):
		if it is Dictionary and it.has("box"):
			var bx: Dictionary = it.box
			bx.uid = int(bx.uid)
			if bx.has("n"):
				bx.n = int(bx.n)
			if bx.has("fish"):
				for f in bx.fish:
					f.uid = int(f.uid)
					TankSim.set_uid_floor(f.uid)
			incoming.append({"box": bx, "day": int(it.day), "minute": int(it.minute)})
	_buid = int(d.get("buid", boxes.size() + 1))
	regulars = d.get("regulars", [])
	if regulars.is_empty():
		for n in REGULAR_NAMES:
			regulars.append({"name": n, "loyalty": 30, "visits": 0})
	complaints = d.get("complaints", [])
	special_orders = []
	for o in d.get("special_orders", []):
		o.qty = int(o.qty)
		o.due = int(o.due)
		special_orders.append(o)
	followers = int(d.get("followers", 0))
	mode = str(d.get("mode", "orta")) if MODES.has(str(d.get("mode", "orta"))) else "orta"
	renovation = d.get("renovation", {})
	if renovation.has("cleaned"):
		renovation.cleaned = (renovation.cleaned as Array).map(func(x): return int(x))
		for sp in renovation.get("spots", []):
			sp.id = int(sp.id)
	tutorial_step = int(d.get("tutorial_step", -1))
	daily_goals = d.get("daily_goals", [])
	goals_day = int(d.get("goals_day", 0))
	lifetime = d.get("lifetime", {"sales": 0, "revenue": 0, "kennel_sales": 0, "species": {}})
	if not lifetime.has("species"):
		lifetime.species = {}
	achievements = []
	for a in d.get("achievements", []):
		achievements.append(str(a))
	pet_returns = d.get("pet_returns", [])
	for rt in pet_returns:
		rt.day = int(rt.day)
		rt.refund = int(rt.refund)
	# Ruhsatlardan önceki kayıtlar: oyuncunun elinden bir şey alınmasın, hepsi açık gelir
	if d.has("licenses"):
		store_xp = int(d.get("store_xp", 0))
		licenses = []
		for l in d.licenses:
			licenses.append(str(l))
		for l in _free_licenses():
			if l not in licenses:
				licenses.append(l)
	else:
		licenses = LicenseDB.all_ids()
		store_xp = int(LicenseDB.LEVEL_XP[LicenseDB.LEVEL_XP.size() - 3])
	loan = d.get("loan", {})
	branches = int(d.get("branches", 0))
	adoption = []
	for a in d.get("adoption", []):
		if ADOPT_KINDS.has(str(a.get("kind", ""))):
			adoption.append({"uid": int(a.uid), "kind": str(a.kind), "name": str(a.name), "age": str(a.get("age", "")),
				"care": float(a.get("care", 60.0)), "cared_day": int(a.get("cared_day", 0))})
	_auid = int(d.get("auid", adoption.size() + 1))
	if not d.has("adoption"):
		refill_adoption(true)
	kennel_reset()
	var ks: Array = d.get("kennels", [])
	for i in mini(ks.size(), KENNEL_COUNT):
		var k: Dictionary = ks[i]
		if not k.is_empty() and KENNEL_KINDS.has(str(k.get("kind", ""))):
			kennels[i] = {"uid": int(k.uid), "kind": str(k.kind), "name": str(k.name), "age": str(k.get("age", "")),
				"price": int(k.price), "care": float(k.get("care", 60.0)), "cared_day": int(k.get("cared_day", 0)), "day": int(k.get("day", 1)),
				"asi": bool(k.get("asi", false)), "trait": str(k.get("trait", PetMatch.random_trait(rng)))}
	_kuid = int(d.get("kuid", 1))
	vet_day = int(d.get("vet_day", 0))
	social = []
	for p in d.get("social", []):
		if p is Dictionary and p.has("user"):
			social.append({"user": str(p.user), "text": str(p.get("text", "")), "img": str(p.get("img", "")), "likes": int(p.get("likes", 0)),
				"day": int(p.get("day", 1)), "mine": bool(p.get("mine", false)), "comments": p.get("comments", [])})
	markup = {}
	var mk: Dictionary = d.get("markup", {})
	for id in mk:
		markup[str(id)] = clampf(float(mk[id]), 0.5, 3.0)
	weather = str(d.get("weather", "gunesli"))
	roll_day(weather in ["gunesli", "bulutlu", "yagmurlu"])
	minute = PREP_MINUTE
	phase = "prep"
	_reset_stats()
	# Başarımlardan önceki kayıt: geçmişte hak edilenler sessizce açılır (para yağmuru olmasın)
	if not d.has("achievements"):
		check_achievements(true)
	return true


## Güvenli kayıt: önce geçici dosyaya yazılır ve geri okunup doğrulanır; sonra eski kayıt
## yedeğe (.bak) alınır, geçici dosya asıl kaydın yerine geçer. Yazarken oyun kapansa ya da
## telefonun pili bitse bile elde her zaman sağlam bir kayıt kalır.
## Doküman: https://docs.godotengine.org/en/stable/tutorials/io/saving_games.html
const SAVE_TMP := SAVE_PATH + ".tmp"
const SAVE_BAK := SAVE_PATH + ".bak"
const AUTOSAVE_SECONDS := 120.0       ## dükkân açıkken gerçek zamanla 2 dakikada bir
var session_active := false            ## oyun yüklendi/başladı (başlık ekranında kaydetme)
var loaded_from_backup := false        ## asıl kayıt bozuktu, yedekten açıldı
var _autosave_t := 0.0


func save_game() -> bool:
	var text := JSON.stringify(to_dict())
	var f := FileAccess.open(SAVE_TMP, FileAccess.WRITE)
	if f == null:
		push_warning("Kayıt açılamadı: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(text)
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK or _read_save(SAVE_TMP).is_empty():
		push_warning("Kayıt doğrulanamadı, eski kayıt korunuyor")
		return false
	# Eski kayıt sağlamsa yedeğe geçer; bozuksa yedeği ezmesin, silinir
	if FileAccess.file_exists(SAVE_PATH) and not _read_save(SAVE_PATH).is_empty():
		_remove(SAVE_BAK)
		DirAccess.rename_absolute(_abs(SAVE_PATH), _abs(SAVE_BAK))
	_remove(SAVE_PATH)
	if DirAccess.rename_absolute(_abs(SAVE_TMP), _abs(SAVE_PATH)) != OK:
		push_warning("Kayıt yerine konamadı")
		return false
	_autosave_t = 0.0
	return true


## Asıl kayıt, olmazsa yedek, o da olmazsa yarım kalmış geçici dosya denenir.
func load_game() -> bool:
	loaded_from_backup = false
	for path in [SAVE_PATH, SAVE_BAK, SAVE_TMP]:
		var data := _read_save(path)
		if data.is_empty():
			continue
		if from_dict(data):
			loaded_from_backup = path != SAVE_PATH
			if loaded_from_backup:
				push_warning("Kayıt yedekten yüklendi: " + path)
				save_game()
			return true
	return false


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SAVE_BAK)


func delete_save() -> void:
	for path in [SAVE_PATH, SAVE_BAK, SAVE_TMP]:
		_remove(path)


func _read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var j := JSON.new()
	if j.parse(f.get_as_text()) != OK:
		return {}
	var data = j.data
	return data if typeof(data) == TYPE_DICTIONARY and not (data as Dictionary).is_empty() else {}


func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(_abs(path))


## Telefonda uygulama arka plana atılınca / kapatılınca otomatik kaydet
func _notification(what: int) -> void:
	if not session_active:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()
