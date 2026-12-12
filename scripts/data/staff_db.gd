class_name StaffDB
extends RefCounted
## Personel adayları: isim, yaş, görünüm (Rocketbox karakteri), günlük ücret ve yetenekler.
## Yetenekler 1-10 arası; çalışanın oyundaki işini doğrudan etkiler (Employee ve Game.skill()).

const SKILLS := [
	["kasa", "Kasiyerlik", "Kasada müşteriyi ne kadar çabuk okutur (6 sn bekleme kısalır)."],
	["guler", "Güler yüz", "Kasada güler yüz itibarı artırır."],
	["dikkat", "Dikkat", "Düşükse para üstünü arada yanlış verir."],
	["bakim", "Hayvan bakımı", "Kedi-köpeği daha iyi sever, tankı daha doğru besler."],
	["hiz", "Çalışma hızı", "Yürüme ve iş bitirme hızı."],
	["duzen", "Raf düzeni", "Bir seferde rafa kaç ürün dizer."],
	["temizlik", "Temizlik", "Yerdeki pisliği ne kadar çabuk temizler."],
]

const ROLES := {"kasiyer": "Kasiyer", "bakimci": "Dükkân Görevlisi"}

## Portresi çizilmiş yetişkin karakterler (tools/ikon_portre.gd → assets/ui/portre/)
const MODELS := [
	"genc_kadin_01", "genc_kadin_02", "genc_erkek_01", "genc_erkek_02",
	"musteri_kadin_01", "musteri_kadin_02", "musteri_kadin_03", "musteri_kadin_04", "musteri_kadin_05",
	"musteri_kadin_06", "musteri_kadin_07", "musteri_kadin_08", "musteri_kadin_09", "musteri_kadin_10",
	"musteri_erkek_01", "musteri_erkek_02", "musteri_erkek_03", "musteri_erkek_04", "musteri_erkek_05",
	"musteri_erkek_06", "musteri_erkek_07", "musteri_erkek_08", "musteri_erkek_09", "musteri_erkek_10",
	"kasiyer_kadin", "bakimci_erkek", "yasli_erkek_02", "yasli_kadin_01",
]

const FEMALE := ["Ayşe", "Elif", "Zeynep", "Merve", "Selin", "Ece", "Damla", "Gizem", "Büşra", "Esra", "Derya", "Seda", "Tuğba", "Melis", "Ceren", "Hande", "Nazlı", "Defne", "Buse", "Sevgi", "Filiz", "Gül"]
const MALE := ["Mehmet", "Ahmet", "Mustafa", "Emre", "Burak", "Can", "Kerem", "Onur", "Serkan", "Murat", "Oğuz", "Barış", "Tolga", "Hakan", "Eren", "Umut", "Cem", "Kaan", "Volkan", "Erkan", "Sinan", "Yusuf"]
const SURNAMES := ["Yılmaz", "Kaya", "Demir", "Şahin", "Çelik", "Yıldız", "Aydın", "Öztürk", "Arslan", "Doğan", "Kılıç", "Aslan", "Çetin", "Kara", "Koç", "Kurt", "Özkan", "Polat", "Erdem", "Güneş", "Akın", "Tekin", "Bulut", "Ege", "Deniz", "Sarı"]

const BIOS := {
	"kasiyer": ["3 yıl zincir markette kasiyerlik yaptı.", "Kafede barista ve kasa sorumlusuydu.", "Eczanede tezgâhtarlık deneyimi var.", "AVM'de mağaza satış danışmanıydı.", "Bayram tatillerinde pazarda tezgâh açtı."],
	"bakimci": ["Veteriner kliniğinde stajyerdi.", "Evinde 3 kedi, 1 köpek ve bir akvaryumu var.", "Barınakta gönüllü çalıştı.", "Akvaryum kulübü üyesi, su kimyasından anlar.", "Depoda raf ve stok işi yaptı."],
	"karma": ["Üniversite öğrencisi, yarı zamanlı iş arıyor.", "İlk işini arıyor, hevesli.", "Turizmde sezonluk çalıştı.", "Kurye olarak çalıştı, mahalleyi iyi bilir.", "Uzun süredir iş arıyor, çok istekli."],
}


static func is_female(model: String) -> bool:
	return model.contains("kadin")


static func portrait(model: String) -> String:
	return "res://assets/ui/portre/%s.png" % model


