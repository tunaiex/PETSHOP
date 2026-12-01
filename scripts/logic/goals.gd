class_name Goals
extends RefCounted
## İlk gün rehberi ve günlük hedefler.
##  - Rehber: yeni oyunda adım adım (kasa, akvaryum, ekipman, balık, raf, açılış, ilk satış, gün sonu).
##    Her adım küçük para + XP verir, sonunda bonus.
##  - Günlük hedefler: rehber bitince her sabah 3 hedef (satış, ciro, mutlu müşteri, bahşiş,
##    yavru sahiplendirme, özel sipariş, müşteri kaçırmamak, temiz tanklar). Seviyeyle zorlaşır.
## Game'e bağımlı değil (döngüsel bağımlılık olmasın): durum parametre olarak gelir.

const TUTORIAL := [
	{"text": "Harap dükkânı temizle", "hint": "Çöpler, koliler, toz, örümcek ağları ve lekeler: bakıp ETKİLEŞ", "check": "temiz"},
	{"text": "Duvarları boya", "hint": "Köşedeki boya setine bak", "check": "boya"},
	{"text": "Sigortayı onar, ışıkları yak", "hint": "Sol duvardaki sigorta kutusuna bak", "check": "isik"},
	{"text": "Kasa tezgâhı yerleştir", "hint": "Depodaki laptop > AkvaPazar > Mobilya > Mağaza (ücretsiz)", "check": "kasa"},
	{"text": "Bir akvaryum al ve yerleştir", "hint": "AkvaPazar > Mobilya > Akvaryum", "check": "tank"},
	{"text": "Akvaryumu donat: kum, filtre, lamba", "hint": "Akvaryuma bakıp ETKİLEŞ", "check": "equipped"},
	{"text": "Balık sipariş et, gelince tanka bırak", "hint": "AkvaPazar > Balık; kargo kapıya gelir", "check": "fish"},
	{"text": "Bir raf kur ve ürün diz", "hint": "Raf al, ürün sipariş et, koliyi rafa diz", "check": "shelf"},
	{"text": "Dükkânı aç", "hint": "Kapıya bakıp ETKİLEŞ", "check": "open"},
	{"text": "İlk satışını yap", "hint": "Müşteri kasaya gelince ürünlere dokunup okut", "check": "sale"},
	{"text": "Günü bitir", "hint": "Kapanış saatinde rapor gelir", "check": "day2"},
]
const RENO_STEPS := 3       ## harap başlangıç adımları (harabesiz oyunda atlanır)
const STEP_MONEY := 150
const STEP_XP := 25
const TUTORIAL_BONUS := 1000

## stat: Game.stats anahtarı; base + per*(seviye-1) hedef
const DAILY := [
	{"id": "sales", "text": "%d satış yap", "stat": "sales", "base": 4, "per": 2},
	{"id": "revenue", "text": "%d ₺ ciro yap", "stat": "revenue", "base": 600, "per": 400},
	{"id": "happy", "text": "%d mutlu müşteri", "stat": "happy", "base": 4, "per": 2},
	{"id": "tips", "text": "%d ₺ bahşiş topla", "stat": "tips", "base": 25, "per": 15},
	{"id": "kennel", "text": "Bir yavruyu yeni yuvasına gönder", "stat": "kennel_sales", "base": 1, "per": 0, "need": "kennel"},
	{"id": "special", "text": "Bir özel siparişi teslim et", "stat": "specials", "base": 1, "per": 0, "need": "special"},
	{"id": "noloss", "text": "Gün boyu hiç müşteri kaçırma", "stat": "lost_customers", "base": 0, "per": 0, "end": true},
	{"id": "clean", "text": "Kapanışta bütün tanklar temiz olsun", "check": "clean", "base": 1, "per": 0, "end": true},
]


static func tutorial_done(g: Node, i: int) -> bool:
	match str(TUTORIAL[i].check):
		"temiz":
			var p: Array = g.renovation_progress()
			return p[0] >= p[1]
		"boya":
			return not bool(g.renovation.get("active", false)) or bool(g.renovation.get("painted", false))
		"isik":
			return not bool(g.renovation.get("active", false)) or bool(g.renovation.get("lights", false))
		"kasa":
			return g.has_furniture("kasa")
		"tank":
			return _water_tanks(g).size() > 0
		"equipped":
			for t in _water_tanks(g):
				if str(t.get("gravel", "")) != "" and int(t.get("filter", 0)) > 0 and bool(t.get("light", false)):
					return true
			return false
		"fish":
			for t in g.tanks:
				if t.unlocked and not (t.fish as Array).is_empty():
					return true
			return false
		"shelf":
			for f in g.furniture:
				if f.has("shelf") and g.shelf_total(f) > 0:
					return true
			return false
		"open":
			return g.phase in ["open", "closing", "report"] or g.day > 1
		"sale":
			return int(g.lifetime.get("sales", 0)) > 0
		"day2":
			return g.day >= 2
	return false


static func _water_tanks(g: Node) -> Array:
	return g.tanks.filter(func(t): return t.unlocked and TankSim.habitat_of(t) == "su")


static func make_daily(rng: RandomNumberGenerator, level: int, has_kennel: bool, has_special: bool) -> Array:
	var pool: Array = DAILY.filter(func(d):
		var need := str(d.get("need", ""))
		return need == "" or (need == "kennel" and has_kennel) or (need == "special" and has_special))
	pool.shuffle()
	var out: Array = []
	for d in pool:
		if out.size() >= 3:
			break
		if out.any(func(o): return bool(o.get("end", false))) and d.get("end", false):
			continue    # günde en fazla bir gün-sonu hedefi
		var target: int = int(d.base) + int(d.per) * (level - 1)
		var text: String = str(d.text) % target if "%d" in str(d.text) else str(d.text)
		out.append({"id": d.id, "text": text, "stat": d.get("stat", ""), "check": d.get("check", ""), "target": target,
			"end": d.get("end", false), "done": false})
	return out


## Gün içinde ilerleme [şu an, hedef]
static func progress(g: Node, goal: Dictionary) -> Array:
	if goal.get("end", false):
		return [0, 1]
	return [int(g.stats.get(str(goal.stat), 0)), int(goal.target)]


## Gün sonunda tutuldu mu (gün-sonu hedefleri için)
static func end_ok(g: Node, goal: Dictionary) -> bool:
	match str(goal.id):
		"noloss":
			return int(g.stats.get("lost_customers", 0)) == 0 and int(g.stats.get("sales", 0)) > 0
		"clean":
			for t in g.tanks:
				if t.unlocked and float(t.get("dirt", 0.0)) > 40.0:
					return false
			return g.tanks.any(func(t): return t.unlocked)
	var p := progress(g, goal)
	return p[0] >= p[1]


static func reward(level: int) -> int:
	return 150 + 60 * level
