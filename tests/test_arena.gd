extends GutTest
## Arena: odblokowanie, dwie drużyny Skavenów, osobny szyk i dowódca, symetryczna walka, Rozkazy obu stron, wsparcie, wyniki.

const CH := "choragiew_skavenow"
const FU := "furia_szczuro_ogra"
const REF := {"thomas": 0, "artur": 1, "ivo": 2, "mortimer": 3, "slavko": 4, "ignacy": 5, "modraszka": 6, "ursa": 7, "ciern": 8, "pia": 9}

var main: Node
var k: BarracksScene
var _stara_sciezka: String
var _wymagani: int

func before_each():
	_stara_sciezka = Save.save_path
	_wymagani = int(Data.arena.get("wymagani_bohaterowie", 10))
	Save.save_path = "user://test_zapis_arena.json"
	Save.delete_save()
	Game.new_game(false)
	Game.ukoncz_prolog()
	Game.state["korony"] = 5000

func after_each():
	Data.arena["wymagani_bohaterowie"] = _wymagani
	Save.delete_save()
	Save.save_path = _stara_sciezka

func otworz_koszary() -> void:
	main = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	main.go("koszary")
	await wait_frames(2)
	k = main.current

func klik(nazwa: String) -> void:
	var b := k.znajdz(nazwa)
	assert_not_null(b, "jest przycisk " + nazwa)
	if b != null:
		assert_false(b.disabled, "przycisk %s jest aktywny" % nazwa)
		b.pressed.emit()
	await wait_frames(2)

func test_arena_zamknieta_ponizej_10_bohaterow():
	assert_eq(Game.arena_wymagani(), 10)
	assert_false(Game.arena_odblokowana(), "dwóch bohaterów to za mało")
	await otworz_koszary()
	await klik("miejsce_arena")
	assert_eq(k.ekran(), "arena", "zamkniętą arenę można obejrzeć")
	assert_true(k.znajdz("btn_wyzwanie_" + CH).disabled, "ale nie da się walczyć")
	await klik("btn_do_tawerny")
	assert_eq(k.ekran(), "tawerna", "zamknięta arena prowadzi do rekrutacji")

## Referencyjna drużyna z testów balansu.
func _nasi(poziom: int = 1, dowodca: String = "ivo") -> Array:
	var out: Array = []
	for id in REF:
		var u := Progression.bohater(id, poziom, "", Data.hero(id)["ekwipunek"], REF[id])
		if id == dowodca:
			u.rozkaz = Rozkaz.aktywny(id, poziom)
		out.append(u)
	return out

func _walka(id: String, ziarno: int = 5, poziom: int = 1, wsparcie: String = "piorun") -> Combat:
	var c := Combat.new()
	c.setup(_nasi(poziom), Game.arena_przygoda(id), 0, Data.difficulty("normal"), ziarno, 0.0, wsparcie)
	return c

func _do_konca(c: Combat, limit: float = 400.0) -> void:
	while c.result == "" and c.time < limit:
		c.step(0.1)
		c.events.clear()

func _dowodca(c: Combat) -> CUnit:
	return Rozkaz.dowodzacy(c.enemies)

# ---------------------------------------------------------------- drużyny i szyk
func test_dwie_druzyny_po_dziesiec_jednostek():
	var lista := Data.arena_lista()
	assert_eq(lista.map(func(p): return p["id"]), [CH, FU])
	for p in lista:
		assert_eq(Game.arena_status(str(p["id"])), "dostepny", "bez blokady kolejności ani poziomu")
		var c := _walka(str(p["id"]))
		assert_eq(c.enemies.size(), 10)
		assert_eq(c.enemies.filter(func(e): return not e.rozkaz.is_empty()).size(), 1, "jeden dowódca")
	var s1: Array = lista[0]["sklad"]
	assert_eq([s1.count("szczur"), s1.count("szczur_mag"), s1.count("szczur_strzelec"), s1.count("szczur_sztandarowy")], [5, 2, 2, 1])
	assert_eq(s1.slice(0, 5).count("szczur"), 5, "pierwszy szereg to wojownicy")
	assert_eq(s1[7], "szczur_sztandarowy", "sztandar w środku drugiego szeregu")
	var s2: Array = lista[1]["sklad"]
	assert_eq([s2.count("szczur"), s2.count("szczur_mag"), s2.count("szczur_strzelec"), s2.count("szczurzy_herszt")], [5, 2, 2, 1])
	assert_eq(s2[2], "szczurzy_herszt", "Szczuro-Ogr w środku pierwszej linii")
	assert_eq(s2[7], "szczur")
	assert_eq(_dowodca(_walka(FU)).nazwa, "Szczuro-Ogr")
	assert_eq(str(Data.enemy("szczurzy_herszt")["nazwa"]), "Szczurzy Herszt", "nazwa z misji bez zmian")

