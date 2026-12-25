extends GutTest
## Karczma „Tłusty Prosiak”: żywa sala, panel bohatera, werbunek, goście i ekran kościanego pokera.

var main: Node
var k: BarracksScene
var _stara_sciezka: String

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_zapis_karczma.json"
	Save.delete_save()
	Game.new_game(false)
	Game.ukoncz_prolog()
	Game.state["korony"] = 1000
	Game.save()
	StolKosci.tempo = 40.0
	main = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	main.go("koszary")
	await wait_seconds(0.05)
	k = main.current
	k.idz("tawerna")
	await wait_seconds(0.1)

func after_each():
	StolKosci.tempo = 1.0
	Save.delete_save()
	Save.save_path = _stara_sciezka

func klik(nazwa: String, czekaj: float = 0.15) -> void:
	var b := k.znajdz(nazwa)
	assert_not_null(b, "jest przycisk " + nazwa)
	if b != null:
		assert_false(b.disabled, nazwa + " aktywny")
		b.pressed.emit()
	await wait_seconds(czekaj)

func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r

func test_wszyscy_najemnicy_stoja_w_sali():
	for id in KTawerna.do_wynajecia():
		assert_not_null(k.znajdz("postac_" + id), id + " jest w sali")
	for n in ["postac_mortimer", "stol_kosci", "btn_lista", "btn_kosci"]:
		assert_not_null(k.znajdz(n), n)

func test_rozstawienie_bez_dwoch_osob_na_jednym_miejscu():
	for s in 40:
		var r := Karczma.rozstaw(_rng(s))
		var zajete := {}
		for id in r:
			var m := Vector2(r[id]["x"], r[id]["y"])
			assert_false(zajete.has(m), "miejsce %s tylko dla jednej osoby" % m)
			zajete[m] = true
			assert_eq(bool(r[id]["gosc"]), Game.ma(id))
		for id in KTawerna.do_wynajecia():
			assert_has(r, id, "każdy najemnik ma miejsce")
		assert_eq(int(r["ursa"]["x"]), 262, "Gerda zawsze przy kominku")

func test_polegly_i_ciezko_ranny_nie_przychodza():
	Game.czas_testowy = 1000.0
	Game.state["bohaterowie"]["borubar"]["hp"] = 0.0
	Game.state["bohaterowie"]["borubar"]["polegly"] = true
	Game.state["bohaterowie"]["borubar"]["polegly_do"] = 1100.0
	Game.state["bohaterowie"]["ivo"]["hp"] = 0.2
	Game.state["bohaterowie"]["ivo"]["hp_czas"] = 1000.0
	for s in 20:
		var r := Karczma.rozstaw(_rng(s))
		assert_does_not_have(r, "borubar", "poległy leży w lazarecie")
		assert_does_not_have(r, "ivo", "ciężko ranny też")
	Game.czas_testowy = -1.0

func test_panel_najemnika_i_karta_postaci():
	await klik("postac_ciern")
	var p := k.find_child("panel_bohatera", true, false)
	assert_not_null(p)
	assert_eq(p.size.y, p.get_combined_minimum_size().y, "panel ma wysokość swojej treści")
	assert_true(k.get_viewport_rect().encloses(p.get_global_rect()), "i mieści się na ekranie")
	await klik("btn_karta_postaci")
	assert_eq(k.ekran(), "najemnik")
	await klik("btn_wroc")
	assert_eq(k.ekran(), "tawerna", "powrót do karczmy")
	assert_not_null(k.find_child("sala", true, false))

func test_werbunek_z_sali():
	var koszt := Game.koszt_zakupu("ciern")
	await klik("postac_ciern")
	await klik("btn_werbuj")
	assert_false(Game.ma("ciern"), "pierwsze dotknięcie tylko pyta")
	await klik("btn_werbuj", 0.1)
	assert_true(Game.ma("ciern"))
	assert_eq(int(Game.state["korony"]), 1000 - koszt)
	assert_false(Game.kup("ciern"), "nie da się zwerbować drugi raz")
	assert_eq(int(Game.state["korony"]), 1000 - koszt)
	assert_does_not_have(k.parametry()["rozstawienie"], "ciern", "miejsce zwolnione")
	await wait_seconds(4.2)
	assert_null(k.znajdz("postac_ciern"), "po toaście wychodzi")
	await klik("btn_lista")
	assert_null(k.znajdz("najemnik_ciern"), "i znika z listy")
	assert_not_null(k.znajdz("najemnik_ursa"))
	await klik("btn_sala")
	assert_not_null(k.find_child("sala", true, false))
	Game.load_game()
	assert_true(Game.ma("ciern"), "werbunek zapisany")

