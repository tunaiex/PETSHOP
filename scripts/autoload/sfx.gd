extends Node
## Ses efektleri ve ortam sesleri.
## - Gerçek kayıtlar assets/sesler/ klasöründe (ElevenLabs ile üretildi). Varsa kodla üretilen bip seslerinin yerine geçer.
## - Kullanım: Sfx.play("kaching"), Sfx.play3d("kopek_havlama", konum), Sfx.voice("kadin_genc", 1, konum)
## - Ortam: dükkân uğultusu, akvaryum fokurtusu (tank sayısına göre), sokak / gece, yağmur, kalabalık mırıltısı.

const RATE := 22050

var _streams: Dictionary = {}
var _pool: Array = []
var _hum: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()
var _pool3d: Array[AudioStreamPlayer3D] = []
var _voice_pool: Array[AudioStreamPlayer3D] = []
var _amb: AudioStreamPlayer       ## dükkân içi uğultu
var _street: AudioStreamPlayer    ## sokak (gündüz) / cırcır böceği (gece)
var _crowd: AudioStreamPlayer     ## müşteri mırıltısı
var _filter: AudioStreamPlayer    ## filtre şırıltısı
var _night: bool = false
var _voices: Dictionary = {}
var _once: Dictionary = {}     ## döngü seslerinin tek seferlik kopyaları

const DIR := "res://assets/sesler/"
## Kayıt dosyaları (assets/sesler/<ad>.ogg)
const FILES := ["akvaryum_huzur", "akvaryum_fokurtu", "araba", "alarm", "yatak", "akvaryum_filtre", "dukkan_ortam", "sokak", "yagmur", "gece", "kalabalik",
	"kus_civilti", "civciv", "hamster_carki", "kedi_mirlama", "kopek_nefes", "ayak_sesi", "gece_havlama", "kapi_zili",
	"kedi_miyav", "koli", "koli_ac", "urun_koy", "korna", "kanat", "kopek_havlama", "kopek_sizlanma", "otomatik_kapi", "poset", "su_sicrama", "yazar_kasa",
	"kedi_tislama", "kopek_buyuk_havlama", "kopek_esneme", "kopek_hapsirma", "kopek_hirlama", "kopek_kasinma",
	"kopek_kucuk_havlama", "kopek_mama", "kopek_oyuncak", "kopek_su", "kopek_uluma", "yavru_havlama"]
const LOOPS := ["akvaryum_huzur", "akvaryum_fokurtu", "akvaryum_filtre", "dukkan_ortam", "sokak", "yagmur", "gece", "kalabalik",
	"kus_civilti", "civciv", "hamster_carki", "kedi_mirlama", "kopek_nefes"]
## Eski sentez adı -> gerçek kayıt
const REPLACE := {"splash": "su_sicrama", "kaching": "yazar_kasa", "chime": "kapi_zili"}


