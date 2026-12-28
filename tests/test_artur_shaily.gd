extends GutTest
## Strata (id: artur, wojownik Smoczego Cechu) i Kapłanka Shaily (medyczka) - najemnicy z tawerny.

const DT := 0.1
var _stara_sciezka: String

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_zapis_artur_shaily.json"
	Save.delete_save()
	Game.new_game(false)
	Game.ukoncz_prolog()

func after_each():
	Save.delete_save()
	Save.save_path = _stara_sciezka

func _dps(u: CUnit) -> float:
	var cel: Dictionary = Data.enemy("szczur")["profil"]
	var cios := Wfrp.obrazenia_srednie(str(u.atak["typ"]), float(u.atak["bron"]), u.cechy, cel, 0.0, 1.0)
	return cios * Wfrp.ataki(u.cechy) / Wfrp.czas_ataku(float(u.atak["czas"]), u.cechy)

func test_obaj_w_tawernie_za_korony():
	var lista := KTawerna.do_wynajecia()
	assert_has(lista, "artur")
	assert_eq(str(Data.hero("artur")["imie"]), "Strata")
	assert_has(lista, "shaily")
	assert_almost_eq(float(Game.koszt_zakupu("shaily")), float(Game.koszt_zakupu("ursa")), 30.0, "Shaily kosztuje podobnie jak Gerda von Zola")
	Game.state["korony"] = Game.koszt_zakupu("artur") + Game.koszt_zakupu("shaily")
	assert_true(Game.kup("artur"))
	assert_true(Game.kup("shaily"))
	assert_false(KTawerna.do_wynajecia().has("artur"), "zwerbowany znika z tawerny")
	assert_eq(str(Game.ekwipunek("artur").get("dodatek", "")), "tarcza_smoczego_cechu", "Strata przychodzi z tarczą")

func test_artur_zbalansowany_wojownik_z_tarcza():
	var a := Progression.bohater("artur", 1, "", Data.hero("artur")["ekwipunek"], 3)
	var p := Progression.bohater("pia", 1, "", Data.hero("pia")["ekwipunek"], 4)
	assert_eq(str(a.atak["typ"]), "wrecz")
	assert_gt(a.max_hp, p.max_hp, "wytrzymalszy od Gwardzistki")
	assert_gt(Wfrp.pancerz(a.cechy, a.pancerz), Wfrp.pancerz(p.cechy, p.pancerz), "tarcza daje więcej pancerza")
	assert_gt(_dps(a), _dps(p) * 0.85, "obrażenia na poziomie Gwardzistów")
	assert_eq(str(Data.hero("artur")["karta"]["wzrost"]), "163 cm", "nieco niski jak na człowieka")

func test_shaily_prawie_bez_obrazen_ale_leczy_od_poziomu_1():
	var s := Progression.bohater("shaily", 1, "", Data.hero("shaily")["ekwipunek"], 5)
	var u := Progression.bohater("ursa", 1, "", Data.hero("ursa")["ekwipunek"], 6)
	assert_lt(_dps(s), 1.0, "praktycznie nie zadaje obrażeń")
	assert_eq(s.skills_of("leczenie").size(), 1, "leczy od pierwszego poziomu")
	assert_lte(s.max_hp, u.max_hp, "bardzo delikatna - najwyżej tyle HP co Gerda von Zola")

func test_shaily_leczy_rannego_w_walce():
	var adv := Data.adventure("piwnice_carroburga")
	var ivo := Progression.bohater("ivo", 3, "", {}, 0)
	var sh := Progression.bohater("shaily", 3, "", {}, 5)
	var c := Combat.new()
	c.setup([ivo, sh], adv, 0, Data.difficulty("normal"), 3)
	ivo.hp = ivo.max_hp * 0.4
	var wyleczono := 0.0
	for i in 300:
		c.step(DT)
		for ev in c.events:
			if str(ev["typ"]) == "leczenie" and int(ev.get("od", -1)) == sh.uid:
				wyleczono += float(ev["ile"])
		c.events.clear()
		if wyleczono > 0.0:
			break
	assert_gt(wyleczono, 0.0, "Dłonie Shaily leczą rannego sojusznika")

