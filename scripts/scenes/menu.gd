class_name MenuScene
extends Control
## Menu główne: nocny Carroburg w tle, logo „Carroburg Champions” jako główny znak gry, pod nim przyciski.

var main: Node

func _ready() -> void:
	theme = Gk.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Audio.play_track("menu")
	add_child(TloKoszar.dla("menu"))

	var srodek := CenterContainer.new()
	srodek.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(srodek)
	# wszystkie przyciski (do 9) muszą się zmieścić na ekranie 720 px wysokości
	var v := Gk.vb(4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	srodek.add_child(v)

	var logo := LogoCC.nowe(150.0)
	logo.name = "logo"
	logo.custom_minimum_size = Vector2(760, 150)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(logo)
	var pod := Gk.tekst("Taktyczny auto-battler w Starym Świecie", 20, Gk.PRZYG, false)
	pod.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(pod)
	v.add_child(Gk.rozpor(0, 2))

	var r := Gk.rama(12.0, 0.88)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pv := Gk.vb(6)
	r.add_child(pv)
	if Save.has_save():
		pv.add_child(_btn("Kontynuuj", _kontynuuj, true, "miecze"))
	pv.add_child(_btn("Nowa gra", _potwierdz.bind(_nowa), not Save.has_save(), "zwoj"))
	pv.add_child(_btn("Pomiń prolog (od razu Koszary)", _potwierdz.bind(_pomin), false, "dalej"))
	if Save.has_save():
		pv.add_child(_btn("Osiągnięcia", _osiagniecia, false, "puchar"))
	var bd := _btn("Dźwięk i efekty", _ustawienia_dzwieku, false, "menu")
	bd.name = "btn_dzwiek"
	pv.add_child(bd)
	var bl := _btn(_liczby_txt(), _liczby, false, "gwiazda")
	bl.name = "btn_liczby"
	pv.add_child(bl)
	_zaladuj_zapis()
	var bs := _btn(_samouczek_txt(), _samouczek, false, "zwoj")
	bs.name = "btn_samouczek"
	pv.add_child(bs)
	if TutorialManager.pominiety() or not TutorialManager.stan()["pokazane"].is_empty():
		var br := _btn("Samouczek od nowa", _samouczek_od_nowa, false, "wstecz")
		br.name = "btn_samouczek_od_nowa"
		pv.add_child(br)
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		pv.add_child(_btn("Wyjście", func(): get_tree().quit(), false, "wstecz"))
	v.add_child(r)

	var herb := Gk.herb(54.0)
	herb.anchor_left = 0.0
	herb.anchor_top = 1.0
	herb.anchor_bottom = 1.0
	herb.offset_left = 18.0
	herb.offset_top = -72.0
	herb.offset_bottom = -18.0
	herb.offset_right = 72.0
	add_child(herb)
	var podpis := Gk.tekst("Szkarłatna Gwardia z Carroburga", 14, Gk.PRZYG, false)
	podpis.anchor_left = 0.0
	podpis.anchor_top = 1.0
	podpis.anchor_bottom = 1.0
	podpis.offset_left = 84.0
	podpis.offset_top = -52.0
	podpis.offset_bottom = -30.0
	podpis.offset_right = 600.0
	add_child(podpis)
	# numer uruchomionego buildu (wersja.json z CI) - mały i przygaszony, w prawym dolnym rogu
	var wersja := Gk.tekst(Wersja.tekst(), 13, Color(Gk.PRZYG, 0.7), false)
	wersja.name = "wersja"
	wersja.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wersja.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	wersja.offset_left = -420.0
	wersja.offset_right = -16.0
	wersja.offset_top = -30.0
	wersja.offset_bottom = -10.0
	wersja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wersja)


func _btn(t: String, cb: Callable, glowny: bool = false, ikona: String = "") -> Button:
	var b := Gk.przycisk(t, cb, glowny, 440.0, 46.0, ikona)
	b.name = "btn_" + t.get_slice(" ", 0).to_lower()
	b.add_theme_font_size_override("font_size", 20)
	return b

## Panel głośności: główna, muzyka, otoczenie, efekty walki, interfejs - zapis w ustawieniach (Save).
func _ustawienia_dzwieku() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 45
	layer.name = "ustawienia_dzwieku"
	add_child(layer)
	var tlo := ColorRect.new()
	tlo.color = Color(0, 0, 0, 0.6)
	tlo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(tlo)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.theme = Gk.theme()
	layer.add_child(cc)
	var r := Gk.rama(18.0, 0.97)
	r.custom_minimum_size = Vector2(560, 0)
	cc.add_child(r)
	var v := Gk.vb(12)
	r.add_child(v)
	v.add_child(Gk.naglowek("Dźwięk i efekty", 24))
	var suwaki := [["Głośność główna", "master_volume", ""], ["Muzyka", "music_volume", ""], ["Otoczenie", "ambient_volume", ""],
		["Efekty walki", "combat_volume", "miecz_swist"], ["Interfejs", "ui_volume", "ui_klik"]]
	for w in suwaki:
		var h := Gk.hb(12)
		var l := Gk.gruby(str(w[0]), 18, Gk.ZLOTO_J)
		l.custom_minimum_size = Vector2(180, 0)
		h.add_child(l)
		var sl := HSlider.new()
		sl.name = "suwak_" + str(w[1])
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = float(Save.get(str(w[1])))
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var proc := Gk.tekst("%d%%" % roundi(sl.value * 100.0), 16, Gk.TEKST, false)
		proc.custom_minimum_size = Vector2(54, 0)
		sl.value_changed.connect(func(x: float):
			Save.set(str(w[1]), x)
			Audio.apply_volumes()
			proc.text = "%d%%" % roundi(x * 100.0)
			if str(w[2]) != "":
				Audio.play(str(w[2])))
		h.add_child(sl)
		h.add_child(proc)
		v.add_child(h)
	v.add_child(_efekty_walki())
	var z := Gk.przycisk("Zamknij", func():
		Save.save_settings()
		layer.queue_free(), true, 200.0, 48.0)
	z.name = "btn_zamknij_dzwiek"
	z.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(z)

