extends GutTest
## Dowódca drużyny, oddziały, Rozkazy i Porucznik Mortimer. Numery w nazwach = kryteria akceptacji ze specyfikacji (rozdział 12).

const GWARDIA := ["ivo", "mortimer", "pia", "ignacy", "thomas", "slavko", "borubar"]
const CECH := ["ciern", "modraszka", "artur"]

var _stara_sciezka: String
var main: Node
var k: BarracksScene

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_zapis_dowodca.json"
	Game.new_game(false)
	Game.ukoncz_prolog()
	Game.state["korony"] = 100000
	Game.state["postep"]["piwnice_carroburga"] = {"normal": true}
	Game.state["pola"] = range(10)

func after_each():
	Save.delete_save()
	Save.save_path = _stara_sciezka

func _szyk(ids: Array, poziomy: Dictionary = {}) -> void:
	for id in ids:
		if not Game.ma(id):
			Game._odblokuj(id)
		Game.state["bohaterowie"][id]["poziom"] = int(poziomy.get(id, 1))
	for i in 10:
		Game.state["formacja"][i] = ids[i] if i < ids.size() else ""

func _walka(dowodca: String, ids: Array, poziomy: Dictionary = {}, plansza: int = 0) -> Combat:
	_szyk(ids, poziomy)
	assert_true(Game.wybierz_dowodce(dowodca), "wybór: " + dowodca)
	var adv := Data.adventure("piwnice_carroburga")
	var c := Combat.new()
	c.setup(Game.druzyna(adv), adv, plansza, Data.difficulty("normal"), 7)
	return c

func _b(c: Combat, id: String) -> CUnit:
	for h in c.heroes:
		if h.id == id:
			return h
	return null

func _rozkaz(u: CUnit) -> Array:
	return u.aury_zrodla.filter(func(z): return str(z.get("rodzaj", "")) == "rozkaz")

# ---------------------------------------------------------------- oddziały
func test_01_oddzialy_i_borubar_w_gwardii():
	for id in Data.hero_ids():
		var o := "szkarlatna_gwardia" if id in GWARDIA else ("smoczy_cech" if id in CECH else "")
		assert_eq(Rozkaz.oddzial_bohatera(id), o, id)
		if o != "":
			assert_ne(str(Data.hero(id).get("funkcja", "")), "", id + ": stopień lub funkcja")
			assert_true(ResourceLoader.exists(str(Rozkaz.oddzial(o)["herb"])), "herb istnieje")
	var c := _walka("ivo", ["ivo", "borubar", "zygfryd"])
	assert_almost_eq(float(_b(c, "borubar").aury.get("obrazenia", 0.0)), 0.12, 0.001, "Borubar dostaje pełną premię Gwardii")
	assert_almost_eq(float(_b(c, "borubar").aury.get("redukcja", 0.0)), 0.08, 0.001)

func test_02_tylko_trzej_dowodcy():
	assert_eq(Rozkaz.dowodcy(), ["ivo", "mortimer", "ciern"])
	_szyk(["zygfryd", "pia", "borubar", "ivo"], {"zygfryd": 20, "pia": 20, "borubar": 20})
	for id in Data.hero_ids():
		if not id in ["ivo", "mortimer", "ciern"]:
			assert_false(Rozkaz.uprawniony(id), id)
			assert_false(Game.wybierz_dowodce(id), id + " nie może dowodzić")
			assert_true(Rozkaz.aktywny(id, 20).is_empty())
	assert_eq(Game.dowodca(), "")