func test_nowa_druzyna_to_sama_konfiguracja():
	var nowa := {"id": "test_psy", "nazwa": "Test", "poziom": 3, "poziomy": {"pies_chaosu": 5}, "sklad": ["pies_chaosu", "", "", "", "", "", "", "szczur_truciciel"],
		"jednostki": {"szczur_truciciel": {"nazwa": "Herold", "oddzial": "psiarnia"}, "pies_chaosu": {"oddzial": "psiarnia"}}, "dowodca": "szczur_truciciel", "rozkaz": "test_rozkaz", "poziom_grafiki": "arena"}
	Data.arena["przeciwnicy"].append(nowa)
	Data.rozkazy["rozkazy_przeciwnikow"]["test_rozkaz"] = {"nazwa": "Bierz!", "oddzial": "psiarnia", "premie": [{"grupa": "podwladni", "efekty": {"obrazenia": 0.5}}]}
	var c := _walka("test_psy")
	assert_eq(c.enemies.size(), 2)
	var pies: CUnit = c.enemies[0]
	assert_eq(pies.poziom, 5)
	assert_gt(pies.max_hp, Progression.wrog("pies_chaosu", 1.0, 1.0).max_hp, "poziom jednostki wzmacnia")
	assert_almost_eq(float(pies.aury.get("obrazenia", 0.0)), 0.5, 0.001)
	assert_eq(_dowodca(c).nazwa, "Herold")
	_do_konca(c)
	assert_ne(c.result, "")
	Data.arena["przeciwnicy"].pop_back()
	Data.rozkazy["rozkazy_przeciwnikow"].erase("test_rozkaz")

func test_osobny_szyk_areny_bez_limitu_miejsc():
	Game.kup("modraszka")
	Game.kup("ursa")
	var kampania: Array = Game.state["formacja"].duplicate()
	Game.arena_auto()
	assert_eq(Game.w_formacji("arena").size(), Game.state["bohaterowie"].size(), "na arenę wchodzą wszyscy, bez limitu miejsc z kampanii")
	assert_eq(Game.state["formacja"], kampania, "szyk kampanii się nie zmienił")
	assert_true(Game.ustaw("ivo", 9, "arena"))
	assert_eq(Game.pole_bohatera("ivo", "arena"), 9)
	assert_ne(Game.pole_bohatera("ivo"), 9)
	Game.zdejmij("ivo", "arena")
	assert_eq(Game.pole_bohatera("ivo", "arena"), -1)
	assert_ne(Game.pole_bohatera("ivo"), -1, "zdjęcie z areny nie rusza kampanii")

# ---------------------------------------------------------------- symetryczna walka
func test_obie_druzyny_ruszaja_na_siebie():
	var c := _walka(CH)
	for h in c.heroes:
		assert_lt(h.x, 400.0, h.id)
	for e in c.enemies:
		assert_gt(e.x, 880.0, e.id)
		assert_almost_eq(e.x, 1280.0 - Formation.pozycja_areny(e.slot, 0).x, 0.01, "lustrzany szyk")
	var h0 := c.heroes.map(func(h): return h.x)
	var e0 := c.enemies.map(func(e): return e.x)
	for i in 10:
		c.step(0.1)
	for i in 10:
		assert_gt(c.heroes[i].x, h0[i], c.heroes[i].id + " idzie w prawo")
		assert_lt(c.enemies[i].x, e0[i], c.enemies[i].id + " idzie w lewo")

