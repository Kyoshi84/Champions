extends Node
## AudioManager (autoload „Audio”): muzyka, pętle otoczenia, efekty walki i interfejsu.
##
## Konfiguracja w data/audio.json: dla każdego efektu liczba wariantów, magistrala, głośność, losowy rozrzut
## wysokości i głośności, limit jednoczesnych odtworzeń, priorytet i najkrótszy odstęp. Pliki
## assets/audio/sfx/<nazwa>_<n>.ogg (generator tools/dzwieki.py; można je podmienić własnymi nagraniami).
## Magistrale: Master ← Music, Ambient, Combat, UI, Glos (narrator) - każda z osobną głośnością zapisywaną w ustawieniach (Save).
## Głosy: osobna pula na magistralę; gdy brak wolnego, ważniejszy dźwięk zabiera głos najmniej ważnemu i najstarszemu,
## a ten sam efekt nie gra więcej niż „limit” razy naraz - dziesięciu bohaterów nie robi kakofonii.
## Stare nazwy z kodu i danych (swing, hit, coin...) tłumaczy sekcja „aliasy”.
## Pliki ładowane w tle po jednym na klatkę po starcie (bez wydłużania uruchomienia); brakujący plik = cisza.

const MAGISTRALE := ["Music", "Ambient", "Combat", "UI", "Glos"]
const KATALOG := "res://assets/audio/sfx/"
const KATALOG_GLOSU := "res://assets/audio/glos/"
const PRZYCISZENIE := 0.4             # muzyka i otoczenie, gdy mówi narrator

var cfg: Dictionary = {}
var _warianty: Dictionary = {}        # nazwa -> [AudioStream] (wczytane)
var _do_wczytania: Array = []          # [nazwa, nr] - ładowanie w tle
var _glosy: Dictionary = {}           # magistrala -> [AudioStreamPlayer]
var _info: Dictionary = {}            # player -> {nazwa, priorytet, start}
var _ostatni: Dictionary = {}         # nazwa -> czas ostatniego odtworzenia (ms)
var _ostatni_wariant: Dictionary = {} # nazwa -> nr wariantu (bez powtórzeń z rzędu)
var _music: AudioStreamPlayer
var _otoczenie: AudioStreamPlayer
var _narrator: AudioStreamPlayer
var mowi: String = ""                  # id wypowiedzi, która teraz gra
var _tlo: float = 1.0                  # mnożnik muzyki i otoczenia (1 = bez przyciszenia)
var _tween_gl: Tween
var _tween_tla: Tween
var current_track: String = ""
var current_ambient: String = ""
var _tween: Tween
var _tween_ot: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Magistrale MUSZĄ być w res://default_bus_layout.tres. W przeglądarce (Godot 4.3, odtwarzanie „sample”)
	# magistrala dodana dopiero w kodzie nie jest podłączona do wyjścia - wszystko na niej gra w ciszy.
	# Poniższe tworzenie zostaje tylko jako zabezpieczenie na desktopie i Androidzie, gdyby pliku zabrakło.
	for bus in MAGISTRALE:
		if AudioServer.get_bus_index(bus) == -1:
			push_warning("Audio: brak magistrali %s w default_bus_layout.tres - w przeglądarce nie będzie dźwięku" % bus)
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	cfg = Data.audio if "audio" in Data and Data.audio is Dictionary else {}
	var glosy: Dictionary = cfg.get("glosy", {"Combat": 14, "UI": 6, "Ambient": 2})
	for bus in ["Combat", "UI"]:
		_glosy[bus] = []
		for i in int(glosy.get(bus, 6)):
			var p := AudioStreamPlayer.new()
			p.bus = bus
			add_child(p)
			_glosy[bus].append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	add_child(_music)
	_otoczenie = AudioStreamPlayer.new()
	_otoczenie.bus = "Ambient"
	add_child(_otoczenie)
	_narrator = AudioStreamPlayer.new()
	_narrator.bus = "Glos"
	_narrator.finished.connect(_koniec_mowy)
	add_child(_narrator)
	for n in cfg.get("dzwieki", {}):
		for i in int(cfg["dzwieki"][n].get("warianty", 1)):
			_do_wczytania.append([str(n), i + 1])
	apply_volumes()

func _process(_d: float) -> void:
	if _do_wczytania.is_empty():
		set_process(false)
		return
	var e: Array = _do_wczytania.pop_front()
	_wczytaj(str(e[0]), int(e[1]))

func _wczytaj(n: String, nr: int) -> void:
	var lista: Array = _warianty.get(n, [])
	var sciezka := "%s%s_%d.ogg" % [KATALOG, n, nr]
	if ResourceLoader.exists(sciezka):
		var s = load(sciezka)
		if s != null and not lista.has(s):
			lista.append(s)
	_warianty[n] = lista

