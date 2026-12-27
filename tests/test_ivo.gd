extends GutTest
## Ivo: nowe klatki, seria ciosów i moment trafienia (docs/ANALIZA_IVO.md).

const FOLDER := "res://assets/characters/ivo"
const KLIPY := {"idle": 6, "walk": 8, "attack": 7, "attack_2": 7, "attack_heavy": 8, "ultimate": 9, "order": 8, "hurt": 3, "death": 8}

var _stara_sciezka: String

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_zapis_ivo.json"
	Game.new_game(false)
	Game.ukoncz_prolog()

func after_each():
	Save.delete_save()
	Save.save_path = _stara_sciezka

func _aktor(id: String) -> Actor:
	var h := Data.hero(id)
	var a := Actor.new()
	add_child_autofree(a)
	a.setup(str(h["grafika"]), "east", h["placeholder"], id, false)
	return a

func test_klatki_i_czasy():
	var meta := Art.sprite_meta(FOLDER)
	var kl := Art.animacje(FOLDER, "east")
	for a in KLIPY:
		assert_eq(kl.get(a, []).size(), KLIPY[a], a + ": liczba klatek")
		assert_eq((meta["czasy"][a] as Array).size(), KLIPY[a], a + ": czas każdej klatki")
		for t in kl.get(a, []):
			assert_eq(t.get_size(), Vector2(meta["canvas"][0], meta["canvas"][1]), a + ": wspólne płótno")

func test_portret_i_sylwetka():
	var t: Texture2D = load(str(Data.hero("ivo")["portret"]))
	assert_gt(t.get_height(), 1000, "pełna postać w dużej rozdzielczości")
	assert_true(t.get_image().has_mipmaps(), "małe portrety bez ziarna")
	assert_eq(Data.hero("ivo")["sylwetka"], Data.hero("ivo")["portret"])

func test_trafienie_przed_wyhamowaniem():
	var a := _aktor("ivo")
	for klip in {"attack": 0.22, "attack_2": 0.22, "attack_heavy": 0.35}:
		var s: float = a.czas_ciosu(klip) * a.moment_trafienia(klip)
		assert_almost_eq(s, {"attack": 0.22, "attack_2": 0.22, "attack_heavy": 0.35}[klip], 0.001, klip + ": moment trafienia")
		assert_gt(s, Actor.DOSKOK_S, klip + ": cios trafia po wylądowaniu, nie w locie")
		assert_lt(a.klatka_trafienia(klip), KLIPY[klip] - 1, klip + ": po trafieniu jest wyhamowanie")
	# bez pola "trafienie" nadal trafia ostatnia klatka
	var m := _aktor("mortimer")
	assert_eq(m.klatka_trafienia("attack"), 3)
	assert_almost_eq(m.moment_trafienia("attack"), 320.0 / 540.0, 0.001)

func test_seria_ciosow():
	var a := _aktor("ivo")
	assert_eq([a.nastepny_cios(), a.nastepny_cios(), a.nastepny_cios()], ["attack", "attack_2", "attack"], "dwa różne ciosy na przemian")
	a.nowa_seria()
	assert_eq(a.nastepny_cios(), "attack", "po Super Ciosie seria od początku")
	var m := _aktor("thomas")
	assert_eq([m.nastepny_cios(), m.nastepny_cios()], ["attack", "attack"], "kto nie ma drugiego ciosu, uderza jak dotąd")

func test_umiejetnosci_maja_wlasne_klipy():
	var klip := {}
	for u in Data.hero("ivo")["umiejetnosci"]:
		klip[u["id"]] = str(u.get("animacja", ""))
	assert_eq(klip["super_cios"], "attack_heavy")
	assert_eq(klip["okrzyk_gwardii"], "ultimate")
	var a := _aktor("ivo")
	for k in ["attack", "attack_2", "attack_heavy", "ultimate", "order"]:
		a.play(k, false, 0.5)
		assert_true(a.w_ciosie(), k + ": marsz i spoczynek nie przerywają")

func test_walka_gra_serie_i_gest_rozkazu():
	Game.state["bohaterowie"]["ivo"]["poziom"] = 6
	Game.wybierz_dowodce("ivo")
	Game.save()
	var main: Node = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	await wait_frames(1)
	main.go("bitwa", {"przygoda": "piwnice_carroburga", "trudnosc": "normal"})
	await wait_frames(2)
	var b: BattleScene = main.current
	var h: CUnit = b.heroes.filter(func(x): return x.id == "ivo")[0]
	var a: Actor = b.aktorzy[h.uid]
	assert_eq(a.anim, "order", "dowódca daje znak na początku planszy")
	var ciosy: Array = []
	var ost := ""
	Engine.time_scale = 6.0
	for i in 2400:
		await get_tree().process_frame      # doskok prowadzi tween, więc potrzebne prawdziwe klatki
		if a.anim != ost:
			ost = a.anim
			if ost in ["attack", "attack_2", "attack_heavy"]:
				ciosy.append(ost)
		if ciosy.size() >= 3 or not h.alive:
			break
	Engine.time_scale = 1.0
	assert_eq(ciosy, ["attack", "attack_2", "attack_heavy"], "seria: z góry, od dołu, Super Cios")