func test_03_04_05_bez_dowodcy_nie_ma_rozkazu_ale_aury_dzialaja():
	var c := _walka("", ["ivo", "mortimer", "ciern", "zygfryd", "pia"], {"mortimer": 8, "ciern": 8})
	assert_eq(Game.dowodca_misji(), "", "obecność trzech dowódców w szyku niczego nie włącza")
	for h in c.heroes:
		assert_true(_rozkaz(h).is_empty(), h.id + " bez Rozkazu")
	assert_almost_eq(float(_b(c, "pia").aury["redukcja"]), 0.08, 0.001, "Porucznikowski szereg działa bez dowodzenia")
	assert_eq(c.premia_koron(), 0.0)
	var i := 0
	while c.result == "" and i < 6000:
		c.step(0.1)
		i += 1
	assert_ne(c.result, "", "misja bez dowódcy normalnie się toczy")

func test_06_jeden_rozkaz_naraz():
	var c := _walka("ivo", ["ivo", "mortimer", "pia"])
	var m := _b(c, "mortimer")
	m.rozkaz = Rozkaz.aktywny("mortimer", 15)          # nawet uszkodzone dane nie włączą drugiego
	Formation.przelicz_aury(c.heroes)
	assert_eq(_rozkaz(_b(c, "pia")).size(), 1)
	assert_almost_eq(float(_b(c, "pia").aury["obrazenia"]), 0.12, 0.001)
	assert_eq(c.heroes.filter(func(h): return not h.rozkaz.is_empty()).size(), 2)
	assert_eq(Rozkaz.dowodzacy(c.heroes).id, "ivo")

func test_07_grupy_odbiorcow():
	var c := _walka("ivo", ["ivo", "pia", "ciern", "zygfryd"])
	assert_almost_eq(float(_b(c, "ivo").aury["obrazenia"]), 0.12, 0.001, "dowódca obejmuje też siebie")
	assert_almost_eq(float(_b(c, "ciern").aury["obrazenia"]), 0.05, 0.001, "pozostali dostają słabszą premię")
	assert_eq(float(_b(c, "ciern").aury["redukcja"]), 0.0)
	c = _walka("ciern", ["ivo", "pia", "ciern", "modraszka", "artur"])
	assert_almost_eq(float(_b(c, "modraszka").aury["obrazenia"]), 0.12, 0.001)
	assert_almost_eq(float(_b(c, "artur").aury["szybkosc"]), 0.05, 0.001)
	assert_true(_rozkaz(_b(c, "pia")).is_empty(), "Znak Smoczego Cechu nic nie daje reszcie")
	c = _walka("mortimer", ["ivo", "mortimer", "ciern"])
	assert_almost_eq(float(_b(c, "ivo").aury["redukcja"]), 0.10, 0.001)
	assert_almost_eq(float(_b(c, "ivo").aury["obrazenia"]), 0.06, 0.001)
	assert_true(_rozkaz(_b(c, "ciern")).is_empty())

func test_08_stopnie_z_tabel():
	var t := {"ivo": [[.12, .08, 0.0, .05, 0.0], [.16, .11, 0.0, .07, 0.0], [.20, .15, .10, .10, 0.0]],
		"mortimer": [[.06, .10, 0.0, 0.0, .10], [.08, .14, 0.0, 0.0, .15], [.10, .18, 0.0, 0.0, .20]],
		"ciern": [[.12, 0.0, .05, 0.0, 0.0], [.15, 0.0, .08, 0.0, 0.0], [.18, 0.0, .10, 0.0, 0.0]]}
	for id in t:
		var poz := [[1, 0], [7, 0], [8, 1], [14, 1], [15, 2], [20, 2]]
		for p in poz:
			var r := Rozkaz.aktywny(id, p[0])
			assert_eq(int(r["stopien"]), p[1], "%s poz. %d" % [id, p[0]])
			var w := {"oddzial": {}, "pozostali": {}, "misja": {}}
			for x in r["premie"]:
				w[x["grupa"]] = x["efekty"]
			var ocz: Array = t[id][p[1]]
			assert_almost_eq(float(w["oddzial"].get("obrazenia", 0)), ocz[0], 0.0001)
			assert_almost_eq(float(w["oddzial"].get("redukcja", 0)), ocz[1], 0.0001)
			assert_almost_eq(float(w["oddzial"].get("szybkosc", 0)), ocz[2], 0.0001)
			assert_almost_eq(float(w["pozostali"].get("obrazenia", 0)), ocz[3], 0.0001)
			assert_almost_eq(Rozkaz.korony_z(r), ocz[4], 0.0001)

