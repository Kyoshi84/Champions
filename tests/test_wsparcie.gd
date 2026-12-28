extends GutTest
## Wsparcie Taktyczne: trzy umiejętności, wybór przed misją, panel i dotknięcia w walce, zapis, podpowiedzi Odetty.

const DT := 0.1
var _stara_sciezka: String
var main: Node

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_zapis_wsparcie.json"
	Save.delete_save()
	Game.new_game(false)
	Game.ukoncz_prolog()

func after_each():
	TutorialManager.wlaczony = false
	TutorialManager.odlacz()
	Game.czas_testowy = -1.0
	Save.delete_save()
	Save.save_path = _stara_sciezka

func _walka(id: String, plansza: int = 0, adv: String = "piwnice_carroburga", hs: Array = []) -> Combat:
	if hs.is_empty():
		hs = [Progression.bohater("borubar", 10, "", {}, 2), Progression.bohater("ivo", 10, "", {}, 1)]
	for h in hs:
		h.skala_obrazen = 0.0          # drużyna nie przeszkadza w pomiarach
	var c := Combat.new()
	c.setup(hs, Data.adventure(adv), plansza, Data.difficulty("normal"), 3, 0.0, id)
	return c

func _do_wroga(c: Combat, x: float, boss: bool = false) -> CUnit:
	for i in 900:
		c.step(DT)
		for e in c.enemies:
			if e.x < x and e.boss == boss:
				c.events.clear()
				return e
	return null

func _krok(c: Combat, s: float) -> void:
	for i in roundi(s / DT):
		c.step(DT)

# ---------------------------------------------------------------- silnik
func test_konfiguracja_kompletna():
	assert_eq(Data.wsparcie_ids(), ["piorun", "podmuch", "uleczenie"])
	for id in Data.wsparcie_ids():
		var d := Data.wsparcie_def(id)
		for k in ["nazwa", "opis", "zastosowanie", "typ", "ikona", "cele", "celowanie", "obrazenia", "leczenie_proc", "odpychanie", "spowolnienie", "spowolnienie_czas", "odnowienie", "vfx", "dzwiek"]:
			assert_has(d, k, "%s: %s" % [id, k])
		assert_not_null(PanelWsparcia.ikona_tex(id), "ikona " + id)
		assert_not_null(PanelWsparcia.ikona_tex(id, true), "kursor " + id)
		assert_false(VfxLib.efekt(str(d["vfx"])).is_empty(), "efekt " + id)
		assert_has(Data.audio["dzwieki"], str(d["dzwiek"]), "dźwięk " + id)
	assert_eq(Data.wsparcie_def("uleczenie")["leczenie_proc"], 0.05, "5% nie zmieniamy bez zgody")
	assert_eq(VfxLib.sprawdz(), [])

func test_piorun_rani_i_spowalnia():
	var c := _walka("piorun")
	var e := _do_wroga(c, 900)
	var hp := e.hp
	assert_true(c.uzyj_wsparcia(e.x, e.y - 30))
	assert_almost_eq(hp - e.hp, 1.5, 0.001)
	assert_almost_eq(e.status("spowolnienie"), 0.35, 0.001)
	var x := e.x
	_krok(c, 1.0)
	assert_almost_eq(x - e.x, e.predkosc * 0.65, 1.0, "idzie o 35% wolniej")

func test_podmuch_odpycha_bez_obrazen_i_wrog_wraca():
	var c := _walka("podmuch")
	var e := _do_wroga(c, 700)
	var x := e.x
	var hp := e.hp
	assert_true(c.uzyj_wsparcia(e.x, e.y, e))
	assert_eq(e.x, x, "odrzut jest płynny, nie skokowy")
	c.step(DT)
	assert_between(e.x, x + 20.0, x + 200.0, "w trakcie lotu")
	_krok(c, 0.5)
	assert_gt(e.x, x + 240.0)
	assert_eq(e.hp, hp, "bez obrażeń")
	assert_true(e.statusy.is_empty())
	var po := e.x
	_krok(c, 1.0)
	assert_lt(e.x, po - 30.0, "potem dalej naciera")

func test_podmuch_nie_wypycha_poza_plansze():
	var c := _walka("podmuch")
	var e := _do_wroga(c, 1150)
	assert_true(c.uzyj_wsparcia(e.x, e.y, e))
	for i in 10:
		c.step(DT)
		assert_lte(e.x, float(Data.wsparcie["odpychanie_granica_x"]) + 0.01)
	# wróg dopiero wchodzący na planszę nie jest ani wciągany, ani wypychany
	e.x = 1300.0
	e.px = 1300.0
	c.wsparcie_cd = 0.0
	c.uzyj_wsparcia(e.x, e.y, e)
	c.step(DT)
	assert_almost_eq(e.x, 1300.0, 0.01)

