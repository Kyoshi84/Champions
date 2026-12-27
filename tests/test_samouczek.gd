extends GutTest
## Samouczek (TutorialManager + TutorialPanel): dane, kolejka, pauza, pominięcie, zapis i cały prolog z Odettą.

const ZDARZENIA := ["STAGE_STARTED", "TAVERN_STAGE", "ENEMY_SPAWNED", "HERO_DAMAGED", "POISON_ENEMY_SPAWNED", "HERO_POISONED",
	"STAGE_COMPLETED", "BOSS_SPAWNED", "HERO_DIED", "PROLOGUE_COMPLETED", "MISJA_OPENED", "WSPARCIE_WYBRANE", "BEZ_DOWODCY",
	"KOSZARY_OPENED", "ZBROJOWNIA_OPENED", "KOSZARY_HELP"]
const CELE := ["", "licznik", "cien_kufla", "gosc", "borubar", "przeciwnik", "boss", "bohater", "pasek_hp", "ikona_zatrucia",
	"umiejetnosc", "tor_plansz", "nastepna_plansza", "cel_misji", "wsparcie", "dowodca", "wsparcie_uleczenie", "wsparcie_podmuch",
	"lista_bohaterow", "stol", "zbrojownia", "pomoc", "magazyn"]

var main: Node
var _stara_sciezka: String
var scena: Node2D

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_samouczek.json"
	Save.delete_save()
	Game.new_game(false)
	TutorialManager.odlacz()
	TutorialManager.wlaczony = true

func after_each():
	TutorialManager.odlacz()
	TutorialManager.wlaczony = false
	Save.delete_save()
	Save.save_path = _stara_sciezka

var cel_atrapy := Rect2(600, 250, 60, 100)

func podlacz_atrape() -> Node2D:
	scena = Node2D.new()
	add_child_autofree(scena)
	TutorialManager.podlacz(scena, func(cel, _k):
		if cel == "_chronione":
			return []
		return cel_atrapy)
	return scena

func ok() -> void:
	var p: TutorialPanel = TutorialManager.panel
	assert_not_null(p, "panel otwarty")
	if p != null:
		p.btn_ok.pressed.emit()

func test_dane_samouczka_sa_kompletne():
	var ids := {}
	for w in TutorialManager.wpisy():
		var id := str(w.get("id", ""))
		assert_false(ids.has(id), "id podpowiedzi jest unikalne: " + id)
		ids[id] = true
		assert_true(str(w.get("zdarzenie", "")) in ZDARZENIA, "%s: znane zdarzenie" % id)
		assert_true(str(w.get("cel", "")) in CELE, "%s: znany cel strzałki" % id)
		assert_true(str(w.get("rodzaj", "")) in ["mechanika", "fabula", "pomoc"], "%s: rodzaj" % id)
		assert_ne(str(w.get("tekst", "")), "", "%s: ma treść" % id)
		var n := TutorialManager.narrator(str(w.get("narrator", "")))
		assert_false(n.is_empty(), "%s: narrator istnieje" % id)
		assert_true(ResourceLoader.exists(str(n.get("portret", ""))), "%s: portret narratora jest w zasobach" % id)
	for t in ["T01_kufel", "T02_droga", "T03_wrog", "T04_zywotnosc", "T05_truciciel", "T06_zatrucie", "T07_plansze", "T08_dalej",
			"T09_champion", "T10_smierc", "T11_koniec"]:
		assert_true(ids.has(t), "scenariusz zawiera " + t)
	# podpowiedzi z karczmy przeniesione bez zmian treści i w tej samej kolejności
	var stare := ["Barman rzuca kufle.", "Inni goście też chcą piwa!", "Strzelaj tuż przed tym", "Coraz większy tłok."]
	var karczma := ["T01_kufel", "T01_goscie", "T01_moment", "T01_tlok"]
	for i in 4:
		var w := TutorialManager.wpis(karczma[i])
		assert_true(str(w["tekst"]).begins_with(stare[i]), "podpowiedź karczmy %d zachowana" % (i + 1))
		assert_eq(int(w["warunek"]["etap"]), i, "i w tej samej kolejności")