func test_cp_nie_zmienia_rozkazu_i_limit_redukcji():
	var c := _walka("mortimer", ["mortimer", "pia"])
	_b(c, "mortimer").cechy["CP"] = 90.0
	Formation.przelicz_aury(c.heroes)
	assert_almost_eq(float(_b(c, "pia").aury["redukcja"]), 0.10, 0.001)
	_b(c, "pia").skills = [{"typ": "aura", "nazwa": "x", "zasieg": "druzyna", "efekty": {"redukcja": 0.7}}]
	Formation.przelicz_aury(c.heroes)
	assert_almost_eq(float(_b(c, "mortimer").aury["redukcja"]), 0.75, 0.001, "limit 75% obejmuje też Rozkaz")

func test_rodzaje_aur_sa_rozroznione():
	assert_eq(Formation.rodzaj_aury("ja"), "ja")
	assert_eq(Formation.rodzaj_aury("druzyna"), "druzyna")
	assert_eq(Formation.rodzaj_aury("sasiednie_skos"), "pozycja")
	assert_eq(Formation.rodzaj_aury("rozkaz"), "rozkaz")

# ---------------------------------------------------------------- śmierć dowódcy
func test_09_10_smierc_dowodcy():
	var c := _walka("ivo", ["ivo", "mortimer", "ciern", "pia"])
	c.events.clear()
	c._zadaj(_b(c, "ivo"), 99999.0, "wrecz")
	assert_eq(c.events.filter(func(e): return e["typ"] == "rozkaz_koniec").size(), 1)
	for h in c.heroes:
		assert_true(_rozkaz(h).is_empty(), h.id + ": Rozkaz zgasł od razu")
	assert_eq(float(_b(c, "pia").aury.get("obrazenia", 0.0)), 0.0, "bez dodatkowej kary")
	assert_null(Rozkaz.dowodzacy(c.heroes), "nikt nie przejmuje dowodzenia")
	var dalej := Combat.new()
	dalej.setup(c.heroes, Data.adventure("piwnice_carroburga"), 1, Data.difficulty("normal"), 8)
	assert_true(_rozkaz(_b(dalej, "pia")).is_empty(), "na następnej planszy też nie wraca")
	assert_eq(Game.dowodca(), "ivo", "gra pamięta wybór")

func test_korony_mortimera_raz_na_druzyne_i_do_smierci():
	var c := _walka("mortimer", ["mortimer", "ivo", "pia", "ignacy", "thomas"])
	assert_almost_eq(c.mnoznik_zlota, 1.10, 0.0001, "pięciu Gwardzistów, jedna premia")
	c.zloto = 50.0
	c._zadaj(_b(c, "mortimer"), 99999.0, "wrecz")
	assert_almost_eq(c.mnoznik_zlota, 1.0, 0.0001)
	assert_eq(c.zloto, 50.0, "zebrane korony zostają")
	assert_eq(c.premia_koron(), 0.0, "nagroda za misję też już bez premii")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var bez := int(Game.ukoncz_przygode("piwnice_carroburga", "hard", rng)["korony"])
	Game.state["postep"]["piwnice_carroburga"].erase("hard")
	var z := int(Game.ukoncz_przygode("piwnice_carroburga", "hard", rng, 1.0, 0.10)["korony"])
	assert_eq(z, roundi(bez * 1.1))

