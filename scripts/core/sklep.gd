class_name Sklep
extends RefCounted
## Losowanie towaru kupca. Zasady w data/items.json -> "sklep", przedmioty generowane -> "generator"
## (scripts/core/generator_przedmiotow.gd), stałe przedmioty sklepowe = "przedmioty" z "sklep": true.

## Zwraca listę id przedmiotów: po jednym ze slotów "stale" (broń, pancerz, wstęga), potem "dodatkowe" z pozostałych slotów.
## Każda pozycja jest dla kogoś z drużyny. Wygenerowane przedmioty trafiają do słownika `rejestr` (id -> przedmiot).
## `stan` (state["sklep"]) daje pamięć dostaw: "historia" (ikony i sloty okazji z ostatnich dostaw) i "licznik" (numer kolejnego id);
## bez niego (testy, stary kod) losowanie działa tak samo, tylko bez rotacji.
static func losuj_oferte(rng: RandomNumberGenerator, druzyna: Array, stan: Dictionary = {}, rejestr = null) -> Array:
	if rejestr == null:
		rejestr = Data.generowane
	var cfg: Dictionary = Data.items.get("sklep", {})
	var stale: Array = cfg.get("stale", [])
	var historia: Array = stan.get("historia", [])
	var unikaj_ikon: Array = []
	var poprzednie_sloty: Array = []
	var niedawne: Array = []        # stałe przedmioty z ostatnich dostaw - rotują tak samo jak ikony
	for h in historia:
		unikaj_ikon.append_array(h.get("ikony", []))
		niedawne.append_array(h.get("stale", []))
	if not historia.is_empty():
		poprzednie_sloty = historia[historia.size() - 1].get("sloty", [])
	var out: Array = []
	var ikony: Array = []
	var ctx := {"stan": stan, "rejestr": rejestr, "unikaj": unikaj_ikon, "ikony": ikony, "niedawne": niedawne}

	for slot in stale:
		var id := _pozycja(rng, str(slot), druzyna, out, ctx)
		if id != "":
			out.append(id)

	# okazje: sloty spoza stałych, bez powtórzeń w dostawie, najpierw inne niż w poprzedniej dostawie
	var wolne: Array = []
	for s in Data.items.get("sloty", []):
		if not stale.has(str(s)) and _ma_towar(str(s), druzyna):
			wolne.append(str(s))
	_tasuj(rng, wolne)
	wolne.sort_custom(func(a, b): return int(poprzednie_sloty.has(a)) < int(poprzednie_sloty.has(b)))
	var sloty_okazji: Array = []
	for i in int(cfg.get("dodatkowe", 0)):
		if wolne.is_empty():
			break
		var slot := str(wolne.pop_front())
		var id := _pozycja(rng, slot, druzyna, out, ctx)
		if id != "":
			out.append(id)
			sloty_okazji.append(slot)

	if stan.has("historia"):
		var stale_id: Array = out.filter(func(id): return not (rejestr as Dictionary).has(id))
		historia.append({"ikony": ikony, "sloty": sloty_okazji, "stale": stale_id})
		var pamiec := int(Data.items.get("generator", {}).get("pamiec_dostaw", 3))
		while historia.size() > maxi(1, pamiec):
			historia.pop_front()
		stan["historia"] = historia
	return out

## Jeden przedmiot slotu: generowany (dla losowego bohatera z drużyny, który ma w tym slocie co nosić),
## czasem albo w braku typu - stały przedmiot sklepowy.
static func _pozycja(rng: RandomNumberGenerator, slot: String, druzyna: Array, bez: Array, ctx: Dictionary) -> String:
	var gcfg: Dictionary = Data.items.get("generator", {})
	var stale_ids := pula(func(it: Dictionary): return str(it.get("slot", "")) == slot)
	var kolejka := druzyna.duplicate()
	_tasuj(rng, kolejka)
	if kolejka.is_empty():
		kolejka = [""]
	for h in kolejka:
		var dla: Array = [h] if str(h) != "" else []
		var typy := GeneratorPrzedmiotow.typy_slotu(slot, dla)
		var stale_dla: Array = stale_ids.filter(func(id): return not bez.has(id) and not ctx["niedawne"].has(id) and (dla.is_empty() or przydatny(str(id), dla)))
		var stary := not stale_dla.is_empty() and (typy.is_empty() or rng.randf() < float(gcfg.get("udzial_stalych", 0.0)))
		if stary:
			return str(stale_dla[rng.randi_range(0, stale_dla.size() - 1)])
		if not typy.is_empty():
			var stan: Dictionary = ctx["stan"]
			var nr := int(stan.get("licznik", 0)) + 1
			stan["licznik"] = nr
			var id := "gen_%05d" % nr
			while (ctx["rejestr"] as Dictionary).has(id) or Data.items.get("przedmioty", {}).has(id):
				nr += 1
				stan["licznik"] = nr
				id = "gen_%05d" % nr
			var it := GeneratorPrzedmiotow.generuj(rng, str(typy[rng.randi_range(0, typy.size() - 1)]), id, ctx["unikaj"] + ctx["ikony"])
			ctx["rejestr"][id] = it
			ctx["ikony"].append(str(it.get("plik_ikony", "")))
			return id
	# nikt z drużyny nie ma tu nic do noszenia - dowolny stały przedmiot slotu
	return _wybierz(rng, stale_ids, druzyna, bez)

static func _ma_towar(slot: String, druzyna: Array) -> bool:
	if not GeneratorPrzedmiotow.typy_slotu(slot, druzyna).is_empty():
		return true
	return not pula(func(it: Dictionary): return str(it.get("slot", "")) == slot and (druzyna.is_empty() or Sklep.przydatny_def(it, druzyna))).is_empty()

## Id stałych przedmiotów sklepowych (data/items.json -> przedmioty, "sklep": true) spełniających warunek.
static func pula(warunek: Callable) -> Array:
	var out: Array = []
	for id in Data.items.get("przedmioty", {}):
		var it := Data.item(str(id))
		if bool(it.get("sklep", false)) and warunek.call(it):
			out.append(str(id))
	return out

## Czy ktoś z podanych bohaterów może nosić przedmiot.
static func przydatny(item_id: String, druzyna: Array) -> bool:
	return przydatny_def(Data.item(item_id), druzyna)

static func przydatny_def(it: Dictionary, druzyna: Array) -> bool:
	var tylko: Array = it.get("tylko", [])
	if tylko.is_empty():
		return true
	for h in druzyna:
		if tylko.has(str(h)):
			return true
	return false

static func _wybierz(rng: RandomNumberGenerator, kandydaci: Array, druzyna: Array, bez: Array = []) -> String:
	var wolne: Array = kandydaci.filter(func(id): return not bez.has(id))
	var dla_druzyny: Array = wolne.filter(func(id): return przydatny(str(id), druzyna))
	var z: Array = dla_druzyny if not dla_druzyny.is_empty() else wolne
	if z.is_empty():
		return ""
	return str(z[rng.randi_range(0, z.size() - 1)])

static func _tasuj(rng: RandomNumberGenerator, a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
