class_name GeneratorPrzedmiotow
extends RefCounted
## Przedmioty generowane na każdą dostawę kramu. Zasady, typy, nazwy i ikony: data/items.json -> "generator".
## Wynik to zwykły słownik przedmiotu (jak w "przedmioty"), z polem generowany=true; Game trzyma go w state["generowane"].
## Przedmioty legendarne nie powstają tutaj (data/items.json -> "legendarne", nagrody za zadania).

const MOTYWY := ["wilk", "kruk", "jelen", "golebica"]

static func cfg() -> Dictionary:
	return Data.items.get("generator", {})

static func typ(typ_id: String) -> Dictionary:
	return cfg().get("typy", {}).get(typ_id, {})

## Bohaterowie, którzy mogą nosić przedmiot typu (pusta lista = każdy). "dla" = rodzaje ataku bohatera.
static func tylko(typ_id: String) -> Array:
	var dla: Array = typ(typ_id).get("dla", [])
	if dla.is_empty():
		return []
	var out: Array = []
	for h in Data.hero_ids():
		if dla.has(str(Data.hero(str(h)).get("atak", {}).get("typ", ""))):
			out.append(str(h))
	return out

## Typy danego slotu, które może nosić ktoś z podanych bohaterów (pusta drużyna = wszystkie typy slotu).
static func typy_slotu(slot: String, druzyna: Array) -> Array:
	var out: Array = []
	for t in cfg().get("typy", {}):
		if str(typ(str(t)).get("slot", "")) != slot:
			continue
		var kto := tylko(str(t))
		if kto.is_empty() or druzyna.is_empty() or druzyna.any(func(h): return kto.has(str(h))):
			out.append(str(t))
	return out

## Plik ikony (bez rozszerzenia) z wpisu "ikony" - wpis to nazwa pliku albo {"plik", "nazwy"?, "cechy"?}.
static func plik(wpis) -> String:
	return str(wpis.get("plik", "")) if wpis is Dictionary else str(wpis)

static func sciezka_ikony(p: String) -> String:
	return str(cfg().get("folder_ikon", "res://assets/items/gen/")) + p + ".png"

static func motyw(p: String) -> String:
	for m in MOTYWY:
		if ("_%s_" % m) in p or p.ends_with("_" + m):
			return m
	return ""

## Tworzy jeden przedmiot typu typ_id. unikaj = pliki ikon z ostatnich dostaw (pomijane, dopóki są inne).
static func generuj(rng: RandomNumberGenerator, typ_id: String, id: String, unikaj: Array = []) -> Dictionary:
	var t := typ(typ_id)
	if t.is_empty():
		return {}
	var ikony: Array = t.get("ikony", [])
	var swieze: Array = ikony.filter(func(w): return not unikaj.has(plik(w)))
	var wpis = _los(rng, swieze if not swieze.is_empty() else ikony)
	var p := plik(wpis)
	var m := motyw(p)
	var patron: Dictionary = cfg().get("patroni", {}).get(m, {})
	var jak := _jakosc(rng)

	# nazwa: [przymiotnik jakości] + nazwa (z ikony albo typu) + [patron]
	var nazwy: Array = wpis.get("nazwy", t.get("nazwy", [])) if wpis is Dictionary else t.get("nazwy", [])
	var nz: Dictionary = _los(rng, nazwy) if not nazwy.is_empty() else {"n": typ_id, "r": "m"}
	var nazwa := str(nz.get("n", typ_id))
	if not patron.is_empty():
		nazwa += " " + str(patron.get("imie", ""))
	var przym := str(jak.get(str(nz.get("r", "m")), ""))
	if przym != "":
		nazwa = przym + " " + nazwa.substr(0, 1).to_lower() + nazwa.substr(1)

	# cechy: stałe typu + "ile_cech" różnych z puli (patron > ikona > typ), każda +wartosc, potem premie jakości i typu po +1
	var cechy: Dictionary = (t.get("stale", {}) as Dictionary).duplicate()
	var pula: Array = (t.get("cechy", []) as Array).duplicate()
	if wpis is Dictionary and wpis.has("cechy"):
		pula = (wpis["cechy"] as Array).duplicate()
	if not patron.is_empty():
		pula = (patron.get("cechy", pula) as Array).duplicate()
	var wartosc := int(t.get("wartosc", 1))
	var wybrane: Array = []
	for i in mini(int(cfg().get("ile_cech", 2)), pula.size()):
		var c := str(pula.pop_at(rng.randi_range(0, pula.size() - 1)))
		wybrane.append(c)
		cechy[c] = int(cechy.get(c, 0)) + wartosc
	for i in int(jak.get("premia", 0)) + int(t.get("premia", 0)):
		if wybrane.is_empty():
			break
		var c := str(_los(rng, wybrane))
		cechy[c] = int(cechy.get(c, 0)) + 1

	var wah := float(cfg().get("wahanie_ceny", 0.0))
	var cena := float(t.get("cena", 30)) * float(jak.get("cena", 1.0)) * (1.0 + rng.randf_range(-wah, wah))
	var opisy: Array = t.get("opisy", [])
	var opis := str(_los(rng, opisy)) if not opisy.is_empty() else ""
	if not patron.is_empty():
		opis = (opis + " " + str(patron.get("dopisek", ""))).strip_edges()

	var it := {
		"nazwa": nazwa,
		"slot": str(t.get("slot", "")),
		"rzadkosc": str(jak.get("rzadkosc", "common")),
		"poziom": 1,
		"sklep": true,
		"generowany": true,
		"typ": typ_id,
		"cena": maxi(5, roundi(cena / 5.0) * 5),
		"cechy": cechy,
		"ikona": sciezka_ikony(p),
		"plik_ikony": p,
		"opis": opis,
	}
	if bool(t.get("jednorazowy", false)):
		it["jednorazowy"] = true
	var kto := tylko(typ_id)
	if not kto.is_empty():
		it["tylko"] = kto
	if id != "":
		it["id"] = id
	return it

static func _jakosc(rng: RandomNumberGenerator) -> Dictionary:
	var lista: Array = cfg().get("jakosci", [])
	if lista.is_empty():
		return {}
	var suma := 0.0
	for j in lista:
		suma += float(j.get("waga", 1))
	var r := rng.randf() * suma
	for j in lista:
		r -= float(j.get("waga", 1))
		if r <= 0.0:
			return j
	return lista[lista.size() - 1]

static func _los(rng: RandomNumberGenerator, a: Array):
	return a[rng.randi_range(0, a.size() - 1)]
