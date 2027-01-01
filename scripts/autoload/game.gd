extends Node
## Stan gry między ekranami: bohaterowie, formacja, waluty, postęp przygód, ranking. Zapis po każdej zmianie.

signal changed

const RANKING_NA_PLANSZE := 5      # tyle najlepszych czasów Hardcore trzymamy dla każdej planszy

var state: Dictionary = {}
var czas_testowy: float = -1.0     # testy podmieniają zegar

func _ready() -> void:
	new_game(false)

func new_game(zapisz: bool = true) -> void:
	state = {
		"wersja": 1,
		"prolog_ukonczony": false,
		"korony": 0,
		"klejnoty": 0,
		"favor": 0.0,
		"bohaterowie": {},        # id -> {poziom, spec, ekwipunek{slot:item}}
		"formacja": [],           # 10 pól: id bohatera albo ""
		"pola": [],               # odblokowane pola szyku kampanii (startowe + wykupione)
		"magazyn": [],            # id przedmiotów bez właściciela
		"postep": {},             # id przygody -> {trudność: true}
		"ranking": [],
		"osiagniecia": {},        # id -> true (nagroda odebrana)
		"arena": {"formacja": [], "pokonani": [], "rekordy": {}, "walki": {}, "wygrane": {}, "dowodca": ""},  # osobny szyk i dowódca, historia starć
		"sklep": {"oferta": [], "kupione": [], "dostawa": 0, "historia": [], "licznik": 0},  # towar kupca, co kupiono, nr dostawy, pamięć dostaw (rotacja), licznik id
		"generowane": {},         # przedmioty z generatora kramu: id -> przedmiot (oferta, magazyn i ekwipunek)
		"kody": [],               # użyte kody z menu (Kody)
		"kosci": KosciPartia.pusta(),   # kościany poker w karczmie: trwająca partia i licznik wyników
		"wsparcie": {"wybrane": str(Data.wsparcie.get("domyslne", "piorun")), "misja": {}, "gotowe_o": 0.0},  # Wsparcie Taktyczne
		"dowodca": {"wybrany": "", "misja": {}},   # dowódca drużyny ("" = Bez dowódcy); misja = {id, polegl} w trakcie wyprawy
		"samouczek": {"pokazane": [], "pominiety": false}   # postęp samouczka (TutorialManager)
	}
	Data.generowane = state["generowane"]
	for i in Formation.POLA:
		state["formacja"].append("")
		state["arena"]["formacja"].append("")
	state["pola"] = pola_startowe()
	for id in Data.hero_ids():
		if str(Data.hero(id).get("odblokowanie", {}).get("typ", "")) == "start":
			_odblokuj(id)
	_auto_formacja()
	if zapisz:
		save()

func save() -> void:
	Save.write(state)
	changed.emit()

func load_game() -> bool:
	var d := Save.read()
	if d.is_empty() or not d.has("bohaterowie"):
		return false
	new_game(false)
	for k in d:
		if state.has(k) and not _ten_sam_rodzaj(state[k], d[k]):      # pole zepsute w pliku - zostaje wartość startowa
			push_warning("Zapis: pole '%s' ma zły typ, pomijam." % k)
			continue
		state[k] = d[k]
	while state["formacja"].size() < Formation.POLA:
		state["formacja"].append("")
	if not d.has("pola"):                                   # starszy zapis: pola startowe + pola, na których już ktoś stoi
		var pola := pola_startowe()
		for i in Formation.POLA:
			if str(state["formacja"][i]) != "" and not pola.has(i):
				pola.append(i)
		state["pola"] = pola
	var pola_int: Array = []
	for i in state["pola"]:
		pola_int.append(int(i))                            # JSON zwraca liczby jako float
	state["pola"] = pola_int
	for k in ["formacja", "pokonani", "rekordy", "walki", "wygrane"]:      # starszy zapis bez części danych areny
		var wzor = [] if k in ["formacja", "pokonani"] else {}
		if typeof(state["arena"].get(k)) != typeof(wzor):
			state["arena"][k] = wzor
	if not state["arena"].get("dowodca") is String:
		state["arena"]["dowodca"] = ""
	while state["arena"]["formacja"].size() < Formation.POLA:
		state["arena"]["formacja"].append("")
	if not state.get("samouczek") is Dictionary:            # starszy zapis bez samouczka
		state["samouczek"] = {"pokazane": [], "pominiety": false}
	if not state.get("sklep") is Dictionary:                # starszy zapis bez sklepu
		state["sklep"] = {}
	for k in ["oferta", "kupione"]:
		if not state["sklep"].has(k):
			state["sklep"][k] = []
	if not state["sklep"].has("dostawa"):
		state["sklep"]["dostawa"] = 0
	if not state["sklep"].get("historia") is Array:
		state["sklep"]["historia"] = []
	state["sklep"]["licznik"] = int(state["sklep"].get("licznik", 0))
	if not state.get("generowane") is Dictionary:           # starszy zapis bez generatora
		state["generowane"] = {}
	Data.generowane = state["generowane"]
	_napraw_zapis()
	_odblokuj_koszary()                                     # nowi bohaterowie w Koszarach także w starszych zapisach
	_auto_formacja()
	changed.emit()
	return true

static func _ten_sam_rodzaj(a, b) -> bool:
	if a is float or a is int:
		return b is float or b is int
	return typeof(a) == typeof(b)