# ---------------------------------------------------------------- wybór i zapis
func test_powody_niedostepnosci():
	_szyk(["ivo", "pia"])
	assert_eq(Game.dowodca_powod("mortimer"), "Nie został jeszcze zwerbowany.")
	Game._odblokuj("ciern")
	assert_eq(Game.dowodca_powod("ciern"), "Nie znajduje się w szyku.")
	assert_eq(Game.dowodca_powod("ivo"), "")
	assert_eq(Game.dowodca_powod("ivo", Data.adventure("prolog_wies")), "Niedostępny w tej misji.")
	Game.czas_testowy = 1000.0
	Game.state["bohaterowie"]["ivo"].merge({"polegly": true, "polegly_do": 1100.0, "hp": 0.0}, true)
	assert_eq(Game.dowodca_powod("ivo"), "Poległ.")
	Game.czas_testowy = -1.0

func test_niedostepny_dowodca_ustepuje_opcji_bez_dowodcy():
	_szyk(["ivo", "ciern", "pia"])
	Game.wybierz_dowodce("ciern")
	assert_eq(Game.sprawdz_dowodce(), "", "dostępny - bez zmian")
	Game.zdejmij("ciern")
	assert_eq(Game.dowodca_misji(), "", "nie dowodzi, a Kapitan nie wchodzi za niego sam")
	assert_string_contains(Game.sprawdz_dowodce(), "Ustawiono „Bez dowódcy”")
	assert_eq(Game.dowodca(), "")

func test_15_premie_bez_dubli_na_kolejnych_planszach_i_po_wczytaniu():
	var c := _walka("ivo", ["ivo", "pia", "zygfryd"])
	var heroes := c.heroes
	var adv := Data.adventure("piwnice_carroburga")
	for i in [1, 2, 3, 4]:
		c = Combat.new()
		c.setup(heroes, adv, i, Data.difficulty("normal"), 7 + i)
	assert_almost_eq(float(_b(c, "pia").aury["obrazenia"]), 0.12, 0.001)
	assert_eq(_rozkaz(_b(c, "pia")).size(), 1)
	Game.rozpocznij_misje("piwnice_carroburga", "normal", "piorun", Game.dowodca_misji(adv))
	Game.dowodca_polegl()
	assert_true(Game.load_game())
	assert_eq(Game.dowodca(), "ivo", "wybór zapisany")
	assert_eq(Game.state["dowodca"]["misja"], {"id": "ivo", "polegl": true}, "śmierć dowódcy zapisana")
	c = Combat.new()
	c.setup(Game.druzyna(adv), adv, 0, Data.difficulty("normal"), 7)
	assert_almost_eq(float(_b(c, "pia").aury["obrazenia"]), 0.12, 0.001, "po wczytaniu ta sama premia, nie podwójna")
	Game.zakoncz_misje()
	assert_eq(Game.state["dowodca"]["misja"], {})

func test_17_stary_i_uszkodzony_zapis():
	_szyk(["ivo", "borubar", "pia"])
	Game.save()
	var d := Save.read()
	d.erase("dowodca")
	Save.write(d)
	assert_true(Game.load_game())
	assert_eq(Game.dowodca(), "", "stary zapis: Bez dowódcy")
	assert_eq(Game.druzyna(Data.adventure("piwnice_carroburga"))[1].oddzial, "szkarlatna_gwardia", "przynależność z danych, nie z zapisu")
	for zly in [{"wybrany": "zygfryd"}, {"wybrany": 5, "misja": []}, {"wybrany": "nie_ma_takiego"}, "tekst"]:
		d["dowodca"] = zly
		Save.write(d)
		assert_true(Game.load_game())
		assert_eq(Game.dowodca(), "")
		assert_eq(Game.state["dowodca"]["misja"], {})

func test_wybor_z_misji_nie_dziala_na_arenie_ani_w_prologu():
	_szyk(["ivo", "pia"])
	Game.wybierz_dowodce("ivo")
	Game.arena_auto()
	for u in Game.arena_druzyna() + Game.druzyna(Data.adventure("prolog_wies")):
		assert_true(u.rozkaz.is_empty(), u.id)

