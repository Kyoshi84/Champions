extends GutTest
## Przepływ ekranów od prologu do Koszar - na prawdziwych scenach, z przyspieszonym czasem.

var main: Node
var _stara_sciezka: String

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_zapis.json"
	Save.delete_save()
	Game.new_game(false)
	main = load("res://scripts/main.gd").new()
	add_child_autofree(main)

func after_each():
	Save.delete_save()
	Save.save_path = _stara_sciezka

func zamknij_opowiesci(scena: Node) -> void:
	# przeklikuje plansze fabularne (przycisk na każdej stronie)
	for i in 12:
		var znaleziono := false
		if not is_instance_valid(scena):
			break
		for l in scena.get_children():
			if l is CanvasLayer and l.layer >= 40 and not l.is_queued_for_deletion():
				var btns := l.find_children("*", "Button", true, false)
				if not btns.is_empty():
					btns[0].pressed.emit()
					znaleziono = true
		await wait_frames(2)
		if not znaleziono:
			break

## Przycisk potwierdzenia w aktualnie otwartej ramce (pomija ramki już zamknięte, czekające na usunięcie).
func przycisk_ramki(scena: Node) -> Button:
	for l in scena.get_children():
		if l is CanvasLayer and l.layer >= 40 and not l.is_queued_for_deletion():
			var b := l.find_child("ramka_ok", true, false)
			if b != null and not b.is_queued_for_deletion():
				return b
	return null

func test_osiagniecia_z_menu_glownego():
	Game.ukoncz_prolog()
	Game.save()
	main.go("menu")
	await wait_frames(2)
	var b: Button = main.current.find_child("btn_osiągnięcia", true, false)
	assert_not_null(b, "w menu głównym jest przycisk Osiągnięcia")
	b.pressed.emit()
	await wait_frames(2)
	assert_true(main.current is BarracksScene)
	assert_eq(main.current.ekran(), "osiagniecia")
	main.current.wroc()
	await wait_frames(2)
	assert_true(main.current is MenuScene, "Wróć z osiągnięć otwartych z menu wraca do menu")

func test_menu_i_karczma():
	await wait_frames(2)
	assert_true(main.current is MenuScene)
	main.go("karczma")
	await wait_frames(2)
	var k: TavernScene = main.current
	assert_false(k.aktywna, "przed startem jest plansza fabularna")
	var ramka := przycisk_ramki(k)
	assert_not_null(ramka, "tekst fabuły jest w ramce z przyciskiem potwierdzenia")
	await zamknij_opowiesci(k)
	assert_true(k.aktywna, "po wstępie gra rusza")
	assert_eq(k.panel_przygody.tor.get_child_count(), 5, "karczma pokazuje tor prologu: 5 plansz")
	for i in 4000:
		k._process(0.05)
		if not k.sim.kufel.is_empty() and float(k.sim.kufel["T"]) - float(k.sim.kufel["t"]) < 1.2:
			for g in k.sim.klienci:
				if g["aktywny"] and absf(float(g["x"]) - float(k.sim.kufel["x1"])) < 120.0:
					k.sim.strzal(float(g["x"]))
					break
		if k.sim.koniec:
			break
	assert_true(k.sim.koniec, "karczma ukończona")
	await zamknij_opowiesci(k)
	await wait_frames(2)
	assert_true(main.current is BattleScene, "po karczmie od razu droga z Hufduhofu, bez menu i Koszar")
	assert_eq(main.current.adv_id, "prolog_wies")
	assert_eq(main.current.plansza, 1, "droga to plansza 2 tej samej przygody")

func test_prolog_wies_konczy_sie_w_koszarach():
	main.go("bitwa", {"przygoda": "prolog_wies", "trudnosc": "normal"})
	await wait_frames(2)
	var b: BattleScene = main.current
	assert_eq(b.heroes.size(), 1)
	assert_eq(b.heroes[0].id, "borubar")
	var najdalej := 0
	for i in 6000:
		if not is_instance_valid(b) or main.current != b:
			break
		b._process(0.1)
		najdalej = maxi(najdalej, b.plansza)
		if b.faza == "walka":
			var best: CUnit = null
			for e in b.sim.enemies:
				if e.alive and e.x < 1250 and (best == null or e.x < best.x):
					best = e
			if best != null:
				b.sim.uzyj_wsparcia(best.x, best.y - 30)
		elif b.faza == "pauza":
			break
	assert_eq(najdalej, 4, "Borubar dociera do Championa Chaosu (plansza 5)")
	assert_eq(b.adv["plansze"].size(), 5)
	assert_eq(b.sim.result, "przegrana", "i z nim przegrywa")
	assert_true(bool(Game.state["prolog_ukonczony"]))
	assert_true(Game.ma("borubar"), "po prologu Borubar dołącza do drużyny")
	await wait_seconds(2.0)          # chwila na upadek Borubara, potem zakończenie prologu
	await zamknij_opowiesci(b)
	await wait_frames(2)
	assert_true(main.current is BarracksScene, "po przegranej trafiamy do Koszar")

