class_name PetMatch
extends RefCounted
## Kedi/köpek eşleştirme: sahiplenmek isteyen müşterinin başvuru kartı ile yavrunun
## özelliklerini karşılaştırır, 0-100 uyum puanı ve gerekçeler üretir.
##
## Doğru eşleşme: satış + bahşiş + itibar + XP. Kötü eşleşme: müşteri vazgeçer ya da
## alır ama birkaç gün sonra gerekçesiyle iade eder (Game.pet_returns).

## Irk özellikleri. enerji 1 sakin, 2 orta, 3 çok enerjik; boy 1 küçük, 2 orta, 3 büyük
const BREEDS := {
	"alman_kurdu": {"enerji": 3, "boy": 3, "cocuk": true, "daire": false, "bekci": true, "tuy": 3, "alerji": false},
	"shiba": {"enerji": 2, "boy": 2, "cocuk": false, "daire": true, "bekci": false, "tuy": 3, "alerji": false},
	"labrador": {"enerji": 3, "boy": 3, "cocuk": true, "daire": false, "bekci": false, "tuy": 2, "alerji": false},
	"corgi": {"enerji": 2, "boy": 2, "cocuk": true, "daire": true, "bekci": false, "tuy": 3, "alerji": false},
	"bulldog": {"enerji": 1, "boy": 2, "cocuk": true, "daire": true, "bekci": false, "tuy": 1, "alerji": false},
	"doberman": {"enerji": 3, "boy": 3, "cocuk": false, "daire": false, "bekci": true, "tuy": 1, "alerji": false},
	"chihuahua": {"enerji": 2, "boy": 1, "cocuk": false, "daire": true, "bekci": false, "tuy": 1, "alerji": false},
	"munchkin": {"enerji": 2, "boy": 1, "cocuk": true, "daire": true, "bekci": false, "tuy": 2, "alerji": false},
	"sfenks": {"enerji": 2, "boy": 1, "cocuk": true, "daire": true, "bekci": false, "tuy": 0, "alerji": true},
}
const CATS := ["munchkin", "sfenks"]
## Her yavrunun kendi huyu (ırkın üstüne)
const PERSONALITIES := {
	"sakin": {"ad": "Sakin", "enerji": -1},
	"oyuncu": {"ad": "Oyuncu", "enerji": 1},
	"sevecen": {"ad": "Sevecen", "cocuk": true},
	"utangac": {"ad": "Utangaç", "cocuk": false},
	"merakli": {"ad": "Meraklı"},
}

const SURNAMES := ["Yılmaz", "Kaya", "Demir", "Şahin", "Çelik", "Yıldız", "Aydın", "Öztürk", "Arslan", "Doğan", "Kılıç", "Aslan", "Çetin", "Koç", "Kurt"]
const HOMES := [["daire", "Apartman dairesi"], ["bahce", "Bahçeli müstakil ev"], ["site", "Bahçeli site dairesi"]]
const LIFE := [["evde", "Evden çalışıyor"], ["disarida", "Gün boyu işte"], ["sporcu", "Koşmayı, yürüyüşü sever"], ["emekli", "Emekli, vakti bol"]]
const FAMILY := [["cocuklu", "Küçük çocukları var"], ["yalniz", "Yalnız yaşıyor"], ["cift", "Çocuksuz çift"], ["yasli", "Yaşlı bir çift"]]
const WISHES := [["", ""], ["", ""], ["alerji", "Evde tüy alerjisi var"], ["bekci", "Evi koruyacak bir köpek istiyor"],
	["sakin", "Sakin bir dost arıyor"], ["oyun", "Çocuklarla oynayacak bir dost istiyor"], ["kucuk", "Küçük bir hayvan istiyor"]]


static func traits(pet: Dictionary) -> Dictionary:
	var t: Dictionary = BREEDS.get(str(pet.get("kind", "")), BREEDS.labrador).duplicate()
	var p: Dictionary = PERSONALITIES.get(str(pet.get("trait", "")), {})
	t.enerji = clampi(int(t.enerji) + int(p.get("enerji", 0)), 1, 3)
	if p.has("cocuk"):
		t.cocuk = bool(p.cocuk)
	return t


## Kartta gösterilecek kısa etiketler
static func pet_tags(pet: Dictionary) -> Array:
	var t := traits(pet)
	var out: Array = []
	out.append(["Sakin", "Dengeli", "Çok enerjik"][int(t.enerji) - 1])
	out.append(["Küçük", "Orta boy", "Büyük"][int(t.boy) - 1])
	out.append("Daireye uygun" if t.daire else "Bahçe ister")
	out.append("Çocuklarla iyi" if t.cocuk else "Yetişkin ev")
	if t.alerji:
		out.append("Tüysüz")
	elif int(t.tuy) >= 3:
		out.append("Çok tüy döker")
	if t.bekci:
		out.append("Bekçi")
	var p: Dictionary = PERSONALITIES.get(str(pet.get("trait", "")), {})
	if not p.is_empty():
		out.append("Huyu: " + str(p.ad))
	return out