## Porządki po wczytaniu: usunięci z danych bohaterowie i przedmioty, dublety w szyku, liczby spoza zakresu.
## Dzięki temu zapis ze starszej wersji (albo ręcznie zmieniony) nie wywraca ekranów Koszar ani walki.
func _napraw_zapis() -> void:
	for k in ["korony", "klejnoty"]:
		state[k] = maxi(0, int(state[k]))
	state["favor"] = maxf(0.0, float(state["favor"]))
	state["kosci"] = KosciPartia.napraw(state["kosci"])
	_napraw_wsparcie()
	_napraw_dowodce()
	for id in state["bohaterowie"].keys():
		var b = state["bohaterowie"][id]
		if not b is Dictionary or Data.hero(str(id)).is_empty():
			state["bohaterowie"].erase(id)
			continue
		b["poziom"] = clampi(int(b.get("poziom", 1)), 1, Progression.max_poziom())
		if not b.get("ekwipunek") is Dictionary:
			b["ekwipunek"] = {}
		for slot in b["ekwipunek"].keys():
			if Data.item(str(b["ekwipunek"][slot])).is_empty():
				b["ekwipunek"].erase(slot)
	for id in Data.hero_ids():        # bohater startowy musi być zawsze, nawet gdy zapis go zgubił
		if str(Data.hero(id).get("odblokowanie", {}).get("typ", "")) == "start":
			_odblokuj(id)
	state["magazyn"] = state["magazyn"].filter(func(it): return not Data.item(str(it)).is_empty())
	for f in [state["formacja"], state["arena"]["formacja"]]:
		var byli := {}
		for i in f.size():
			var id := str(f[i])
			if id != "" and (byli.has(id) or not ma(id)):
				f[i] = ""
			byli[id] = true

# ---------------------------------------------------------------- bohaterowie
func _odblokuj(id: String) -> void:
	if state["bohaterowie"].has(id):
		return
	state["bohaterowie"][id] = {"poziom": 1, "spec": "", "ekwipunek": Data.hero(id).get("ekwipunek", {}).duplicate(true)}

func ma(id: String) -> bool:
	return state["bohaterowie"].has(id)

func poziom(id: String) -> int:
	return int(state["bohaterowie"].get(id, {}).get("poziom", 1))

func spec(id: String) -> String:
	return str(state["bohaterowie"].get(id, {}).get("spec", ""))

func ekwipunek(id: String) -> Dictionary:
	return state["bohaterowie"].get(id, {}).get("ekwipunek", {})

func koszt_zakupu(id: String) -> int:
	return int(Data.hero(id).get("odblokowanie", {}).get("koszt", 0))

func moze_kupic(id: String) -> bool:
	var o: Dictionary = Data.hero(id).get("odblokowanie", {})
	return not ma(id) and str(o.get("typ", "")) == "sklep" and werbunek_wymaga(id) == "" and int(state["korony"]) >= int(o.get("koszt", 0))

## Id przygody, którą trzeba najpierw ukończyć, żeby zwerbować bohatera; "" = warunek spełniony albo go nie ma.
func werbunek_wymaga(id: String) -> String:
	var w := str(Data.hero(id).get("odblokowanie", {}).get("wymaga", ""))
	return "" if w == "" or ukonczona(w) else w

func kup(id: String) -> bool:
	if not moze_kupic(id):
		return false
	state["korony"] = int(state["korony"]) - koszt_zakupu(id)
	_odblokuj(id)
	_auto_formacja()
	save()
	return true

func koszt_awansu(id: String) -> int:
	return Progression.koszt_poziomu(poziom(id))

func moze_awansowac(id: String) -> bool:
	return ma(id) and poziom(id) < Progression.max_poziom() and int(state["korony"]) >= koszt_awansu(id)

func awansuj(id: String) -> bool:
	if not moze_awansowac(id):
		return false
	state["korony"] = int(state["korony"]) - koszt_awansu(id)
	state["bohaterowie"][id]["poziom"] = poziom(id) + 1
	save()
	return true

func wybierz_spec(id: String, spec_id: String) -> bool:
	var def := Data.hero(id)
	if not ma(id) or not Progression.moze_wybrac_spec(def, poziom(id), spec(id)):
		return false
	if Progression.galaz(def, spec_id).is_empty():
		return false
	state["bohaterowie"][id]["spec"] = spec_id
	save()
	return true

func zestaw(id: String) -> Dictionary:
	return Progression.zbuduj(Data.hero(id), poziom(id), spec(id), ekwipunek(id))

# ---------------------------------------------------------------- ekwipunek
func pasuje(item_id: String, hero_id: String, slot: String) -> bool:
	var it := Data.item(item_id)
	if it.is_empty() or str(it.get("slot", "")) != slot:
		return false
	var tylko: Array = it.get("tylko", [])
	return tylko.is_empty() or tylko.has(hero_id)

## Zakłada następny pasujący przedmiot z magazynu w danym slocie (albo zdejmuje, gdy nie ma kolejnego).
func przelacz_przedmiot(hero_id: String, slot: String) -> void:
	if not ma(hero_id):
		return
	var ekw: Dictionary = state["bohaterowie"][hero_id]["ekwipunek"]
	var obecny := str(ekw.get(slot, ""))
	var kandydaci: Array = []
	for it in state["magazyn"]:
		if pasuje(str(it), hero_id, slot):
			kandydaci.append(str(it))
	if obecny != "":
		state["magazyn"].append(obecny)
		ekw.erase(slot)
	if not kandydaci.is_empty():
		var nowy: String = kandydaci[0]
		state["magazyn"].erase(nowy)
		ekw[slot] = nowy
	save()

## Zakłada wskazany przedmiot z magazynu (poprzedni z tego slotu wraca do magazynu).
func zaloz(hero_id: String, item_id: String) -> bool:
	var slot := str(Data.item(item_id).get("slot", ""))
	if not ma(hero_id) or not state["magazyn"].has(item_id) or not pasuje(item_id, hero_id, slot):
		return false
	var ekw: Dictionary = state["bohaterowie"][hero_id]["ekwipunek"]
	var obecny := str(ekw.get(slot, ""))
	state["magazyn"].erase(item_id)
	if obecny != "":
		state["magazyn"].append(obecny)
	ekw[slot] = item_id
	save()
	return true