func test_koszary_i_pierwsza_przygoda():
	Game.ukoncz_prolog()
	Game.state["korony"] = 500
	main.go("koszary")
	await wait_frames(2)
	var k: BarracksScene = main.current
	assert_true(Game.w_formacji().has("ivo") and Game.w_formacji().has("borubar"), "Ivo i Borubar w formacji")
	assert_eq(Game.miejsca(), 4, "na start 3 pola z przodu i 1 w drugiej linii")
	assert_false(Game.ustaw("ivo", 0), "na zamknięte pole nie da się wejść")
	assert_true(Game.ustaw("ivo", 1), "przestawienie w formacji")
	assert_true(Game.kup("modraszka"))
	assert_ne(Game.pole_bohatera("modraszka"), -1, "Modraszka wchodzi na wolne pole")
	for id in Game.w_formacji():
		if not id in ["ivo", "borubar"]:
			Game.zdejmij(id)        # pierwszą przygodę idą sami Ivo i Borubar
	assert_true(Game.awansuj("ivo"))
	assert_eq(Game.poziom("ivo"), 2)
	k._buduj()
	await wait_frames(2)
	main.go("bitwa", {"przygoda": "piwnice_carroburga", "trudnosc": "normal"})
	await wait_frames(2)
	var b: BattleScene = main.current
	b.rng.seed = 11                 # stałe ziarno: poziom 2 i 1 przegrywa tu raz na ok. 200 losowych walk
	b._start(0)
	assert_eq(b.heroes.size(), 2)
	var korony := int(Game.state["korony"])
	for i in 9000:
		b._process(0.1)
		if b.faza == "walka":
			var best: CUnit = null
			for e in b.sim.enemies:
				if e.alive and e.x < 1250 and (best == null or e.x < best.x):
					best = e
			if best != null:
				b.sim.uzyj_wsparcia(best.x, best.y - 30)
		elif b.faza == "pauza":
			break
	assert_eq(b.sim.result, "wygrana", "Ivo + Borubar przechodzą Piwnice")
	assert_true(Game.ukonczona("piwnice_carroburga", "normal"))
	assert_gt(int(Game.state["korony"]), korony, "przygoda daje korony")
	assert_eq(Game.miejsca(), 4, "przygoda nie otwiera pól - wykupuje się je za korony")
	assert_true(Game.dostepna("trakt_do_hufduhofu", "normal"))
	assert_true(Game.dostepna("piwnice_carroburga", "hard"))
	# zapis i odczyt
	var k2 := int(Game.state["korony"])
	Game.new_game(false)
	assert_true(Game.load_game())
	assert_eq(int(Game.state["korony"]), k2, "zapis progresji działa")

func test_plansza_ukonczona_nie_zatrzymuje_walki():
	Game.ukoncz_prolog()
	Game.state["bohaterowie"]["ivo"]["poziom"] = 20
	main.go("bitwa", {"przygoda": "piwnice_carroburga", "trudnosc": "normal"})
	await wait_frames(2)
	var b: BattleScene = main.current
	var fazy_miedzy_planszami: Array = []
	var poprzednia := 0
	for i in 9000:
		b._process(0.1)
		if b.plansza != poprzednia:
			poprzednia = b.plansza
			fazy_miedzy_planszami.append(b.faza)
			assert_eq(b.tor_plansz.get_child_count() - b.tor_plansz.get_children().filter(func(c): return c.is_queued_for_deletion()).size(), 5, "tor pokazuje wszystkie plansze przygody")
		if b.faza == "pauza":
			break
		var best: CUnit = null
		for e in b.sim.enemies:
			if e.alive and e.x < 1250 and (best == null or e.x < best.x):
				best = e
		if best != null:
			b.sim.uzyj_wsparcia(best.x, best.y - 30)
	assert_eq(fazy_miedzy_planszami, ["walka", "walka", "walka", "walka"], "po każdej planszy walka trwa dalej bez pauzy")
	assert_eq(b.sim.result, "wygrana")
	assert_true(bool(b.sim.board.get("boss", false)), "przygoda kończy się planszą z bossem")