# ---------------------------------------------------------------- Mortimer
func test_11_mortimer_statystyki_i_umiejetnosci():
	var m := Data.hero("mortimer")
	var p: Dictionary = m["profil"]
	var ivo: Dictionary = Data.hero("ivo")["profil"]
	var tho: Dictionary = Data.hero("thomas")["profil"]
	assert_eq(int(p["CP"]), 40)
	assert_between(int(p["WW"]), int(tho["WW"]), int(ivo["WW"]))
	assert_between(int(p["K"]), int(tho["K"]), int(ivo["K"]))
	assert_lt(int(p["Odp"]), int(tho["Odp"]))
	assert_gt(int(p["Ogd"]), int(ivo["Ogd"]))
	assert_lt(int(p["US"]), int(tho["US"]))
	var u := Progression.bohater("mortimer", 8, "", m["ekwipunek"], 2)
	assert_almost_eq(float(u.skills_of("atak_mnoznik")[0]["mnoznik"]), 1.25, 0.001)
	assert_eq(int(u.skills_of("co_n_atak")[0]["n"]), 5)
	assert_almost_eq(float(u.skills_of("co_n_atak")[0]["mnoznik"]), 2.6, 0.001)
	assert_eq(str(u.skills_of("aura")[0]["zasieg"]), "rzad_przedni")
	assert_eq(str(u.ult["nazwa"]), "Wszystko na jedną kartę")
	for g in m["specjalizacja"]["galezie"]:
		var a := Progression.zbuduj(m, 12, g["id"], {})
		assert_ne(str(a["umiejetnosci"]) + str(a["cechy"]), str(Progression.zbuduj(m, 12, "", {})["umiejetnosci"]) + str(Progression.zbuduj(m, 12, "", {})["cechy"]), g["id"])

func test_ultimate_mortimera_trafia_kazdego_i_wzmacnia_druzyne():
	var c := _walka("", ["mortimer", "pia"], {"mortimer": 6})
	for i in 60:
		c.step(0.1)
	var przed := {}
	for e in c.enemies:
		e.x = 900.0
		e.max_hp = 1000.0
		e.hp = 1000.0
		przed[e.uid] = e.hp
	assert_gt(przed.size(), 1)
	var m := _b(c, "mortimer")
	m.ult_cd = 0.0
	assert_true(c.uzyj_ult(m))
	for e in c.enemies:
		assert_lt(e.hp, przed[e.uid], "każdy wróg oberwał")
	for h in c.heroes:
		assert_almost_eq(h.status("wzmocnienie"), 0.20, 0.001)

func test_animacje_mortimera():
	var kl := Art.animacje("res://assets/characters/mortimer", "east")
	var czasy: Dictionary = Art.sprite_meta("res://assets/characters/mortimer")["czasy"]
	for a in ["idle", "walk", "attack", "attack_heavy", "ultimate", "hurt", "death"]:
		assert_true(kl.has(a), a)
		assert_gt(kl.get(a, []).size(), 1, a + ": prawdziwe klatki")
		assert_eq(kl.get(a, []).size(), czasy[a].size(), a + ": czas każdej klatki")
	for s in Data.hero("mortimer")["umiejetnosci"]:
		if s.has("animacja"):
			assert_true(kl.has(s["animacja"]))

func test_12_werbunek_mortimera():
	assert_has(KTawerna.do_wynajecia(), "mortimer")
	Game.state["postep"].erase("piwnice_carroburga")
	assert_false(Game.moze_kupic("mortimer"), "najpierw Piwnice Carroburga")
	assert_string_contains(KTawerna.warunek("mortimer"), "Piwnice Carroburga")
	Game.state["postep"]["piwnice_carroburga"] = {"normal": true}
	Game.state["korony"] = 260
	assert_true(Game.kup("mortimer"), "bez żadnej partii kości")
	assert_eq(int(Game.state["korony"]), 0)
	assert_eq(int(Game.state["kosci"].get("partie", 0)), 0)
	assert_eq(Game.poziom("mortimer"), 1)

