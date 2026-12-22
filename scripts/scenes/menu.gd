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
	pv.add_child(_btn(_muzyka_txt(), _muzyka, false, "menu"))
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
	var wersja := Gk.tekst("Szkarłatna Gwardia z Carroburga  ·  wersja %s" % str(ProjectSettings.get_setting("application/config/version", "0.1")), 14, Gk.PRZYG, false)
	wersja.anchor_left = 0.0
	wersja.anchor_top = 1.0
	wersja.anchor_bottom = 1.0
	wersja.offset_left = 84.0
	wersja.offset_top = -52.0
	wersja.offset_bottom = -30.0
	wersja.offset_right = 600.0
	add_child(wersja)


func _btn(t: String, cb: Callable, glowny: bool = false, ikona: String = "") -> Button:
	var b := Gk.przycisk(t, cb, glowny, 440.0, 46.0, ikona)
	b.name = "btn_" + t.get_slice(" ", 0).to_lower()
	b.add_theme_font_size_override("font_size", 20)
	return b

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