func test_kolejka_jedna_naraz_wedlug_priorytetu_i_jednorazowo():
	podlacz_atrape()
	var pokazane: Array = []
	TutorialManager.pokazano.connect(func(id): pokazane.append(id))
	TutorialManager.zdarzenie("BOSS_SPAWNED", {"przygoda": "prolog_wies", "ma_ult": true})
	assert_eq(TutorialManager.id_otwartej(), "T09_champion", "najwyższy priorytet pierwszy")
	assert_eq(TutorialManager.kolejka.size(), 2, "reszta czeka w kolejce")
	assert_eq(scena.get_children().filter(func(c): return c is TutorialPanel).size(), 1, "jeden panel naraz")
	ok()
	ok()
	ok()
	assert_eq(pokazane, ["T09_champion", "T09_pancerz", "T09_ultimate"])
	assert_false(TutorialManager.czy_otwarty())
	TutorialManager.zdarzenie("BOSS_SPAWNED", {"przygoda": "prolog_wies", "ma_ult": true})
	assert_false(TutorialManager.czy_otwarty(), "każda podpowiedź pokazuje się tylko raz")
	TutorialManager.zdarzenie("HERO_DIED", {"przygoda": "piwnice_carroburga"})
	assert_false(TutorialManager.czy_otwarty(), "warunek: śmierć w prologu, nie w innej przygodzie")

func test_podpowiedz_wstrzymuje_scene_a_ok_wznawia():
	podlacz_atrape()
	TutorialManager.zdarzenie("HERO_DAMAGED", {"przygoda": "prolog_wies", "uid": 102})
	assert_true(TutorialManager.czy_otwarty())
	assert_eq(scena.process_mode, Node.PROCESS_MODE_DISABLED, "scena stoi: symulacja, liczniki, wrogowie, statusy")
	assert_true(TutorialManager.panel.can_process(), "panel działa mimo pauzy")
	assert_true(TutorialManager.blokuje_klik(), "klik w grze ignorowany")
	await wait_seconds(0.4)
	var p: TutorialPanel = TutorialManager.panel
	assert_eq(p.strzalka.cel, cel_atrapy, "strzałka bierze pozycję celu ze sceny")
	assert_true(p.ramka.get_global_rect().position.y > 360.0, "panel na dole ekranu")
	assert_false(p.ramka.get_global_rect().intersects(cel_atrapy), "i nie zasłania wskazywanego elementu")
	assert_eq(str(p.imie.text), "Odetta von Legershof")
	ok()
	assert_eq(scena.process_mode, Node.PROCESS_MODE_INHERIT, "po OK gra rusza")
	assert_true(TutorialManager.blokuje_klik(), "tuż po OK klik nadal nie jest strzałem")

func test_panel_ustepuje_miejsca_elementowi_na_dole():
	cel_atrapy = Rect2(40, 650, 230, 56)        # np. przycisk Ultimate w dolnym pasku
	podlacz_atrape()
	TutorialManager.zdarzenie("BOSS_SPAWNED", {"przygoda": "piwnice_carroburga", "ma_ult": true})
	assert_eq(TutorialManager.id_otwartej(), "T09_ultimate", "podpowiedź o Ultimate tam, gdzie drużyna je ma")
	await wait_seconds(0.4)
	var p: TutorialPanel = TutorialManager.panel
	assert_false(p.ramka.get_global_rect().intersects(cel_atrapy), "panel przenosi się w górę i nie zasłania przycisku")
	assert_true(p.strzalka.punkt()[1].y > 0.0, "strzałka wskazuje w dół na przycisk")
	cel_atrapy = Rect2(600, 250, 60, 100)

