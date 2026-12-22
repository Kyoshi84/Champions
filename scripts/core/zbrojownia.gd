class_name Zbrojownia
extends RefCounted
## Zbrojownia: wspólny magazyn wyposażenia Szkarłatnej Gwardii, widok nad JEDNYM źródłem danych gry:
##   Game.state["magazyn"]                          - przedmioty bez właściciela,
##   Game.state["bohaterowie"][id]["ekwipunek"]     - przedmioty założone (slot -> przedmiot).
## Przedmiot jest zawsze dokładnie w jednym z tych miejsc - wyposażenie go PRZENOSI, nigdy nie kopiuje.
## Egzemplarz ma klucz unikalny w bieżącym stanie: "m:<przedmiot>#<n>" (n-ta sztuka w magazynie) albo
## "h:<bohater>:<slot>" (założony). Przedmioty z generatora kramu mają też własne unikalne id (gen_N).
## Zdobywanie (łup), zakup (kram), przechowywanie, zakładanie, zdejmowanie i zmiana właściciela idą przez Game,
## więc zapis gry i zgodność ze starszymi zapisami zostają bez zmian. Gotowe do podpięcia sprzedaży w kramie.

const KATEGORIE := [
	["wszystkie", "Wszystkie", "skrzynia"],
	["bron", "Broń", "miecze"],
	["lekkie", "Pancerze lekkie", "zbroja"],
	["ciezkie", "Pancerze ciężkie", "zbroja"],
	["helm", "Hełmy", "helm"],
	["dodatek", "Tarcze i dodatki", "dodatek"],
	["rekawice", "Akcesoria (rękawice)", "rekawice"],
	["talizmany", "Talizmany i wstęgi", "amulet"],
	["eliksir", "Eliksiry", "eliksir"],
]
const PROG_CIEZKIEJ := 1.0          # zbroja z pancerzem od 1,0 to pancerz ciężki

static func kategoria(it: Dictionary) -> String:
	var slot := str(it.get("slot", ""))
	match slot:
		"zbroja":
			return "ciezkie" if float(it.get("cechy", {}).get("pancerz", 0.0)) >= PROG_CIEZKIEJ else "lekkie"
		"amulet", "wstega":
			return "talizmany"
	return slot

static func nazwa_kategorii(k: String) -> String:
	for w in KATEGORIE:
		if w[0] == k:
			return w[1]
	return k

## Wszystkie egzemplarze: [{klucz, przedmiot, wlasciciel ("" = magazyn), slot}].
static func egzemplarze() -> Array:
	var out: Array = []
	var licz: Dictionary = {}
	for m in Game.state["magazyn"]:
		var id := str(m)
		licz[id] = int(licz.get(id, 0)) + 1
		out.append({"klucz": "m:%s#%d" % [id, licz[id]], "przedmiot": id, "wlasciciel": "", "slot": str(Data.item(id).get("slot", ""))})
	for h in Data.hero_ids():
		if not Game.ma(h):
			continue
		var ekw := Game.ekwipunek(h)
		for slot in ekw:
			out.append({"klucz": "h:%s:%s" % [h, slot], "przedmiot": str(ekw[slot]), "wlasciciel": h, "slot": str(slot)})
	return out.filter(func(e): return not Data.item(str(e["przedmiot"])).is_empty())

## Pozycje siatki: sztuki z magazynu tego samego rodzaju razem (z liczbą), założone - każda osobno.
static func pozycje(kat: String = "wszystkie") -> Array:
	var out: Array = []
	var grupy: Dictionary = {}
	for e in egzemplarze():
		var it := Data.item(str(e["przedmiot"]))
		if kat != "wszystkie" and kategoria(it) != kat:
			continue
		if str(e["wlasciciel"]) == "":
			var id := str(e["przedmiot"])
			if grupy.has(id):
				grupy[id]["ile"] = int(grupy[id]["ile"]) + 1
				continue
			grupy[id] = {"przedmiot": id, "wlasciciel": "", "ile": 1, "klucz": "m:" + id}
			out.append(grupy[id])
		else:
			out.append({"przedmiot": str(e["przedmiot"]), "wlasciciel": str(e["wlasciciel"]), "ile": 1, "klucz": str(e["klucz"])})
	var waga := {"legendary": 0, "epic": 1, "rare": 2, "uncommon": 3, "common": 4}
	out.sort_custom(func(a, b):
		var ia := Data.item(str(a["przedmiot"]))
		var ib := Data.item(str(b["przedmiot"]))
		var ka := str(ia.get("slot", ""))
		var kb := str(ib.get("slot", ""))
		if ka != kb:
			return ka < kb
		var ra := int(waga.get(str(ia.get("rzadkosc", "common")), 5))
		var rb := int(waga.get(str(ib.get("rzadkosc", "common")), 5))
		if ra != rb:
			return ra < rb
		return str(ia.get("nazwa", "")) < str(ib.get("nazwa", "")))
	return out

static func liczba(kat: String) -> int:
	var n := 0
	for e in egzemplarze():
		if kat == "wszystkie" or kategoria(Data.item(str(e["przedmiot"]))) == kat:
			n += 1
	return n

static func w_magazynie(item_id: String) -> int:
	return Game.state["magazyn"].count(item_id)

## Kto może nosić przedmiot (ograniczenia „tylko” i slotu z danych).
static func moze_nosic(item_id: String, hero_id: String) -> bool:
	return Game.pasuje(item_id, hero_id, str(Data.item(item_id).get("slot", "")))

## Porównanie z tym, co bohater ma teraz w tym slocie: [[cecha, nowa, stara, różnica], ...].
static func porownanie(item_id: String, hero_id: String) -> Array:
	var it := Data.item(item_id)
	var slot := str(it.get("slot", ""))
	var obecny := Data.item(str(Game.ekwipunek(hero_id).get(slot, "")))
	var nowe: Dictionary = it.get("cechy", {})
	var stare: Dictionary = obecny.get("cechy", {}) if str(Game.ekwipunek(hero_id).get(slot, "")) != item_id else nowe
	var klucze: Array = []
	for k in nowe.keys() + stare.keys():
		if not klucze.has(k):
			klucze.append(k)
	var out: Array = []
	for k in klucze:
		var a := float(nowe.get(k, 0.0))
		var b := float(stare.get(k, 0.0))
		out.append([str(k), a, b, a - b])
	return out

## Wyposaża bohatera w przedmiot z magazynu albo zabiera go innemu bohaterowi (zmiana właściciela).
static func wyposaz(item_id: String, hero_id: String, od: String = "") -> bool:
	if od != "" and od != hero_id:
		return Game.przenies(item_id, od, hero_id)
	return Game.zaloz(hero_id, item_id)

## Zdejmuje przedmiot z bohatera - wraca do Zbrojowni.
static func zdejmij(hero_id: String, slot: String) -> bool:
	return Game.zdejmij_przedmiot(hero_id, slot)

## Materiał do dźwięku zakładania.
static func material(it: Dictionary) -> String:
	match str(it.get("slot", "")):
		"bron", "helm", "dodatek": return "metal"
		"zbroja": return "metal" if kategoria(it) == "ciezkie" else "skora"
		"rekawice": return "skora"
		"eliksir": return "szklo"
	return "tkanina"
