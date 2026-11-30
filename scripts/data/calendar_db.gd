class_name CalendarDB
extends RefCounted
## Gerçek takvime göre özel günler (telefonun tarihi). O gün oyunda: sabah haberi, PatiGram
## paylaşımı, daha kalabalık dükkân, türe göre ek etkiler (çocuk müşteri, sahiplendirme...).
## Dini bayramların tarihleri yıla göre değişir; 2026-2028 için tablo (yaklaşık, Diyanet takvimi).

## spawn: müşteri sıklığı çarpanı, child: çocuk müşteri ihtimaline ek, adopt: yavru alıcısı sıklığı çarpanı
const FIXED := [
	{"id": "yilbasi", "m": 12, "d0": 24, "d1": 31, "name": "Yılbaşı Haftası", "desc": "Herkes hediye peşinde: dükkân kalabalık!", "spawn": 1.35},
	{"id": "yilbasi", "m": 1, "d0": 1, "d1": 1, "name": "Yeni Yıl", "desc": "Mutlu yıllar! Yeni yılın ilk müşterileri kapıda.", "spawn": 1.2},
	{"id": "sevgililer", "m": 2, "d0": 14, "d1": 14, "name": "Sevgililer Günü", "desc": "Sevgiliye hediye: beta ve japon balığı çok aranır.", "spawn": 1.2},
	{"id": "cocuk", "m": 4, "d0": 23, "d1": 23, "name": "23 Nisan Çocuk Bayramı", "desc": "Çocuklar dükkânı doldurdu: hamster ve civciv favori!", "spawn": 1.25, "child": 0.3},
	{"id": "hayvan", "m": 10, "d0": 4, "d1": 4, "name": "4 Ekim Hayvanları Koruma Günü", "desc": "Sahiplendirme günü: yavru almak isteyen aileler artar.", "spawn": 1.15, "adopt": 3.0},
	{"id": "cumhuriyet", "m": 10, "d0": 29, "d1": 29, "name": "29 Ekim Cumhuriyet Bayramı", "desc": "Bayramınız kutlu olsun! Sokaklar bayraklarla süslü.", "spawn": 1.2},
]
## [yıl, ay, gün başı, gün sonu]
const RAMAZAN := [[2026, 3, 20, 22], [2027, 3, 9, 11], [2028, 2, 26, 28]]
const KURBAN := [[2026, 5, 27, 30], [2027, 5, 16, 19], [2028, 5, 4, 7]]


## d: Time.get_date_dict_from_system() biçiminde {year, month, day, weekday}
static func event_for(d: Dictionary) -> Dictionary:
	var y := int(d.year)
	var m := int(d.month)
	var day := int(d.day)
	for e in FIXED:
		if m == int(e.m) and day >= int(e.d0) and day <= int(e.d1):
			return e
	for r in RAMAZAN:
		if y == r[0] and m == r[1] and day >= r[2] and day <= r[3]:
			return {"id": "bayram", "name": "Ramazan Bayramı", "desc": "Bayramınız mübarek olsun! Bayram harçlığıyla gelen çocuklar var.", "spawn": 1.25, "child": 0.2}
	for r in KURBAN:
		if y == r[0] and m == r[1] and day >= r[2] and day <= r[3]:
			return {"id": "bayram", "name": "Kurban Bayramı", "desc": "Bayramınız mübarek olsun! Tatildeki aileler dükkânı geziyor.", "spawn": 1.2, "child": 0.15}
	# Efsane Cuma: kasımın son cuması (Time weekday: 0 pazar ... 5 cuma)
	if m == 11 and int(d.get("weekday", -1)) == 5 and day + 7 > 30:
		return {"id": "efsane", "name": "Efsane Cuma", "desc": "İndirim çılgınlığı: müşteriler kapıda kuyruk!", "spawn": 1.6}
	# Anneler Günü: mayısın ikinci pazarı
	if m == 5 and int(d.get("weekday", -1)) == 0 and day >= 8 and day <= 14:
		return {"id": "anneler", "name": "Anneler Günü", "desc": "Annelere hediye: kuşlar ve akvaryumlar çok satar.", "spawn": 1.2}
	return {}
