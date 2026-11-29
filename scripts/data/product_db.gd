class_name ProductDB
extends RefCounted
## Raf ürünleri ve bakım malzemeleri.
## "use" alanı: oyuncu bakım için kullanır mı (yem, ilaç, su düzenleyici).

const PRODUCTS := {
	"yem": {
		"name": "Tropikal Balık Yemi", "buy": 18, "price": 45, "use": true,
		"color": Color(0.1, 0.45, 0.3), "shape": "can", "model": "yem_tropikal", "food": "tropikal",
		"desc": "Pul yem. Tropikal tatlı su ve deniz balıkları için.",
	},
	"yem_japon": {
		"name": "Japon Balığı Yemi", "buy": 20, "price": 50, "use": true,
		"color": Color(0.75, 0.1, 0.12), "shape": "can", "model": "yem_japon", "food": "soguk",
		"desc": "Pul yem. Japon balığı, koi ve alabalık gibi soğuk su balıkları için.",
	},
	"kafes_yemi": {
		"name": "AegeanEats Kemirgen Yemi 500 g", "buy": 22, "price": 55, "use": true,
		"color": Color(0.85, 0.65, 0.2), "shape": "bag", "model": "ae_kemirgen", "h": 0.24, "food": "kafes",
		"desc": "Tohum karışımı. Hamster ve civcivler için.",
	},
	"kedi_konservesi": {
		"name": "Kedi Konservesi", "buy": 14, "price": 35, "use": false,
		"color": Color(0.9, 0.5, 0.2), "shape": "can", "model": "cat_food_can", "h": -1.0,
		"desc": "Yaş kedi maması. Kedi sahipleri severek alır.",
	},
	"kopek_etli": {
		"name": "AegeanEats Köpek Maması Etli 1 kg", "buy": 55, "price": 120, "use": false,
		"color": Color(0.7, 0.2, 0.3), "shape": "bag", "model": "kopek_etli", "h": 0.26,
		"desc": "Yetişkin köpekler için etli kuru mama.",
	},
	"kopek_karidesli": {
		"name": "AegeanEats Köpek Maması Karidesli 1 kg", "buy": 58, "price": 125, "use": false,
		"color": Color(0.2, 0.6, 0.6), "shape": "bag", "model": "kopek_karidesli", "h": 0.26,
		"desc": "Yetişkin köpekler için karidesli kuru mama.",
	},
	"kopek_kuzulu": {
		"name": "AegeanEats Köpek Maması Kuzulu 1 kg", "buy": 60, "price": 130, "use": false,
		"color": Color(0.5, 0.3, 0.6), "shape": "bag", "model": "kopek_kuzulu", "h": 0.26,
		"desc": "Yetişkin köpekler için kuzu etli kuru mama.",
	},
	"kopek_somonlu": {
		"name": "AegeanEats Köpek Maması Somonlu 1 kg", "buy": 60, "price": 130, "use": false,
		"color": Color(0.2, 0.5, 0.8), "shape": "bag", "model": "kopek_somonlu", "h": 0.26,
		"desc": "Yetişkin köpekler için somonlu kuru mama.",
	},
	"kedi_karidesli": {
		"name": "AegeanEats Kedi Maması Karidesli 1 kg", "buy": 50, "price": 110, "use": false,
		"color": Color(0.1, 0.55, 0.55), "shape": "bag", "model": "kedi_mamalari", "part": "prisma-m3", "h": 0.26,
		"desc": "Yetişkin kediler için kuru mama.",
	},
	"kedi_etli": {
		"name": "AegeanEats Kedi Maması Etli 1 kg", "buy": 48, "price": 105, "use": false,
		"color": Color(0.7, 0.25, 0.3), "shape": "bag", "model": "kedi_mamalari", "part": "prisma-m2", "h": 0.26,
		"desc": "Yetişkin kediler için kuru mama.",
	},
	"kedi_somonlu": {
		"name": "AegeanEats Kedi Maması Somonlu 1 kg", "buy": 52, "price": 115, "use": false,
		"color": Color(0.15, 0.55, 0.8), "shape": "bag", "model": "kedi_mamalari", "part": "prisma-m1", "h": 0.26,
		"desc": "Yetişkin kediler için kuru mama.",
	},
	"kedi_kuzulu": {
		"name": "AegeanEats Kedi Maması Kuzulu 1 kg", "buy": 52, "price": 115, "use": false,
		"color": Color(0.5, 0.35, 0.7), "shape": "bag", "model": "kedi_mamalari", "part": "prisma-m0", "h": 0.26,
		"desc": "Yetişkin kediler için kuru mama.",
	},
	"konserve_tavuklu": {
		"name": "AegeanEats Köpek Konservesi Tavuklu", "buy": 16, "price": 40, "use": false,
		"color": Color(0.95, 0.6, 0.2), "shape": "can", "model": "kopek_konserve", "part": "Grup3", "h": 0.11,
		"desc": "Yaş köpek maması.",
	},
	"konserve_somonlu": {
		"name": "AegeanEats Köpek Konservesi Somonlu", "buy": 18, "price": 42, "use": false,
		"color": Color(0.95, 0.5, 0.3), "shape": "can", "model": "kopek_konserve", "part": "Grup2", "h": 0.11,
		"desc": "Yaş köpek maması.",
	},
	"konserve_karidesli": {
		"name": "AegeanEats Köpek Konservesi Karidesli", "buy": 18, "price": 42, "use": false,
		"color": Color(0.85, 0.2, 0.25), "shape": "can", "model": "kopek_konserve", "part": "Grup5", "h": 0.11,
		"desc": "Yaş köpek maması.",
	},
	"kopek_kemigi": {
		"name": "Çiğneme Kemiği", "buy": 10, "price": 30, "use": false,
		"color": Color(0.9, 0.85, 0.7), "shape": "box", "model": "kemik", "part": "polySurface1", "h": 0.2,
		"desc": "Köpeklerin diş sağlığı için doğal kemik.",
	},
	"ae_kedi_odul": {
		"name": "AegeanEats Kedi Ödül Çubuğu (Somonlu)", "buy": 22, "price": 55, "use": false,
		"color": Color(0.62, 0.18, 0.45), "shape": "box", "model": "ae_kedi_odul", "h": 0.17,
		"desc": "Kedilerin bayıldığı somonlu ödül çubukları, 10'lu paket.",
	},
	"ae_kopek_odul": {
		"name": "AegeanEats Köpek Bisküvisi (Kuzulu)", "buy": 30, "price": 75, "use": false,
		"color": Color(0.85, 0.42, 0.12), "shape": "can", "model": "ae_kopek_odul", "h": 0.18,
		"desc": "Fırında pişmiş kuzulu ödül bisküvisi, 300 g kavanoz.",
	},
	"ae_kus_kraker": {
		"name": "AegeanEats Ballı Kuş Krakeri", "buy": 16, "price": 40, "use": false,
		"color": Color(0.2, 0.55, 0.3), "shape": "box", "model": "ae_kus_kraker", "h": 0.24,
		"desc": "Kafese asılan ballı tohum krakeri, 2'li.",
	},
	"ae_civciv_yemi": {
		"name": "AegeanEats Civciv Başlangıç Yemi 1 kg", "buy": 20, "price": 50, "use": true, "food": "kafes",
		"color": Color(0.96, 0.85, 0.35), "shape": "bag", "model": "ae_kafes_yemi_civciv", "h": 0.22,
		"desc": "Civcivler için kırık tane başlangıç yemi.",
	},
	"mama_kabi": {
		"name": "Paslanmaz Mama Kabı", "buy": 25, "price": 65, "use": false,
		"color": Color(0.2, 0.2, 0.22), "shape": "box", "model": "mama_kabi", "h": 0.07,
		"desc": "Kaymaz tabanlı çelik mama kabı.",
	},
	"kedi_tuvaleti": {
		"name": "Kedi Tuvaleti", "buy": 60, "price": 140, "use": false,
		"color": Color(0.6, 0.7, 0.8), "shape": "box", "model": "pet_aksesuar", "part": "pCube3", "h": 0.16,
		"desc": "Kapaklı kedi tuvaleti.",
	},
	"kedi_oyuncagi": {
		"name": "Kedi Oyuncağı", "buy": 12, "price": 35, "use": false,
		"color": Color(0.9, 0.5, 0.6), "shape": "box", "model": "pet_aksesuar", "part": "toy_busybuddy", "h": 0.08,
		"desc": "Kedilerin saatlerce oynadığı oyuncak.",
	},
	"tasma": {
		"name": "Tasma", "buy": 15, "price": 45, "use": false,
		"color": Color(0.8, 0.2, 0.2), "shape": "box", "model": "pet_aksesuar", "part": "pCube2", "h": 0.04,
		"desc": "Ayarlanabilir kedi/köpek tasması.",
	},
	"kedi_kumu": {
		"name": "Kedi Kumu 5 L", "buy": 45, "price": 105, "use": false,
		"color": Color(0.5, 0.6, 0.75), "shape": "bag", "model": "cat_litter_bag", "h": -1.0,
		"desc": "Topaklanan kedi kumu.",
	},
	"kus_yemi": {
		"name": "Kuş Yemi", "buy": 20, "price": 50, "use": true, "food": "kus",
		"color": Color(0.85, 0.7, 0.3), "shape": "bag", "model": "bird_seed_bag", "h": -1.0,
		"desc": "Muhabbet kuşu ve kanarya için tohum karışımı.",
	},
	"donuk_artemia": {
		"name": "AegeanEats Donuk Artemia", "buy": 30, "price": 75, "use": true, "cold": true,
		"color": Color(0.85, 0.3, 0.35), "shape": "box", "model": "ae_artemia", "h": 0.09, "food": "hepsi",
		"desc": "Dondurulmuş canlı yem. Bütün balıklar bayılır. Sadece soğutucuda saklanır.",
	},
	"su_duzenleyici": {
		"name": "AegeanEats Aqua Safe Su Düzenleyici", "buy": 25, "price": 60, "use": true,
		"color": Color(0.15, 0.45, 0.8), "shape": "bottle", "model": "ae_su_duzenleyici", "h": 0.19,
		"desc": "Su değişiminde gerekir. Klor ve ağır metalleri giderir.",
	},
	"ilac": {
		"name": "AegeanEats Aqua Med Beyaz Benek İlacı", "buy": 40, "price": 95, "use": true,
		"color": Color(0.85, 0.15, 0.2), "shape": "bottle", "model": "ae_ilac", "h": 0.13,
		"desc": "Hastalıklı tanka uygulanır.",
	},
	"filtre": {
		"name": "AegeanEats Aqua Flow 400 İç Filtre", "buy": 120, "price": 260, "use": false,
		"color": Color(0.2, 0.2, 0.22), "shape": "box", "model": "ae_filtre", "h": 0.22,
		"desc": "Müşterilere satılır.",
	},
	"dekor": {
		"name": "AegeanEats Dekor Taş Seti", "buy": 35, "price": 85, "use": false,
		"color": Color(0.55, 0.5, 0.45), "shape": "box", "model": "ae_dekor", "h": 0.14,
		"desc": "Müşterilere satılır.",
	},
	"kum": {
		"name": "AegeanEats Akvaryum Kumu 5 kg", "buy": 30, "price": 70, "use": false,
		"color": Color(0.85, 0.78, 0.6), "shape": "bag", "model": "ae_kum", "h": 0.3,
		"desc": "Müşterilere satılır.",
	},
}