## Zmiana właściciela: przedmiot przechodzi z bohatera „od” na bohatera „do” (poprzedni przedmiot „do” wraca do magazynu).
## Jeden egzemplarz nigdy nie jest u dwóch bohaterów naraz.
func przenies(item_id: String, od: String, do: String) -> bool:
	var slot := str(Data.item(item_id).get("slot", ""))
	if not ma(od) or not ma(do) or od == do or str(ekwipunek(od).get(slot, "")) != item_id or not pasuje(item_id, do, slot):
		return false
	state["bohaterowie"][od]["ekwipunek"].erase(slot)
	var ekw: Dictionary = state["bohaterowie"][do]["ekwipunek"]
	var obecny := str(ekw.get(slot, ""))
	if obecny != "":
		state["magazyn"].append(obecny)
	ekw[slot] = item_id
	save()
	return true

func zdejmij_przedmiot(hero_id: String, slot: String) -> bool:
	if not ma(hero_id):
		return false
	var ekw: Dictionary = state["bohaterowie"][hero_id]["ekwipunek"]
	var obecny := str(ekw.get(slot, ""))
	if obecny == "":
		return false
	state["magazyn"].append(obecny)
	ekw.erase(slot)
	save()
	return true

func losuj_przedmiot(rng: RandomNumberGenerator) -> String:
	var wagi: Dictionary = Data.balance.get("ekonomia", {}).get("wagi_rzadkosci", {})
	var pula: Array = []
	var suma := 0.0
	for id in Data.items.get("przedmioty", {}):
		var it := Data.item(id)
		if bool(it.get("loot", false)):
			var w := float(wagi.get(str(it.get("rzadkosc", "common")), 1))
			pula.append([id, w])
			suma += w
	if pula.is_empty():
		return ""
	var r := rng.randf() * suma
	for p in pula:
		r -= float(p[1])
		if r <= 0.0:
			return str(p[0])
	return str(pula[pula.size() - 1][0])

# ---------------------------------------------------------------- sklep
## Bieżący towar kupca (losuje pierwszą dostawę, jeśli jeszcze jej nie było).
func sklep_oferta() -> Array:
	var s: Dictionary = state["sklep"]
	if s["oferta"].is_empty():
		s["oferta"] = Sklep.losuj_oferte(_rng(), state["bohaterowie"].keys(), s, state["generowane"])
		s["kupione"] = []
		s["dostawa"] = maxi(1, int(s["dostawa"]))
		save()          # inaczej ponowne uruchomienie gry losowałoby pierwszą dostawę od nowa
	return s["oferta"]

func sklep_dostawa() -> int:
	sklep_oferta()
	return int(state["sklep"]["dostawa"])

## Nowy towar - wywoływane po każdej misji kampanii (wygranej albo przegranej).
func sklep_nowa_dostawa(rng: RandomNumberGenerator = null) -> void:
	var s: Dictionary = state["sklep"]
	s["oferta"] = Sklep.losuj_oferte(rng if rng != null else _rng(), state["bohaterowie"].keys(), s, state["generowane"])
	s["kupione"] = []
	s["dostawa"] = int(s["dostawa"]) + 1
	_sprzataj_generowane()
	save()

## Usuwa wygenerowane przedmioty, których nie ma już na kramie, w magazynie ani na żadnym bohaterze.
func _sprzataj_generowane() -> void:
	var uzywane := {}
	for id in state["sklep"]["oferta"] + state["magazyn"]:
		uzywane[str(id)] = true
	for h in state["bohaterowie"]:
		for slot in ekwipunek(str(h)):
			uzywane[str(ekwipunek(str(h))[slot])] = true
	for id in state["generowane"].keys():
		if not uzywane.has(str(id)):
			state["generowane"].erase(id)

## Po misji kampanii: eliksiry (jednorazowy) bohaterów z szyku są wypite. Zwraca nazwy zużytych.
func zuzyj_eliksiry() -> Array:
	var out: Array = []
	for h in state["formacja"]:
		if str(h) == "" or not ma(str(h)):
			continue
		var ekw: Dictionary = state["bohaterowie"][str(h)]["ekwipunek"]
		for slot in ekw.keys():
			var it := Data.item(str(ekw[slot]))
			if bool(it.get("jednorazowy", false)):
				out.append(str(it.get("nazwa", "")))
				ekw.erase(slot)
	return out

## Nagroda za zadanie: przedmiot legendarny (data/items.json -> legendarne) trafia do magazynu, jeśli jeszcze go nie ma.
func daj_legendarny(id: String) -> bool:
	if Data.legendarny(id).is_empty() or posiada_przedmiot(id):
		return false
	state["magazyn"].append(id)
	save()
	return true

func posiada_przedmiot(id: String) -> bool:
	if state["magazyn"].has(id):
		return true
	for h in state["bohaterowie"]:
		if ekwipunek(str(h)).values().has(id):
			return true
	return false

func sklep_kupiony(item_id: String) -> bool:
	return state["sklep"]["kupione"].has(item_id)

func cena(item_id: String) -> int:
	return int(Data.item(item_id).get("cena", 0))

func moze_kupic_przedmiot(item_id: String) -> bool:
	return sklep_oferta().has(item_id) and not sklep_kupiony(item_id) and int(state["korony"]) >= cena(item_id)

