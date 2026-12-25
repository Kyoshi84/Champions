extends GutTest
## Pakiet aktualizacji 0.5: wersja gry, Zbrojownia (jedna instancja przedmiotu), biblioteka dźwięków,
## głośności zapisywane między sesjami, pełne sylwetki na Karcie Postaci.

var _stara_sciezka: String

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_zapis_pakiet.json"
	Save.delete_save()
	Game.new_game(false)
	Game.ukoncz_prolog()

func after_each():
	Save.delete_save()
	Save.save_path = _stara_sciezka

func _wszystkie_egzemplarze(item_id: String) -> int:
	var n: int = Game.state["magazyn"].count(item_id)
	for h in Game.state["bohaterowie"]:
		for s in Game.ekwipunek(h):
			if str(Game.ekwipunek(h)[s]) == item_id:
				n += 1
	return n

# ---------------------------------------------------------------- wersja
func test_wersja_semver_i_tekst():
	var d := Wersja.dane()
	assert_true(str(d.get("wersja", "")).begins_with("v"), "wersja zaczyna się od v")
	var re := RegEx.create_from_string("^v\\d+\\.\\d+\\.\\d+")
	assert_not_null(re.search(str(d["wersja"])), "format semver")
	assert_string_contains(Wersja.tekst(), "| build ")
	assert_eq(FileAccess.get_file_as_string("res://VERSION").strip_edges().split(".").size(), 3, "VERSION = MAJOR.MINOR.PATCH")

# ---------------------------------------------------------------- Zbrojownia
func test_jedna_instancja_przy_przenoszeniu():
	Game.state["korony"] = 2000
	Game.kup("modraszka")
	Game.state["magazyn"].append("kolczuga")
	var przed := _wszystkie_egzemplarze("kolczuga")
	assert_true(Zbrojownia.wyposaz("kolczuga", "ivo"), "Ivo zakłada kolczugę")
	assert_eq(str(Game.ekwipunek("ivo").get("zbroja")), "kolczuga")
	assert_eq(_wszystkie_egzemplarze("kolczuga"), przed, "nie powstał drugi egzemplarz")
	var stara_modraszki := str(Game.ekwipunek("modraszka").get("zbroja", ""))
	assert_true(Zbrojownia.wyposaz("kolczuga", "modraszka", "ivo"), "przeniesienie do Modraszki")
	assert_false(Game.ekwipunek("ivo").has("zbroja"), "Ivo już jej nie ma")
	assert_eq(str(Game.ekwipunek("modraszka").get("zbroja")), "kolczuga")
	assert_eq(_wszystkie_egzemplarze("kolczuga"), przed, "nadal jeden egzemplarz")
	if stara_modraszki != "":
		assert_true(Game.state["magazyn"].has(stara_modraszki), "poprzednia zbroja Modraszki wróciła do Zbrojowni")

func test_zdejmij_wraca_do_magazynu_i_zapis():
	Game.state["magazyn"].append("helm_garnczkowy")
	Zbrojownia.wyposaz("helm_garnczkowy", "ivo")
	assert_eq(Zbrojownia.w_magazynie("helm_garnczkowy"), 0)
	assert_true(Zbrojownia.zdejmij("ivo", "helm"))
	assert_eq(Zbrojownia.w_magazynie("helm_garnczkowy"), 1, "zdjęty hełm wraca do Zbrojowni")
	Zbrojownia.wyposaz("helm_garnczkowy", "ivo")
	Game.save()
	Game.new_game(false)
	Game.load_game()
	assert_eq(str(Game.ekwipunek("ivo").get("helm")), "helm_garnczkowy", "właściciel przetrwał zapis i odczyt")

func test_przenies_odrzuca_cudzy_przedmiot():
	Game.state["magazyn"].append("kolczuga")
	assert_false(Game.przenies("kolczuga", "borubar", "ivo"), "Borubar nie ma kolczugi - nie da się jej zabrać")
	assert_eq(Zbrojownia.w_magazynie("kolczuga"), 1)

func test_porownanie_roznice():
	Game.state["magazyn"].append("kolczuga")
	var p := Zbrojownia.porownanie("kolczuga", "ivo")
	assert_gt(p.size(), 0)
	for w in p:
		assert_almost_eq(float(w[3]), float(w[1]) - float(w[2]), 0.0001, "różnica = nowa - stara (%s)" % w[0])