const EFEKTY := ["pelne", "ograniczone", "minimalne"]
const EFEKTY_OPIS := {"pelne": "pełne", "ograniczone": "ograniczone", "minimalne": "minimalne"}

## Efekty walki: ilość drobin, drgania i rozbłyski ekranu, wejście do podglądu.
func _efekty_walki() -> Control:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	var be := Gk.przycisk("", Callable(), false, 258.0, 44.0)
	be.name = "btn_efekty"
	var bd := Gk.przycisk("", Callable(), false, 258.0, 44.0)
	bd.name = "btn_drgania"
	var bb := Gk.przycisk("", Callable(), false, 258.0, 44.0)
	bb.name = "btn_blyski"
	var napisy := func():
		be.text = "Grafika efektów: %s" % EFEKTY_OPIS[Save.efekty]
		bd.text = "Drgania ekranu: %s" % ("tak" if Save.drgania else "nie")
		bb.text = "Rozbłyski: %s" % ("pełne" if Save.blyski else "łagodne")
	be.pressed.connect(func():
		Save.efekty = EFEKTY[(EFEKTY.find(Save.efekty) + 1) % EFEKTY.size()]
		napisy.call())
	bd.pressed.connect(func():
		Save.drgania = not Save.drgania
		napisy.call())
	bb.pressed.connect(func():
		Save.blyski = not Save.blyski
		napisy.call())
	napisy.call()
	var bl := Gk.przycisk("Podgląd efektów", func():
		Save.save_settings()
		main.go("vfx_lab"), false, 258.0, 44.0)
	bl.name = "btn_vfx_lab"
	for b in [be, bd, bb, bl]:
		b.add_theme_font_size_override("font_size", 16)
		g.add_child(b)
	return g

func _muzyka_txt() -> String:
	return "Muzyka: %s" % ("włączona" if Save.music_volume > 0.01 else "wyłączona")

func _muzyka() -> void:
	Save.music_volume = 0.0 if Save.music_volume > 0.01 else 0.8
	Save.save_settings()
	Audio.apply_volumes()
	main.go("menu")

const LICZBY := ["wszystkie", "krytyki", "brak"]
const LICZBY_OPIS := {"wszystkie": "wszystkie", "krytyki": "krytyki i leczenie", "brak": "wyłączone"}

func _liczby_txt() -> String:
	return "Liczby obrażeń: %s" % str(LICZBY_OPIS.get(Save.liczby, Save.liczby))

func _liczby() -> void:
	Save.liczby = LICZBY[(LICZBY.find(Save.liczby) + 1) % LICZBY.size()]
	Save.save_settings()
	main.go("menu")

## Postęp samouczka leży w zapisie gry - w menu czytamy go z zapisu, żeby przełączniki działały na właściwy stan.
func _zaladuj_zapis() -> void:
	if Save.has_save() and not _wczytany:
		_wczytany = Game.load_game()

static var _wczytany: bool = false

func _samouczek_txt() -> String:
	return "Samouczek: %s" % ("pominięty" if TutorialManager.pominiety() else "włączony")

func _samouczek() -> void:
	TutorialManager.ustaw_pominiety(not TutorialManager.pominiety())
	if Save.has_save():
		Game.save()
	main.go("menu")

func _samouczek_od_nowa() -> void:
	TutorialManager.od_nowa()
	if Save.has_save():
		Game.save()
	main.go("menu")

func _kontynuuj() -> void:
	if not Game.load_game():
		Game.new_game()
	main.go("koszary" if bool(Game.state.get("prolog_ukonczony", false)) else "karczma")

func _osiagniecia() -> void:
	if not Game.load_game():
		Game.new_game()
	main.go("koszary", {"ekran": "osiagniecia", "powrot": "menu"})

## Nowa gra kasuje postęp, więc przy istniejącym zapisie najpierw pyta.
func _potwierdz(cb: Callable) -> void:
	if not Save.has_save():
		cb.call()
		return
	var layer := CanvasLayer.new()
	layer.name = "potwierdzenie"
	layer.layer = 40
	add_child(layer)
	layer.add_child(UiKit.overlay("Zacząć od nowa?", "Obecny zapis zostanie zastąpiony: bohaterowie, korony i ukończone misje przepadną.", [
		["Wróć do menu", layer.queue_free],
		["Zacznij od nowa", func():
			layer.queue_free()
			cb.call()]]))

func _nowa() -> void:
	var pomijaj := TutorialManager.pominiety()     # wybór z menu przechodzi na nową grę
	Game.new_game(false)
	TutorialManager.ustaw_pominiety(pomijaj)
	Game.save()
	main.go("karczma")

func _pomin() -> void:
	Game.new_game()
	Game.ukoncz_prolog()
	main.go("koszary")
