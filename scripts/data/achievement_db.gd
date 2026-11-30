class_name AchievementDB
extends RefCounted
## Başarımlar ve koleksiyon albümü verisi. Game'e bağımlı değil; durum parametreyle gelir.
## Başarım açılınca ödül parası verilir, HUD'da duyurulur, Telefon > Albüm'de görünür.

const LIST := [
	{"id": "ilk_satis", "name": "Siftah", "desc": "İlk satışını yap", "reward": 200, "stat": "sales", "goal": 1},
	{"id": "satis_100", "name": "Esnaf", "desc": "100 satış yap", "reward": 1500, "stat": "sales", "goal": 100},
	{"id": "satis_1000", "name": "Mahallenin Pet Shop'u", "desc": "1000 satış yap", "reward": 8000, "stat": "sales", "goal": 1000},
	{"id": "ciro_10k", "name": "İlk 10 Bin", "desc": "Toplam 10.000 ₺ ciro", "reward": 1000, "stat": "revenue", "goal": 10000},
	{"id": "ciro_100k", "name": "Yüz Binlik", "desc": "Toplam 100.000 ₺ ciro", "reward": 6000, "stat": "revenue", "goal": 100000},
	{"id": "ciro_1m", "name": "Milyoner Kuyruğu", "desc": "Toplam 1.000.000 ₺ ciro", "reward": 25000, "stat": "revenue", "goal": 1000000},
	{"id": "yuva_1", "name": "Yeni Bir Yuva", "desc": "Bir yavruyu sahiplendir", "reward": 800, "stat": "kennel_sales", "goal": 1},
	{"id": "yuva_10", "name": "Mutlu Aileler", "desc": "10 yavruyu sahiplendir", "reward": 5000, "stat": "kennel_sales", "goal": 10},
	{"id": "eslesme_90", "name": "Tam İsabet", "desc": "%90 ve üstü uyumla eşleştir", "reward": 1500, "stat": "best_match", "goal": 90},
	{"id": "nadir", "name": "Koleksiyoncu", "desc": "Nadir renkli bir balık sat", "reward": 2000, "stat": "rare_sold", "goal": 1},
	{"id": "izleyici", "name": "Yayının Yıldızı", "desc": "Bir Twitch izleyicisine satış yap", "reward": 1000, "stat": "viewer_sales", "goal": 1},
	{"id": "gun_7", "name": "Bir Hafta", "desc": "7. güne ulaş", "reward": 1500, "stat": "day", "goal": 7},
	{"id": "gun_30", "name": "Bir Ay", "desc": "30. güne ulaş", "reward": 8000, "stat": "day", "goal": 30},
	{"id": "seviye_5", "name": "Bilinen Dükkân", "desc": "Dükkân seviyesi 5", "reward": 3000, "stat": "level", "goal": 5},
	{"id": "seviye_10", "name": "Efsane Pet Shop", "desc": "Dükkân seviyesi 10", "reward": 12000, "stat": "level", "goal": 10},
	{"id": "ruhsat_hepsi", "name": "Tam Yetkili", "desc": "Bütün ruhsatları al", "reward": 10000, "stat": "licenses", "goal": 9},
	{"id": "album_50", "name": "Yarı Yolda", "desc": "Albümün yarısını doldur", "reward": 3000, "stat": "album_pct", "goal": 50},
	{"id": "album_100", "name": "Tam Albüm", "desc": "Albümün tamamını doldur", "reward": 15000, "stat": "album_pct", "goal": 100},
]


## Albüme giren her canlı (balık/kafes hayvanı + kedi/köpek ırkları)
static func album_ids(fish_ids: Array, kennel_kinds: Array) -> Array:
	return fish_ids + kennel_kinds


static func value(stat: String, s: Dictionary) -> int:
	return int(s.get(stat, 0))
