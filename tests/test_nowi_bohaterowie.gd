extends GutTest
## Cierń (łucznik Smoczego Cechu, najemnik) i Zygfryd (Najwyższy Kapłan Ulryka, czeka w Koszarach).

var _stara_sciezka: String

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_zapis_nowi.json"
	Save.delete_save()

func after_each():
	Save.delete_save()
	Save.save_path = _stara_sciezka

func _dps(u: CUnit) -> float:
	var cel: Dictionary = Data.enemy("szczur")["profil"]
	var mn := 1.0
	for s in u.skills_of("atak_mnoznik"):
		mn *= float(s.get("mnoznik", 1.0))
	var cios := Wfrp.obrazenia_srednie(str(u.atak["typ"]), float(u.atak["bron"]), u.cechy, cel, 0.0, mn)
	return cios * Wfrp.ataki(u.cechy) / Wfrp.czas_ataku(float(u.atak["czas"]), u.cechy)

func test_ciern_lepszym_lucznikiem_niz_modraszka_ale_nie_leczy():
	for poz in [1, 5, 10]:
		var c := Progression.bohater("ciern", poz, "", Data.hero("ciern")["ekwipunek"], 7)
		var m := Progression.bohater("modraszka", poz, "", Data.hero("modraszka")["ekwipunek"], 6)
		assert_gt(_dps(c), _dps(m), "poziom %d: Cierń strzela mocniej" % poz)
		assert_gt(float(c.cechy["US"]), float(m.cechy["US"]))
	var c10 := Progression.bohater("ciern", 10, "", {}, 7)
	assert_eq(c10.skills_of("leczenie").size(), 0, "Cierń nie potrafi leczyć")

func test_ciern_do_wynajecia_za_korony():
	Game.new_game(false)
	Game.ukoncz_prolog()
	assert_false(Game.ma("ciern"))
	assert_eq(str(Data.hero("ciern")["odblokowanie"]["typ"]), "sklep")
	Game.state["korony"] = Game.koszt_zakupu("ciern") - 1
	assert_false(Game.kup("ciern"), "bez koron nie przyjdzie")
	Game.state["korony"] = Game.koszt_zakupu("ciern")
	assert_true(Game.kup("ciern"))
	assert_eq(int(Game.state["korony"]), 0)

func test_zygfryd_za_darmo_w_koszarach_po_prologu():
	Game.new_game(false)
	assert_false(Game.ma("zygfryd"), "w prologu go jeszcze nie ma")
	var korony := int(Game.state["korony"])
	Game.ukoncz_prolog()
	assert_true(Game.ma("zygfryd"), "czeka w Koszarach")
	assert_eq(int(Game.state["korony"]), korony, "za darmo")
	assert_eq(Game.koszt_zakupu("zygfryd"), 0)

func test_zygfryd_dochodzi_do_starego_zapisu():
	Game.new_game(false)
	Game.ukoncz_prolog()
	Game.state["bohaterowie"].erase("zygfryd")        # zapis sprzed dodania Zygfryda
	Game.save()
	assert_true(Game.load_game())
	assert_true(Game.ma("zygfryd"))

func test_aury_zygfryda_chronia_przed_magia():
	var zyg := Progression.bohater("zygfryd", 5, "", {}, 7)
	var ivo := Progression.bohater("ivo", 1, "", {}, 2)       # pole 2 sąsiaduje z 7 (przed nim)
	var daleko := Progression.bohater("modraszka", 1, "", {}, 9)
	Formation.przelicz_aury([zyg, ivo, daleko])
	assert_almost_eq(float(ivo.aury.get("redukcja_magii", 0.0)), 0.37, 0.001, "sąsiad: Płaszcz Ulryka + Niezłomna wiara")
	assert_almost_eq(float(daleko.aury.get("redukcja_magii", 0.0)), 0.12, 0.001, "dalej tylko Niezłomna wiara")
	assert_gt(float(ivo.aury.get("obrazenia", 0.0)), 0.0, "Zew watahy wzmacnia sąsiada")
	assert_eq(float(ivo.aury.get("redukcja", 0.0)), 0.0, "ochrona dotyczy czarów, nie ciosów")

func test_redukcja_magii_dziala_tylko_na_czary():
	var adv := Data.adventure("piwnice_carroburga")
	var zyg := Progression.bohater("zygfryd", 5, "", {}, 7)
	var ivo := Progression.bohater("ivo", 1, "", {}, 2)
	var c := Combat.new()
	c.setup([zyg, ivo], adv, 0, Data.difficulty("normal"), 3)
	var mag := Progression.wrog("szczur_mag", 1.0, 1.0)
	var bez := Wfrp.obrazenia("magia", float(mag.atak["bron"]), mag.cechy, ivo.cechy, ivo.pancerz, 1.0)
	var hp := ivo.hp
	c._trafienie(mag, ivo, "magia", 1.0, {})
	assert_almost_eq(hp - ivo.hp, bez * (1.0 - 0.37), 0.01, "czar osłabiony aurami Zygfryda")
	hp = ivo.hp
	var fiz := Wfrp.obrazenia("wrecz", float(mag.atak["bron"]), mag.cechy, ivo.cechy, ivo.pancerz, 1.0)
	c._trafienie(mag, ivo, "wrecz", 1.0, {})
	assert_almost_eq(hp - ivo.hp, fiz, 0.01, "cios fizyczny bez zmian")

func test_gniew_ulryka_oslania_i_wzmacnia():
	var adv := Data.adventure("piwnice_carroburga")
	var zyg := Progression.bohater("zygfryd", 6, "", {}, 7)
	var ivo := Progression.bohater("ivo", 1, "", {}, 2)
	var c := Combat.new()
	c.setup([zyg, ivo], adv, 0, Data.difficulty("normal"), 3)
	assert_true(c.uzyj_ult(zyg))
	assert_gt(ivo.status("tarcza"), 0.0)
	assert_gt(ivo.status("wzmocnienie"), 0.0)

func test_salwa_smoczego_cechu_trafia_wszystkich():
	var adv := Data.adventure("piwnice_carroburga")
	var ciern := Progression.bohater("ciern", 6, "", {}, 7)
	var c := Combat.new()
	c.setup([ciern, Progression.bohater("borubar", 6, "", {}, 2)], adv, 0, Data.difficulty("normal"), 3, 0.5)
	for i in 120:
		c.step(0.1)
	var na_polu: Array = c.enemies.filter(func(e): return e.alive and e.x <= 1260)
	assert_gt(na_polu.size(), 0)
	var hp: Array = na_polu.map(func(e): return e.hp)
	assert_true(c.uzyj_ult(ciern))
	for i in na_polu.size():
		assert_true(not na_polu[i].alive or na_polu[i].hp < hp[i], "każdy wróg na polu dostał strzałę")