## Kupno z kramu: korony -> przedmiot do magazynu; do następnej dostawy ta pozycja jest wyprzedana.
func kup_przedmiot(item_id: String) -> bool:
	if not moze_kupic_przedmiot(item_id):
		return false
	state["korony"] = int(state["korony"]) - cena(item_id)
	state["magazyn"].append(item_id)
	state["sklep"]["kupione"].append(item_id)
	save()
	return true

func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r

# ---------------------------------------------------------------- formacja
## Liczba odblokowanych pól szyku kampanii.
func miejsca() -> int:
	return state["pola"].size()

func pola_startowe() -> Array:
	var out: Array = []
	for i in Data.balance.get("progresja", {}).get("pola_start", [1, 2, 3, 7]):
		out.append(int(i))
	return out

## Czy pole jest dostępne w danym szyku. Arena ma zawsze wszystkie 10 pól.
func pole_odblokowane(pole: int, klucz: String = "formacja") -> bool:
	return klucz == "arena" or state["pola"].has(pole)

## Ile pól gracz już dokupił (ponad startowe).
func kupione_pola() -> int:
	return maxi(0, miejsca() - pola_startowe().size())

## Cena następnego pola: każde kolejne droższe (baza x mnożnik^kupione, zaokrąglone do 10).
func koszt_pola() -> int:
	var p: Dictionary = Data.balance.get("progresja", {})
	var k := float(p.get("koszt_pola_baza", 100)) * pow(float(p.get("koszt_pola_mnoznik", 1.7)), kupione_pola())
	return int(roundf(k / 10.0) * 10.0)

func moze_kupic_pole(pole: int) -> bool:
	return pole >= 0 and pole < Formation.POLA and not pole_odblokowane(pole) and int(state["korony"]) >= koszt_pola()

func kup_pole(pole: int) -> bool:
	if not moze_kupic_pole(pole):
		return false
	state["korony"] = int(state["korony"]) - koszt_pola()
	state["pola"].append(pole)
	_auto_formacja()
	save()
	return true

## Szyk: "formacja" (kampania, limit miejsc) albo "arena" (osobny szyk 10 bohaterów, bez limitu miejsc).
func szyk(klucz: String = "formacja") -> Array:
	return state["arena"]["formacja"] if klucz == "arena" else state["formacja"]

func limit_szyku(klucz: String = "formacja") -> int:
	return Formation.POLA if klucz == "arena" else miejsca()

func w_formacji(klucz: String = "formacja") -> Array:
	var out: Array = []
	for id in szyk(klucz):
		if str(id) != "":
			out.append(str(id))
	return out

func pole_bohatera(id: String, klucz: String = "formacja") -> int:
	return szyk(klucz).find(id)

## Ustawia bohatera na polu. Jeśli pole jest zajęte - zamienia miejscami. Zwraca false, gdy brak wolnych miejsc.
func ustaw(id: String, pole: int, klucz: String = "formacja") -> bool:
	if not ma(id) or pole < 0 or pole >= Formation.POLA or not pole_odblokowane(pole, klucz):
		return false
	var f: Array = szyk(klucz)
	var stare := f.find(id)
	var kto := str(f[pole])
	if stare == -1 and kto == "" and w_formacji(klucz).size() >= limit_szyku(klucz):
		return false
	if stare != -1:
		f[stare] = kto
	f[pole] = id
	save()
	return true

func zdejmij(id: String, klucz: String = "formacja") -> void:
	var f: Array = szyk(klucz)
	var i: int = f.find(id)
	if i != -1:
		f[i] = ""
		save()

func _auto_formacja(klucz: String = "formacja") -> void:
	# nowy bohater trafia na pierwsze wolne pole odpowiedniego rzędu (wręcz -> przód, reszta -> tył)
	var f: Array = szyk(klucz)
	for id in state["bohaterowie"]:
		if f.find(id) != -1 or w_formacji(klucz).size() >= limit_szyku(klucz):
			continue
		var wrecz := str(Data.hero(id).get("atak", {}).get("typ", "wrecz")) == "wrecz"
		var kolej: Array = [2, 1, 3, 0, 4] if wrecz else [7, 6, 8, 5, 9]
		kolej.append_array([7, 6, 8, 5, 9] if wrecz else [2, 1, 3, 0, 4])
		for p in kolej:
			if str(f[p]) == "" and pole_odblokowane(p, klucz):
				f[p] = id
				break

## Jednostki bojowe dla przygody (wymuszona drużyna prologu albo formacja gracza).
func druzyna(adv: Dictionary) -> Array:
	var out: Array = []
	var wym: Array = adv.get("druzyna_wymuszona", [])
	if not wym.is_empty():
		var pola := [2, 1, 3, 0, 4]
		for i in wym.size():
			var id := str(wym[i])
			out.append(Progression.bohater(id, 1, "", Data.hero(id).get("ekwipunek", {}), pola[i % pola.size()]))
		return out
	for pole in Formation.POLA:
		var id := str(state["formacja"][pole])
		if id != "" and ma(id) and not polegly(id):
			var u := Progression.bohater(id, poziom(id), spec(id), ekwipunek(id), pole)
			u.hp = maxf(1.0, u.max_hp * hp_proc(id))
			out.append(u)
	var d := dowodca_misji(adv)
	for u in out:
		if u.id == d:
			u.rozkaz = Rozkaz.aktywny(d, u.poziom)
	return out

## Ilu bohaterów z formacji może teraz wyruszyć (polegli zostają w lazarecie).
func gotowi() -> int:
	var n := 0
	for id in w_formacji():
		if ma(id) and not polegly(id):
			n += 1
	return n

# ---------------------------------------------------------------- arena
func arena_wymagani() -> int:
	return int(Data.arena.get("wymagani_bohaterowie", 10))