func test_podmuch_dziala_na_kazdego_bossa_ale_nie_bez_konca():
	for adv in ["piwnice_carroburga", "trakt_do_hufduhofu", "odbicie_hufduhofu"]:
		var c := _walka("podmuch", 4, adv, [Progression.bohater("borubar", 20, "", {}, 2)])
		c.heroes[0].max_hp = 100000.0
		c.heroes[0].hp = 100000.0
		var b := _do_wroga(c, 560, true)
		assert_not_null(b)
		var pchniecia: Array = []
		var przy := 0
		var razem := 0
		for i in 600:
			if b.w_kontakcie and c.wsparcie_gotowe():
				var x := b.x
				c.uzyj_wsparcia(b.x, b.y, b)
				_krok(c, 0.5)
				pchniecia.append(b.x - x)
			c.step(DT)
			razem += 1
			przy += 1 if b.w_kontakcie else 0
		assert_gt(pchniecia[0], 120.0, "%s: pierwszy podmuch silny" % b.nazwa)
		for p in pchniecia:
			assert_gt(p, 20.0, "żaden podmuch nie jest bez skutku")
		assert_gt(float(przy) / razem, 0.5, "%s: mimo podmuchów przy każdej okazji boss walczy przez większość czasu" % b.nazwa)

func test_podmuch_nie_dziala_na_sojusznika_ani_w_pustke():
	var c := _walka("podmuch")
	_do_wroga(c, 900)
	var x: float = c.heroes[0].x
	assert_false(c.uzyj_wsparcia(x, c.heroes[0].y, c.heroes[0]))
	assert_false(c.uzyj_wsparcia(640, 480, null))
	assert_eq(c.wsparcie_cd, 0.0, "chybione wskazanie nie zużywa umiejętności")
	assert_eq(c.heroes[0].x, x)

func test_uleczenie_dokladnie_5_procent():
	var c := _walka("uleczenie", 4)
	var b := _do_wroga(c, 1100, true)
	for x in [[c.heroes[0], 200.0, 10.0], [c.heroes[1], 500.0, 25.0], [b, 2000.0, 100.0]]:
		var u: CUnit = x[0]
		u.max_hp = x[1]
		u.hp = 50.0
		c.wsparcie_cd = 0.0
		assert_true(c.uzyj_wsparcia(u.x, u.y, u))
		assert_almost_eq(u.hp, 50.0 + x[2], 0.001, "%s: 5%% z %d" % [u.nazwa, int(x[1])])
	b.hp = b.max_hp - 3.0
	c.wsparcie_cd = 0.0
	c.uzyj_wsparcia(b.x, b.y, b)
	assert_eq(b.hp, b.max_hp, "nie ponad maksimum")

func test_uleczenie_nie_wskrzesza_i_nie_zdejmuje_statusow():
	var c := _walka("uleczenie")
	var h: CUnit = c.heroes[0]
	h.hp = 20.0
	h.dodaj_status("trucizna", 1.0, 5.0)
	assert_true(c.uzyj_wsparcia(h.x, h.y, h))
	assert_true(h.ma_status("trucizna"))
	c.wsparcie_cd = 0.0
	h.hp = 0.0
	h.alive = false
	assert_false(c.uzyj_wsparcia(h.x, h.y, h))
	assert_eq(h.hp, 0.0)
	assert_eq(c.wsparcie_cd, 0.0)

func test_odnowienie_ogranicza_klikanie():
	for id in Data.wsparcie_ids():
		var c := _walka(id, 4)
		var b := _do_wroga(c, 1100, true)
		b.max_hp = 100000.0
		b.hp = 50000.0
		c.heroes[0].max_hp = 100000.0
		c.heroes[0].hp = 100000.0
		var ile := 0
		for i in 120:               # 12 s bardzo szybkiego klikania
			for k in 5:
				if c.uzyj_wsparcia(b.x, b.y - 60, b):
					ile += 1
			c.step(DT)
		assert_lte(ile, ceili(12.0 / float(c.wsparcie["odnowienie"])) + 1, id)
		assert_gt(ile, 1, id)

func test_samo_klikanie_nie_pokonuje_bossa():
	for id in Data.wsparcie_ids():
		var c := _walka(id, 4, "piwnice_carroburga", [Progression.bohater("borubar", 3, "", {}, 2)])
		while c.result == "" and c.time < 400.0:
			c.step(DT)
			c.events.clear()
			for e in c.enemies:
				if e.x < 1200 and c.uzyj_wsparcia(e.x, e.y - 40, e if id != "uleczenie" else c.heroes[0]):
					break
		assert_ne(c.result, "wygrana", id)

