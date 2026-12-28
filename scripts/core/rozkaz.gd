class_name Rozkaz
extends RefCounted
## Dowodzenie: oddziały (data/oddzialy.json) i Rozkazy dowódców (data/rozkazy.json).
## Rozkaz to aura dowódcza: odbiorców wybiera przynależność do oddziału, nie pole w szyku. Nalicza go Formation.przelicz_aury
## razem ze zwykłymi aurami, więc premie sumują się i mają wspólny limit redukcji.

const RZYMSKIE := ["I", "II", "III", "IV", "V"]

static func oddzial(id: String) -> Dictionary:
	return Data.oddzialy.get("oddzialy", {}).get(id, Data.oddzialy.get("oddzialy_wrogow", {}).get(id, {}))

static func oddzial_bohatera(id: String) -> String:
	return str(Data.hero(id).get("oddzial", ""))

## Zamknięta lista uprawnionych - w kolejności wyświetlania.
static func dowodcy() -> Array:
	return Data.rozkazy.get("dowodcy", []).filter(func(id): return uprawniony(str(id)))

static func uprawniony(id: String) -> bool:
	return Data.rozkazy.get("dowodcy", []).has(id) and bool(Data.hero(id).get("dowodca", false)) and not bohatera(id).is_empty()

static func def(rozkaz_id: String) -> Dictionary:
	return Data.rozkazy.get("rozkazy", {}).get(rozkaz_id, {})

static func bohatera(id: String) -> Dictionary:
	return def(str(Data.hero(id).get("rozkaz", "")))

## Indeks stopnia (0, 1, 2) na danym poziomie dowódcy; -1, gdy poziom jest niższy niż pierwszy próg.
static func stopien(r: Dictionary, poziom: int) -> int:
	var out := -1
	var st: Array = r.get("stopnie", [])
	for i in st.size():
		if poziom >= int(st[i].get("poziom", 1)):
			out = i
	return out

static func rzymska(i: int) -> String:
	if i < 0:
		return ""
	return RZYMSKIE[clampi(i, 0, RZYMSKIE.size() - 1)]

## Gotowy Rozkaz do położenia na jednostce dowódcy (CUnit.rozkaz). Pusty słownik = bohater nie może dowodzić.
static func aktywny(id: String, poziom: int) -> Dictionary:
	if not uprawniony(id):
		return {}
	var r := bohatera(id)
	var i := stopien(r, poziom)
	if i < 0:
		return {}
	return {"id": str(Data.hero(id)["rozkaz"]), "dowodca": id, "nazwa": str(r.get("nazwa", "")), "ikona": str(r.get("ikona", "sztandar")),
		"oddzial": str(r.get("oddzial", "")), "stopien": i, "premie": r["stopnie"][i].get("premie", [])}

## Rozkaz dowódcy przeciwników (data/rozkazy.json -> rozkazy_przeciwnikow): bez stopni i bez listy uprawnionych.
static func przeciwnika(rozkaz_id: String, dowodca: String) -> Dictionary:
	var r: Dictionary = Data.rozkazy.get("rozkazy_przeciwnikow", {}).get(rozkaz_id, {})
	if r.is_empty():
		return {}
	return {"id": rozkaz_id, "dowodca": dowodca, "nazwa": str(r.get("nazwa", "")), "ikona": str(r.get("ikona", "sztandar")),
		"oddzial": str(r.get("oddzial", "")), "stopien": -1, "premie": r.get("premie", []), "kolor": str(r.get("kolor", "")),
		"komunikat_smierci": str(r.get("komunikat_smierci", ""))}

## Filtr odbiorców: czy bohater z oddziału 'jego' należy do grupy premii Rozkazu oddziału 'oddzial_r'.
static func w_grupie(grupa: String, oddzial_r: String, jego: String) -> bool:
	match grupa:
		"oddzial", "podwladni":
			return jego != "" and jego == oddzial_r
		"pozostali":
			return jego != oddzial_r
	return false              # "misja" to premia ekonomiczna - nie trafia do żadnego bohatera

## Dowódca, którego Rozkaz teraz działa (żywy). Najwyżej jeden, nawet gdyby dane były uszkodzone.
static func dowodzacy(units: Array) -> CUnit:
	for u in units:
		if u.alive and not u.rozkaz.is_empty():
			return u
	return null

## Premia ekonomiczna Rozkazu: ułamek koron z misji, liczony raz dla całej drużyny.
static func korony(units: Array) -> float:
	var d := dowodzacy(units)
	return korony_z(d.rozkaz) if d != null else 0.0

static func korony_z(r: Dictionary) -> float:
	var w := 0.0
	for p in r.get("premie", []):
		if str(p.get("grupa", "")) == "misja":
			w += float(p.get("efekty", {}).get("korony", 0.0))
	return w

## Kto z listy bohaterów korzysta z Rozkazu: {"oddzial": [id], "pozostali": [id]} (pozostali tylko, gdy Rozkaz coś im daje).
static func objeci(r: Dictionary, ids: Array) -> Dictionary:
	var out := {"oddzial": [], "pozostali": []}
	for p in r.get("premie", []):
		var g := str(p.get("grupa", ""))
		if not out.has(g):
			continue
		for id in ids:
			if w_grupie(g, str(r.get("oddzial", "")), oddzial_bohatera(str(id))) and not out[g].has(str(id)):
				out[g].append(str(id))
	return out

## Premie jednej grupy jako tekst: "+12% obrażeń, -8% otrzymywanych obrażeń". Pusty tekst, gdy grupa nic nie dostaje.
static func opis_grupy(r: Dictionary, grupa: String) -> String:
	var t: Array = []
	for p in r.get("premie", []):
		if str(p.get("grupa", "")) == grupa:
			for k in p.get("efekty", {}):
				t.append(Formation.nazwa_efektu(str(k), float(p["efekty"][k])))
	return ", ".join(t)

static func nazwa_grupy(r: Dictionary, grupa: String) -> String:
	match grupa:
		"oddzial": return str(oddzial(str(r.get("oddzial", ""))).get("krotko", "Oddział"))
		"pozostali": return "Pozostali"
		"podwladni": return str(oddzial(str(r.get("oddzial", ""))).get("podwladni", "Podwładni"))
	return "Misja"