static func random_trait(rng: RandomNumberGenerator) -> String:
	var keys := PERSONALITIES.keys()
	return keys[rng.randi_range(0, keys.size() - 1)]


## Rastgele başvuru: {name, want ("kopek"|"kedi"|""), home, life, family, wish, budget, lines}
static func make_applicant(rng: RandomNumberGenerator, max_price: int) -> Dictionary:
	var a := {}
	a.name = "%s ailesi" % SURNAMES[rng.randi_range(0, SURNAMES.size() - 1)]
	var r := rng.randf()
	a.want = "kopek" if r < 0.5 else ("kedi" if r < 0.8 else "")
	var h: Array = HOMES[rng.randi_range(0, HOMES.size() - 1)]
	var l: Array = LIFE[rng.randi_range(0, LIFE.size() - 1)]
	var f: Array = FAMILY[rng.randi_range(0, FAMILY.size() - 1)]
	var w: Array = WISHES[rng.randi_range(0, WISHES.size() - 1)]
	if w[0] == "bekci" and a.want == "kedi":
		w = ["", ""]
	if w[0] == "oyun" and f[0] != "cocuklu":
		f = FAMILY[0]
	a.home = h[0]
	a.life = l[0]
	a.family = f[0]
	a.wish = w[0]
	a.budget = int(snapped(max_price * rng.randf_range(0.85, 1.35), 100))
	a.lines = [h[1], l[1], f[1]]
	if w[1] != "":
		a.lines.append(w[1])
	a.lines.append("Bütçe: en fazla %d ₺" % int(a.budget))
	return a


## {score: 0-100, good: [..], bad: [..]}
static func score(a: Dictionary, pet: Dictionary) -> Dictionary:
	var dog: bool = not str(pet.get("kind", "")) in CATS
	var t := traits(pet)
	var s := 70.0
	var good: Array = []
	var bad: Array = []
	if a.want == "kopek" and not dog:
		s -= 45; bad.append("Köpek istiyordu, bu bir kedi")
	elif a.want == "kedi" and dog:
		s -= 45; bad.append("Kedi istiyordu, bu bir köpek")
	elif a.want != "":
		s += 5; good.append("Tam aradığı tür")
	if a.home == "daire":
		if not t.daire:
			s -= 25; bad.append("Dairede bu boy/enerji zor")
		else:
			s += 8; good.append("Daireye uygun")
	elif a.home == "bahce" and int(t.boy) == 3:
		s += 10; good.append("Bahçe büyük köpeğe ideal")
	if a.family == "cocuklu":
		if t.cocuk:
			s += 10; good.append("Çocuklarla iyi geçinir")
		else:
			s -= 25; bad.append("Küçük çocuklu eve uygun değil")
	if a.life == "disarida" and int(t.enerji) == 3:
		s -= 20; bad.append("Gün boyu yalnız kalırsa sıkılır")
	elif a.life == "sporcu" and int(t.enerji) == 3:
		s += 15; good.append("Enerjisi sahibine denk")
	elif a.life in ["emekli", "evde"] and int(t.enerji) == 1:
		s += 10; good.append("Sakin ev hayatına uygun")
	elif a.life == "sporcu" and int(t.enerji) == 1:
		s -= 10; bad.append("Koşu arkadaşı olamaz")
	if a.family == "yasli" and int(t.enerji) == 3:
		s -= 15; bad.append("Yaşlı çifte fazla hareketli")
	match str(a.wish):
		"alerji":
			if t.alerji:
				s += 20; good.append("Tüysüz: alerjiye uygun")
			else:
				s -= 40; bad.append("Tüy alerjisi olan eve uygun değil")
		"bekci":
			if t.bekci:
				s += 20; good.append("İyi bir bekçi")
			else:
				s -= 10; bad.append("Bekçi köpeği değil")
		"sakin":
			if int(t.enerji) == 1:
				s += 15; good.append("Aradığı sakin dost")
			elif int(t.enerji) == 3:
				s -= 15; bad.append("Sakin değil, çok enerjik")
		"oyun":
			if t.cocuk and int(t.enerji) >= 2:
				s += 15; good.append("Çocuklarla oyuna bayılır")
		"kucuk":
			if int(t.boy) == 1:
				s += 15; good.append("Tam istediği gibi küçük")
			elif int(t.boy) == 3:
				s -= 20; bad.append("Fazla büyük")
	if int(pet.get("price", 0)) > int(a.budget):
		s -= 30; bad.append("Bütçesini aşıyor")
	return {"score": int(clamp(s, 0.0, 100.0)), "good": good, "bad": bad}


## Puandan 0-3 kalp
static func hearts(score: int) -> int:
	return 3 if score >= 85 else (2 if score >= 65 else (1 if score >= 45 else 0))