func arena_odblokowana() -> bool:
	return state["bohaterowie"].size() >= arena_wymagani()

func arena_pokonany(id: String) -> bool:
	return state["arena"]["pokonani"].has(id)

## Stan drużyny przeciwników: "pokonany" | "dostepny" | "wkrotce". Kolejności nie ma - każde wyzwanie można podjąć od razu.
func arena_status(id: String) -> String:
	var p := Data.arena_przeciwnik(id)
	if p.is_empty() or bool(p.get("wkrotce", false)):
		return "wkrotce"
	return "pokonany" if arena_pokonany(id) else "dostepny"

func arena_wygrane(id: String) -> int:
	return maxi(int(state["arena"]["wygrane"].get(id, 0)), 1 if arena_pokonany(id) else 0)

func arena_moze_walczyc(id: String) -> bool:
	return arena_odblokowana() and arena_status(id) in ["dostepny", "pokonany"] and not w_formacji("arena").is_empty()

## Uzupełnia szyk areny: najpierw układ z kampanii, potem pozostali bohaterowie według roli.
func arena_auto() -> void:
	var f: Array = szyk("arena")
	if w_formacji("arena").is_empty():
		for p in Formation.POLA:
			f[p] = str(state["formacja"][p])
	_auto_formacja("arena")
	save()

## Jednostki na arenę: szyk areny, pełne zdrowie (arena nie rani na stałe i nie wysyła do lazaretu).
func arena_druzyna() -> Array:
	var out: Array = []
	var f: Array = szyk("arena")
	for pole in Formation.POLA:
		var id := str(f[pole])
		if id != "" and ma(id):
			out.append(Progression.bohater(id, poziom(id), spec(id), ekwipunek(id), pole))
	var d := dowodca_misji({}, "arena")
	for u in out:
		if u.id == d:
			u.rozkaz = Rozkaz.aktywny(d, u.poziom)
	return out

## Przeciwnik areny jako przygoda z jedną planszą - silnik walki liczy ją jak każdą inną.
func arena_przygoda(id: String) -> Dictionary:
	var p := Data.arena_przeciwnik(id)
	return {
		"nazwa": "Arena: " + str(p.get("nazwa", id)),
		"arena": true,
		"auto_ult": true,
		"ult_ladowanie_start": float(Data.arena.get("ult_ladowanie_start", 0.5)),
		"poziom_grafiki": str(p.get("poziom_grafiki", "piwnice")),
		"muzyka": str(p.get("muzyka", "walka")),
		"skala_hp": float(p.get("skala_hp", 1.0)),
		"skala_obrazen": float(p.get("skala_obrazen", 1.0)),
		"plansze": [{"cel": "pokonaj_wszystkich", "sklad": p.get("sklad", []), "bez_lupu": true,
			"poziom": int(p.get("poziom", 1)), "poziomy": p.get("poziomy", {}), "jednostki": p.get("jednostki", {}),
			"dowodca": str(p.get("dowodca", "")), "rozkaz": str(p.get("rozkaz", "")),
			"opis": "%s. Ultimate bohaterów odpalają się same, wsparcie należy do ciebie." % str(p.get("nazwa", id))}]}

## [korony, klejnoty] za najbliższe zwycięstwo z tą drużyną.
func arena_nagroda(id: String) -> Array:
	var p := Data.arena_przeciwnik(id)
	var pierwszy := not arena_pokonany(id)
	return [roundi(float(p.get("nagroda_korony", 0)) * (1.0 if pierwszy else float(Data.arena.get("powtorka_mnoznik", 0.25)))),
		int(p.get("nagroda_klejnoty", 0)) if pierwszy else 0]

func _arena_licz(id: String, co: String) -> void:
	state["arena"][co][id] = int(state["arena"][co].get(id, 0)) + 1

func arena_porazka(id: String) -> void:
	_arena_licz(id, "walki")
	save()

## Zwycięstwo na arenie: pełna nagroda za pierwszy raz, przy powtórce część koron. Zapisuje rekord czasu.
func arena_wygrana(id: String, czas: float) -> Dictionary:
	var pierwszy := not arena_pokonany(id)
	var n := {"pierwszy_raz": pierwszy, "korony": 0, "klejnoty": 0, "rekord": false}
	var nagroda := arena_nagroda(id)
	n["korony"] = nagroda[0]
	n["klejnoty"] = nagroda[1]
	_arena_licz(id, "walki")
	_arena_licz(id, "wygrane")
	if pierwszy:
		state["arena"]["pokonani"].append(id)
	var rek: Dictionary = state["arena"]["rekordy"]
	if not rek.has(id) or czas < float(rek[id]):
		rek[id] = snappedf(czas, 0.1)
		n["rekord"] = true
	state["korony"] = int(state["korony"]) + int(n["korony"])
	state["klejnoty"] = int(state["klejnoty"]) + int(n["klejnoty"])
	save()
	return n

# ---------------------------------------------------------------- zdrowie i lazaret
func teraz() -> float:
	return czas_testowy if czas_testowy >= 0.0 else Time.get_unix_time_from_system()

## Nalicza regenerację od ostatniego odczytu (działa też po przerwie w grze).
func _odswiez_zdrowie(id: String) -> void:
	if not ma(id):
		return
	var b: Dictionary = state["bohaterowie"][id]
	var t := teraz()
	var hp := float(b.get("hp", 1.0))
	var od := minf(float(b.get("hp_czas", t)), t)
	# cofnięty zegar telefonu: poległy nie może czekać dłużej niż pełny pobyt w lazarecie
	var najdalej := t + float(Data.lazaret().get("czas_poleglego_s", 180))
	if float(b.get("polegly_do", 0.0)) > najdalej:
		b["polegly_do"] = najdalej
	if bool(b.get("polegly", false)):
		if t < float(b.get("polegly_do", 0.0)):
			b["hp"] = 0.0
			return
		b["polegly"] = false
		hp = float(Data.lazaret().get("hp_po_powrocie", 0.3))
		od = float(b.get("polegly_do", t))
	if hp < 1.0:
		hp = minf(1.0, hp + maxf(0.0, t - od) / 60.0 * float(Data.lazaret().get("regeneracja_na_min", 0.1)))
	b["hp"] = hp
	b["hp_czas"] = t

