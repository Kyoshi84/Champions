extends Node
## Wczytuje wszystkie dane gry z res://data/*.json. Kod nie zawiera liczb balansu - wszystko jest tutaj.

var balance: Dictionary = {}
var heroes: Dictionary = {}
var enemies: Dictionary = {}
var adventures: Dictionary = {}
var tutorial: Dictionary = {}     # data/tutorial.json - narratorzy i podpowiedzi samouczka
var audio: Dictionary = {}        # data/audio.json - efekty dźwiękowe, aliasy, dźwięki ataków, otoczenie
var vfx: Dictionary = {}          # data/vfx.json - efekty wizualne walki
var kody: Dictionary = {}         # data/kody.json - kody z ukrytego okna w menu
var karczma: Dictionary = {}      # data/karczma.json - sala „Tłustego Prosiaka” i stół do kości
var wsparcie: Dictionary = {}     # data/wsparcie.json - Wsparcie Taktyczne (piorun, podmuch, uleczenie)
var oddzialy: Dictionary = {}     # data/oddzialy.json - Szkarłatna Gwardia, Smoczy Cech
var rozkazy: Dictionary = {}      # data/rozkazy.json - Rozkazy dowódców (czytać przez klasę Rozkaz)
var items: Dictionary = {}
var music: Dictionary = {}
var art: Dictionary = {}
var achievements: Dictionary = {}
var arena: Dictionary = {}
var generowane: Dictionary = {}     # przedmioty z generatora kramu (id -> przedmiot); ten sam słownik co Game.state["generowane"]

func _ready() -> void:
	load_all()

func load_all() -> void:
	balance = _load("balance")
	heroes = _load("heroes")
	enemies = _load("enemies")
	adventures = _load("adventures")
	items = _load("items")
	music = _load("music")
	art = _load("levels_art")
	achievements = _load("achievements")
	arena = _load("arena")
	tutorial = _load("tutorial")
	audio = _load("audio")
	vfx = _load("vfx")
	kody = _load("kody")
	karczma = _load("karczma")
	wsparcie = _load("wsparcie")
	oddzialy = _load("oddzialy")
	rozkazy = _load("rozkazy")

func _load(n: String) -> Dictionary:
	var path := "res://data/%s.json" % n
	if not FileAccess.file_exists(path):
		push_error("Brak pliku danych: " + path)
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary:
		push_error("Błąd składni JSON: " + path)
		return {}
	return d

func hero(id: String) -> Dictionary:
	return heroes.get("bohaterowie", {}).get(id, {})

func hero_ids() -> Array:
	return heroes.get("kolejnosc", [])

func enemy(id: String) -> Dictionary:
	return enemies.get("wrogowie", {}).get(id, {})

## Wszystkie wyglądy wroga: lista "grafiki" (te same cechy, inny wygląd), a bez niej samo "grafika".
func grafiki_wroga(def: Dictionary) -> Array:
	var g: Array = def.get("grafiki", [])
	return g if not g.is_empty() else [str(def.get("grafika", ""))]

## Wygląd konkretnego wroga na polu bitwy: nr (np. uid) wybiera z listy "grafiki", więc sąsiedzi wyglądają różnie.
func grafika_wroga(def: Dictionary, nr: int) -> String:
	var g := grafiki_wroga(def)
	return str(g[posmod(nr, g.size())])

func adventure(id: String) -> Dictionary:
	return adventures.get("przygody", {}).get(id, {})

func adventure_ids() -> Array:
	return adventures.get("kolejnosc", [])

func difficulty(id: String) -> Dictionary:
	return adventures.get("trudnosci", {}).get(id, {})

## Przedmiot po id: stały (przedmioty), legendarny (legendarne.przedmioty) albo wygenerowany dla kramu (generowane).
func item(id: String) -> Dictionary:
	var it: Dictionary = items.get("przedmioty", {}).get(id, {})
	if it.is_empty():
		it = legendarny(id)
	if it.is_empty():
		it = generowane.get(id, {})
	return it

func legendarny(id: String) -> Dictionary:
	return items.get("legendarne", {}).get("przedmioty", {}).get(id, {})

func walka() -> Dictionary:
	return balance.get("walka", {})

func campaigns() -> Array:
	return adventures.get("kampanie", [])

func achievement_list() -> Array:
	return achievements.get("osiagniecia", [])

func lazaret() -> Dictionary:
	return balance.get("lazaret", {})

func arena_lista() -> Array:
	return arena.get("przeciwnicy", [])

func arena_przeciwnik(id: String) -> Dictionary:
	for p in arena_lista():
		if str(p.get("id", "")) == id:
			return p
	return {}

func wsparcie_ids() -> Array:
	return wsparcie.get("kolejnosc", [])

## Konfiguracja wsparcia z ewentualnymi nadpisaniami przygody (prolog). Pusty słownik = nie ma takiego wsparcia.
func wsparcie_def(id: String, nadpisz: Dictionary = {}) -> Dictionary:
	var d: Dictionary = wsparcie.get("umiejetnosci", {}).get(id, {})
	if d.is_empty():
		return {}
	d = d.duplicate(true)
	d["id"] = id
	d.merge(nadpisz, true)
	return d