func test_role_na_arenie():
	var c := _walka(CH)
	while c.time < 7.0:
		c.step(0.1)
	var front := c.enemies.filter(func(e): return e.id == "szczur")
	assert_true(front.any(func(e): return e.w_kontakcie), "wojownicy w zwarciu")
	for e in c.enemies:
		if e.id in ["szczur_mag", "szczur_strzelec", "szczur_sztandarowy"]:
			for f in front:
				assert_gt(e.x, f.x, "%s trzyma się za wojownikami" % e.id)
	for h in c.heroes:
		if h.id in ["modraszka", "ciern", "ursa"]:
			assert_lt(h.x, 560.0, h.id + " zatrzymuje się w zasięgu strzału")
			assert_gt(h.licznik_atakow, 0, h.id + " strzela")
	_do_konca(c)
	for h in c.heroes:
		assert_gt(h.licznik_atakow, 0, h.id + " bierze udział w walce")

func test_walka_ma_zawsze_wynik_i_jedna_fale():
	for id in [CH, FU]:
		for z in 6:
			var c := _walka(id, z)
			assert_eq(c._pozostalo(), 10)
			_do_konca(c)
			assert_ne(c.result, "", "%s, ziarno %d" % [id, z])
			assert_eq(c.zloto, 0.0, "bez monet z arenowych wrogów")
			assert_eq(c.statystyki["polegli"][1] == 10, c.result == "wygrana")
			assert_eq(c.statystyki["polegli"][0] == 10, c.result == "przegrana")

func test_to_samo_ziarno_ten_sam_wynik():
	var a := _walka(CH, 9)
	var b := _walka(CH, 9)
	_do_konca(a)
	_do_konca(b)
	assert_eq(a.time, b.time)
	assert_eq(a.statystyki, b.statystyki)

# ---------------------------------------------------------------- Rozkazy obu stron
func test_rozkaz_sztandarowego_obejmuje_caly_oddzial():
	var c := _walka(CH)
	var ef: Dictionary = Data.rozkazy["rozkazy_przeciwnikow"]["pod_sztandarem"]["premie"][0]["efekty"]
	for e in c.enemies:
		assert_almost_eq(float(e.aury.get("obrazenia", 0.0)), float(ef["obrazenia"]), 0.001, e.id)
		assert_almost_eq(float(e.aury.get("ruch", 0.0)), float(ef["ruch"]), 0.001, e.id)
	for h in c.heroes:
		for z in h.aury_zrodla:
			assert_ne(str(z["nazwa"]), "Pod sztandarem Wielkiego Rogatego Szczura!", "premia nie przechodzi na bohaterów")
		assert_false(h.aury.has("ruch"))
	for i in 5:
		c.step(0.1)
	assert_almost_eq(float(c.enemies[0].aury["obrazenia"]), float(ef["obrazenia"]), 0.001, "kolejne kroki nie dublują premii")

func test_smierc_sztandarowego_gasi_rozkaz_od_razu():
	var c := _walka(CH)
	c._zadaj(_dowodca(c), 99999.0, "test")
	assert_null(_dowodca(c), "nikt nie przejmuje dowodzenia")
	for e in c.enemies:
		if e.alive:
			for k in ["obrazenia", "szybkosc", "redukcja", "ruch"]:
				assert_eq(float(e.aury.get(k, 0.0)), 0.0, "%s: %s" % [e.id, k])
	var ev := c.events.filter(func(x): return x["typ"] == "rozkaz_koniec")
	assert_eq(ev.size(), 1)
	assert_eq(str(ev[0]["komunikat"]), "Sztandar Skavenów upadł!")
	assert_gt(float(c.heroes[0].aury["obrazenia"]), 0.0, "Rozkaz Kapitana działa dalej")

func test_smierc_kapitana_nie_rusza_rozkazu_przeciwnika():
	var c := _walka(CH)
	c._zadaj(c.heroes[2], 99999.0, "test")
	assert_eq(c.heroes[2].id, "ivo")
	assert_eq(float(c.heroes[0].aury.get("obrazenia", 0.0)), 0.0)
	assert_not_null(_dowodca(c))
	assert_gt(float(c.enemies[0].aury["obrazenia"]), 0.0)