func test_bez_koron_nie_ma_werbunku():
	Game.state["korony"] = 5
	await klik("postac_ursa")
	assert_true(k.znajdz("btn_werbuj").disabled)

func test_gosc_z_gwardii():
	await klik("postac_borubar")
	assert_null(k.znajdz("btn_werbuj"), "swojego się nie werbuje")
	await klik("btn_karta_postaci")
	assert_eq(k.ekran(), "bohater")

func test_wypowiedzi_w_danych():
	for id in Data.hero_ids():
		var w: Dictionary = Data.hero(id).get("wypowiedzi", {})
		assert_gt(w.get("gosc", []).size(), 0, id + ": kwestia gościa")
		if str(Data.hero(id)["odblokowanie"]["typ"]) == "sklep":
			assert_gt(w.get("najemnik", []).size(), 0, id + ": kwestia najemnika")
			assert_ne(Karczma.kwestia(id, "zwerbowany"), "", id + ": kwestia po werbunku")

func test_cala_partia_na_ekranie():
	await klik("stol_kosci")
	assert_eq(k.ekran(), "kosci")
	(k.find_child("pole_stawki", true, false) as LineEdit).text_changed.emit("5000")
	assert_true(k.znajdz("btn_stawka").disabled, "stawka ponad saldo zablokowana")
	(k.find_child("pole_stawki", true, false) as LineEdit).text_changed.emit("50")
	await klik("btn_stawka")
	assert_eq(int(Game.state["korony"]), 950, "stawka zarezerwowana od razu")
	await klik("btn_rzuc", 0.6)
	assert_eq(KosciPartia.etap(), "wybor")
	var st: StolKosci = k.find_child("stol", true, false)
	st._przelacz(1)
	assert_true(st.ja[1].zachowana)
	# wyjście w trakcie partii: stawka i rzut czekają
	var rzut: Array = KosciPartia.stan()["gracz1"].duplicate()
	await klik("btn_do_karczmy")
	assert_eq(k.ekran(), "tawerna")
	await klik("btn_kosci")
	assert_eq(KosciPartia.stan()["gracz1"], rzut, "te same kości po powrocie")
	st = k.find_child("stol", true, false)
	st._przelacz(1)
	k.znajdz("btn_przerzuc").pressed.emit()
	k.znajdz("btn_przerzuc").pressed.emit()      # drugie kliknięcie bez skutku
	var po := int(Game.state["korony"])
	assert_eq(int(KosciPartia.stan()["gracz"][1]), int(rzut[1]), "zachowana kość bez zmian")
	await wait_seconds(2.0)
	assert_not_null(k.find_child("podsumowanie", true, false))
	assert_eq(int(Game.state["korony"]), po, "animacja nie zmienia koron")
	assert_eq(int(KosciPartia.stan()["partie"]), 1)
	await klik("btn_ponownie")
	assert_eq(KosciPartia.etap(), "")

func test_wyjscie_w_trakcie_animacji():
	k.idz("kosci")
	await wait_seconds(0.05)
	KosciPartia.zacznij(20)
	KosciPartia.rzuc()
	k.odswiez()
	await wait_seconds(0.05)
	StolKosci.tempo = 1.0
	k.znajdz("btn_zakoncz").pressed.emit()
	var po := int(Game.state["korony"])
	await wait_seconds(0.2)
	k.wroc()
	await wait_seconds(0.3)
	k.idz("kosci")
	await wait_seconds(0.1)
	assert_not_null(k.find_child("podsumowanie", true, false), "wynik czeka na obejrzenie")
	assert_eq(int(Game.state["korony"]), po)