func test_prolog_bez_zmian():
	var c := Combat.new()
	c.setup(Game.druzyna(Data.adventure("prolog_wies")), Data.adventure("prolog_wies"), 1, Data.difficulty("normal"), 3, 0.0, "uleczenie")
	assert_eq(str(c.wsparcie["id"]), "piorun", "prolog zawsze z Piorunem")
	var e := _do_wroga(c, 1000)
	e.max_hp = 100.0
	e.hp = 100.0
	assert_true(c.uzyj_wsparcia(e.x, e.y - 30))
	assert_almost_eq(e.hp, 95.5, 0.001, "trzykrotna siła")
	assert_true(e.ma_status("ogluszenie"))
	assert_false(e.ma_status("spowolnienie"))
	assert_almost_eq(c.wsparcie_cd, 0.6, 0.001)

# ---------------------------------------------------------------- wybór i zapis
func _koszary_misja() -> BarracksScene:
	main = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	main.go("koszary")
	await wait_seconds(0.05)
	var k: BarracksScene = main.current
	k.idz("misja", {"id": "piwnice_carroburga"})
	await wait_seconds(0.1)
	return k

func test_wybor_przed_misja():
	var k := await _koszary_misja()
	assert_eq(Game.wsparcie(), "piorun", "domyślnie Piorun")
	for id in Data.wsparcie_ids():
		assert_not_null(k.znajdz("wsparcie_" + id), "karta " + id)
	assert_eq((k.find_child("ostrzezenie", true, false) as Label).text, "Uwaga! Uleczenie działa również na przeciwników.")
	k.znajdz("wsparcie_uleczenie").pressed.emit()
	await wait_seconds(0.1)
	assert_eq(Game.wsparcie(), "uleczenie")
	assert_eq((k.znajdz("wsparcie_uleczenie").get_parent().get_theme_stylebox("panel") as StyleBoxFlat).border_color, Gk.ZLOTO_J, "złota ramka")
	assert_ne((k.znajdz("wsparcie_piorun").get_parent().get_theme_stylebox("panel") as StyleBoxFlat).border_color, Gk.ZLOTO_J)
	Game.load_game()
	assert_eq(Game.wsparcie(), "uleczenie", "zapamiętane")
	assert_true(k.znajdz("btn_start").get_global_rect().end.y <= k.size.y, "przycisk startu mieści się na ekranie")

func test_ostrzezenie_o_strzelcach():
	Game.state["formacja"] = Game.state["formacja"].map(func(x): return x if x in ["ivo", "borubar"] else "")
	Game.wybierz_wsparcie("podmuch")
	assert_ne(KMisja._brak_dystansu(Data.adventure("piwnice_carroburga")), "")
	Game.wybierz_wsparcie("piorun")
	assert_eq(KMisja._brak_dystansu(Data.adventure("piwnice_carroburga")), "")

func test_stary_i_zepsuty_zapis():
	Game.save()
	var d := Save.read()
	d.erase("wsparcie")
	Save.write(d)
	assert_true(Game.load_game())
	assert_eq(Game.wsparcie(), "piorun")
	d["wsparcie"] = {"wybrane": "miotacz_ognia", "misja": 5, "gotowe_o": "x"}
	Save.write(d)
	assert_true(Game.load_game())
	assert_eq(Game.wsparcie(), "piorun")
	assert_eq(Game.state["wsparcie"]["misja"], {})

func test_wczytanie_nie_zeruje_odnowienia():
	Game.czas_testowy = 1000.0
	Game.rozpocznij_misje("piwnice_carroburga", "normal", "podmuch")
	Game.wsparcie_uzyte(4.0)
	Game.save()
	Game.czas_testowy = 1001.5
	Game.load_game()
	assert_almost_eq(Game.wsparcie_pozostalo(4.0), 2.5, 0.01)
	assert_eq(str(Game.state["wsparcie"]["misja"]["umiejetnosc"]), "podmuch", "wsparcie zapisane z misją")
	Game.czas_testowy = 0.0
	assert_lte(Game.wsparcie_pozostalo(4.0), 4.0, "cofnięty zegar nie blokuje")

# ---------------------------------------------------------------- ekran walki
func _bitwa(id: String, plansza: int = 0) -> BattleScene:
	Game.wybierz_wsparcie(id)
	main = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	main.go("bitwa", {"przygoda": "piwnice_carroburga", "plansza": plansza})
	await wait_seconds(0.1)
	return main.current