# ---------------------------------------------------------------- ekrany
func _ekran() -> void:
	main = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	await wait_seconds(0.05)
	main.go("koszary")
	k = main.current
	await wait_seconds(0.05)

func test_ekran_misji_i_wybor_dowodcy():
	_szyk(["ivo", "ciern", "borubar", "zygfryd"], {"ivo": 8})
	await _ekran()
	k.idz("misja", {"id": "piwnice_carroburga"})
	await wait_seconds(0.1)
	assert_not_null(k.find_child("bez_dowodcy", true, false), "pusty sztandar i komunikat")
	assert_false(k.znajdz("btn_start").disabled, "brak dowódcy nie blokuje misji")
	k.znajdz("btn_dowodca").pressed.emit()
	await wait_seconds(0.1)
	assert_eq(k.ekran(), "dowodca")
	for n in ["dowodca_brak", "dowodca_ivo", "dowodca_mortimer", "dowodca_ciern"]:
		assert_not_null(k.znajdz(n), n)
	k.znajdz("dowodca_mortimer").pressed.emit()
	await wait_seconds(0.05)
	assert_eq(k.ekran(), "dowodca", "niezwerbowanego nie da się wybrać")
	assert_eq((k.find_child("powod_mortimer", true, false) as Label).text, "Nie został jeszcze zwerbowany.")
	k.znajdz("dowodca_ivo").pressed.emit()
	await wait_seconds(0.1)
	assert_eq(k.ekran(), "misja")
	assert_eq(Game.dowodca(), "ivo")
	assert_eq((k.find_child("ilu_objetych", true, false) as Label).text, "Korzysta: 2 z Gwardii, pozostali: 2")
	assert_true(k.get_viewport_rect().encloses(k.znajdz("btn_start").get_global_rect()), "start mieści się na ekranie")
	Game.zdejmij("ivo")
	k.odswiez()
	await wait_seconds(0.05)
	assert_eq(Game.dowodca(), "")
	assert_not_null(k.find_child("dowodca_info", true, false), "gracz dostaje informację")

func test_13_karta_postaci():
	_szyk(["ivo", "ciern", "mortimer", "zygfryd", "borubar"], {"mortimer": 9})
	await _ekran()
	for id in ["ivo", "ciern", "mortimer", "zygfryd", "borubar"]:
		var maja: bool = id in ["ivo", "ciern", "mortimer"]
		assert_eq(KBohater.elementy(id).filter(func(e): return e[1] == "rozkaz").size(), 1 if maja else 0, id)
	k.idz("bohater", {"id": "mortimer"})
	await wait_seconds(0.1)
	assert_not_null(k.find_child("pole_oddzial", true, false))
	assert_not_null(k.find_child("pole_dowodzenie", true, false))
	k.parametry()["strona"] = 2
	k.parametry()["wybor"] = "r:trzymac_szereg"
	k.odswiez()
	await wait_seconds(0.1)
	for i in [1, 2, 3]:
		assert_eq(k.find_child("stopien_%d" % i, true, false).get_meta("obecny"), i == 2, "stopień %d" % i)
	assert_eq((k.find_child("zasada_rozkazu", true, false) as Label).text, "Rozkaz działa wyłącznie wtedy, gdy bohater został wybrany jako dowódca drużyny.")

