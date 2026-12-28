class_name BarracksScene
extends Control
## Koszary Szkarłatnej Gwardii - powłoka: tło, nagłówek z herbem i walutami, stos ekranów (Wróć / Hub).
## Każdy ekran to osobny plik w scripts/scenes/koszary/ i ma jedną funkcję. Po każdej zmianie stanu bieżący ekran
## buduje się od nowa z danych gry, więc widok nigdy nie rozjeżdża się ze stanem.
##
## Hub (nocny plac, klikalne budynki) ─┬─ Formacja (przewijana lista bohaterów + szyk) ── Bohater ─┬─ Rozwój i drzewko umiejętności
##      │                                                          └─ Ekwipunek
##      ├─ Misje ── Szczegóły misji (trudność, nagrody, rekord Hardcore) ── start
##      ├─ Karczma „Tłusty Prosiak” (żywa sala albo lista) ─┬─ Najemnik (pełna karta postaci) ── rekrutacja
##      │                                                    └─ Kościany poker (stół hazardzisty)
##      ├─ Sklep (zamknięty)
##      ├─ Osiągnięcia
##      └─ Arena (karty drużyn) ── Przygotowanie pojedynku ─┬─ Drużyna areny (osobny szyk 10 bohaterów)
##                                                          ├─ Wybór dowódcy
##                                                          └─ pojedynek

const EKRANY := {
	"hub": "Carroburg", "koszary": "Koszary Szkarłatnej Gwardii", "bohater": "Bohater", "rozwoj": "Trening i umiejętności",
	"ekwipunek": "Ekwipunek", "formacja": "Koszary Szkarłatnej Gwardii", "misje": "Misje i kampanie", "misja": "Szczegóły misji", "dowodca": "Wybór dowódcy drużyny",
	"tawerna": "Karczma „Tłusty Prosiak”", "kosci": "Kościany poker – stół hazardzisty", "najemnik": "Najemnik", "sklep": "Sklep", "osiagniecia": "Osiągnięcia",
	"arena": "Arena", "arena_przygotowanie": "Przygotowanie pojedynku", "formacja_areny": "Drużyna areny", "wrog": "Karta wroga"}

var main: Node
var start: Dictionary = {}           # "stos": [[ekran, parametry], ...] - cała ścieżka nad Hubem (powrót z areny do szyku)
                                     # {"ekran": nazwa} - od razu otwórz ten ekran nad Hubem (np. powrót z areny);
                                     # "powrot": "menu" - Wróć z tego ekranu prowadzi do menu głównego (Osiągnięcia z menu)
var stos: Array = [["hub", {}]]      # [nazwa ekranu, parametry]
var komunikat: String = ""           # jednorazowa informacja pokazywana na bieżącym ekranie
var zywe: Array = []                 # funkcje odświeżane co sekundę (liczniki lazaretu, paski zdrowia)
var _tresc: Control = null
var _podpis_zdrowia: String = ""
var _sek: float = 0.0

func _ready() -> void:
	theme = Gk.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Audio.play_track("koszary")
	var e := str(start.get("ekran", ""))
	if EKRANY.has(e) and e != "hub":
		stos.append([e, start.get("parametry", {})])
	stos.append_array(start.get("stos", []))
	_buduj()

# ---------------------------------------------------------------- nawigacja
func ekran() -> String:
	return str(stos[stos.size() - 1][0])

func parametry() -> Dictionary:
	return stos[stos.size() - 1][1]

func idz(nazwa: String, p: Dictionary = {}) -> void:
	if not EKRANY.has(nazwa):
		return
	komunikat = ""
	stos.append([nazwa, p])
	var dzwiek := str({"formacja": "ui_drzwi", "misje": "ui_pergamin", "misja": "ui_pergamin", "tawerna": "ui_drzwi"}.get(nazwa, ""))
	if dzwiek != "":
		Audio.play(dzwiek)
	_buduj()

func wroc() -> void:
	komunikat = ""
	if stos.size() == 2 and str(start.get("powrot", "")) == "menu" and ekran() == str(start.get("ekran", "")):
		main.go("menu")
	elif stos.size() > 1:
		stos.pop_back()
		_buduj()
	else:
		main.go("menu")

func hub() -> void:
	komunikat = ""
	stos = [["hub", {}]]
	_buduj()

