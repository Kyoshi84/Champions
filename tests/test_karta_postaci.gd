extends GutTest
## Karta Postaci: układ dwóch stron, lista umiejętności z panelem szczegółów, wartości zgodne z mechaniką.

var main: Node
var k: BarracksScene
var _stara_sciezka: String

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_zapis_karta.json"
	Save.delete_save()
	Game.new_game(false)
	Game.ukoncz_prolog()
	Game.state["korony"] = 2000
	for id in ["modraszka", "zygfryd"]:
		Game.kup(id)
	Game.state["bohaterowie"]["borubar"]["poziom"] = 9
	Game.save()
	main = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	main.go("koszary")
	await wait_seconds(0.1)
	k = main.current

func after_each():
	Save.delete_save()
	Save.save_path = _stara_sciezka

func _teksty(n: Node) -> String:
	var t := ""
	if n is Label:
		t += (n as Label).text + "\n"
	for c in n.get_children():
		t += _teksty(c)
	return t

func _otworz(id: String, strona: int, wybor: String = "") -> void:
	var p := {"id": id, "strona": strona}
	if wybor != "":
		p["wybor"] = wybor
	k.idz("bohater", p)
	await wait_seconds(0.1)

func test_strona_pierwsza_uklad():
	await _otworz("borubar", 1)
	var lewa := k.find_child("strona_lewa", true, false)
	var prawa := k.find_child("strona_prawa", true, false)
	assert_not_null(lewa)
	assert_not_null(prawa)
	var tl := _teksty(lewa).to_upper()
	var tp := _teksty(prawa).to_upper()
	assert_false((tl + tp).contains("PODSUMOWANIE"), "bez podsumowania zdolności")
	assert_not_null(lewa.find_child("sylwetka", true, false), "sylwetka po lewej")
	assert_not_null(lewa.find_child("zdrowie", true, false), "zdrowie po lewej")
	assert_true(tl.contains("WIEK") and tl.contains("KAMPANIA"), "szczegóły osobiste i służba po lewej")
	assert_true(tp.contains("GŁÓWNE") and tp.contains("POZIOM") and tp.contains("PANCERZ") and tp.contains("CZAS MIĘDZY ATAKAMI"),
		"profil, doświadczenie i walka (z pancerzem i czasem ataku) po prawej")
	# pasek zdrowia nad sylwetką
	var zdr: Control = lewa.find_child("zdrowie", true, false)
	var syl: Control = lewa.find_child("sylwetka", true, false)
	assert_lt(zdr.get_global_rect().position.y, syl.get_global_rect().position.y, "pasek zdrowia nad portretem")

func test_strona_druga_bez_historii_i_z_lista():
	await _otworz("borubar", 2)
	var t := _teksty(k).to_upper()
	for zakazane in ["HISTORIA", "ROLA W DRUŻYNIE", "POCHODZENIE"]:
		assert_false(t.contains(zakazane), "strona II bez sekcji " + zakazane)
	assert_false(str(Data.hero("borubar").get("fabula", "")) == "", "historia nadal jest w danych bohatera")
	var lista := k.find_child("lista_umiejetnosci", true, false)
	assert_not_null(lista, "lista po lewej")
	assert_true(k.find_child("strona_lewa", true, false).is_ancestor_of(lista))
	assert_true(k.find_child("strona_prawa", true, false).is_ancestor_of(k.find_child("panel_szczegolow", true, false)), "szczegóły po prawej")

func test_automatyczne_zaznaczenie_pierwszej_odblokowanej():
	await _otworz("borubar", 2)
	var pierwsza := ""
	for e in KBohater.elementy("borubar"):
		if bool(e[2].get("odblokowana", false)):
			pierwsza = str(e[0])
			break
	assert_eq(str(k.parametry()["wybor"]), pierwsza)
	var nazwa: Label = k.find_child("nazwa_umiejetnosci", true, false)
	assert_eq(nazwa.text, str(Data.hero("borubar")["umiejetnosci"][0]["nazwa"]))

func test_klikniecie_bez_przeladowania_i_zablokowana():
	await _otworz("borubar", 2)
	var lista := k.find_child("lista_umiejetnosci", true, false)
	var przycisk: Button = k.find_child("umiejetnosc_u_lyk_piwa", true, false)
	assert_not_null(przycisk, "zablokowana umiejętność jest na liście")
	przycisk.emit_signal("pressed")
	await wait_seconds(0.1)
	assert_same(k.find_child("lista_umiejetnosci", true, false), lista, "lista nie została przebudowana")
	assert_eq(str(k.parametry()["wybor"]), "u:lyk_piwa")
	assert_true(bool(przycisk.get_meta("zaznaczony")), "zaznaczony element wyróżniony")
	var info: Label = k.find_child("info_blokady", true, false)
	assert_not_null(info, "zablokowana pokazuje informację o poziomie")
	assert_string_contains(info.text, "zostanie odblokowana na poziomie 12")
	assert_not_null(przycisk.get_parent().find_child("klodka", true, false), "kłódka na zablokowanej")