func _ready() -> void:
	_rng.seed = 7
	_streams["chime"] = _wav(_chime())
	_streams["kaching"] = _wav(_kaching())
	_streams["bubble"] = _wav(_bubbles())
	_streams["splash"] = _wav(_splash())
	_streams["click"] = _wav(_tone(1200.0, 0.025, 0.4))
	_streams["alarm"] = _wav(_alarm())
	_streams["shutter"] = _wav(_shutter())
	_streams["bad"] = _wav(_buzz())
	_streams["good"] = _wav(_arpeggio())
	_streams["scan"] = _wav(_tone(1800.0, 0.105, 0.42))
	for f in FILES:
		if ResourceLoader.exists(DIR + f + ".ogg"):
			var st: AudioStream = load(DIR + f + ".ogg")
			if st is AudioStreamOggVorbis:
				(st as AudioStreamOggVorbis).loop = LOOPS.has(f)
				# Döngü sesleri tek seferlik çalınınca durmadan tekrar etmesin (köpek soluması gibi)
				if LOOPS.has(f):
					var once: AudioStreamOggVorbis = st.duplicate()
					once.loop = false
					_once[f] = once
			_streams[f] = st
	for k in REPLACE:
		if _streams.has(REPLACE[k]):
			_streams[k] = _streams[REPLACE[k]]
	GameSettings.ensure_buses()
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Efekt"
		add_child(p)
		_pool.append(p)
	for i in 10:
		var p3 := AudioStreamPlayer3D.new()
		p3.unit_size = 3.0
		p3.max_distance = 22.0
		p3.bus = "Efekt"
		add_child(p3)
		_pool3d.append(p3)
	for i in 6:
		var speaker := AudioStreamPlayer3D.new()
		speaker.unit_size = 5.0
		speaker.max_distance = 24.0
		speaker.attenuation_filter_cutoff_hz = 7000.0
		speaker.bus = "Konusma"
		add_child(speaker)
		_voice_pool.append(speaker)
	_hum = AudioStreamPlayer.new()
	_hum.stream = _streams.get("akvaryum_huzur", _streams.get("akvaryum_fokurtu", _wav(_hum_loop(), true)))
	_hum.volume_db = -60.0
	_hum.bus = "Ortam"
	add_child(_hum)
	_hum.play()
	_rain = AudioStreamPlayer.new()
	_rain.stream = _streams.get("yagmur", _wav(_rain_loop(), true))
	_rain.volume_db = -16.0
	_rain.bus = "Ortam"
	add_child(_rain)
	_filter = _loop_player("akvaryum_filtre", -60.0)
	_amb = _loop_player("dukkan_ortam", -30.0)
	_street = _loop_player("sokak", -30.0)
	_crowd = _loop_player("kalabalik", -60.0)
	var game := get_node_or_null("/root/Game")
	if game:
		game.time_changed.connect(_on_time)