## Przebudowuje bieżący ekran po zmianie stanu gry.
func odswiez(info: String = "") -> void:
	komunikat = info
	_buduj()

func wyrusz(adv_id: String, trudnosc: String) -> void:
	main.go("bitwa", {"przygoda": adv_id, "trudnosc": trudnosc})

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		wroc()

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel"):
		wroc()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	_sek += delta
	if _sek < 1.0:
		return
	_sek = 0.0
	if ekran() in ["tawerna", "kosci"]:     # żywa sala i gra w kości: przebudowa przerwałaby animacje
		return
	if _podpis() != _podpis_zdrowia:       # ktoś wrócił z lazaretu albo wyzdrowiał
		_buduj()
		return
	for f in zywe:
		f.call()

func _podpis() -> String:
	var s := ""
	for id in Game.state["bohaterowie"]:
		s += "p" if Game.polegly(id) else ("r" if Game.ranny(id) else "z")
	return s

# ---------------------------------------------------------------- budowa
func _buduj() -> void:
	var przewiniecia: Array = []
	for s in find_children("*", "ScrollContainer", true, false):
		przewiniecia.append([s.scroll_vertical, s.scroll_horizontal])
	var poprzedni := str(get_meta("ekran", ""))
	for c in get_children():
		remove_child(c)
		c.queue_free()
	zywe.clear()
	_podpis_zdrowia = _podpis()
	var nazwa := ekran()
	set_meta("ekran", nazwa)
	var sala := nazwa == "tawerna" and KTawerna.w_sali(parametry())
	if nazwa in ["tawerna", "najemnik", "kosci"]:
		Audio.play_ambient("karczma")
	else:
		Audio.stop_ambient()
	if nazwa != "hub" and not sala and nazwa != "kosci":        # Hub, sala karczmy i stół do kości mają własne tła
		add_child(TloKoszar.dla(nazwa))
	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for m in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + m, 18)
	mc.add_theme_constant_override("margin_top", 10)
	mc.add_theme_constant_override("margin_bottom", 12)
	add_child(mc)
	var v := Gk.vb(10)
	mc.add_child(v)
	v.add_child(_naglowek(nazwa))
	if komunikat != "":
		var k := Gk.rama(8.0)
		k.name = "komunikat"
		k.add_child(Gk.tekst(komunikat, 17, Gk.ZLOTO_J))
		v.add_child(k)
	_tresc = Control.new()
	_tresc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tresc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_tresc)
	if nazwa == "hub" or sala:        # warstwy interfejsu przepuszczają dotknięcia do budynków na placu i postaci w sali
		for n in [mc, v, _tresc]:
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := parametry()
	match nazwa:
		"bohater": KBohater.buduj(self, _tresc, p)
		"rozwoj": KRozwoj.buduj(self, _tresc, p)
		"ekwipunek": KEkwipunek.buduj(self, _tresc, p)
		"formacja", "formacja_areny": KFormacja.buduj(self, _tresc, p)
		"arena": KArena.buduj(self, _tresc, p)
		"arena_przygotowanie": KArena.przygotowanie(self, _tresc, p)
		"wrog": KWrog.buduj(self, _tresc, p)
		"misje": KMisje.buduj(self, _tresc, p)
		"misja": KMisja.buduj(self, _tresc, p)
		"dowodca": KDowodca.buduj(self, _tresc, p)
		"tawerna": KTawerna.buduj(self, _tresc, p)
		"najemnik": KTawerna.najemnik(self, _tresc, p)
		"kosci": StolKosci.buduj(self, _tresc, p)
		"sklep": KSklep.buduj(self, _tresc, p)
		"osiagniecia": KInne.osiagniecia(self, _tresc, p)
		_: KHub.buduj(self, _tresc, p)
	if poprzedni == nazwa and not przewiniecia.is_empty():
		_przywroc_przewiniecia.call_deferred(przewiniecia)

func _przywroc_przewiniecia(stare: Array) -> void:
	var nowe := find_children("*", "ScrollContainer", true, false)
	for i in mini(stare.size(), nowe.size()):
		nowe[i].scroll_vertical = stare[i][0]
		nowe[i].scroll_horizontal = stare[i][1]