func test_furia_stada_mocniejsza_i_bez_samego_ogra():
	var c := _walka(FU)
	var ogr := _dowodca(c)
	assert_true(ogr.boss)
	assert_eq(float(ogr.aury.get("obrazenia", 0.0)), 0.0, "Szczuro-Ogr sam premii nie dostaje")
	var r: Dictionary = Data.rozkazy["rozkazy_przeciwnikow"]
	for k in ["obrazenia", "szybkosc", "redukcja", "ruch"]:
		assert_gt(float(r["furia_stada"]["premie"][0]["efekty"][k]), float(r["pod_sztandarem"]["premie"][0]["efekty"][k]), k)
		assert_almost_eq(float(c.enemies.filter(func(e): return not e.boss)[0].aury[k]), float(r["furia_stada"]["premie"][0]["efekty"][k]), 0.001)
	c._zadaj(ogr, 99999.0, "test")
	assert_eq(float(c.enemies[0].aury.get("obrazenia", 0.0)), 0.0)

func test_premie_przeciwnika_dzialaja_w_walce():
	var c := _walka(CH)
	var bez := _walka(CH)
	_dowodca(bez).rozkaz = {}
	bez._aury_wrogow()
	var x0: float = c.enemies[0].x
	for i in 10:
		c.step(0.1)
		bez.step(0.1)
	assert_almost_eq((x0 - c.enemies[0].x) / (x0 - bez.enemies[0].x), 1.1, 0.01, "+10% prędkości")

func test_rozkaz_kapitana_wedlug_oddzialow():
	var c := _walka(CH)
	for h in c.heroes:
		var oczek := 0.12 if h.oddzial == "szkarlatna_gwardia" else 0.05
		assert_almost_eq(float(h.aury.get("obrazenia", 0.0)), oczek, 0.001, h.id)

func test_dowodca_areny_jest_osobnym_wyborem():
	Game.arena_auto()
	assert_true(Game.wybierz_dowodce("ivo", "arena"))
	assert_eq(Game.dowodca("arena"), "ivo")
	assert_eq(Game.dowodca(), "", "misje mają własny wybór")
	assert_eq(Game.arena_druzyna().filter(func(u): return not u.rozkaz.is_empty()).size(), 1)
	Game.zdejmij("ivo", "arena")
	assert_string_contains(Game.sprawdz_dowodce({}, "arena"), "Bez dowódcy")
	assert_eq(Game.dowodca("arena"), "")

# ---------------------------------------------------------------- balans i wsparcie
func test_balans_poziomu_pierwszego():
	var wygrane := {CH: 0, FU: 0}
	for id in wygrane:
		for z in 20:
			var c := _walka(id, 1000 + z)
			_do_konca(c)
			wygrane[id] += 1 if c.result == "wygrana" else 0
	assert_between(wygrane[CH], 7, 18, "Chorągiew: trudna, ale do pokonania")
	assert_eq(wygrane[FU], 0, "Furia: poza zasięgiem świeżej drużyny")

func test_wszystkie_wsparcia_dzialaja_na_arenie():
	for w in Data.wsparcie_ids():
		var c := _walka(CH, 5, 1, w)
		while c.time < 6.0:
			c.step(0.1)
		var e: CUnit = c.enemies[0]
		var hp := e.hp
		var x := e.x
		if w == "uleczenie":
			e.hp = e.max_hp * 0.5
			hp = e.hp
		assert_true(c.uzyj_wsparcia(e.x, e.y - 30.0, e), w)
		assert_eq(c.statystyki["wsparcie_uzycia"], 1)
		match w:
			"piorun": assert_lt(e.hp, hp)
			"uleczenie": assert_almost_eq(e.hp, hp + e.max_hp * 0.05, 0.01, "leczy też przeciwnika")
			"podmuch":
				for i in 4:
					c.step(0.1)
				assert_gt(e.x, x + 100.0)