## Wszystkie warianty efektu (doładowuje te, które jeszcze czekają w kolejce).
func _strumienie(n: String) -> Array:
	var brak := false
	for e in _do_wczytania:
		if str(e[0]) == n:
			brak = true
	if brak:
		_do_wczytania = _do_wczytania.filter(func(e):
			if str(e[0]) == n:
				_wczytaj(n, int(e[1]))
				return false
			return true)
	return _warianty.get(n, [])

func nazwa(n: String) -> String:
	return str(cfg.get("aliasy", {}).get(n, n))

func ma(n: String) -> bool:
	return cfg.get("dzwieki", {}).has(nazwa(n))

func apply_volumes() -> void:
	_set_bus("Master", Save.master_volume)
	_set_bus("Music", Save.music_volume * _tlo)
	_set_bus("Ambient", Save.ambient_volume * _tlo)
	_set_bus("Combat", Save.combat_volume)
	_set_bus("UI", Save.ui_volume)
	_set_bus("Glos", Save.voice_volume)

func _set_bus(bus: String, v: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, v <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))

## Odtwarza efekt. pitch mnoży wysokość (po losowym rozrzucie z konfiguracji).
## Zwraca true, gdy dźwięk faktycznie zagrał (nie zablokowały go limit, odstęp ani priorytet).
func play(name_: String, pitch: float = 1.0, glosnosc_db: float = 0.0) -> bool:
	var n := nazwa(name_)
	var d: Dictionary = cfg.get("dzwieki", {}).get(n, {})
	if d.is_empty():
		return false
	var teraz := Time.get_ticks_msec()
	if teraz - int(_ostatni.get(n, -100000)) < int(d.get("odstep_ms", 40)):
		return false
	var bus := str(d.get("magistrala", "Combat"))
	var glosy: Array = _glosy.get(bus, _glosy.get("Combat", []))
	var aktywne := 0
	for p in glosy:
		if p.playing and str(_info.get(p, {}).get("nazwa", "")) == n:
			aktywne += 1
	if aktywne >= int(d.get("limit", 3)):
		return false
	var lista := _strumienie(n)
	if lista.is_empty():
		return false
	var prio := int(d.get("priorytet", 50))
	var gracz: AudioStreamPlayer = null
	for p in glosy:
		if not p.playing:
			gracz = p
			break
	if gracz == null:            # wszystkie zajęte: zabierz głos najmniej ważnemu (i najstarszemu)
		var kand: AudioStreamPlayer = null
		for p in glosy:
			var ip: Dictionary = _info.get(p, {})
			if int(ip.get("priorytet", 0)) > prio:
				continue
			if kand == null:
				kand = p
				continue
			var ik: Dictionary = _info.get(kand, {})
			if int(ip.get("priorytet", 0)) < int(ik.get("priorytet", 0)) or (int(ip.get("priorytet", 0)) == int(ik.get("priorytet", 0)) and int(ip.get("start", 0)) < int(ik.get("start", 0))):
				kand = p
		if kand == null:
			return false
		gracz = kand
		gracz.stop()
	var nr := randi() % lista.size()
	if lista.size() > 1 and nr == int(_ostatni_wariant.get(n, -1)):
		nr = (nr + 1) % lista.size()
	_ostatni_wariant[n] = nr
	var wys := float(d.get("wysokosc", 0.05))
	var roz := float(d.get("rozrzut_db", 1.5))
	gracz.stream = lista[nr]
	gracz.pitch_scale = clampf(pitch * randf_range(1.0 - wys, 1.0 + wys), 0.3, 3.0)
	gracz.volume_db = float(d.get("db", 0.0)) + glosnosc_db + randf_range(-roz, roz)
	gracz.play()
	_info[gracz] = {"nazwa": n, "priorytet": prio, "start": teraz}
	_ostatni[n] = teraz
	return true

## Dźwięki ataku z data/audio.json "ataki": [dźwięk wykonania, dźwięk trafienia] dla rodzaju, dźwięku i pocisku.
## Pole atak.dzwieki ({start, trafienie}) w danych jednostki ma pierwszeństwo.
func dzwieki_ataku(rodzaj: String, dzwiek: String, pocisk: String, wlasne: Dictionary = {}) -> Array:
	var a: Dictionary = cfg.get("ataki", {})
	var w: Dictionary = {}
	if rodzaj == "wrecz":
		w = a.get("wrecz", {}).get(dzwiek, {})
	else:
		w = a.get("pociski", {}).get(pocisk.get_file(), {})
	var start := str(wlasne.get("start", w.get("start", dzwiek)))
	var traf := str(wlasne.get("trafienie", w.get("trafienie", "auto" if rodzaj == "wrecz" else "")))
	return [start, traf]