## Kontener wypełniający obszar treści - ekrany wkładają tu swój układ.
func pelny(c: Control, do: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	do.add_child(c)
	return c

func _naglowek(nazwa: String) -> Control:
	var h := Gk.hb(12)
	h.custom_minimum_size = Vector2(0, 62)
	var na_hubie := stos.size() <= 1
	if not na_hubie:
		var w := Gk.przycisk("Wróć", wroc, false, 118.0, 50.0, "wstecz")
		w.name = "btn_wroc"
		w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(w)
	# herb: znak rozpoznawczy na każdym ekranie; poza Hubem jest też przyciskiem powrotu do Hubu
	var herb_k := Gk.karta(hub, false, 2.0)
	var hp: PanelContainer = herb_k[0]
	hp.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	Gk.do_karty(herb_k, Gk.herb(88.0 if na_hubie else 60.0))
	herb_k[1].name = "btn_hub"
	herb_k[1].disabled = na_hubie
	herb_k[1].add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	herb_k[1].tooltip_text = "" if na_hubie else "Hub Koszar"
	hp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(hp)
	var tv := Gk.vb(0)
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t := tytul_ekranu(stos.size() - 1)
	if na_hubie:
		# miasto jest głównym hubem gry: zamiast napisu - pomniejszone logo z menu głównego (ten sam LogoCC)
		var logo := LogoCC.nowe(66.0)
		logo.name = "logo_miasta"
		logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		tv.add_child(logo)
	else:
		tv.add_child(Gk.tytul(t, 32, Gk.ZLOTO_J))
		var sciezka: Array = []
		for i in stos.size() - 1:
			sciezka.append(tytul_ekranu(i))
		tv.add_child(Gk.tekst("  ›  ".join(sciezka), 15, Gk.PRZYG, false))
	h.add_child(tv)
	if nazwa == "sklep":        # zwój z nazwą kramu na środku nagłówka (tekst z data/items.json)
		h.add_child(Gk.zwoj(str(Data.items.get("sklep", {}).get("kupiec", {}).get("kram", "Kram"))))
		h.add_child(Gk.rozpor())
		h.get_child(h.get_child_count() - 1).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wal := Gk.rama(8.0, 0.85)
	wal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var wh := Gk.hb(18)
	wal.add_child(wh)
	var st := wal.get_theme_stylebox("panel").duplicate()
	st.content_margin_left = 18
	st.content_margin_right = 18
	wal.add_theme_stylebox_override("panel", st)
	var kor := Gk.waluta("korona", str(int(Game.state["korony"])))
	kor.name = "korony"
	wh.add_child(kor)
	wh.add_child(Gk.waluta("klejnot", str(int(Game.state["klejnoty"])), Color(0.92, 0.36, 0.42)))
	var fav := Gk.gruby("Favor +%d%%" % roundi(float(Game.state["favor"]) * 100.0), 18, Gk.ZLOTO)
	fav.tooltip_text = "Favor: stała premia do wszystkich zdobywanych koron. Rośnie za pierwsze ukończenie przygody."
	fav.mouse_filter = Control.MOUSE_FILTER_STOP
	wh.add_child(fav)
	h.add_child(wal)
	if not na_hubie and stos.size() > 2:
		var hb2 := Gk.przycisk("Hub", hub, false, 96.0, 50.0)
		hb2.name = "btn_hub2"
		hb2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(hb2)
	return h

## Aktualizuje korony w nagłówku bez przebudowy ekranu (animacje w karczmie trwają dalej).
func odswiez_korony() -> void:
	var w := find_child("korony", true, false)
	if w != null:
		for l in w.find_children("*", "Label", true, false):
			l.text = str(int(Game.state["korony"]))

func tytul_ekranu(i: int) -> String:
	var nazwa := str(stos[i][0])
	var p: Dictionary = stos[i][1]
	match nazwa:
		"bohater", "najemnik":
			return str(Data.hero(str(p.get("id", ""))).get("imie", EKRANY[nazwa]))
		"misja":
			return str(Data.adventure(str(p.get("id", ""))).get("nazwa", EKRANY[nazwa]))
		"wrog":
			return str(p.get("nazwa", Data.enemy(str(p.get("id", ""))).get("nazwa", EKRANY[nazwa])))
	return str(EKRANY.get(nazwa, nazwa))

## Do testów i skrótów: przycisk o podanej nazwie węzła.
func znajdz(nazwa_wezla: String) -> Button:
	return find_child(nazwa_wezla, true, false) as Button