func test_liczby_i_smierc_bohatera_w_bitwie():
	Game.ukoncz_prolog()
	Game.kup("modraszka")
	main.go("bitwa", {"przygoda": "piwnice_carroburga", "trudnosc": "normal"})
	await wait_frames(2)
	var b: BattleScene = main.current
	Save.liczby = "wszystkie"
	var ev := {"typ": "obrazenia", "rodzaj": "wrecz", "krytyk": false}
	var cel: Actor = b.aktorzy[b.heroes[0].uid]
	b._pokaz_obrazenia([{"typ": "obrazenia", "uid": b.heroes[0].uid, "ile": 18.0, "rodzaj": "wrecz", "krytyk": false, "seria": 7},
		{"typ": "obrazenia", "uid": b.heroes[0].uid, "ile": 18.0, "rodzaj": "wrecz", "krytyk": false, "seria": 7},
		{"typ": "obrazenia", "uid": b.heroes[0].uid, "ile": 18.0, "rodzaj": "wrecz", "krytyk": false, "seria": 7}])
	assert_eq(b.liczby.wpisy.size(), 1, "trzy ciosy jednej serii = jedna liczba")
	assert_eq(str(b.liczby.wpisy[0]["txt"]), "18 ×3")
	b._pokaz_obrazenia([{"typ": "obrazenia", "uid": b.heroes[0].uid, "ile": 1.0, "rodzaj": "ogien", "krytyk": false, "seria": 0},
		{"typ": "obrazenia", "uid": b.heroes[0].uid, "ile": 1.0, "rodzaj": "ogien", "krytyk": false, "seria": 0}])
	assert_eq(b.liczby.wpisy.size(), 1, "ogień czeka na zbiorczą liczbę")
	b._zrzuc_dot()
	assert_eq(str(b.liczby.wpisy[1]["txt"]), "2", "ogień z 0,5 s zsumowany")
	Save.liczby = "krytyki"
	b._pokaz_obrazenia([{"typ": "obrazenia", "uid": b.heroes[0].uid, "ile": 5.0, "rodzaj": "wrecz", "krytyk": false, "seria": 8}])
	assert_eq(b.liczby.wpisy.size(), 2, "w trybie krytyków zwykłe ciosy są ukryte")
	b._pokaz_obrazenia([{"typ": "obrazenia", "uid": b.heroes[0].uid, "ile": 9.0, "rodzaj": "wrecz", "krytyk": true, "seria": 9}])
	assert_eq(b.liczby.wpisy.size(), 3, "krytyki widać")
	Save.liczby = "wszystkie"
	# śmierć bohatera: ciało i kałuża zostają, na kolejnej planszy nie wstaje
	var h: CUnit = b.heroes[0]
	h.hp = 0.0
	h.alive = false
	b._polegl(h.uid, cel)
	assert_eq(b.polegli.size(), 1, "pod poległym jest kałuża")
	await wait_seconds(1.2)
	assert_true(cel.martwy)
	b.sim.odpoczynek()
	b._start(1)
	assert_false(h.alive, "poległy nie wraca na kolejną planszę")
	assert_true(cel.martwy, "ciało nie wstaje")
	assert_false(b.kregi[h.uid].visible, "krąg pod poległym ukryty")

func test_wyjscie_z_misji_zuzywa_eliksir_i_przywozi_dostawe():
	Game.ukoncz_prolog()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	Game.state["generowane"]["gen_test_eliksir"] = GeneratorPrzedmiotow.generuj(rng, "eliksir", "gen_test_eliksir")
	Game.state["magazyn"].append("gen_test_eliksir")
	assert_true(Game.zaloz("ivo", "gen_test_eliksir"))
	var dostawa := int(Game.state["sklep"]["dostawa"])
	main.go("bitwa", {"przygoda": "piwnice_carroburga", "trudnosc": "normal"})
	await wait_frames(2)
	var przyciski: Array = main.current.hud.find_children("*", "Button", true, false).filter(func(x): return x.text == "Koszary")
	assert_eq(przyciski.size(), 1)
	przyciski[0].pressed.emit()
	await wait_frames(2)
	assert_true(main.current is BarracksScene)
	assert_false(Game.ekwipunek("ivo").has("eliksir"), "eliksir wypity mimo wyjścia w połowie")
	assert_eq(int(Game.state["sklep"]["dostawa"]), dostawa + 1, "misja rozegrana - nowa dostawa")

func test_widok_pamieta_zabitego_wroga():
	Game.ukoncz_prolog()
	main.go("bitwa", {"przygoda": "piwnice_carroburga", "trudnosc": "normal"})
	await wait_frames(2)
	var b: BattleScene = main.current
	for i in 300:
		if not b.sim.enemies.is_empty():
			break
		b._process(0.1)
	b._process(0.1)
	assert_false(b.sim.enemies.is_empty(), "wrogowie na planszy")
	var e: CUnit = b.sim.enemies[0]
	e.alive = false
	b.sim.enemies.erase(e)      # tak robi symulacja, zanim widok odczyta zdarzenie "smierc"
	assert_eq(b._jednostka(e.uid), e, "dźwięk śmierci i trafienia nadal zna zabitego")
