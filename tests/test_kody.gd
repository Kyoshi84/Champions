extends GutTest
## Ukryte okno kodów w menu (numer wersji) i kod testera KAPTIVO.

var _stara_sciezka: String

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_zapis_kody.json"
	Save.delete_save()
	Game.new_game(false)

func after_each():
	Save.delete_save()
	Save.save_path = _stara_sciezka
	Game.new_game(false)

func test_kod_testera_dodaje_korony_do_zapisu():
	Game.state["korony"] = 120
	Game.save()
	Game.new_game(false)          # w menu pamięć może być pusta - liczy się zapis
	assert_true(Kody.uzyj(" kaptivo ")["ok"], "wielkość liter i spacje bez znaczenia")
	assert_eq(int(Save.read()["korony"]), 5120, "5000 dodane do koron z zapisu")
	assert_true(Game.load_game())
	assert_false(Kody.uzyj("KAPTIVO")["ok"], "drugi raz w tej samej grze nie działa")
	assert_eq(int(Save.read()["korony"]), 5120)
	Game.new_game()
	assert_true(Kody.uzyj("KAPTIVO")["ok"], "w nowej grze znowu działa")

func test_zly_kod_i_brak_zapisu():
	assert_false(Kody.uzyj("KAPTIVO")["ok"], "bez zapisu nie ma komu dać koron")
	assert_false(Save.has_save(), "i nie powstaje pusty zapis")
	Game.save()
	for k in ["", "  ", "KAPTIV", "opis"]:
		assert_false(Kody.uzyj(k)["ok"], "zły kod: '%s'" % k)
	assert_eq(int(Save.read()["korony"]), 0)

func test_starszy_zapis_bez_pola_kody():
	Game.save()
	var d := Save.read()
	d.erase("kody")
	Save.write(d)
	assert_true(Kody.uzyj("KAPTIVO")["ok"])

func _dotknij(p: Vector2) -> void:
	for wcisniety in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = wcisniety
		e.position = p
		e.global_position = p
		get_viewport().push_input(e, true)
		await wait_frames(2)

func test_okno_z_numeru_wersji():
	Game.save()
	var m := MenuScene.new()
	add_child_autofree(m)
	await wait_frames(3)
	var wersja: Button = m.get_node("wersja")
	assert_eq(wersja.text, Wersja.tekst(), "wygląda jak numer wersji")
	assert_true(m.get_viewport_rect().encloses(Rect2(wersja.global_position, wersja.size - Vector2(0, 2))), "mieści się na ekranie")
	await _dotknij(wersja.get_global_rect().get_center())
	var okno := m.get_node_or_null("okno_kodow")
	assert_not_null(okno, "dotknięcie numeru otwiera okno")
	if okno == null:
		return
	var pole: LineEdit = okno.find_child("pole_kodu", true, false)
	pole.text = "KAPTIVO"
	okno.find_child("btn_zatwierdz_kod", true, false).emit_signal("pressed")
	await wait_frames(2)
	assert_string_contains(okno.find_child("wynik_kodu", true, false).text, "+5000 koron")
	assert_eq(int(Save.read()["korony"]), 5000)
	okno.find_child("btn_zamknij_kody", true, false).emit_signal("pressed")
	await wait_frames(2)
	assert_null(m.get_node_or_null("okno_kodow"), "okno się zamyka")