func test_pominiecie_zostawia_fabule_i_da_sie_zaczac_od_nowa():
	podlacz_atrape()
	TutorialManager.zdarzenie("HERO_DAMAGED", {"przygoda": "prolog_wies"})
	assert_not_null(TutorialManager.panel.btn_pomin, "przy podpowiedzi mechanicznej jest „Pomiń samouczek”")
	TutorialManager.panel.btn_pomin.pressed.emit()
	assert_true(TutorialManager.pominiety())
	assert_false(TutorialManager.czy_otwarty())
	TutorialManager.zdarzenie("ENEMY_SPAWNED", {"przygoda": "prolog_wies", "wrog": "szczur"})
	assert_false(TutorialManager.czy_otwarty(), "po pominięciu mechanika milczy")
	TutorialManager.zdarzenie("STAGE_STARTED", {"przygoda": "prolog_wies", "plansza": 1})
	assert_eq(TutorialManager.id_otwartej(), "T02_droga", "wydarzenia fabularne zostają")
	ok()
	TutorialManager.od_nowa()
	assert_false(TutorialManager.pominiety())
	TutorialManager.zdarzenie("STAGE_STARTED", {"przygoda": "prolog_wies", "plansza": 1})
	assert_eq(TutorialManager.id_otwartej(), "T02_droga", "od nowa: podpowiedzi wracają")

func test_postep_samouczka_w_zapisie_gry():
	podlacz_atrape()
	TutorialManager.zdarzenie("HERO_DAMAGED", {"przygoda": "prolog_wies"})
	ok()
	TutorialManager.ustaw_pominiety(true)
	Game.save()
	Game.new_game(false)
	assert_false(TutorialManager.pokazany("T04_zywotnosc"), "nowa gra = samouczek od początku")
	assert_true(Game.load_game())
	assert_true(TutorialManager.pokazany("T04_zywotnosc"), "odczyt pamięta pokazane podpowiedzi")
	assert_true(TutorialManager.pominiety(), "i decyzję o pominięciu")
	Save.write({"wersja": 1, "prolog_ukonczony": true, "korony": 5, "klejnoty": 0, "favor": 0.0, "bohaterowie": {}, "formacja": []})
	assert_true(Game.load_game(), "starszy zapis bez samouczka też się wczytuje")
	assert_false(TutorialManager.pominiety())
	assert_eq(TutorialManager.stan()["pokazane"], [])

func test_ok_nie_jest_strzalem_w_bitwie():
	Game.ukoncz_prolog()
	main = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	main.go("bitwa", {"przygoda": "prolog_wies", "trudnosc": "normal", "plansza": 1})
	await wait_frames(2)
	var b: BattleScene = main.current
	assert_eq(TutorialManager.id_otwartej(), "T02_droga", "na drodze Odetta wita od razu")
	var t := b.sim.time
	await wait_seconds(0.3)
	assert_eq(b.sim.time, t, "walka stoi, póki panel jest otwarty")
	ok()
	var klik := InputEventMouseButton.new()
	klik.button_index = MOUSE_BUTTON_LEFT
	klik.pressed = true
	klik.position = Vector2(700, 450)
	b._unhandled_input(klik)
	assert_eq(b.sim.wsparcie_cd, 0.0, "kliknięcie „OK” nie zostało strzałem z nieba")

