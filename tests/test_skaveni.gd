extends GutTest
## Skaveni: dwa wyglądy Szczura (te same cechy), Szczur Sztandarowy z aurą Sztandar Klanu i karta wroga na Arenie.

const ANIM := ["idle", "walk", "attack", "hurt", "death"]

func _adv(sklad: Array) -> Dictionary:
	var adv := Game.arena_przygoda("choragiew_skavenow")
	adv["plansze"][0]["dowodca"] = ""          # tu sprawdzamy samą aurę sztandaru, bez Rozkazu
	adv["plansze"][0]["sklad"] = sklad
	return adv

func _druzyna() -> Array:
	return [Progression.bohater("borubar", 1, "", {}, 2)]

func test_szczur_ma_dwa_wyglady_z_kompletem_animacji():
	var def := Data.enemy("szczur")
	var g := Data.grafiki_wroga(def)
	assert_eq(g.size(), 2, "ostrze z tarczą i buzdygan z tarczą")
	for folder in g + [str(Data.enemy("szczur_sztandarowy").get("grafika", "")), str(Data.enemy("szczur_mag").get("grafika", ""))]:
		for a in ANIM:
			assert_gt(Art.frames(str(folder), a, "west").size(), 1, "%s: %s" % [folder, a])
	assert_ne(Data.grafika_wroga(def, 1), Data.grafika_wroga(def, 2), "sąsiedzi wyglądają różnie")
	assert_eq(Data.grafika_wroga(Data.enemy("szczur_mag"), 7), str(Data.enemy("szczur_mag")["grafika"]), "wróg bez wariantów - zwykła grafika")

func test_sztandar_klanu_chroni_sasiednich_wojownikow_na_arenie():
	# sztandarowy na polu 7 (tylny rząd, środek); szczury: 2 (przed nim), 1 (po skosie), 4 (daleko), mag 6 (obok, ale to nie wojownik)
	var sklad := ["", "szczur", "szczur", "", "szczur", "", "szczur_mag", "szczur_sztandarowy", "", ""]
	var c := Combat.new()
	c.setup(_druzyna(), _adv(sklad), 0, Data.difficulty("normal"), 3)
	c.step(0.1)
	var po_polu := {}
	for e in c.enemies:
		po_polu[e.slot] = e
	assert_almost_eq(float(po_polu[2].aury.get("redukcja", 0.0)), 0.2, 0.001, "szczur przed sztandarem")
	assert_almost_eq(float(po_polu[1].aury.get("redukcja", 0.0)), 0.2, 0.001, "szczur po skosie (CP 40 = sąsiednie i po skosie)")
	assert_eq(float(po_polu[4].aury.get("redukcja", 0.0)), 0.0, "szczur daleko od sztandaru")
	assert_eq(float(po_polu[6].aury.get("redukcja", 0.0)), 0.0, "mag nie jest wojownikiem")
	assert_eq(float(po_polu[7].aury.get("redukcja", 0.0)), 0.0, "sztandarowy nie chroni sam siebie")
	# gdy sztandarowy padnie, ochrona znika
	po_polu[7].alive = false
	po_polu[7].hp = 0.0
	c.step(0.1)
	assert_eq(float(po_polu[2].aury.get("redukcja", 0.0)), 0.0, "bez sztandaru nie ma ochrony")

func test_sztandar_klanu_poza_arena_dziala_w_promieniu():
	var c := Combat.new()
	c.setup(_druzyna(), Data.adventure("piwnice_carroburga"), 0, Data.difficulty("normal"), 3)
	c.enemies.clear()
	var s := Progression.wrog("szczur_sztandarowy", 1.0, 1.0)
	var blisko := Progression.wrog("szczur", 1.0, 1.0)
	var daleko := Progression.wrog("szczur", 1.0, 1.0)
	s.x = 1000.0; s.y = 480.0
	blisko.x = 1080.0; blisko.y = 520.0
	daleko.x = 1300.0; daleko.y = 480.0
	for e in [s, blisko, daleko]:
		e.px = e.x
		e.py = e.y
	c.enemies = [s, blisko, daleko]
	c._aury_wrogow()
	assert_almost_eq(float(blisko.aury.get("redukcja", 0.0)), 0.2, 0.001)
	assert_eq(float(daleko.aury.get("redukcja", 0.0)), 0.0)

func test_karta_wroga_z_areny():
	Save.save_path = "user://test_zapis_skaveni.json"
	Save.delete_save()
	Game.new_game(false)
	Game.ukoncz_prolog()
	var main: Node = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	main.go("koszary", {"ekran": "wrog", "parametry": {"id": "szczur_sztandarowy"}})
	await wait_frames(2)
	var k: BarracksScene = main.current
	assert_eq(k.ekran(), "wrog")
	assert_eq(k.tytul_ekranu(k.stos.size() - 1), "Szczur Sztandarowy")
	var teksty := ""
	for l in k.find_children("*", "Label", true, false):
		teksty += (l as Label).text + "\n"
	assert_string_contains(teksty, "Sztandar Klanu")
	assert_string_contains(teksty, "Szczur")
	assert_eq(k.find_children("wyglad*", "TextureRect", true, false).size(), 1)
	k.wroc()
	await wait_frames(2)
	main.go("koszary", {"ekran": "wrog", "parametry": {"id": "szczur"}})
	await wait_frames(2)
	k = main.current
	assert_eq(k.find_children("wyglad*", "TextureRect", true, false).size(), 2, "oba wyglądy szczura")
	Save.delete_save()
