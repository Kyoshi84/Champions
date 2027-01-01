extends GutTest
## Generator przedmiotów kramu: ikony, nazwy, cechy, rotacja dostaw, eliksiry jednorazowe, sprzątanie i legendarne.

var _stara_sciezka: String

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_zapis_generator.json"
	Save.delete_save()
	Game.new_game(false)
	Game.ukoncz_prolog()

func after_each():
	Save.delete_save()
	Save.save_path = _stara_sciezka

func test_kazda_ikona_generatora_istnieje_i_bez_krzyza():
	var g: Dictionary = Data.items["generator"]
	var ile := 0
	for t in g["typy"]:
		for w in g["typy"][t]["ikony"]:
			var p := GeneratorPrzedmiotow.plik(w)
			assert_true(ResourceLoader.exists(GeneratorPrzedmiotow.sciezka_ikony(p)), "ikona %s istnieje" % p)
			assert_false("krzyz" in p, "żadnych ikon z krzyżem")
			ile += 1
	assert_gt(ile, 80, "duży wybór ikon")

func test_kazdy_typ_generuje_poprawny_przedmiot():
	var rng := RandomNumberGenerator.new()
	for t in Data.items["generator"]["typy"]:
		for proba in 20:
			rng.seed = proba
			var it := GeneratorPrzedmiotow.generuj(rng, str(t), "x")
			assert_true(Data.items["sloty"].has(it["slot"]), "%s: znany slot" % t)
			assert_ne(str(it["nazwa"]), "", "%s: ma nazwę" % t)
			assert_gt(int(it["cena"]), 0, "%s: ma cenę" % t)
			assert_true(ResourceLoader.exists(str(it["ikona"])), "%s: ikona %s" % [t, it["ikona"]])
			assert_ne(str(it["rzadkosc"]), "legendary", "generator nie robi legendarnych")
			var suma := 0
			for c in it["cechy"]:
				if c in KW.CECHY:
					suma += int(it["cechy"][c])
			assert_between(suma, 2, 8, "%s: proste bonusy (%d)" % [t, suma])

func test_motyw_ikony_daje_patrona_w_nazwie():
	var rng := RandomNumberGenerator.new()
	var widziane := {}
	for proba in 60:
		rng.seed = proba
		var it := GeneratorPrzedmiotow.generuj(rng, "pieczec", "x")
		var m := GeneratorPrzedmiotow.motyw(str(it["plik_ikony"]))
		if m == "":
			continue      # ikona bez motywu (np. pieczęć z kuflem) nie ma patrona
		var imie := str(Data.items["generator"]["patroni"][m]["imie"])
		assert_true(str(it["nazwa"]).ends_with(imie), "%s kończy się na %s" % [it["nazwa"], imie])
		widziane[m] = true
	assert_eq(widziane.size(), 4, "wszyscy patroni się pojawiają")

func test_bron_dla_rodzaju_ataku():
	assert_false(GeneratorPrzedmiotow.tylko("miecz").has("modraszka"), "łuczniczka nie dostaje miecza")
	assert_true(GeneratorPrzedmiotow.tylko("kusza").has("modraszka"))
	assert_true(GeneratorPrzedmiotow.typy_slotu("bron", ["ursa"]).has("kostur"), "magini dostaje kostury z generatora")
	assert_false(GeneratorPrzedmiotow.typy_slotu("bron", ["ursa"]).has("miecz"))

func test_dostawa_z_generatora_i_rotacja_ikon():
	var o1: Array = Game.sklep_oferta().duplicate()
	assert_eq(o1.size(), 3 + int(Data.items["sklep"]["dodatkowe"]))
	var ikony1 := {}
	for id in o1:
		assert_false(Data.item(str(id)).is_empty(), "przedmiot %s da się odczytać" % id)
		ikony1[str(Data.item(str(id)).get("plik_ikony", ""))] = true
	Game.sklep_nowa_dostawa()
	var o2: Array = Game.sklep_oferta()
	for id in o2:
		assert_false(o1.has(id), "nowa dostawa - nowe przedmioty")
		var p := str(Data.item(str(id)).get("plik_ikony", ""))
		if p != "":
			assert_false(ikony1.has(p), "ikona %s nie wraca od razu" % p)

func test_kupiony_przezywa_dostawy_reszta_sprzatnieta():
	Game.state["korony"] = 5000
	var o1: Array = Game.sklep_oferta().duplicate()
	var kupiony := str(o1[0])
	assert_true(Game.kup_przedmiot(kupiony))
	for i in 5:
		Game.sklep_nowa_dostawa()
	assert_false(Data.item(kupiony).is_empty(), "kupiony przedmiot zostaje")
	for id in o1.slice(1):
		if str(id).begins_with("gen_"):
			assert_false(Game.state["generowane"].has(id), "niekupiony %s sprzątnięty" % id)
	assert_lte(Game.state["generowane"].size(), 6, "zapis nie puchnie")

func test_eliksir_znika_po_misji():
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var it := GeneratorPrzedmiotow.generuj(rng, "eliksir", "gen_test_eliksir")
	Game.state["generowane"]["gen_test_eliksir"] = it
	var h := str(Game.state["formacja"].filter(func(x): return str(x) != "")[0])
	Game.state["magazyn"].append("gen_test_eliksir")
	assert_true(Game.zaloz(h, "gen_test_eliksir"))
	assert_eq(str(Game.ekwipunek(h).get("eliksir", "")), "gen_test_eliksir")
	var wypite := Game.zuzyj_eliksiry()
	assert_eq(wypite.size(), 1)
	assert_false(Game.ekwipunek(h).has("eliksir"), "po misji flaszka pusta")

func test_zapis_i_odczyt_zachowuje_wygenerowane():
	Game.state["korony"] = 5000
	var id := str(Game.sklep_oferta()[0])
	Game.kup_przedmiot(id)
	var nazwa := str(Data.item(id)["nazwa"])
	Game.save()
	Game.new_game(false)
	assert_true(Data.item(id).is_empty() or not Game.state["magazyn"].has(id))
	assert_true(Game.load_game())
	assert_eq(str(Data.item(id).get("nazwa", "")), nazwa, "po wczytaniu przedmiot ten sam")

func test_legendarny_za_zadanie():
	Data.items["legendarne"]["przedmioty"]["test_legenda"] = {"nazwa": "Testowa legenda", "slot": "amulet", "rzadkosc": "legendary", "cechy": {"SW": 10}, "zadanie": "test"}
	assert_eq(str(Data.item("test_legenda")["nazwa"]), "Testowa legenda")
	assert_true(Game.daj_legendarny("test_legenda"))
	assert_false(Game.daj_legendarny("test_legenda"), "tylko raz")
	assert_true(Game.state["magazyn"].has("test_legenda"))
	Data.items["legendarne"]["przedmioty"].erase("test_legenda")

func test_stale_przedmioty_maja_ikony():
	var bez: Array = []
	for id in Data.items["przedmioty"]:
		var p := str(Data.items["przedmioty"][id].get("ikona", ""))
		if p == "":
			bez.append(id)
		else:
			assert_true(ResourceLoader.exists(p), "ikona %s" % p)
	assert_lte(bez.size(), 6, "bez grafiki tylko czekające na nowe ikony: %s" % str(bez))