func test_talent_i_specjalizacja_aktualizuja_panel():
	Game.state["bohaterowie"]["ivo"]["poziom"] = 8
	await _otworz("ivo", 2)
	var t: Button = k.find_child("umiejetnosc_u_silniejsze_uderzenie", true, false)
	t.emit_signal("pressed")
	await wait_seconds(0.1)
	assert_eq((k.find_child("nazwa_umiejetnosci", true, false) as Label).text, "Silniejsze uderzenie")
	var s: Button = k.find_child("umiejetnosc_s_szybkosc", true, false)
	s.emit_signal("pressed")
	await wait_seconds(0.1)
	assert_eq((k.find_child("nazwa_umiejetnosci", true, false) as Label).text, "Mistrz Szybkości")

func test_zmiana_bohatera_odswieza_liste():
	await _otworz("ivo", 2)
	await wait_seconds(0.05)
	k.znajdz("btn_nastepny").emit_signal("pressed")
	await wait_seconds(0.1)
	var id := str(k.parametry()["id"])
	assert_ne(id, "ivo")
	var pierwszy := ""
	for e in KBohater.elementy(id):
		if KBohater._odblokowany(id, e):
			pierwszy = str(e[0])
			break
	assert_eq(str(k.parametry()["wybor"]), pierwszy, "zaznaczenie ustawione dla nowego bohatera")

func test_schemat_aury():
	await _otworz("borubar", 2, "u:zaslona_z_beczki")
	assert_not_null(k.find_child("schemat_aury", true, false), "aura pozycyjna ma schemat formacji")
	await _otworz("borubar", 2, "u:prowokacja")
	assert_null(k.find_child("schemat_aury", true, false), "inne umiejętności nie mają schematu")

# ---------------------------------------------------------------- wartości z mechaniki
func _wiersz(w: Array, et: String) -> String:
	for r in w:
		if str(r[0]) == et:
			return str(r[1])
	return ""

func test_wartosci_z_mechaniki():
	Game.state["bohaterowie"]["borubar"]["poziom"] = 12
	var z := Game.zestaw("borubar")
	var def := Data.hero("borubar")
	var lecz: Dictionary = z["wszystkie"].filter(func(s): return s["id"] == "lyk_piwa")[0]
	var w := KOpisUm.wiersze(lecz, z, def)
	var hp := Wfrp.leczenie(float(lecz["moc"]), z["cechy"])
	assert_string_contains(_wiersz(w, "Leczenie"), KOpisUm._l(hp), "leczenie liczone jak w walce (moc + Int/10)")
	assert_eq(_wiersz(w, "Czas odnowienia"), "", "pole nieistotne dla leczenia nie jest pokazane")
	var ult: Dictionary = z["wszystkie"].filter(func(s): return s["typ"] == "ultimate")[0]
	assert_string_contains(_wiersz(KOpisUm.wiersze(ult, z, def), "Czas odnowienia"), KOpisUm._l(float(ult["odnowienie"])))

func test_specjalizacja_zmienia_wartosci_w_opisie():
	Game.state["bohaterowie"]["ivo"]["poziom"] = 12
	Game.state["bohaterowie"]["ivo"]["spec"] = "szybkosc"
	var z := Game.zestaw("ivo")
	var sc: Dictionary = z["wszystkie"].filter(func(s): return s["id"] == "super_cios")[0]
	assert_eq(int(sc["n"]), 2, "Mistrz Szybkości: Super Cios co drugi cykl")
	var w := KOpisUm.wiersze(sc, z, Data.hero("ivo"))
	assert_string_contains(_wiersz(w, "Warunek aktywacji"), "Co 2. cykl", "opis pokazuje rzeczywisty licznik po specjalizacji")
	assert_gt(KOpisUm.zrodla_zmian(sc, z, Data.hero("ivo"), "szybkosc", 12).size(), 0, "widać, skąd zmiana")

func test_kazda_umiejetnosc_kazdego_bohatera_ma_opis():
	for id in Data.hero_ids():
		var def := Data.hero(id)
		var z := Progression.zbuduj(def, 20, "", {})
		for s in z["wszystkie"]:
			var w := KOpisUm.wiersze(s, z, def)
			assert_gt(w.size(), 0, "%s / %s ma parametry" % [id, s["id"]])
			for r in w:
				assert_ne(str(r[1]).strip_edges(), "", "%s / %s: brak pustych pól" % [id, s["id"]])
		for g in def.get("specjalizacja", {}).get("galezie", []):
			assert_gt(KOpisUm.wiersze_galezi(g, def).size(), 1, "%s / gałąź %s" % [id, g["id"]])