func test_14_stol_taktyczny_i_walka():
	_szyk(["ivo", "pia", "zygfryd", "ciern"])
	Game.wybierz_dowodce("ivo")
	await _ekran()
	k.idz("formacja", {"sel": "ivo"})
	await wait_seconds(0.1)
	var s: Control = k.find_child("stol_taktyczny", true, false)
	assert_not_null(s.find_child("sztandar_dowodcy", true, false), "sztandar na polu dowódcy")
	assert_eq(s._zasieg_rozkazu("ivo"), {0: "oddzial", 1: "oddzial", 2: "pozostali", 3: "pozostali"})
	assert_eq(s._zasieg_rozkazu("pia"), {}, "tylko po zaznaczeniu dowódcy")
	assert_not_null(k.find_child("opis_rozkazu", true, false))
	main.go("bitwa", {"przygoda": "piwnice_carroburga", "trudnosc": "normal"})
	await wait_seconds(0.2)
	var b = main.current
	var ivo: CUnit = b.heroes.filter(func(h): return h.id == "ivo")[0]
	assert_true(b.aktorzy[ivo.uid].sztandar)
	assert_true(b.panel_rozkazu.visible)
	b.sim._zadaj(ivo, 99999.0, "wrecz")
	await wait_seconds(0.3)
	assert_false(b.aktorzy[ivo.uid].sztandar)
	assert_false(b.panel_rozkazu.visible)
	assert_eq(b.lbl_podp.text, "Dowódca padł! Rozkaz przestał działać!")
	assert_true(bool(Game.state["dowodca"]["misja"]["polegl"]))

func test_mortimer_w_karczmie_przy_kosciach():
	await _ekran()
	k.idz("tawerna")
	await wait_seconds(0.2)
	k.znajdz("postac_mortimer").pressed.emit()
	await wait_seconds(0.1)
	assert_not_null(k.znajdz("btn_zagraj"), "partia kości dostępna bez werbunku")
	k.znajdz("btn_werbuj").pressed.emit()
	k.znajdz("btn_werbuj").pressed.emit()
	await wait_seconds(4.0)
	assert_true(Game.ma("mortimer"))
	assert_not_null(k.znajdz("postac_mortimer"), "zostaje przy stole jako przeciwnik")
	k.odswiez()
	await wait_seconds(0.1)
	assert_eq(k.find_children("postac_mortimer", "Button", true, false).size(), 1, "jest tylko jeden Mortimer")
	k.znajdz("stol_kosci").pressed.emit()
	await wait_seconds(0.1)
	assert_eq(k.ekran(), "kosci")

# ---------------------------------------------------------------- Odetta
func test_podpowiedzi_odetty():
	_szyk(["ivo", "ciern", "pia"])
	TutorialManager.wlaczony = true
	TutorialManager.od_nowa()
	TutorialManager.stan()["pokazane"].append("W01_wybor")
	await _ekran()
	k.idz("misja", {"id": "piwnice_carroburga"})
	await wait_seconds(0.1)
	assert_eq(TutorialManager.id_otwartej(), "D01_dowodca")
	TutorialManager.zamknij()
	Game.wybierz_dowodce("ciern")
	k.znajdz("btn_start").pressed.emit()
	assert_ne(TutorialManager.id_otwartej(), "D02_bez_dowodcy", "z Cierniem Odetta milczy o braku dowódcy")
	await wait_seconds(0.2)
	assert_false(TutorialManager.pokazany("D02_bez_dowodcy"))
	Game.wybierz_dowodce("")
	main.go("koszary")
	k = main.current
	k.idz("misja", {"id": "piwnice_carroburga"})
	await wait_seconds(0.1)
	k.znajdz("btn_start").pressed.emit()
	await wait_seconds(0.05)
	assert_eq(TutorialManager.id_otwartej(), "D02_bez_dowodcy")
	assert_true(main.current is BarracksScene, "misja czeka na OK")
	TutorialManager.zamknij()
	await wait_seconds(0.2)
	assert_true(main.current is BattleScene, "i rusza po potwierdzeniu")
	TutorialManager.odlacz()
	TutorialManager.wlaczony = false
	for id in ["D01_dowodca", "D02_bez_dowodcy"]:
		assert_true(bool(TutorialManager.wpis(id)["bez_nagrania"]), "nagranie dopiero po akceptacji tekstu")
