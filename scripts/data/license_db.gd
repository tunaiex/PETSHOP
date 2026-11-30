class_name LicenseDB
extends RefCounted
## Dükkân seviyeleri ve ruhsatlar.
##
## Oyuncu satış yaptıkça, müşteriyi memnun ettikçe XP kazanır; seviye atlayınca yeni ruhsatlar
## alınabilir hale gelir. Ruhsat parayla alınır ve AkvaPazar'da yeni türleri/ürünleri/mobilyaları açar.
## Hiçbir ruhsatta geçmeyen şeyler her zaman açıktır (mama, bakım ürünleri, raflar, dekor...).
##
## Yayın için tasarım: ilk seviye ilk günün içinde gelir, her seviye bir "açılış anı" verir
## (büyük kutlama + yeni kartlar), kilitli kartlar katalogda görünür kalır ki izleyici neyin
## geleceğini görsün.

## Seviye n için gereken toplam XP (index = seviye - 1)
const LEVEL_XP := [0, 250, 700, 1400, 2400, 3800, 5600, 8000, 11000, 15000, 20000, 26000]

const LICENSES := [
	{"id": "tatli_su", "name": "Tatlı Su Akvaryumu", "lv": 1, "price": 0, "icon": "fish_lepistes",
		"desc": "Lepistes, neon, japon, beta, moli, zebra: her pet shop'un ekmeği.",
		"species": ["lepistes", "neon", "japon", "beta", "moli", "zebra", "alabalik", "kedi"],
		"furniture": ["akvaryum_beyaz", "akvaryum_ceviz", "tank_rafi"]},
	{"id": "kucuk_dostlar", "name": "Küçük Dostlar", "lv": 2, "price": 400, "icon": "fish_hamster",
		"desc": "Hamster, civciv ve cüce tavşan. Çocuklu aileler bayılır.",
		"species": ["hamster", "civciv", "tavsan"], "products": ["kafes_yemi", "ae_civciv_yemi"],
		"furniture": ["hamster_kafesi", "civciv_kafesi", "kucuk_hayvan_kafesi"]},
	{"id": "tropikal", "name": "Tropikal Akvaryum", "lv": 3, "price": 900, "icon": "fish_melek",
		"desc": "Melek, koi, pirana, diskus ve kemancı yengeç. Büyük akvaryum duvarları.",
		"species": ["melek", "koi", "pirana", "diskus", "yengec"],
		"furniture": ["tank_rafi_2", "turk_akvaryum_rafi", "balikci_duvari_siyah", "balikci_duvari_beyaz", "akvaryum_kabin"]},
	{"id": "kus", "name": "Kuş Ruhsatı", "lv": 4, "price": 1300, "icon": "fish_cennet_papagani",
		"desc": "Cennet papağanı ve kuş yemleri. Dükkân cıvıl cıvıl olur.",
		"species": ["cennet_papagani"], "products": ["kus_yemi", "ae_kus_kraker"]},
	{"id": "kedi", "name": "Kedi Ruhsatı", "lv": 5, "price": 1900, "icon": "",
		"desc": "Kedi odasına Munchkin ve Sfenks yavruları.", "kennel": ["munchkin", "sfenks"]},
	{"id": "kopek", "name": "Köpek Ruhsatı", "lv": 6, "price": 2600, "icon": "",
		"desc": "Alman kurdu, Shiba, Labrador, Corgi, Bulldog, Doberman ve kostümlü Chihuahua yavruları.",
		"kennel": ["alman_kurdu", "shiba", "labrador", "corgi", "bulldog", "doberman", "chihuahua"]},
	{"id": "tuzlu", "name": "Tuzlu Su (Resif)", "lv": 7, "price": 3500, "icon": "fish_palyaco",
		"desc": "Palyaço, cerrah, mandarin, aslan, balon ve deniz atı.",
		"species": ["palyaco", "cerrah", "mandarin", "aslan", "balon", "denizati"]},
	{"id": "egzotik", "name": "Egzotik Hayvanlar", "lv": 8, "price": 5000, "icon": "fish_aksolotl",
		"desc": "Kaplumbağa, tarantula ve aksolotl. Teraryum açılır.",
		"species": ["kaplumbaga", "orumcek", "aksolotl"], "furniture": ["teraryum"]},
	{"id": "nadir", "name": "Nadir Türler (CITES)", "lv": 10, "price": 9000, "icon": "fish_arowana",
		"desc": "Gümüş arowana, fener balığı ve kara mamba. Koleksiyoncular kapıda.",
		"species": ["arowana", "fener", "mamba"]},
]

## kind ("fish" | "prod" | "furn" | "kennel") -> anahtar adı
const KIND_KEY := {"fish": "species", "prod": "products", "furn": "furniture", "kennel": "kennel"}


static func level_for_xp(xp: int) -> int:
	var lv := 1
	for i in LEVEL_XP.size():
		if xp >= int(LEVEL_XP[i]):
			lv = i + 1
	return lv


static func max_level() -> int:
	return LEVEL_XP.size()


## [bu seviyede kazanılan, bir sonraki seviyeye gereken] (son seviyede [1, 1])
static func progress(xp: int) -> Array:
	var lv := level_for_xp(xp)
	if lv >= max_level():
		return [1, 1]
	var lo: int = LEVEL_XP[lv - 1]
	var hi: int = LEVEL_XP[lv]
	return [xp - lo, hi - lo]


static func get_license(id: String) -> Dictionary:
	for l in LICENSES:
		if l.id == id:
			return l
	return {}


## Bu şeyi açan ruhsat (yoksa boş: her zaman açık)
static func license_for(kind: String, id: String) -> Dictionary:
	var key: String = KIND_KEY.get(kind, "")
	for l in LICENSES:
		if id in l.get(key, []):
			return l
	return {}


## Bu seviyede yeni alınabilir olan ruhsatlar
static func unlocked_at(lv: int) -> Array:
	return LICENSES.filter(func(l): return int(l.lv) == lv)


static func all_ids() -> Array:
	return LICENSES.map(func(l): return l.id)