func hp_proc(id: String) -> float:
	_odswiez_zdrowie(id)
	return float(state["bohaterowie"].get(id, {}).get("hp", 1.0))

func polegly(id: String) -> bool:
	_odswiez_zdrowie(id)
	return bool(state["bohaterowie"].get(id, {}).get("polegly", false))

func ranny(id: String) -> bool:
	return not polegly(id) and hp_proc(id) < 0.995

func hp_max(id: String) -> int:
	return roundi(Wfrp.max_hp(zestaw(id)["cechy"]))

func hp_akt(id: String) -> int:
	if polegly(id):
		return 0
	return maxi(1, roundi(float(hp_max(id)) * hp_proc(id)))

## Sekundy do pełnego zdrowia (ranny) albo do powrotu z lazaretu (poległy).
func czas_do_zdrowia(id: String) -> float:
	if polegly(id):
		return maxf(0.0, float(state["bohaterowie"][id].get("polegly_do", 0.0)) - teraz())
	var reg := float(Data.lazaret().get("regeneracja_na_min", 0.1))
	return (1.0 - hp_proc(id)) / maxf(reg, 0.0001) * 60.0

func koszt_leczenia(id: String) -> int:
	if polegly(id):
		return poziom(id) * int(Data.lazaret().get("koszt_postawienia_za_poziom", 10))
	if not ranny(id):
		return 0
	return maxi(1, ceili((1.0 - hp_proc(id)) * float(poziom(id)) * float(Data.lazaret().get("koszt_leczenia_za_poziom", 4))))

func moze_uleczyc(id: String) -> bool:
	return ma(id) and (polegly(id) or ranny(id)) and int(state["korony"]) >= koszt_leczenia(id)

## Natychmiastowe leczenie za korony (rannego do pełna, poległego stawia na nogi).
func ulecz(id: String) -> bool:
	if not moze_uleczyc(id):
		return false
	state["korony"] = int(state["korony"]) - koszt_leczenia(id)
	var b: Dictionary = state["bohaterowie"][id]
	b["polegly"] = false
	b["hp"] = 1.0
	b["hp_czas"] = teraz()
	save()
	return true

## Zapisuje stan drużyny po wyjściu z misji: HP zostaje, kto padł - trafia do lazaretu.
func zapisz_zdrowie(units: Array) -> void:
	var t := teraz()
	for u in units:
		if not ma(u.id):
			continue
		var b: Dictionary = state["bohaterowie"][u.id]
		if not u.alive or u.hp <= 0.0:
			b["polegly"] = true
			b["polegly_do"] = t + float(Data.lazaret().get("czas_poleglego_s", 180))
			b["hp"] = 0.0
		else:
			b["polegly"] = false
			b["hp"] = clampf(u.hp / maxf(u.max_hp, 1.0), 0.01, 1.0)
		b["hp_czas"] = t
	save()

# ---------------------------------------------------------------- osiągnięcia
## Zwraca [postęp, cel] osiągnięcia.
func osiagniecie_postep(o: Dictionary) -> Array:
	var w: Dictionary = o.get("warunek", {})
	var cel := int(w.get("cel", 1))
	var akt := 0
	match str(w.get("typ", "")):
		"prolog":
			akt = 1 if bool(state.get("prolog_ukonczony", false)) else 0
		"przygody":
			for id in state["postep"]:
				if not state["postep"][id].is_empty():
					akt += 1
		"trudnosc":
			for id in state["postep"]:
				if bool(state["postep"][id].get(str(w.get("trudnosc", "")), false)):
					akt += 1
		"bohaterowie":
			akt = state["bohaterowie"].size()
		"poziom":
			for id in state["bohaterowie"]:
				akt = maxi(akt, poziom(id))
		"specjalizacje":
			for id in state["bohaterowie"]:
				if spec(id) != "":
					akt += 1
		"miejsca":
			akt = miejsca()
		"favor":
			akt = roundi(float(state.get("favor", 0.0)) * 100.0)
		"rzadkosc":
			var kol: Array = Data.achievements.get("kolejnosc_rzadkosci", [])
			var prog := kol.find(str(w.get("rzadkosc", "rare")))
			var wszystkie: Array = state["magazyn"].duplicate()
			for id in state["bohaterowie"]:
				wszystkie.append_array(ekwipunek(id).values())
			for it in wszystkie:
				if kol.find(str(Data.item(str(it)).get("rzadkosc", "common"))) >= prog:
					akt += 1
		"pelny_ekwipunek":
			for id in state["bohaterowie"]:
				if ekwipunek(id).size() >= Data.items.get("sloty", []).size():
					akt += 1
	return [mini(akt, cel), cel]

func osiagniecie_zdobyte(o: Dictionary) -> bool:
	var p := osiagniecie_postep(o)
	return int(p[0]) >= int(p[1])

func osiagniecie_odebrane(id: String) -> bool:
	return bool(state.get("osiagniecia", {}).get(id, false))