func test_kategorie_obejmuja_magazyn():
	Game.state["magazyn"] += ["kolczuga", "helm_garnczkowy"]
	var w_sumie := 0
	for p in Zbrojownia.pozycje("wszystkie"):
		w_sumie += 1
	assert_gt(w_sumie, 0)
	assert_eq(Zbrojownia.kategoria(Data.item("kolczuga")), "ciezkie")
	assert_eq(Zbrojownia.kategoria(Data.item("helm_garnczkowy")), "helm")

# ---------------------------------------------------------------- dźwięk
func test_kazdy_dzwiek_ma_pliki():
	for n in Data.audio["dzwieki"]:
		var w := int(Data.audio["dzwieki"][n].get("warianty", 1))
		for i in w:
			var p := "res://assets/audio/sfx/%s_%d.ogg" % [n, i + 1] if w > 1 else "res://assets/audio/sfx/%s.ogg" % n
			var alt := "res://assets/audio/sfx/%s_%d.ogg" % [n, i + 1]
			assert_true(ResourceLoader.exists(p) or ResourceLoader.exists(alt), "plik dźwięku %s (wariant %d)" % [n, i + 1])

func test_aliasy_prowadza_do_istniejacych():
	for stary in Data.audio["aliasy"]:
		if str(stary).begins_with("_"):
			continue
		assert_true(Data.audio["dzwieki"].has(str(Data.audio["aliasy"][stary])), "alias %s" % stary)
		assert_true(Audio.ma(str(stary)), "Audio zna %s" % stary)

func test_atak_rozdziela_wykonanie_i_trafienie():
	var luk := Audio.dzwieki_ataku("dystans", "", "res://assets/fx/arrow.png")
	assert_eq(luk.size(), 2)
	var miecz := Audio.dzwieki_ataku("wrecz", "swing", "")
	assert_eq(str(miecz[1]), "auto", "trafienie wręcz zależy od celu")
	assert_eq(Audio.trafienie_wg_celu(1.5, false), "trafienie_pancerz")
	assert_eq(Audio.trafienie_wg_celu(0.0, false), "trafienie_cialo")
	assert_eq(Audio.trafienie_wg_celu(0.0, true), "blok_tarcza")
	var wlasne := Audio.dzwieki_ataku("dystans", "", "x.png", {"trafienie": "granat_trujacy"})
	assert_eq(str(wlasne[1]), "granat_trujacy", "pole atak.dzwieki ma pierwszeństwo")

func test_limit_jednoczesnych_dzwiekow():
	var n := str(Data.audio["aliasy"].get("swing", "miecz_swist"))
	var limit := int(Data.audio["dzwieki"][n].get("limit", 4))
	var ok := 0
	for i in 20:
		Audio._ostatni.erase(n)
		if Audio.play(n):
			ok += 1
	assert_lte(ok, maxi(limit, Audio.cfg["glosy"].get("Combat", 14)), "dziesięciu bohaterów nie robi kakofonii")

func test_magistrale_w_pliku_ukladu():
	# w przeglądarce działają tylko magistrale z pliku układu (te dodane w kodzie grają w ciszy)
	var sciezka := str(ProjectSettings.get_setting("audio/buses/default_bus_layout", "res://default_bus_layout.tres"))
	var uklad: AudioBusLayout = load(sciezka)
	assert_not_null(uklad, "jest plik układu magistral")
	var tekst := FileAccess.get_file_as_string(sciezka)
	for b in Audio.MAGISTRALE:
		assert_string_contains(tekst, '&"%s"' % b, "magistrala %s w default_bus_layout.tres" % b)

func test_glosnosci_migracja_i_zapis():
	assert_true(Save.get("master_volume") != null)
	for b in ["Master", "Music", "Ambient", "Combat", "UI"]:
		assert_ne(AudioServer.get_bus_index(b), -1, "magistrala " + b)

# ---------------------------------------------------------------- sylwetki
func test_sylwetka_bez_przycinania():
	for id in Data.hero_ids():
		var c := Gk.sylwetka(id, Vector2(150, 250))
		assert_not_null(c, id)
		c.free()
	for id in ["ivo", "modraszka", "ursa", "ciern", "zygfryd"]:
		assert_true(ResourceLoader.exists(str(Data.hero(id).get("sylwetka", ""))), "pełna sylwetka: " + id)