func _jad(odp: float) -> float:
	var adv := Data.adventure("prolog_wies")
	var bor := Progression.bohater("borubar", 1, "", {}, 2)
	var c := Combat.new()
	c.setup([bor], adv, 1, Data.difficulty("normal"), 5)
	var od_jadu := 0.0
	for i in 900:
		bor.aury["odp_trucizna"] = odp           # jak od aury Shaily (przeliczane co krok)
		c.step(DT)
		for ev in c.events:
			if str(ev["typ"]) == "obrazenia" and int(ev["uid"]) == bor.uid and str(ev["rodzaj"]) == "trucizna":
				od_jadu += float(ev["ile"])
		c.events.clear()
		if c.result != "":
			break
	return od_jadu

func test_ochrona_przed_trucizna():
	assert_eq(Formation.nazwa_efektu("odp_trucizna", 0.5), "-50% obrażeń od trucizny")
	assert_eq(Formation.nazwa_efektu("odp_trucizna", 1.0), "odporność na truciznę")
	var bez := _jad(0.0)
	var pol := _jad(0.5)
	var pelna := _jad(1.0)
	assert_gt(bez, 0.0, "bez ochrony jad rani")
	assert_lt(pol, bez, "Kadzidło oczyszczenia zmniejsza obrażenia od jadu")
	assert_eq(pelna, 0.0, "pełna odporność - jad nie rani")

func test_aura_kadzidla_obejmuje_sasiadow():
	var sh := Progression.bohater("shaily", 3, "", {}, 5)
	var ivo := Progression.bohater("ivo", 3, "", {}, 0)       # pole 0 - przedni rząd, tor 1; Shaily na polu 5 za nim
	var daleki := Progression.bohater("pia", 3, "", {}, 9)
	Formation.przelicz_aury([sh, ivo, daleki])
	assert_almost_eq(float(ivo.aury.get("odp_trucizna", 0.0)), 0.5, 0.001, "sąsiad kapłanki chroniony")
	assert_almost_eq(float(daleki.aury.get("odp_trucizna", 0.0)), 0.0, 0.001, "daleki bohater bez ochrony")

func test_animacje_w_grze():
	for id in ["artur", "shaily"]:
		var g := str(Data.hero(id)["grafika"])
		for a in ["idle", "walk", "attack", "hurt", "death"]:
			assert_gt(Art.frames(g, a, "east").size(), 0, "%s: animacja %s" % [id, a])
		var sj = JSON.parse_string(FileAccess.get_file_as_string(g + "/sprite.json"))
		assert_eq((sj["czasy"]["attack"] as Array).size(), Art.frames(g, "attack", "east").size(), "%s: czasy klatek ataku" % id)
		assert_true(ResourceLoader.exists(str(Data.hero(id)["sylwetka"])), "%s: pełna sylwetka" % id)
		for s in Data.hero(id)["umiejetnosci"]:
			assert_gt(KOpisUm.wiersze(s, Progression.zbuduj(Data.hero(id), 20, "", {}), Data.hero(id)).size(), 0, "%s: opis %s" % [id, s["id"]])

## Zasięg 0 oznaczał, że bohater wręcz nigdy nie dosięgał wroga (Strata stał bezczynnie w misjach).
func test_kazdy_walczacy_wrecz_dosiega_wroga_w_misji():
	for id in Data.hero_ids():
		if str(Data.hero(id)["atak"]["typ"]) != "wrecz":
			continue
		var h := Progression.bohater(id, 8, "", {}, 2)
		var c := Combat.new()
		c.setup([h], Data.adventure("piwnice_carroburga"), 0, Data.difficulty("normal"), 5)
		for i in 300:
			c.step(0.1)
		assert_gt(h.licznik_atakow, 0, id)