func test_ultimate_na_arenie_sam_sie_odpala():
	Game.kup("ursa")
	Game.state["bohaterowie"]["ursa"]["poziom"] = 20
	var adv := Game.arena_przygoda(CH)
	adv["skala_obrazen"] = 0.2
	adv["skala_hp"] = 40.0                 # długa walka, żeby Ultimate zdążył się naładować
	var h := Progression.bohater("ursa", 20, "", {}, 7)
	assert_false(h.ult.is_empty())
	var c := Combat.new()
	c.setup([h, Progression.bohater("borubar", 20, "", {}, 2)], adv, 0, Data.difficulty("normal"), 1)
	assert_gt(h.ult_cd, 0.0, "Ultimate nie jest gotowy od pierwszej sekundy")
	var uzyty := false
	for i in 3000:
		c.step(0.1)
		for ev in c.events:
			if str(ev["typ"]) == "ultimate":
				uzyty = true
		c.events.clear()
		if uzyty or c.result != "":
			break
	assert_true(uzyty, "bohater sam użył Ultimate")

# ---------------------------------------------------------------- historia, ekrany, wyniki
func test_historia_i_nagrody():
	var kor := int(Game.state["korony"])
	Game.arena_porazka(CH)
	assert_false(Game.arena_pokonany(CH))
	var n := Game.arena_wygrana(CH, 30.0)
	assert_true(bool(n["pierwszy_raz"]))
	assert_eq([int(n["korony"]), int(n["klejnoty"])], [150, 5])
	assert_eq([int(Game.state["korony"]), int(Game.state["klejnoty"])], [kor + 150, 5])
	assert_eq(Game.arena_nagroda(CH), [38, 0], "powtórka: 25% koron, bez klejnotów")
	assert_eq(Game.arena_nagroda(FU), [400, 15])
	assert_eq(Game.arena_status(CH), "pokonany")
	assert_false(bool(Game.arena_wygrana(CH, 40.0)["rekord"]))
	assert_eq([Game.arena_wygrane(CH), int(Game.state["arena"]["walki"][CH])], [2, 3])
	assert_string_contains(KArena.historia(CH), "2 z 3")
	assert_true(Game.load_game())
	assert_eq(Game.arena_wygrane(CH), 2, "historia w zapisie")

func _teksty(w: Node) -> String:
	var t := ""
	for l in w.find_children("*", "Label", true, false) + w.find_children("*", "Button", true, false):
		t += l.text + "\n"
	return t

func test_karty_druzyn_pokazuja_wszystko():
	await otworz_koszary()
	await klik("miejsce_arena")
	for id in [CH, FU]:
		var t := _teksty(k.find_child("druzyna_" + id, true, false))
		var r: Dictionary = Data.rozkazy["rozkazy_przeciwnikow"][str(Data.arena_przeciwnik(id)["rozkaz"])]
		for x in [str(Data.arena_przeciwnik(id)["nazwa"]), str(r["nazwa"]), "5 × Szczur Wojownik", "2 × Szczur Mag", "Podejmij wyzwanie"]:
			assert_string_contains(t, x)
		for e in r["premie"][0]["efekty"]:
			assert_string_contains(t, Formation.nazwa_efektu(str(e), float(r["premie"][0]["efekty"][e])))
		assert_not_null(k.find_child("formacja_" + id, true, false))
		assert_not_null((k.find_child("druzyna_" + id, true, false).find_child("portret_dowodcy", true, false) as TextureRect).texture)