func _loop_player(name: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = "Ortam"
	add_child(p)
	if _streams.has(name):
		p.stream = _streams[name]
		p.volume_db = db
		p.play()
	return p


## Gündüz sokak, akşam (19:30 sonrası) cırcır böcekleri
func _on_time(minute: int) -> void:
	var night: bool = minute >= 19 * 60 + 30 or minute < 6 * 60 + 30
	if night == _night or _street == null:
		return
	_night = night
	var key: String = "gece" if night else "sokak"
	if _streams.has(key):
		_street.stream = _streams[key]
		_street.play()


## Dükkândaki müşteri sayısına göre arka plan mırıltısı
func set_crowd(n: int) -> void:
	if _crowd:
		_crowd.volume_db = -60.0 if n < 2 else clamp(-34.0 + n * 2.0, -34.0, -22.0)


## Bir noktadan gelen ses (uzaklaştıkça kısılır). Süresini döndürür.
func play3d(name: String, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> float:
	if not _streams.has(name):
		return 0.0
	return _play_at(_pool3d, _once.get(name, _streams[name]), pos, volume_db, pitch)


func _play_at(pool: Array[AudioStreamPlayer3D], st: AudioStream, pos: Vector3, volume_db: float, pitch: float) -> float:
	var best: AudioStreamPlayer3D = null
	for p in pool:
		if not p.playing:
			best = p
			break
	if best == null:
		return 0.0
	best.stream = st
	best.global_position = pos
	best.volume_db = volume_db
	best.pitch_scale = pitch
	best.play()
	return st.get_length() / max(pitch, 0.01)


## Müşteri konuşması: ses (kadin_genc, kadin_orta, erkek_genc, erkek_orta, erkek_yasli) ve cümle no (1-34).
## Cümleler: tools/ses/satirlar.txt
## Konuşma düzeni (ses kalabalığı olmasın):
##  - aynı anda tek konuşma; önemli cümleler (kasa, sahiplendirme, oyuncuya hitap) bir öncekinin
##    bitmesini bekler
##  - gündelik cümleler (selam, kendi kendine yorum, müşteri sohbeti) son konuşmadan 7 sn sonra
##    ve yarı ihtimalle söylenir
var _voice_end_ms: int = 0
const CASUAL_GAP_MS := 7000


func voice(who: String, line: int, pos: Vector3, pitch: float = 1.0, important: bool = true) -> float:
	var now := Time.get_ticks_msec()
	if now < _voice_end_ms + (0 if important else CASUAL_GAP_MS):
		return 0.0
	if not important and _rng.randf() > 0.5:
		return 0.0
	var key := "%s_%02d" % [who, line]
	if not _voices.has(key):
		var path := DIR + "konusma/" + key + ".ogg"
		_voices[key] = load(path) if ResourceLoader.exists(path) else null
	if _voices[key] == null:
		return 0.0
	var d: float = _play_at(_voice_pool, _voices[key], pos, 0.0, pitch)
	if d > 0.0:
		_voice_end_ms = now + int(d * 1000.0) + 400
	return d


## Akvaryumun kendi fokurtusu/filtre sesi (sırayla dağıtılır ki hepsi aynı duyulmasın). Elektrik kesilince susar.
var _aq_loops: Array = []
var _power_on: bool = true


func attach_aquarium(parent: Node3D, pos: Vector3, volume_db: float) -> AudioStreamPlayer3D:
	# Yumuşak şırıltı + minik kabarcıklar (tools/ses_akvaryum.py): pet shop havası, kulağı yormaz.
	# Her tank farklı yerden başlar, yakına gelince duyulur, uzaklaşınca kaybolur.
	var name: String = "akvaryum_huzur" if _streams.has("akvaryum_huzur") else "akvaryum_fokurtu"
	var p := attach_loop(parent, name, volume_db, 0.9)
	if p:
		p.position = pos
		p.max_distance = 6.0
		p.attenuation_filter_cutoff_hz = 4500.0
		p.pitch_scale = _rng.randf_range(0.94, 1.06)
		p.play(_rng.randf() * 18.0)
		p.stream_paused = not _power_on
		_aq_loops.append(weakref(p))
	return p


## Bir düğüme bağlı, sürekli çalan döngü sesi (kafesteki kuşlar, hamster çarkı...)
func attach_loop(parent: Node3D, name: String, volume_db: float = -8.0, unit_size: float = 1.5) -> AudioStreamPlayer3D:
	if not _streams.has(name):
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = _streams[name]
	p.bus = "Ortam"
	p.volume_db = volume_db
	p.unit_size = unit_size
	p.max_distance = 12.0
	parent.add_child(p)
	p.play(_rng.randf() * 5.0)
	return p


func play(name: String, volume_db: float = -6.0) -> void:
	if not _streams.has(name):
		return
	for p in _pool:
		if not p.playing:
			p.stream = _once.get(name, _streams[name])
			p.volume_db = volume_db
			p.pitch_scale = _rng.randf_range(0.96, 1.04)
			p.play()
			return


## Filtre/hava motoru uğultusu, tank sayısına göre
func set_hum(tanks: int, power_on: bool) -> void:
	# Genel uğultu sadece hafif bir taban; asıl ses her akvaryumun kendi yerinden gelir
	_hum.volume_db = -60.0 if (tanks == 0 or not power_on) else clamp(-42.0 + tanks * 0.3, -42.0, -34.0)
	if _filter:
		_filter.volume_db = -60.0 if (tanks == 0 or not power_on) else clamp(-44.0 + tanks * 0.2, -44.0, -36.0)
	if power_on != _power_on:
		_power_on = power_on
		for w in _aq_loops:
			var p := (w as WeakRef).get_ref() as AudioStreamPlayer3D
			if p:
				p.stream_paused = not power_on


func set_rain(on: bool) -> void:
	if on and not _rain.playing:
		_rain.play()
	elif not on and _rain.playing:
		_rain.stop()


# ------------------------------------------------------------------ Sentez

func _wav(data: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clamp(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = data.size()
	return w


func _tone(freq: float, dur: float, vol: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		out[i] = sin(TAU * freq * t) * vol * (1.0 - float(i) / n)
	return out


func _bell(out: PackedFloat32Array, start: float, freq: float, dur: float, vol: float) -> void:
	var s0 := int(start * RATE)
	for i in int(dur * RATE):
		var idx := s0 + i
		if idx >= out.size():
			break
		var t := float(i) / RATE
		var env := exp(-t * 4.0)
		out[idx] += (sin(TAU * freq * t) + 0.4 * sin(TAU * freq * 2.76 * t) * exp(-t * 8.0)) * vol * env


func _buffer(dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(dur * RATE))
	return out


func _chime() -> PackedFloat32Array:
	var out := _buffer(1.4)
	_bell(out, 0.0, 1318.5, 1.0, 0.35)
	_bell(out, 0.32, 1046.5, 1.1, 0.35)
	return out


func _kaching() -> PackedFloat32Array:
	var out := _buffer(0.9)
	for i in int(0.06 * RATE):
		out[i] += _rng.randf_range(-1, 1) * 0.5 * (1.0 - float(i) / (0.06 * RATE))
	_bell(out, 0.05, 2093.0, 0.8, 0.3)
	_bell(out, 0.05, 2637.0, 0.8, 0.25)
	_bell(out, 0.05, 3136.0, 0.8, 0.2)
	return out


func _bubbles() -> PackedFloat32Array:
	var out := _buffer(0.6)
	for b in 6:
		var start := int(_rng.randf_range(0.0, 0.45) * RATE)
		var f0 := _rng.randf_range(350.0, 700.0)
		var n := int(0.06 * RATE)
		var ph := 0.0
		for i in n:
			var k := float(i) / n
			ph += TAU * (f0 + k * f0 * 1.8) / RATE
			if start + i < out.size():
				out[start + i] += sin(ph) * 0.35 * sin(PI * k)
	return out


func _splash() -> PackedFloat32Array:
	var out := _buffer(0.6)
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		lp = lerp(lp, _rng.randf_range(-1, 1), 0.35)
		out[i] = lp * exp(-t * 7.0) * 0.8
	return out


func _alarm() -> PackedFloat32Array:
	var out := _buffer(1.2)
	for i in out.size():
		var t := float(i) / RATE
		var f := 950.0 if int(t * 6.0) % 2 == 0 else 700.0
		out[i] = (1.0 if sin(TAU * f * t) > 0.0 else -1.0) * 0.18
	return out


func _shutter() -> PackedFloat32Array:
	var out := _buffer(0.25)
	for burst in [0.0, 0.09]:
		var s0 := int(burst * RATE)
		for i in int(0.03 * RATE):
			out[s0 + i] += _rng.randf_range(-1, 1) * 0.6 * (1.0 - float(i) / (0.03 * RATE))
	return out


func _buzz() -> PackedFloat32Array:
	var out := _buffer(0.35)
	for i in out.size():
		var t := float(i) / RATE
		out[i] = (fmod(t * 140.0, 1.0) * 2.0 - 1.0) * 0.18 * (1.0 - t / 0.35)
	return out


func _arpeggio() -> PackedFloat32Array:
	var out := _buffer(0.7)
	_bell(out, 0.0, 1046.5, 0.5, 0.25)
	_bell(out, 0.1, 1318.5, 0.5, 0.25)
	_bell(out, 0.2, 1568.0, 0.5, 0.25)
	return out


func _hum_loop() -> PackedFloat32Array:
	var out := _buffer(1.0)
	var lp := 0.0
	for i in out.size():
		var t := float(i) / RATE
		lp = lerp(lp, _rng.randf_range(-1, 1), 0.05)
		out[i] = sin(TAU * 60.0 * t) * 0.25 + sin(TAU * 120.0 * t) * 0.12 + lp * 0.3
	return out


func _rain_loop() -> PackedFloat32Array:
	var out := _buffer(2.0)
	var lp := 0.0
	for i in out.size():
		lp = lerp(lp, _rng.randf_range(-1, 1), 0.25)
		out[i] = lp * 0.45 + (_rng.randf_range(-1, 1) * 0.6 if _rng.randf() < 0.002 else 0.0)
	return out
