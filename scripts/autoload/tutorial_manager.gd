extends Node
## Samouczek: jedno miejsce, które decyduje, kiedy i co mówi narrator (np. Odetta von Legershof).
##
## Sceny nie piszą komunikatów same - zgłaszają tylko zdarzenia: TutorialManager.zdarzenie("HERO_DAMAGED", {...}).
## Podpowiedzi leżą w data/tutorial.json (id, narrator, zdarzenie, tekst, cel strzałki, priorytet, warunek,
## pauza, jednorazowa, rodzaj). Zasady:
## - jedna podpowiedź naraz, reszta czeka w kolejce (wyższy priorytet pierwszy, przy remisie kolejność zgłoszeń),
## - mechaniczne pokazują się raz (zapis w Game.state["samouczek"], razem z zapisem gry),
## - pominięcie samouczka wyłącza mechaniczne, fabularne zostają,
## - na czas podpowiedzi z pauzą scena stoi (process_mode DISABLED): symulacja, liczniki, ruch wrogów i statusy.
##   Czas walki się nie liczy, więc rekordy i balans zostają nietknięte.
##
## Scena podłącza się przez podlacz(scena, dostawca). Dostawca to funkcja (cel: String, kontekst) -> Rect2
## w układzie ekranu gry 1280x720 (strzałka szuka celu na żywo co klatkę) albo, dla celu "_chronione",
## lista prostokątów, których panel nie powinien zasłaniać.

signal pokazano(id: String)
signal zamknieto(id: String)

var wlaczony: bool = true          # wyłącznik na czas testów; nie trafia do zapisu
var kolejka: Array = []            # [{wpis, kontekst, nr}]
var otwarty: Dictionary = {}       # {wpis, kontekst} - podpowiedź na ekranie
var scena: Node = null
var dostawca: Callable = Callable()
var panel: TutorialPanel = null
var _po: Array = []                # funkcje do wywołania, gdy kolejka opustoszeje (np. ekran końca prologu)
var _nr: int = 0
var _zamkniety_ms: int = -100000
var _tryb_sceny: int = Node.PROCESS_MODE_INHERIT
var _wstrzymana: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

# ---------------------------------------------------------------- stan (zapisywany z grą)
func stan() -> Dictionary:
	if not Game.state.get("samouczek") is Dictionary:
		Game.state["samouczek"] = {"pokazane": [], "pominiety": false}
	var s: Dictionary = Game.state["samouczek"]
	if not s.get("pokazane") is Array:
		s["pokazane"] = []
	return s

func pominiety() -> bool:
	return bool(stan().get("pominiety", false))

func pokazany(id: String) -> bool:
	return stan()["pokazane"].has(id)

## Doświadczony gracz pomija samouczek (fabularne wypowiedzi zostają).
func ustaw_pominiety(tak: bool) -> void:
	stan()["pominiety"] = tak
	if tak:
		kolejka = kolejka.filter(func(e): return _fabula(e["wpis"]))

## Samouczek od nowa: wszystkie podpowiedzi znów się pokażą.
func od_nowa() -> void:
	Game.state["samouczek"] = {"pokazane": [], "pominiety": false}

func wpisy() -> Array:
	return Data.tutorial.get("wpisy", [])

func wpis(id: String) -> Dictionary:
	for w in wpisy():
		if str(w.get("id", "")) == id:
			return w
	return {}

func narrator(id: String) -> Dictionary:
	return Data.tutorial.get("narratorzy", {}).get(id, {})

# ---------------------------------------------------------------- scena
func podlacz(s: Node, d: Callable) -> void:
	odlacz()
	scena = s
	dostawca = d
	s.tree_exiting.connect(func():
		if scena == s:
			odlacz(), CONNECT_ONE_SHOT)

func odlacz() -> void:
	kolejka.clear()
	_po.clear()
	if is_instance_valid(panel):
		panel.queue_free()
	panel = null
	otwarty = {}
	Audio.zamilcz()
	_wznow()
	scena = null
	dostawca = Callable()

# ---------------------------------------------------------------- zdarzenia
## Zgłoszenie zdarzenia gry. Pasujące podpowiedzi trafiają do kolejki; pierwsza od razu na ekran.
func zdarzenie(nazwa: String, kontekst: Dictionary = {}) -> void:
	if not wlaczony or scena == null:
		return
	for w in wpisy():
		if str(w.get("zdarzenie", "")) != nazwa:
			continue
		var id := str(w.get("id", ""))
		if bool(w.get("jednorazowa", true)) and pokazany(id):
			continue
		if not _fabula(w) and pominiety():
			continue
		if not _warunek(w.get("warunek", {}), kontekst):
			continue
		if _w_kolejce(id):
			continue
		_nr += 1
		kolejka.append({"wpis": w, "kontekst": kontekst, "nr": _nr})
	if otwarty.is_empty():
		_dalej()