func odbierz_osiagniecie(id: String) -> bool:
	for o in Data.achievement_list():
		if str(o["id"]) == id:
			if osiagniecie_odebrane(id) or not osiagniecie_zdobyte(o):
				return false
			if not state.has("osiagniecia"):
				state["osiagniecia"] = {}
			state["osiagniecia"][id] = true
			state["klejnoty"] = int(state["klejnoty"]) + int(o.get("nagroda_klejnoty", 0))
			save()
			return true
	return false

func osiagniecia_do_odebrania() -> int:
	var n := 0
	for o in Data.achievement_list():
		if osiagniecie_zdobyte(o) and not osiagniecie_odebrane(str(o["id"])):
			n += 1
	return n

## Najlepszy czas planszy z bossem na Hardcore (pusty słownik, gdy brak).
func rekord(adv_id: String) -> Dictionary:
	var adv := Data.adventure(adv_id)
	var ost: int = adv.get("plansze", []).size()
	for r in state["ranking"]:
		if str(r.get("przygoda", "")) == str(adv.get("nazwa", adv_id)) and int(r.get("plansza", 0)) == ost:
			return r
	return {}

# ---------------------------------------------------------------- przygody
func ukonczona(adv_id: String, trudnosc: String = "") -> bool:
	var p: Dictionary = state["postep"].get(adv_id, {})
	if trudnosc == "":
		return not p.is_empty()
	return bool(p.get(trudnosc, false))

func dostepna(adv_id: String, trudnosc: String) -> bool:
	var adv := Data.adventure(adv_id)
	var wym := str(adv.get("wymaga", ""))
	if wym != "" and not ukonczona(wym):
		return false
	var kol: Array = Data.adventures.get("kolejnosc_trudnosci", ["normal"])
	var i := kol.find(trudnosc)
	return i <= 0 or ukonczona(adv_id, str(kol[i - 1]))

func dodaj_korony(ile: float) -> void:
	state["korony"] = int(state["korony"]) + roundi(ile)

func ukoncz_prolog() -> void:
	state["prolog_ukonczony"] = true
	for id in Data.hero_ids():
		if str(Data.hero(id).get("odblokowanie", {}).get("typ", "")) == "prolog":
			_odblokuj(id)
	_odblokuj_koszary()
	_auto_formacja()
	save()

## Bohaterowie czekający w Koszarach (typ "koszary") dołączają za darmo, gdy gracz do nich dotrze po prologu.
## Docelowo część z nich (np. Zygfryd) będzie odblokowywana w misji fabularnej.
func _odblokuj_koszary() -> void:
	if not bool(state.get("prolog_ukonczony", false)):
		return
	for id in Data.hero_ids():
		if str(Data.hero(id).get("odblokowanie", {}).get("typ", "")) == "koszary":
			_odblokuj(id)

## Nagrody za ukończenie przygody. Zwraca opis nagród do pokazania graczowi.
## premia_koron = Rozkaz żyjącego dowódcy (Combat.premia_koron): powiększa też nagrodę za misję.
func ukoncz_przygode(adv_id: String, trudnosc: String, rng: RandomNumberGenerator, mnoznik_klejnotow: float = 1.0, premia_koron: float = 0.0) -> Dictionary:
	var adv := Data.adventure(adv_id)
	var d := Data.difficulty(trudnosc)
	var pierwszy := not ukonczona(adv_id, trudnosc)
	var nagroda := {"korony": 0, "klejnoty": 0, "przedmiot": "", "favor": 0.0, "pierwszy_raz": pierwszy}
	nagroda["korony"] = roundi(float(adv.get("nagroda_korony", 0)) * float(d.get("zloto", 1.0)) * (1.0 if pierwszy else 0.25) * (1.0 + premia_koron))
	nagroda["klejnoty"] = roundi(float(d.get("klejnoty_za_bossa", 0)) * mnoznik_klejnotow)
	var eko: Dictionary = Data.balance.get("ekonomia", {})
	if rng.randf() <= float(eko.get("szansa_przedmiotu_boss", 1.0)):
		nagroda["przedmiot"] = losuj_przedmiot(rng)
		if nagroda["przedmiot"] != "":
			state["magazyn"].append(nagroda["przedmiot"])
	if pierwszy:
		nagroda["favor"] = float(eko.get("favor_za_przygode", 0.05))
		state["favor"] = float(state["favor"]) + float(nagroda["favor"])
	if not state["postep"].has(adv_id):
		state["postep"][adv_id] = {}
	state["postep"][adv_id][trudnosc] = true
	state["korony"] = int(state["korony"]) + int(nagroda["korony"])
	state["klejnoty"] = int(state["klejnoty"]) + int(nagroda["klejnoty"])
	_auto_formacja()
	save()
	return nagroda

func zapisz_ranking(adv_id: String, trudnosc: String, plansza: int, czas: float, sklad: Array) -> void:
	if not bool(Data.difficulty(trudnosc).get("ranking", false)):
		return
	state["ranking"].append({"przygoda": str(Data.adventure(adv_id).get("nazwa", adv_id)), "trudnosc": trudnosc,
		"plansza": plansza, "czas": snappedf(czas, 0.1), "sklad": sklad})
	state["ranking"].sort_custom(func(a, b): return float(a["czas"]) < float(b["czas"]))
	# limit osobno na każdą planszę: krótkie pierwsze plansze nie wypychają rekordów z bossem
	var ile := {}
	state["ranking"] = state["ranking"].filter(func(r):
		var klucz := "%s|%d" % [str(r.get("przygoda", "")), int(r.get("plansza", 0))]
		ile[klucz] = int(ile.get(klucz, 0)) + 1
		return ile[klucz] <= RANKING_NA_PLANSZE)

# ---------------------------------------------------------------- Wsparcie Taktyczne
## Umiejętność gracza wybrana na najbliższą misję (zapamiętana z poprzedniej).
func wsparcie() -> String:
	return str(state["wsparcie"]["wybrane"])