## Oyundaki görünüm: önlüklü özel modeller varsa onlar, yoksa düz model (önlük kodla eklenir)
static func model_path(model: String) -> String:
	var onluk := "res://assets/models/characters/%s_onluk.glb" % model
	if ResourceLoader.exists(onluk):
		return onluk
	return "res://assets/models/characters/%s.glb" % model


static func has_baked_apron(model: String) -> bool:
	return ResourceLoader.exists("res://assets/models/characters/%s_onluk.glb" % model)


## Rol uygunluğu 0-10
static func fit(c: Dictionary, role: String) -> float:
	var s: Dictionary = c.get("skills", {})
	if role == "kasiyer":
		return float(s.get("kasa", 5)) * 0.45 + float(s.get("guler", 5)) * 0.3 + float(s.get("dikkat", 5)) * 0.25
	return float(s.get("bakim", 5)) * 0.35 + float(s.get("hiz", 5)) * 0.2 + float(s.get("duzen", 5)) * 0.2 + float(s.get("temizlik", 5)) * 0.25


static func best_role(c: Dictionary) -> String:
	return "kasiyer" if fit(c, "kasiyer") >= fit(c, "bakimci") else "bakimci"


static func wage_for(skills: Dictionary, age: int, rng: RandomNumberGenerator) -> int:
	var total := 0
	for k in skills:
		total += int(skills[k])
	var w: float = 70.0 + total * 2.6 + (8.0 if age > 35 else 0.0) + rng.randf_range(-12.0, 12.0)
	return int(round(w / 5.0) * 5.0)


## Bir günün başvuruları. Aynı gün aynı karakter iki kez gelmez.
static func generate(count: int, seed_value: int, start_id: int, exclude_models: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pool: Array = MODELS.filter(func(m): return m not in exclude_models)
	var out: Array = []
	for i in count:
		if pool.is_empty():
			pool = MODELS.duplicate()
		var model: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		out.append(make(model, rng, start_id + i))
	return out


static func make(model: String, rng: RandomNumberGenerator, id: int) -> Dictionary:
	var female := is_female(model)
	var first: String = (FEMALE if female else MALE)[rng.randi_range(0, (FEMALE if female else MALE).size() - 1)]
	var last: String = SURNAMES[rng.randi_range(0, SURNAMES.size() - 1)]
	var age: int
	if model.begins_with("genc"):
		age = rng.randi_range(19, 25)
	elif model.begins_with("yasli"):
		age = rng.randi_range(52, 61)
	else:
		age = rng.randi_range(24, 47)
	# Her adayın bir eğilimi var: kasa, bakım ya da karma (ortalama)
	var focus: String = ["kasiyer", "bakimci", "karma"][rng.randi_range(0, 2)]
	var skills := {}
	for s in SKILLS:
		var key: String = s[0]
		var mid := 5.0
		if focus == "kasiyer":
			mid = 7.0 if key in ["kasa", "guler", "dikkat"] else 4.0
		elif focus == "bakimci":
			mid = 7.0 if key in ["bakim", "hiz", "duzen", "temizlik"] else 4.0
		if age > 45 and key == "hiz":
			mid -= 1.5
		if age > 45 and key == "dikkat":
			mid += 1.0
		if age < 23 and key == "hiz":
			mid += 1.0
		skills[key] = clampi(int(round(rng.randfn(mid, 1.8))), 1, 10)
	var bios: Array = BIOS[focus]
	var years: int = 0 if focus == "karma" and age < 23 else rng.randi_range(1, clampi(age - 18, 1, 15))
	return {
		"id": id, "name": "%s %s" % [first, last], "age": age, "model": model,
		"skills": skills, "wage": wage_for(skills, age, rng),
		"bio": bios[rng.randi_range(0, bios.size() - 1)], "years": years,
	}


## Eski kayıtlarda ya da profil yoksa kullanılan varsayılan çalışan
static func default_profile(role: String) -> Dictionary:
	var skills := {}
	for s in SKILLS:
		skills[s[0]] = 5
	if role == "kasiyer":
		return {"id": 0, "name": "Selin Aydın", "age": 29, "model": "kasiyer_kadin", "skills": skills, "wage": 180, "bio": "", "years": 4}
	return {"id": 0, "name": "Murat Kaya", "age": 34, "model": "bakimci_erkek", "skills": skills, "wage": 140, "bio": "", "years": 6}