## Dźwięk trafienia „auto”: tarcza, pancerz metalowy albo ciało; krytyk wzmacnia ciężkim uderzeniem.
func trafienie_wg_celu(pancerz: float, ma_tarcze: bool) -> String:
	if ma_tarcze:
		return "blok_tarcza"
	return "trafienie_pancerz" if pancerz >= float(cfg.get("ataki", {}).get("pancerz_metalowy", 1.0)) else "trafienie_cialo"

func dzwiek_smierci(id_wroga: String, boss: bool) -> String:
	var m: Dictionary = cfg.get("smierc", {})
	for klucz in m:
		if not str(klucz).begins_with("_") and id_wroga.begins_with(str(klucz)):
			return str(m[klucz])
	return str(m.get("_boss" if boss else "_domyslna", "smierc_szczur"))

# ---------------------------------------------------------------- muzyka i otoczenie
func play_track(id: String) -> void:
	if id == current_track and _music.playing:
		return
	var c: Dictionary = Data.music.get("tracks", {}).get(id, {})
	var path: String = str(c.get("file", ""))
	if path == "" or not ResourceLoader.exists(path):
		stop_music()
		return
	var st = load(path)
	if st is AudioStreamOggVorbis:
		st.loop = true
	elif st is AudioStreamMP3:
		st.loop = true
	current_track = id
	_music.stream = st
	var target: float = float(c.get("volume_db", 0.0))
	_music.volume_db = -30.0
	_music.play()
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_music, "volume_db", target, float(Data.music.get("fade_in", 0.8)))

func stop_music(fade: float = 0.6) -> void:
	current_track = ""
	if _tween:
		_tween.kill()
	if not _music.playing:
		return
	_tween = create_tween()
	_tween.tween_property(_music, "volume_db", -40.0, fade)
	_tween.tween_callback(_music.stop)

## Pętla otoczenia poziomu (data/audio.json "otoczenie"): ogień i wiatr we wsi, las, krople w piwnicach.
func play_ambient(poziom: String) -> void:
	var plik := str(cfg.get("otoczenie", {}).get(poziom, ""))
	if plik == current_ambient and _otoczenie.playing:
		return
	stop_ambient(0.3)
	var sciezka := KATALOG + plik + ".ogg"
	if plik == "" or not ResourceLoader.exists(sciezka):
		return
	var st = load(sciezka)
	if st is AudioStreamOggVorbis:
		st.loop = true
	current_ambient = plik
	_otoczenie.stream = st
	_otoczenie.volume_db = -40.0
	_otoczenie.play()
	if _tween_ot:
		_tween_ot.kill()
	_tween_ot = create_tween()
	_tween_ot.tween_property(_otoczenie, "volume_db", float(cfg.get("otoczenie_db", -14.0)), 1.2)

func stop_ambient(fade: float = 0.8) -> void:
	current_ambient = ""
	if _tween_ot:
		_tween_ot.kill()
	if not _otoczenie.playing:
		return
	_tween_ot = create_tween()
	_tween_ot.tween_property(_otoczenie, "volume_db", -40.0, fade)
	_tween_ot.tween_callback(_otoczenie.stop)

# ---------------------------------------------------------------- głos narratora
## Nagranie wypowiedzi: assets/audio/glos/<narrator>/<id podpowiedzi>.ogg. Brak pliku = sam tekst, bez głosu.
## Nowa wypowiedź przerywa poprzednią. Muzyka i otoczenie cichną na czas mówienia.
func mow(narrator: String, id: String) -> bool:
	var sciezka := "%s%s/%s.ogg" % [KATALOG_GLOSU, narrator, id]
	if narrator == "" or id == "" or not ResourceLoader.exists(sciezka):
		zamilcz()
		return false
	if _tween_gl:
		_tween_gl.kill()
	_narrator.stop()
	_narrator.stream = load(sciezka)
	_narrator.volume_db = 0.0
	_narrator.play()
	mowi = id
	_przycisz_tlo(PRZYCISZENIE if Save.voice_volume > 0.001 else 1.0)
	return true

## Koniec wypowiedzi na życzenie (OK, pominięcie, wyjście ze sceny): krótkie wyciszenie zamiast ucięcia.
func zamilcz(czas: float = 0.15) -> void:
	if mowi == "":
		return
	mowi = ""
	_przycisz_tlo(1.0)
	if _tween_gl:
		_tween_gl.kill()
	_tween_gl = create_tween()
	_tween_gl.tween_property(_narrator, "volume_db", -40.0, czas)
	_tween_gl.tween_callback(_narrator.stop)

func _koniec_mowy() -> void:
	mowi = ""
	_przycisz_tlo(1.0)

func _przycisz_tlo(do: float) -> void:
	if _tween_tla:
		_tween_tla.kill()
	if is_equal_approx(_tlo, do):
		return
	_tween_tla = create_tween()
	_tween_tla.tween_method(func(x: float):
		_tlo = x
		apply_volumes(), _tlo, do, 0.3)