## Cały prolog od wejścia do karczmy po Championa i Koszary - z panelami Odetty, tak jak zobaczy go gracz.
func test_caly_prolog_z_odetta():
	main = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	await wait_frames(2)
	main.go("karczma")
	await wait_frames(2)
	var pokazane: Array = []
	var bez_celu: Array = []
	var pauza_ok := [true]
	TutorialManager.pokazano.connect(func(id):
		pokazane.append(id)
		var w := TutorialManager.wpis(id)
		if str(w.get("cel", "")) != "" and not TutorialManager.rect_celu().has_area():
			bez_celu.append(id))
	var k: TavernScene = main.current
	await zamknij_fabule(k)
	for i in 6000:
		if TutorialManager.czy_otwarty():
			await sprawdz_pauze_i_zamknij(k, pauza_ok)
			continue
		k._process(0.05)
		if not k.sim.kufel.is_empty() and float(k.sim.kufel["T"]) - float(k.sim.kufel["t"]) < 1.2:
			for g in k.sim.klienci:
				if g["aktywny"] and absf(float(g["x"]) - float(k.sim.kufel["x1"])) < 120.0:
					k.sim.strzal(float(g["x"]))
					break
		if k.sim.koniec:
			break
	assert_true(k.sim.koniec, "karczma ukończona")
	await zamknij_fabule(k)
	await wait_frames(2)
	var b: BattleScene = main.current
	assert_true(b is BattleScene, "z karczmy prosto na drogę")
	assert_eq(b.plansza, 1)
	for i in 9000:
		if not is_instance_valid(b) or main.current != b:
			break
		if TutorialManager.czy_otwarty():
			await sprawdz_pauze_i_zamknij(b, pauza_ok)
			continue
		b._process(0.1)
		if b.faza == "walka":
			var best: CUnit = null
			# Truciciela (i wrogów obok niego - piorun trafia obszarowo) zostawiamy w spokoju, aż zatruje Borubara
			var chroniony: CUnit = null
			if not TutorialManager.pokazany("T06_zatrucie"):
				for e in b.sim.enemies:
					if e.alive and e.id == "szczur_truciciel":
						chroniony = e
			for e in b.sim.enemies:
				if chroniony != null and Vector2(e.x, e.y).distance_to(Vector2(chroniony.x, chroniony.y)) < 150.0:
					continue
				if e.alive and e.x < 1250 and (best == null or e.x < best.x):
					best = e
			if best != null:
				b.sim.uzyj_wsparcia(best.x, best.y - 30)
		elif b.faza == "pauza":
			break
	assert_eq(b.plansza, 4, "dochodzimy do Championa")
	assert_eq(b.sim.result, "przegrana", "Champion zamyka prolog")
	# upadek Borubara, słowa Odetty, zakończenie prologu, Koszary
	for i in 200:
		if not is_instance_valid(b) or main.current != b:
			break
		if TutorialManager.czy_otwarty():
			await sprawdz_pauze_i_zamknij(b, pauza_ok)
		else:
			await zamknij_fabule(b, 1)
			await wait_frames(3)
	assert_true(main.current is BarracksScene, "po prologu dalsza gra w Koszarach")
	gut.p("Odetta: " + ", ".join(pokazane))
	for id in ["T01_wstep", "T01_kufel", "T01_goscie", "T01_moment", "T01_tlok", "T02_droga", "T03_wrog", "T04_zywotnosc",
			"T05_truciciel", "T06_zatrucie", "T03_strzelcy", "T07_plansze", "T07_lup", "T08_dalej", "T03_sfora", "T09_champion",
			"T09_pancerz", "T10_smierc", "T10_zasady", "T11_koniec"]:
		assert_eq(pokazane.count(id), 1, "podpowiedź %s pokazana dokładnie raz" % id)
	assert_false(pokazane.has("T09_ultimate"), "Borubar nie ma Ultimate - bez tej podpowiedzi")
	for a in [["T01_tlok", "T02_droga"], ["T02_droga", "T03_wrog"], ["T05_truciciel", "T06_zatrucie"], ["T07_plansze", "T07_lup"],
			["T07_lup", "T08_dalej"], ["T09_champion", "T09_pancerz"], ["T10_smierc", "T10_zasady"], ["T10_zasady", "T11_koniec"]]:
		assert_lt(pokazane.find(a[0]), pokazane.find(a[1]), "%s przed %s" % a)
	assert_eq(pokazane.back(), "T11_koniec", "Odetta zamyka prolog")
	assert_eq(bez_celu, [], "złota strzałka zawsze znalazła wskazywany element")
	assert_true(pauza_ok[0], "każda podpowiedź wstrzymała grę")
	assert_true(Game.load_game())
	assert_eq(TutorialManager.stan()["pokazane"].size(), pokazane.size(), "postęp samouczka zapisany z grą")