## Wywołaj 'cb', gdy samouczek skończy mówić (od razu, jeśli nic nie czeka).
func po_kolejce(cb: Callable) -> void:
	if otwarty.is_empty() and kolejka.is_empty():
		cb.call()
	else:
		_po.append(cb)

func czy_otwarty() -> bool:
	return not otwarty.is_empty()

## Klik w grze ignorujemy, póki panel jest otwarty i tuż po jego zamknięciu (OK nie może być strzałem).
func blokuje_klik() -> bool:
	return czy_otwarty() or Time.get_ticks_msec() - _zamkniety_ms < 250

func id_otwartej() -> String:
	return "" if otwarty.is_empty() else str(otwarty["wpis"].get("id", ""))

## Prostokąt elementu wskazywanego złotą strzałką (pusty = bez strzałki).
func rect_celu() -> Rect2:
	if otwarty.is_empty() or not dostawca.is_valid():
		return Rect2()
	var cel := str(otwarty["wpis"].get("cel", ""))
	if cel == "":
		return Rect2()
	var r = dostawca.call(cel, otwarty["kontekst"])
	return r if r is Rect2 else Rect2()

func obszary_chronione() -> Array:
	if not dostawca.is_valid():
		return []
	var r = dostawca.call("_chronione", {})
	return r if r is Array else []

## OK na panelu.
func zamknij() -> void:
	if otwarty.is_empty():
		return
	var id := id_otwartej()
	otwarty = {}
	if is_instance_valid(panel):
		panel.schowaj()
	panel = null
	Audio.zamilcz()
	_zamkniety_ms = Time.get_ticks_msec()
	zamknieto.emit(id)
	_dalej()

## „Pomiń samouczek” na panelu: zamyka bieżącą i wyłącza dalsze podpowiedzi mechaniczne.
func pomin() -> void:
	ustaw_pominiety(true)
	Game.save()
	zamknij()

# ---------------------------------------------------------------- wnętrze
## Fabuła i pomoc na żądanie („?”) pokazują się zawsze - także po pominięciu samouczka.
func _fabula(w: Dictionary) -> bool:
	return str(w.get("rodzaj", "mechanika")) in ["fabula", "pomoc"]

func _warunek(war: Dictionary, k: Dictionary) -> bool:
	for klucz in war:
		var chce = war[klucz]
		if not k.has(klucz):
			return false
		var jest = k[klucz]
		if chce is Array:
			if not chce.any(func(v): return _rowne(v, jest)):
				return false
		elif not _rowne(chce, jest):
			return false
	return true

func _rowne(a, b) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return is_equal_approx(float(a), float(b))
	return str(a) == str(b)

func _w_kolejce(id: String) -> bool:
	if id_otwartej() == id:
		return true
	for e in kolejka:
		if str(e["wpis"].get("id", "")) == id:
			return true
	return false

func _dalej() -> void:
	if kolejka.is_empty() or scena == null:
		_wznow()
		var cbs := _po.duplicate()
		_po.clear()
		for cb in cbs:
			if cb.is_valid():
				cb.call()
		return
	var best: Dictionary = kolejka[0]
	for e in kolejka:
		var p := int(e["wpis"].get("priorytet", 0))
		var pb := int(best["wpis"].get("priorytet", 0))
		if p > pb or (p == pb and int(e["nr"]) < int(best["nr"])):
			best = e
	kolejka.erase(best)
	var w: Dictionary = best["wpis"]
	otwarty = {"wpis": w, "kontekst": best["kontekst"]}
	var lista: Array = stan()["pokazane"]
	if not lista.has(str(w.get("id", ""))):
		lista.append(str(w.get("id", "")))
	Game.save()
	if bool(w.get("pauza", true)):
		_wstrzymaj()
	else:
		_wznow()
	var n := narrator(str(w.get("narrator", "")))
	panel = TutorialPanel.new()
	panel.setup(w, n, zamknij, pomin, not _fabula(w) and not pominiety())
	scena.add_child(panel)
	Audio.mow(str(w.get("narrator", "")), str(w.get("id", "")))
	pokazano.emit(str(w.get("id", "")))

func _wstrzymaj() -> void:
	if _wstrzymana or scena == null:
		return
	_tryb_sceny = scena.process_mode
	scena.process_mode = Node.PROCESS_MODE_DISABLED
	_wstrzymana = true

func _wznow() -> void:
	if not _wstrzymana:
		return
	_wstrzymana = false
	if is_instance_valid(scena):
		scena.process_mode = _tryb_sceny