static func get_product(id: String) -> Dictionary:
	return PRODUCTS.get(id, {})


const MODEL := "res://assets/models/products/%s.glb"


## Ürünün hazır modeli varsa, yüksekliği `height` olacak, tabanı y=0'da ve
## ortalanmış biçimde örnekler. Model yoksa null.
static func instance_model(pid: String, height: float) -> Node3D:
	var p: Dictionary = get_product(pid)
	return instance_path(str(p.get("model", "")), str(p.get("part", "")), height)


## Ürün klasöründeki bir modeli (isteğe bağlı tek parçasını) verilen boyda örnekler.
static func instance_path(m: String, part: String, height: float) -> Node3D:
	if m == "" or not ResourceLoader.exists(MODEL % m):
		return null
	var n: Node3D = (load(MODEL % m) as PackedScene).instantiate()
	# Birden çok ürün içeren dosyadan sadece istenen parça görünsün
	if part != "":
		for c in n.find_children("*", "MeshInstance3D", true, false):
			var chain := ""
			var q: Node = c
			while q != n and q != null:
				chain = str(q.name) + "/" + chain
				q = q.get_parent()
			if not chain.contains(part):
				c.visible = false
	var box := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		if not mi.visible:
			continue
		var xf: Transform3D = Transform3D.IDENTITY
		var pn: Node = mi
		while pn != n and pn != null:
			xf = (pn as Node3D).transform * xf
			pn = pn.get_parent()
		var b: AABB = xf * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	# height < 0: modelin gerçek boyu (raf aralığına sığsın diye en fazla 30 cm)
	var k: float = height / max(box.size.y, 0.001) if height > 0.0 else min(1.0, 0.3 / max(box.size.y, 0.001))
	var wrap := Node3D.new()
	n.scale = Vector3.ONE * k
	n.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k
	wrap.add_child(n)
	return wrap


## Elde/sepette taşınan ürün: kendi gerçek boyunda, ama en uzun kenarı 'max_side'ı geçmez
## (yassı mama kabı gibi ürünler yüksekliğe göre büyütülünce dev görünmesin).
static func instance_fit(pid: String, max_side: float = 0.2) -> Node3D:
	var p: Dictionary = get_product(pid)
	var h: float = float(p.get("h", 0.15))
	var n := instance_model(pid, h if h > 0.0 else -1.0)
	if n == null:
		return null
	var box: AABB = MeshKit.model_aabb(n)
	var side: float = max(box.size.x, max(box.size.y, box.size.z))
	if side > max_side:
		n.scale *= max_side / side
	return n


## Yem ürünleri (depoda bulunan ve tanka verilebilen)
static func food_ids() -> Array:
	return PRODUCTS.keys().filter(func(k): return PRODUCTS[k].has("food"))


static func ids() -> Array:
	return PRODUCTS.keys()