func sprawdz_pauze_i_zamknij(sc: Node, pauza_ok: Array) -> void:
	var t := -1.0
	if sc is BattleScene and sc.sim != null:
		t = sc.sim.time
	elif sc is TavernScene:
		t = sc.sim.time
	await wait_seconds(0.06)
	if sc.can_process():
		pauza_ok[0] = false
	if sc is BattleScene and sc.sim != null and sc.sim.time != t:
		pauza_ok[0] = false
	if sc is TavernScene and sc.sim.time != t:
		pauza_ok[0] = false
	ok()
	await wait_frames(1)

func zamknij_fabule(sc: Node, ile: int = 12) -> void:
	for i in ile:
		if not is_instance_valid(sc):
			return
		var jest := false
		for l in sc.get_children():
			if l is CanvasLayer and l.layer >= 40 and l.layer < 60 and not l.is_queued_for_deletion():
				var btns := l.find_children("*", "Button", true, false)
				if not btns.is_empty():
					btns[0].pressed.emit()
					jest = true
		await wait_frames(2)
		if not jest:
			return

# ---------------------------------------------------------------- głos Odetty
func test_kazda_wypowiedz_odetty_ma_nagranie_albo_znacznik_braku():
	var id_wpisow: Array = []
	for w in TutorialManager.wpisy():
		if str(w["narrator"]) != "odetta":
			continue
		if bool(w.get("bez_nagrania", false)):        # jawnie czeka na nagranie; po dodaniu pliku znacznik trzeba usunąć
			assert_false(ResourceLoader.exists("res://assets/audio/glos/odetta/%s.ogg" % w["id"]), "nagranie już jest - usuń 'bez_nagrania': %s" % w["id"])
			continue
		id_wpisow.append(str(w["id"]))
		var st = load("res://assets/audio/glos/odetta/%s.ogg" % w["id"])
		assert_true(st is AudioStreamOggVorbis, "nagranie %s" % w["id"])
		if st is AudioStreamOggVorbis:
			assert_false(st.loop, "bez pętli: %s" % w["id"])
			assert_between(str(w["tekst"]).length() / st.get_length(), 8.0, 20.0, "długość pasuje do tekstu: %s" % w["id"])
	assert_gt(id_wpisow.size(), 0)

func test_glos_startuje_z_panelem_i_milknie_po_ok():
	podlacz_atrape()
	TutorialManager.zdarzenie("BOSS_SPAWNED", {"przygoda": "prolog_wies", "ma_ult": false})
	assert_eq(Audio.mowi, "T09_champion")
	assert_true(Audio._narrator.playing, "głos gra, choć scena stoi")
	await wait_seconds(0.5)
	assert_almost_eq(Audio._tlo, Audio.PRZYCISZENIE, 0.01, "muzyka ściszona")
	ok()
	assert_eq(Audio.mowi, "T09_pancerz", "OK przechodzi do następnej wypowiedzi")
	await wait_seconds(0.3)
	assert_true(Audio._narrator.playing, "wyciszanie poprzedniej nie ucina nowej")
	assert_eq(Audio._narrator.volume_db, 0.0)
	ok()
	assert_eq(Audio.mowi, "")
	await wait_seconds(0.5)
	assert_false(Audio._narrator.playing, "po zamknięciu panelu cisza")
	assert_almost_eq(Audio._tlo, 1.0, 0.01, "muzyka wraca")

func test_wyjscie_ze_sceny_ucisza_a_brak_nagrania_nie_psuje_panelu():
	podlacz_atrape()
	TutorialManager.zdarzenie("HERO_DAMAGED", {"przygoda": "prolog_wies", "uid": 1})
	assert_eq(Audio.mowi, "T04_zywotnosc")
	TutorialManager.odlacz()
	assert_eq(Audio.mowi, "")
	assert_false(Audio.mow("odetta", "nie_ma_takiej"))