func test_wsparcie_stale_przez_cala_misje_i_odnowienie_miedzy_planszami():
	var b := await _bitwa("podmuch")
	assert_eq(str(b.sim.wsparcie["id"]), "podmuch")
	assert_eq(str(Game.state["wsparcie"]["misja"]["umiejetnosc"]), "podmuch")
	assert_eq((b.panel_ws.find_child("stan", true, false) as Label).text, "Gotowe")
	Game.wybierz_wsparcie("uleczenie")            # nawet gdyby zapisany wybór się zmienił
	b.sim.wsparcie_cd = 3.0
	b._start(1)
	assert_eq(str(b.sim.wsparcie["id"]), "podmuch")
	assert_almost_eq(b.sim.wsparcie_cd, 3.0, 0.01, "nowa plansza nie zeruje odnowienia")
	b._process(0.05)
	assert_string_contains((b.panel_ws.find_child("stan", true, false) as Label).text, "Odnowienie")

func test_wskazywanie_nakladajacych_sie_jednostek():
	var b := await _bitwa("uleczenie")
	b.set_process(false)
	var e := Progression.wrog("szczur", 1.0, 1.0)
	e.uid = 5001
	b.sim.enemies.append(e)
	var h: CUnit = b.heroes[0]
	var ah: Actor = b.aktorzy[h.uid]
	var ae := b._aktor_wroga(e)
	# szczur stoi tuż przed bohaterem (niżej na ekranie = bliżej gracza)
	ae.position = ah.position + Vector2(0, 6)
	var na_szczurze := Vector2.INF
	var tylko_bohater := Vector2.INF
	for y in range(-int(ah.wys), 6, 3):
		for x in range(-50, 51, 3):
			var p := ah.position + Vector2(x, y)
			if ae.trafiony(p) and ah.trafiony(p):
				na_szczurze = p
			elif ah.trafiony(p) and not ae.trafiony(p):
				tylko_bohater = p
	assert_eq(b.jednostka_pod(na_szczurze), e, "z przodu jest szczur - Uleczenie trafi w niego, bez taryfy ulgowej")
	assert_eq(b.jednostka_pod(tylko_bohater), h, "piksel samego bohatera wskazuje bohatera")
	ae.position.y = ah.position.y - 6
	assert_eq(b.jednostka_pod(na_szczurze - Vector2(0, 0)), h, "gdy szczur jest z tyłu, wygrywa bohater")
	e.hp = 1.0
	ae.position.y = ah.position.y + 6
	assert_true(b.uzyj_wsparcia(na_szczurze))
	assert_gt(e.hp, 1.0, "przeciwnik naprawdę uleczony")
	assert_null(b.jednostka_pod(Vector2(700, 200)), "puste miejsce")

func _klik(p: Vector2) -> void:
	for w in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = w
		ev.position = p
		ev.global_position = p
		get_viewport().push_input(ev, true)

func test_klik_w_interfejs_nie_uzywa_wsparcia():
	var b := await _bitwa("piorun")
	for c in [b.panel_ws, b.panel_celu, b.btn_tempo]:
		_klik((c as Control).get_global_rect().get_center())
		await wait_seconds(0.02)
		assert_eq(b.sim.wsparcie_cd, 0.0, "klik w %s" % c)
	b.sim.step(0.0)
	_klik(Vector2(640, 420))
	assert_gt(b.sim.wsparcie_cd, 0.0, "klik w pole bitwy działa")

func test_arena_ma_wybrane_wsparcie():
	var c := Combat.new()
	c.setup([Progression.bohater("ivo", 1, "", {}, 2)], Game.arena_przygoda("choragiew_skavenow"), 0, Data.difficulty("normal"), 1, 0.0, "uleczenie")
	assert_eq(str(c.wsparcie["id"]), "uleczenie")
	assert_true(c.uzyj_wsparcia(c.heroes[0].x, c.heroes[0].y, c.heroes[0]))

# ---------------------------------------------------------------- Odetta
func test_podpowiedzi_odetty():
	TutorialManager.wlaczony = true
	var k := await _koszary_misja()
	assert_eq(TutorialManager.id_otwartej(), "W01_wybor")
	assert_true(TutorialManager.rect_celu().has_area(), "strzałka ma cel")
	TutorialManager.zamknij()
	k.znajdz("wsparcie_uleczenie").pressed.emit()
	assert_eq(TutorialManager.id_otwartej(), "W02_uleczenie")
	assert_eq(TutorialManager.rect_celu(), k.znajdz("wsparcie_uleczenie").get_global_rect(), "strzałka na właściwej karcie")
	TutorialManager.zamknij()
	k.znajdz("wsparcie_podmuch").pressed.emit()
	assert_eq(TutorialManager.id_otwartej(), "W03_podmuch")
	TutorialManager.zamknij()
	k.znajdz("wsparcie_uleczenie").pressed.emit()
	assert_eq(TutorialManager.id_otwartej(), "", "tylko przy pierwszym wyborze")
