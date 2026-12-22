extends GutTest
## Rewizja 22.12.2026: odporny zapis, ranking, powtórka po porażce, płynny ruch i skutki ciosu w chwili trafienia.

var main: Node
var _stara_sciezka: String

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_rewizja.json"
	Save.delete_save()
	Game.new_game(false)

func after_each():
	Game.czas_testowy = -1.0
	Save.delete_save()
	var zly := Save.save_path + ".uszkodzony"
	if FileAccess.file_exists(zly):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(zly))
	Save.save_path = _stara_sciezka

func bitwa(przygoda: String = "piwnice_carroburga") -> BattleScene:
	Game.ukoncz_prolog()
	main = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	main.go("bitwa", {"przygoda": przygoda, "trudnosc": "normal"})
	await wait_frames(2)
	return main.current

func zepsuj(p: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string('{"korony": 12')
	f.close()

# ---------------------------------------------------------------- zapis
func test_uszkodzony_zapis_wraca_z_kopii():
	Game.state["korony"] = 100
	Game.save()
	Game.state["korony"] = 200
	Game.save()
	zepsuj(Save.save_path)
	assert_true(Save.has_save())
	assert_true(Game.load_game(), "gra wczytuje kopię")
	assert_eq(int(Game.state["korony"]), 100, "kopia = poprzedni zapis")
	Game.state["korony"] = 300
	Game.save()
	assert_eq(int(Save._czytaj(Save.save_path)["korony"]), 300)
	assert_eq(int(Save._czytaj(Save.sciezka_kopii())["korony"]), 100, "uszkodzony plik nie zastąpił dobrej kopii")

func test_zapis_z_nieznanymi_i_zepsutymi_danymi():
	Save.write({"bohaterowie": {"ivo": {"poziom": 999, "ekwipunek": {"helm": "nie_ma_takiego"}}, "duch": {"poziom": 3}},
		"formacja": ["", "ivo", "duch", "ivo"], "magazyn": ["nie_ma", "szyszak"], "korony": -50, "postep": "tekst", "ranking": 7})
	assert_true(Game.load_game())
	assert_eq(int(Game.state["korony"]), 0)
	assert_eq(Game.poziom("ivo"), Progression.max_poziom())
	assert_false(Game.ma("duch"), "nieznany bohater znika")
	assert_eq(Game.w_formacji().count("ivo"), 1, "bez dubletów w szyku")
	assert_eq(Game.state["magazyn"], ["szyszak"])
	assert_true(Game.ekwipunek("ivo").is_empty())
	assert_true(Game.state["postep"] is Dictionary, "pole o złym typie zostaje domyślne")

func test_cofniety_zegar_nie_wiezi_w_lazarecie():
	Game.state["bohaterowie"]["ivo"].merge({"polegly": true, "polegly_do": 1000180.0, "hp": 0.0, "hp_czas": 1000000.0}, true)
	Game.czas_testowy = 1000.0
	assert_lte(Game.czas_do_zdrowia("ivo"), 180.0, "najwyżej pełny pobyt")
	Game.czas_testowy = 1200.0
	assert_false(Game.polegly("ivo"))

func test_ranking_trzyma_rekord_bossa():
	Game.zapisz_ranking("piwnice_carroburga", "hardcore", 5, 90.0, ["ivo"])
	for i in 80:
		Game.zapisz_ranking("piwnice_carroburga", "hardcore", 1, 10.0 + i * 0.1, ["ivo"])
	assert_almost_eq(float(Game.rekord("piwnice_carroburga").get("czas", 0.0)), 90.0, 0.01, "szybkie plansze 1 nie wypychają czasu z bossem")
	assert_eq(Game.state["ranking"].size(), Game.RANKING_NA_PLANSZE + 1)

func test_nowa_gra_pyta_przed_skasowaniem_postepu():
	Game.ukoncz_prolog()
	Game.state["korony"] = 777
	Game.save()
	main = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	await wait_frames(2)
	var m: MenuScene = main.current
	(m.find_child("btn_nowa", true, false) as Button).pressed.emit()
	await wait_frames(2)
	assert_true(main.current == m, "samo dotknięcie nie zaczyna nowej gry")
	assert_eq(int(Save.read()["korony"]), 777)
	var okno := m.find_child("potwierdzenie", true, false)
	assert_not_null(okno)
	okno.find_children("*", "Button", true, false)[1].pressed.emit()
	await wait_frames(2)
	assert_true(main.current is TavernScene, "po potwierdzeniu rusza nowa gra")

# ---------------------------------------------------------------- walka i animacje
func test_powtorka_podnosi_postacie_mimo_trwajacego_upadku():
	var b: BattleScene = await bitwa()
	var h: CUnit = b.heroes[0]
	var a: Actor = b.aktorzy[h.uid]
	h.alive = false
	b._polegl(h.uid, a)
	await wait_seconds(0.3)          # upadek w toku
	h.alive = true
	h.hp = h.max_hp
	b._wskrzes_widok()
	b._start(0)
	b.faza = "pauza"                 # sprawdzamy sam widok
	await wait_seconds(1.5)
	assert_false(a.martwy)
	assert_true(a.visible)
	assert_almost_eq(a.position.y, (b.dom[h.uid] as Vector2).y, 0.5, "ciało nie tonie po wskrzeszeniu")
	assert_almost_eq(a.rotation, 0.0, 0.01)

func test_skutek_ciosu_widac_w_chwili_trafienia():
	var b: BattleScene = await bitwa()
	var h: CUnit = b.heroes[0]
	b.faza = "pauza"
	b._plan.clear()
	var e := Progression.wrog("szczur", 1.0, 1.0)
	e.uid = 5000
	e.x = 520.0
	e.y = 410.0
	var a := b._aktor_wroga(e)
	b.sim.events = [
		{"typ": "atak", "od": h.uid, "do": 5000, "rodzaj": "wrecz", "specjalny": "", "pocisk": "", "dzwiek": "hit", "promien": 0.0, "seria": 9},
		{"typ": "obrazenia", "uid": 5000, "ile": 12.0, "rodzaj": "wrecz", "krytyk": false, "seria": 9},
		{"typ": "smierc", "uid": 5000, "team": 1}]
	b.liczby.wpisy.clear()
	b._zdarzenia()
	assert_false(a.martwy, "wróg nie pada, zanim dosięgnie go miecz")
	assert_eq(b.liczby.wpisy.size(), 0)
	b._wykonaj_plan(1.0)
	assert_true(a.martwy, "pada w chwili trafienia")
	assert_eq(b.liczby.wpisy.size(), 1, "razem z liczbą obrażeń")

func test_ruch_wroga_jest_rowny_w_kazdej_klatce():
	var b: BattleScene = await bitwa()
	for h in b.heroes:
		h.cd = 99.0                  # nikt nie strzela do idących wrogów
	b.set_process(false)
	for i in 120:
		b._process(1.0 / 60.0)
	var a: Actor = null
	for e in b.sim.enemies:
		if e.zachowanie == "wrecz" and not e.w_kontakcie:
			a = b.aktorzy[e.uid]
	assert_not_null(a)
	var kroki: Array = []
	var x := a.position.x
	for i in 24:
		b._process(1.0 / 60.0)
		kroki.append(x - a.position.x)
		x = a.position.x
	assert_almost_eq(float(kroki.max()), float(kroki.min()), 0.05, "bez szarpania co krok symulacji")
	assert_gt(float(kroki.min()), 0.5)

func test_kazdy_bohater_i_wrog_rusza_sie_przy_ataku():
	var definicje: Array = Data.heroes["bohaterowie"].values() + Data.enemies["wrogowie"].values()
	for d in definicje:
		var wrog: bool = not d.has("odblokowanie")
		var a := Actor.new()
		add_child_autofree(a)
		a.setup(str(d.get("grafika", "")), "west" if wrog else "east", d.get("placeholder", {}), "", wrog)
		a.set_process(false)
		a.play("attack", false, a.czas_ciosu())
		assert_eq(a.anim, "attack")
		assert_between(a.moment_trafienia(), 0.2, 0.9)
		if not a.ma_klatki("attack"):
			a._t = a._czas_jednorazowy * 0.3
			var zamach: Vector2 = a._poza()[0]
			a._t = a._czas_jednorazowy * 0.5
			assert_ne(zamach, a._poza()[0], "%s ma ruch zastępczy" % str(d.get("grafika", "")))

func test_przyciski_ultimate_nie_zaslaniaja_tempa():
	Game.ukoncz_prolog()
	for id in Data.hero_ids():
		Game._odblokuj(id)
		Game.state["bohaterowie"][id]["poziom"] = Progression.max_poziom()
	Game.state["pola"] = range(10)
	Game._auto_formacja()
	var b: BattleScene = await bitwa()
	await wait_frames(2)
	assert_gte(b.ult_btns.size(), 6)
	for x in b.ult_btns.values():
		assert_false((x as Control).get_global_rect().intersects(b.btn_tempo.get_global_rect()), "Ultimate nie nachodzi na Tempo")