func wybierz_wsparcie(id: String) -> bool:
	if not Data.wsparcie_ids().has(id):
		return false
	if wsparcie() != id:
		state["wsparcie"]["wybrane"] = id
		save()
	return true

## Początek misji: wsparcie obowiązuje do jej końca. Zapisujemy je razem z misją.
func rozpocznij_misje(adv_id: String, trudnosc: String, umiejetnosc: String, dowodca_id: String = "") -> void:
	state["wsparcie"]["misja"] = {"przygoda": adv_id, "trudnosc": trudnosc, "umiejetnosc": umiejetnosc}
	state["dowodca"]["misja"] = {"id": dowodca_id, "polegl": false}
	save()

func zakoncz_misje() -> void:
	state["wsparcie"]["misja"] = {}
	state["dowodca"]["misja"] = {}

## Wyjście w trakcie misji rozlicza ją jak rozegraną: inaczej jednorazowy eliksir działałby bez końca.
func opusc_misje(heroes: Array, rng: RandomNumberGenerator = null) -> void:
	zakoncz_misje()
	zapisz_zdrowie(heroes)
	zuzyj_eliksiry()
	sklep_nowa_dostawa(rng)      # zapisuje grę już bez wypitych eliksirów

## Czas odnowienia trzymamy jako godzinę gotowości, więc wczytanie gry ani wyjście i nowa misja go nie zerują.
func wsparcie_uzyte(za_ile: float) -> void:
	state["wsparcie"]["gotowe_o"] = teraz() + za_ile

## Ile odnowienia zostało po poprzedniej misji (najwyżej pełne odnowienie - cofnięty zegar nie blokuje gracza).
func wsparcie_pozostalo(odnowienie: float) -> float:
	return clampf(float(state["wsparcie"]["gotowe_o"]) - teraz(), 0.0, odnowienie)

func _napraw_wsparcie() -> void:
	var w: Dictionary = state["wsparcie"]
	if not Data.wsparcie_ids().has(str(w.get("wybrane", ""))):
		w["wybrane"] = str(Data.wsparcie.get("domyslne", "piorun"))
	if not w.get("misja") is Dictionary:
		w["misja"] = {}
	var g = w.get("gotowe_o", 0.0)
	w["gotowe_o"] = float(g) if (g is float or g is int) else 0.0

# ---------------------------------------------------------------- dowódca drużyny
## Zapamiętany dowódca: id bohatera albo "" (Bez dowódcy). Sama obecność uprawnionego w szyku nic nie włącza.
## klucz jak w szyku: "formacja" (misje) albo "arena" (osobny wybór, bo osobna drużyna).
func dowodca(klucz: String = "formacja") -> String:
	return str(state["arena"]["dowodca"] if klucz == "arena" else state["dowodca"]["wybrany"])

func _ustaw_dowodce(id: String, klucz: String) -> void:
	if klucz == "arena":
		state["arena"]["dowodca"] = id
	else:
		state["dowodca"]["wybrany"] = id
	save()

## Dlaczego bohater nie może teraz dowodzić w tej przygodzie. Pusty tekst = może.
func dowodca_powod(id: String, adv: Dictionary = {}, klucz: String = "formacja") -> String:
	if not Rozkaz.uprawniony(id):
		return "Nie ma prawa do dowodzenia."
	if not ma(id):
		return "Nie został jeszcze zwerbowany."
	if not adv.get("druzyna_wymuszona", []).is_empty():        # skład narzuca przygoda (prolog)
		return "Niedostępny w tej misji."
	if klucz != "arena" and polegly(id):        # na arenę każdy wychodzi zdrowy
		return "Poległ."
	if pole_bohatera(id, klucz) == -1:
		return "Nie znajduje się w szyku."
	return ""

func wybierz_dowodce(id: String, klucz: String = "formacja") -> bool:
	if id != "" and dowodca_powod(id, {}, klucz) != "":
		return false
	if dowodca(klucz) != id:
		_ustaw_dowodce(id, klucz)
	return true

## Kto poprowadzi tę przygodę: zapamiętany dowódca, o ile może; inaczej nikt.
func dowodca_misji(adv: Dictionary = {}, klucz: String = "formacja") -> String:
	var id := dowodca(klucz)
	return id if id != "" and dowodca_powod(id, adv, klucz) == "" else ""

## Porządek przed misją: niedostępny dowódca ustępuje opcji „Bez dowódcy”. Zwraca wiadomość dla gracza ("" = bez zmian).
func sprawdz_dowodce(adv: Dictionary = {}, klucz: String = "formacja") -> String:
	var id := dowodca(klucz)
	if id == "":
		return ""
	var powod := dowodca_powod(id, adv, klucz)
	if powod == "":
		return ""
	_ustaw_dowodce("", klucz)
	return "%s: %s Ustawiono „Bez dowódcy”." % [str(Data.hero(id).get("imie", id)), powod.left(1).to_lower() + powod.substr(1)]

## Dowódca padł w trakcie misji - zapisane razem z misją, następcy nie ma.
func dowodca_polegl(polegl: bool = true) -> void:
	var m: Dictionary = state["dowodca"]["misja"]
	if str(m.get("id", "")) != "" and bool(m.get("polegl", false)) != polegl:
		m["polegl"] = polegl
		save()

func _napraw_dowodce() -> void:
	var d: Dictionary = state["dowodca"]
	if not d.get("wybrany") is String or (d["wybrany"] != "" and not Rozkaz.uprawniony(d["wybrany"])):
		d["wybrany"] = ""
	if not d.get("misja") is Dictionary:
		d["misja"] = {}