func test_pelna_sciezka_od_miasta_do_wynikow():
	Data.arena["wymagani_bohaterowie"] = 4
	Game.kup("modraszka")
	Game.kup("ursa")
	await otworz_koszary()
	await klik("miejsce_arena")
	await klik("btn_wyzwanie_" + CH)
	assert_eq(k.ekran(), "arena_przygotowanie")
	assert_eq(Game.w_formacji("arena").size(), Game.state["bohaterowie"].size(), "pierwsze wejście układa drużynę areny")
	assert_eq((k.find_child("podglad_formacji", true, false) as PodgladAreny).jednostki.size(), Game.w_formacji("arena").size() + 10, "obie formacje")
	await klik("btn_dowodca")
	await klik("dowodca_ivo")
	assert_eq(Game.dowodca("arena"), "ivo")
	await klik("wsparcie_uleczenie")
	await klik("btn_druzyna_areny")
	assert_eq(k.ekran(), "formacja_areny")
	await klik("wybierz_ivo")
	await klik("pole_3")
	assert_eq(Game.pole_bohatera("ivo", "arena"), 3)
	await klik("btn_wroc")
	await klik("btn_arena_start")
	var b: BattleScene = main.current
	assert_eq(b.arena_id, CH)
	assert_eq(b.wsparcie_id, "uleczenie")
	assert_not_null(b.panel_ws)
	assert_not_null(b.panel_rozkazu)
	assert_true(b.panel_rozkazu_wroga.visible)
	assert_true(b.ult_btns.is_empty(), "Ultimate same")
	assert_true(b.aktorzy[_dowodca(b.sim).uid].sztandar, "dowódca przeciwników oznaczony")
	var x0: float = b.aktorzy[b.heroes[0].uid].position.x
	for i in 10:
		b._process(0.1)
	assert_gt(b.aktorzy[b.heroes[0].uid].position.x, x0, "bohater idzie także na ekranie")
	for i in 4000:
		b._process(0.1)
		if b.faza == "pauza":
			break
	assert_ne(b.sim.result, "")
	assert_eq(int(Game.state["arena"]["walki"][CH]), 1)
	assert_false(Game.ranny("ivo") or Game.polegly("ivo"), "arena nie zostawia ran")
	var w := b.find_child("podsumowanie_areny", true, false)
	assert_not_null(w)
	var t := _teksty(w)
	for x in ["Chorągiew Skavenów", "Czas walki", "Pozostałe zdrowie", "Polegli bohaterowie", "Zadane obrażenia", "Otrzymane obrażenia", "Przywrócone zdrowie",
			"Wasz dowódca", "Dowódca przeciwników", "Uleczenie: nieużyte"]:
		assert_string_contains(t, x)
	(w.find_child("btn_formacja", true, false) as Button).pressed.emit()
	await wait_frames(2)
	k = main.current
	assert_eq(k.ekran(), "formacja_areny")
	await klik("btn_wroc")
	assert_eq(k.ekran(), "arena_przygotowanie")
	await klik("btn_wroc")
	assert_eq(k.ekran(), "arena")
	await klik("btn_wroc")
	assert_eq(k.ekran(), "hub")

func test_statystyki_zgadzaja_sie_z_walka():
	var c := _walka(CH, 3)
	var maks := 0.0
	for e in c.enemies:
		maks += e.max_hp
	_do_konca(c)
	var zostalo := 0.0
	for e in c.enemies:
		zostalo += e.hp
	assert_almost_eq(c.statystyki["zadane"][0] - c.statystyki["leczenie"][1], maks - zostalo, 0.5)
	assert_eq(c.statystyki["dowodca"], ["Ivo Eggert", "Szczur Sztandarowy"])

func test_stary_zapis_bez_areny():
	Save.write({"wersja": 1, "prolog_ukonczony": true, "korony": 10, "klejnoty": 0, "favor": 0.0,
		"bohaterowie": {"ivo": {"poziom": 2, "spec": "", "ekwipunek": {}}}, "formacja": ["", "", "ivo"], "magazyn": [], "postep": {}, "ranking": []})
	assert_true(Game.load_game())
	assert_eq(Game.szyk("arena").size(), Formation.POLA)
	assert_eq(Game.arena_status(CH), "dostepny")
	assert_eq(Game.dowodca("arena"), "")
	assert_eq(Game.arena_wygrane(CH), 0)

func test_zapis_ze_stara_drabinka():
	Game.state["arena"] = {"formacja": Game.szyk("arena"), "pokonani": ["szczurza_banda"], "rekordy": {"szczurza_banda": 30.0}}
	Save.write(Game.state)
	assert_true(Game.load_game())
	assert_eq(Game.state["arena"]["walki"], {})
	assert_eq(Game.arena_status(CH), "dostepny", "stary przeciwnik niczego nie blokuje")
