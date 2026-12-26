class_name StolKosci
extends Control
## Ekran kościanego pokera „stół hazardzisty”. Sam widok: pokazuje stan z KosciPartia i odtwarza zapisane już wyniki.
## Każdy przycisk najpierw zmienia (i zapisuje) stan gry, a dopiero potem rusza animacja - przerwanie animacji nic nie psuje.
## Widok jest pionowo z góry, światło pada z lewej u góry: wysokość nad blatem = większy rysunek i dalszy cień, nigdy przesunięcie w górę ekranu.
## Układ: góra = przeciwnik, środek = pula, etap i komunikaty (na końcu podsumowanie), dół = kości gracza i przyciski.

const UI := "res://assets/ui/kosci/"
const SZER := 1244.0                 # szerokość układu; na szerszym ekranie środkujemy
const KOSC := 84.0
const ODST := 14.0
const CIEN := Vector2(13, 13)        # cień kości leżącej na blacie; w locie ucieka dalej
const KUBEK := Vector2(1122, 252)    # środek stojącego kubka
static var tempo: float = 1.0        # testy przyspieszają animacje

var k: BarracksScene
var ja: Array = []                   # Array[Kosc]
var on: Array = []
var kubek: Kubek
var zajety: bool = false
var stawka: int = 10
var pole: LineEdit
var l_etap: Label
var l_kom: Label
var l_ja: Label
var l_on: Label
var l_pula: Label
var l_saldo: Label
var l_kwestia: Label
var srodek: Control
var przyciski: HBoxContainer
var wybor_stawki: PanelContainer
var podsumowanie: PanelContainer = null

# ================================================================ kość
class Kosc extends Control:
	signal klik
	var wartosc: int = 0             # 0 = jeszcze nie rzucona (puste miejsce)
	var zachowana: bool = false
	var w_ukladzie: bool = false
	var aktywna: bool = false
	var _t: float = -1.0
	var _dl: float = 1.0
	var _skad: Vector2
	var _obrot: float = 0.0
	var _widac: int = 1
	var _zmiana: float = 0.0
	var _odbicia: int = 0

	func _init() -> void:
		custom_minimum_size = Vector2(KOSC, KOSC)
		size = custom_minimum_size
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		gui_input.connect(func(ev: InputEvent):
			if aktywna and ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				klik.emit())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	## Tocz się z punktu „skad” (globalnie). Wynik jest już ustalony - animacja go tylko odsłania.
	func rzuc(wynik: int, skad: Vector2, dl: float) -> void:
		wartosc = wynik
		zachowana = false
		w_ukladzie = false
		_skad = skad - global_position - size * 0.5
		_dl = dl
		_t = 0.0
		_odbicia = 0
		_obrot = randf_range(2.0, 3.5) * TAU * (1.0 if randf() < 0.5 else -1.0)

	func ustaw(w: int) -> void:
		wartosc = w
		_t = -1.0
		queue_redraw()

	func toczy() -> bool:
		return _t >= 0.0

	func _process(delta: float) -> void:
		if _t < 0.0:
			return
		_t += delta / _dl
		_zmiana -= delta
		if _zmiana <= 0.0:
			_zmiana = 0.045 + 0.1 * _t
			_widac = 1 + randi() % 6
		var o := int(_t * 4.0)
		if o > _odbicia and _t < 0.95:
			_odbicia = o
			Audio.play("kosc_stuk", 1.0, -4.0 * _t)
		if _t >= 1.0:
			_t = -1.0
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if wartosc == 0:
			draw_rect(r.grow(-6), Color(0, 0, 0, 0.28))
			draw_rect(r.grow(-6), Color(0.75, 0.55, 0.25, 0.35), false, 2.0)
			return
		var poz := size * 0.5
		var rot := 0.0
		var wys := 0.0               # 0 = na blacie, 1 = najwyżej
		var w := wartosc
		if _t >= 0.0:
			var e := 1.0 - pow(1.0 - _t, 2.4)
			poz += _skad * (1.0 - e)
			rot = _obrot * (1.0 - e)
			wys = absf(sin(_t * PI * 4.0)) * pow(1.0 - _t, 1.6)
			if _t < 0.82:
				w = _widac
		var skala := 1.0 + 0.4 * wys
		# cień: obrys kości rozciągnięty w stronę przeciwną do światła
		var rogi := PackedVector2Array()
		var od := CIEN * (3.2 * wys)
		for v in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var q: Vector2 = poz + (v * (KOSC * 0.5 - 4.0) * skala).rotated(rot) + od
			rogi.append(q)
			rogi.append(q + CIEN * skala)
		draw_colored_polygon(Geometry2D.convex_hull(rogi).slice(0, -1), Color(0.03, 0.015, 0.01, 0.5 - 0.22 * wys))
		draw_set_transform(poz, rot, Vector2(skala, skala))
		draw_texture_rect(Art.tex(UI + "kosc_%d.png" % w), Rect2(-KOSC * 0.5, -KOSC * 0.5, KOSC, KOSC), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if _t >= 0.0:
			return
		if zachowana:
			draw_rect(r.grow(3), Gk.ZLOTO_J, false, 4.0)
			draw_rect(r.grow(6), Color(0.35, 0.22, 0.05), false, 2.0)
			_klodka(Vector2(size.x - 6, 4))
		elif w_ukladzie:
			draw_rect(r.grow(2), Color(0.95, 0.75, 0.35, 0.55), false, 2.0)
		elif aktywna and get_global_rect().has_point(get_global_mouse_position()):
			draw_rect(r.grow(2), Color(1, 0.9, 0.6, 0.7), false, 2.0)

	func _klodka(p: Vector2) -> void:
		draw_circle(p, 14.0, Color(0.1, 0.05, 0.03))
		draw_arc(p, 14.0, 0, TAU, 24, Gk.ZLOTO, 2.0)
		draw_arc(p + Vector2(0, -2), 4.5, PI, TAU, 12, Gk.ZLOTO_J, 2.5)
		draw_rect(Rect2(p.x - 7, p.y - 2, 14, 10), Gk.ZLOTO_J)
		draw_rect(Rect2(p.x - 1, p.y + 1, 2, 4), Color(0.2, 0.1, 0.03))

## Płomień świecy widziany z góry: migocząca plama z pikseli w siatce rekwizytów (3 px) i łuna na blacie.
class Plomien extends Control:
	var _t: float = randf() * 9.0
	func _process(d: float) -> void:
		_t += d
		queue_redraw()
	func _draw() -> void:
		var f := 0.5 * sin(_t * 7.1) + 0.3 * sin(_t * 12.9 + 1.3) + 0.2 * sin(_t * 23.3)
		for i in 6:
			draw_circle(Vector2.ZERO, 190.0 - i * 30.0 + f * 6.0, Color(1.0, 0.62, 0.22, 0.03))
		var srodek := Vector2(sin(_t * 3.1) * 0.8, cos(_t * 2.3) * 0.7)
		for y in range(-8, 9):
			for x in range(-8, 9):
				var v := Vector2(x, y) - srodek
				var brzeg := 6.2 + f * 0.8 + 0.6 * sin(v.angle() * 2.0 + _t * 4.0) + 0.5 * sin(v.angle() * 5.0 - _t * 6.0)
				var d := v.length() / brzeg
				if d < 1.0:
					draw_rect(Rect2(x * 3 - 1.5, y * 3 - 1.5, 3, 3), Color(1.0, 0.98, 0.84) if d < 0.36 else (Color(1.0, 0.84, 0.3) if d < 0.62 else (Color(1.0, 0.58, 0.12) if d < 0.86 else Color(0.86, 0.28, 0.06))))

## Kubek do kości: stoi (z kośćmi w środku albo pusty), unosi się przy potrząsaniu i przechyla klatkami przy wysypywaniu.
class Kubek extends Control:
	const SRODEK := Vector2(204, 108)   # środek dna stojącego kubka na rysunku (tools/stol_z_gory_3d.py, KADR_KUBKA)
	const WYLOT := Vector2(-150, 0)     # brzeg kubka po pełnym przechyleniu
	var klatka: int = 0:
		set(v):
			klatka = v
			queue_redraw()
	var pelny: bool = true:
		set(v):
			pelny = v
			queue_redraw()
	var wys: float = 0.0:
		set(v):
			wys = v
			queue_redraw()
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	func _draw() -> void:
		var s := 1.0 + 0.14 * wys
		draw_set_transform(Vector2(30, 30) * wys, 0.0, Vector2(s, s))
		draw_texture(Art.tex(UI + "kubek_cien_%d.png" % klatka), -SRODEK, Color(1, 1, 1, 1.0 - 0.35 * wys))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
		draw_texture(Art.tex(UI + ("kubek_pelny.png" if pelny and klatka == 0 else "kubek_%d.png" % klatka)), -SRODEK)

# ================================================================ budowa
static func buduj(kosz: BarracksScene, c: Control, _p: Dictionary) -> void:
	var tlo := TextureRect.new()
	tlo.texture = Art.tex(UI + "stol.png")
	tlo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tlo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tlo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	kosz.add_child(tlo)
	kosz.move_child(tlo, 0)
	var s := StolKosci.new()
	s.name = "stol"
	s.k = kosz
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kosz.pelny(s, c)
	s._zbuduj()

func _dane() -> Dictionary:
	return Karczma.dane().get("kosci", {})

func _obraz(plik: String, p: Vector2, skala: float = 1.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Art.tex(UI + plik)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = t.texture.get_size() * skala
	t.position = p
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	srodek.add_child(t)
	return t

func _napis(l: Label, p: Vector2, w: float) -> Label:
	l.position = p
	l.custom_minimum_size = Vector2(w, 0)
	l.size = Vector2(w, 0)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.01))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	srodek.add_child(l)
	return l

func _zbuduj() -> void:
	srodek = Control.new()
	srodek.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(srodek)
	resized.connect(func(): srodek.position = Vector2(roundf((size.x - SZER) * 0.5), maxf(0.0, (size.y - 626.0) * 0.5)))
	srodek.position = Vector2(roundf((size.x - SZER) * 0.5), 0)
	# ozdoby na blacie
	_obraz("kufel.png", Vector2(1042, 0))
	_obraz("kufel_2.png", Vector2(1010, 356))
	var sw := _obraz("swieca.png", Vector2(-4, 142))
	var pl := Plomien.new()
	pl.position = sw.position + Vector2(96, 96)
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	srodek.add_child(pl)
	_obraz("sakiewka.png", Vector2(8, 330))
	_obraz("korony.png", Vector2(168, 146))
	# przeciwnik
	var d := _dane()
	var r := Gk.rama(12.0, 0.9)
	r.position = Vector2(0, 0)
	r.custom_minimum_size = Vector2(388, 0)
	var h := Gk.hb(12)
	h.add_child(Gk.portret_z(d, Vector2(104, 104)))
	var v := Gk.vb(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Gk.tytul(str(d.get("imie", "")), 21))
	v.add_child(Gk.tekst(str(d.get("tytul", "")), 14, Gk.SZKARLAT_J))
	l_kwestia = Gk.tekst("", 15, Gk.TEKST)
	l_kwestia.custom_minimum_size = Vector2(0, 58)
	l_kwestia.name = "kwestia"
	v.add_child(l_kwestia)
	h.add_child(v)
	r.add_child(h)
	srodek.add_child(r)
	var x0 := (SZER - 5 * KOSC - 4 * ODST) * 0.5 + 60.0
	for i in 5:
		on.append(_kosc(Vector2(x0 + i * (KOSC + ODST), 14)))
		ja.append(_kosc(Vector2(x0 + i * (KOSC + ODST), 366)))
		ja[i].name = "kosc_%d" % i
		ja[i].klik.connect(_przelacz.bind(i))
	var wd := 5 * KOSC + 4 * ODST
	l_on = _napis(Gk.gruby("", 19, Gk.ZLOTO_J), Vector2(x0, 106), wd)
	l_ja = _napis(Gk.gruby("", 21, Gk.ZLOTO_J), Vector2(x0, 462), wd)
	l_ja.name = "uklad_gracza"
	l_on.name = "uklad_rywala"
	l_etap = _napis(Gk.tytul("", 27), Vector2(x0 - 60, 176), wd + 120)
	l_kom = _napis(Gk.tekst("", 18, Gk.TEKST), Vector2(x0 - 60, 218), wd + 120)
	l_pula = _napis(Gk.gruby("", 20, Gk.ZLOTO_J), Vector2(176, 318), 200)
	l_pula.name = "pula"
	l_saldo = _napis(Gk.gruby("", 19, Gk.ZLOTO_J), Vector2(0, 514), 190)
	l_saldo.name = "saldo"
	kubek = Kubek.new()
	kubek.name = "kubek"
	kubek.position = KUBEK
	srodek.add_child(kubek)
	przyciski = Gk.hb(14)
	przyciski.alignment = BoxContainer.ALIGNMENT_CENTER
	przyciski.position = Vector2(0, 556)
	przyciski.custom_minimum_size = Vector2(SZER, 56)
	przyciski.mouse_filter = Control.MOUSE_FILTER_IGNORE
	srodek.add_child(przyciski)
	if KosciPartia.etap() == "koniec" and int(KosciPartia.stan()["obejrzane"]) == 1:
		KosciPartia.nowa()
	var kw := "powitanie"
	if KosciPartia.trwa():
		kw = "wznowienie"
	elif int(Game.state["korony"]) < 1 and KosciPartia.etap() == "":
		kw = "bez_koron"
	_mow(kw)
	stawka = clampi(10, 1, maxi(1, int(Game.state["korony"])))
	_pokaz()

func _kosc(p: Vector2) -> Kosc:
	var o := Kosc.new()
	o.position = p
	srodek.add_child(o)
	return o

func _mow(rodzaj: String) -> void:
	l_kwestia.text = "„%s”" % SalaKarczmy.kwestia_mortimera(rodzaj)

func _przycisk(nazwa: String, t: String, cb: Callable, glowny: bool = false, w: float = 230.0) -> Button:
	var b := Gk.przycisk(t, cb, glowny, w, 54.0)
	b.name = nazwa
	b.add_theme_font_size_override("font_size", 20)
	przyciski.add_child(b)
	return b

func _czysc_przyciski() -> void:
	for n in przyciski.get_children():
		przyciski.remove_child(n)
		n.queue_free()

func _saldo() -> void:
	l_saldo.text = "Twoje korony: %d" % int(Game.state["korony"])
	k.odswiez_korony()

# ================================================================ stan -> widok
func _pokaz() -> void:
	var s := KosciPartia.stan()
	var e := KosciPartia.etap()
	_czysc_przyciski()
	for x in [wybor_stawki, podsumowanie]:
		if x != null and is_instance_valid(x):
			srodek.remove_child(x)
			x.queue_free()
	wybor_stawki = null
	podsumowanie = null
	zajety = false
	_saldo()
	l_pula.text = "Pula: %d koron" % (int(s["stawka"]) * 2) if e != "" else ""
	kubek.pelny = e in ["", "rzut"]
	for i in 5:
		ja[i].aktywna = e == "wybor"
		ja[i].mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if e == "wybor" else Control.CURSOR_ARROW
		ja[i].zachowana = false
		ja[i].w_ukladzie = false
		on[i].zachowana = false
		on[i].w_ukladzie = false
		ja[i].ustaw(int(s["gracz"][i]) if e == "koniec" else (int(s["gracz1"][i]) if e == "wybor" else 0))
		on[i].ustaw(int(s["rywal"][i]) if e == "koniec" else 0)
	l_on.text = ""
	l_ja.text = ""
	l_kom.text = ""
	match e:
		"":
			l_etap.text = "Ustal stawkę"
			_buduj_stawke()
		"rzut":
			l_etap.text = "Twój pierwszy rzut"
			l_kom.text = "Stawka leży na stole: %d koron od ciebie i tyle samo od przeciwnika." % int(s["stawka"])
			_przycisk("btn_rzuc", "Rzuć kośćmi", _rzuc, true)
			_przycisk("btn_do_karczmy", "Wróć do Karczmy", k.wroc)
		"wybor":
			l_etap.text = "Wybierz kości, które zostają"
			l_kom.text = "Dotknij kości, żeby ją zachować (złota ramka i kłódka). Resztę przerzucisz raz."
			_przycisk("btn_przerzuc", "Przerzuć pozostałe", _przerzuc, true, 250.0)
			_przycisk("btn_zakoncz", "Zakończ turę", _bez_przerzutu)
			_przycisk("btn_do_karczmy", "Wróć do Karczmy", k.wroc)
			_uklad_gracza(s["gracz1"])
			_opis_przerzutu()
		"koniec":
			l_etap.text = ""
			_uklad_gracza(s["gracz"])
			_uklad_rywala(s["rywal"])
			_buduj_podsumowanie()

func _uklad_gracza(kosci: Array) -> void:
	l_ja.text = KosciUklad.nazwa(kosci)
	var u := KosciUklad.w_ukladzie(kosci)
	for i in 5:
		ja[i].w_ukladzie = u.has(i)
		ja[i].queue_redraw()

func _uklad_rywala(kosci: Array) -> void:
	l_on.text = KosciUklad.nazwa(kosci)
	var u := KosciUklad.w_ukladzie(kosci)
	for i in 5:
		on[i].w_ukladzie = u.has(i)
		on[i].queue_redraw()

# ---------------------------------------------------------------- stawka
func _buduj_stawke() -> void:
	var korony := int(Game.state["korony"])
	stawka = clampi(stawka, 1, maxi(1, korony))
	wybor_stawki = Gk.rama(18.0, 0.94)
	wybor_stawki.position = Vector2(336, 316)
	wybor_stawki.custom_minimum_size = Vector2(700, 0)
	var v := Gk.vb(12)
	wybor_stawki.add_child(v)
	var h := Gk.hb(8)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var kroki: Array = _dane().get("stawki", [1, 10, 100])
	var odwr := kroki.duplicate()
	odwr.reverse()
	for x in odwr:
		_krok(h, -int(x))
	pole = LineEdit.new()
	pole.name = "pole_stawki"
	pole.text = str(stawka)
	pole.alignment = HORIZONTAL_ALIGNMENT_CENTER
	pole.max_length = 9
	pole.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	pole.custom_minimum_size = Vector2(130, 48)
	pole.add_theme_font_override("font", Gk.f_gruby())
	pole.add_theme_font_size_override("font_size", 24)
	pole.add_theme_color_override("font_color", Gk.ZLOTO_J)
	pole.add_theme_stylebox_override("normal", Gk.sb(Color(0.03, 0.015, 0.012), Gk.ZLOTO, 2, 8.0))
	pole.add_theme_stylebox_override("focus", Gk.sb(Color(0.06, 0.03, 0.02), Gk.ZLOTO_J, 2, 8.0))
	pole.text_changed.connect(func(t: String):
		var cyfry := ""
		for z in t:
			if z >= "0" and z <= "9":
				cyfry += z
		if cyfry != t:
			pole.text = cyfry
			pole.caret_column = cyfry.length()
		stawka = int(cyfry) if cyfry != "" else 0
		_odswiez_stawke())
	h.add_child(pole)
	for x in kroki:
		_krok(h, int(x))
	v.add_child(h)
	var h2 := Gk.hb(8)
	h2.alignment = BoxContainer.ALIGNMENT_CENTER
	for w in [["Połowa", maxi(1, korony / 2)], ["Wszystko", korony]]:
		var b := Gk.przycisk(str(w[0]), func(): _stawka(int(w[1])), false, 130.0, 40.0)
		b.disabled = korony < 1
		h2.add_child(b)
	v.add_child(h2)
	var info := Gk.tekst("", 17, Gk.TEKST)
	info.name = "info_stawki"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	srodek.add_child(wybor_stawki)
	_przycisk("btn_stawka", "Ustal stawkę", _zacznij, true)
	_przycisk("btn_do_karczmy", "Wróć do Karczmy", k.wroc)
	_odswiez_stawke()

func _krok(h: HBoxContainer, ile: int) -> void:
	var b := Gk.przycisk("%s%d" % ["+" if ile > 0 else "−", absi(ile)], func(): _stawka(stawka + ile), false, 74.0, 48.0)
	b.disabled = int(Game.state["korony"]) < 1
	h.add_child(b)

func _stawka(ile: int) -> void:
	stawka = clampi(ile, 1, maxi(1, int(Game.state["korony"])))
	pole.text = str(stawka)
	Audio.play("monety_przesun", 1.1, -6.0)
	_odswiez_stawke()

func _odswiez_stawke() -> void:
	var info: Label = wybor_stawki.find_child("info_stawki", true, false)
	var b: Button = przyciski.get_node("btn_stawka")
	var ok := KosciPartia.moze_zaczac(stawka)
	b.disabled = not ok
	if int(Game.state["korony"]) < 1:
		info.text = "Nie masz koron na stawkę. Zdobędziesz je w misjach."
	elif ok:
		info.text = "Przeciwnik dołoży tyle samo. Do wygrania: %d koron." % (stawka * 2)
	else:
		info.text = "Stawka musi być od 1 do %d koron." % int(Game.state["korony"])
	info.add_theme_color_override("font_color", Gk.TEKST if ok else Gk.SZKARLAT_J)

func _zacznij() -> void:
	if zajety or not KosciPartia.zacznij(stawka):
		return
	Audio.play("monety_przesun")
	_mow("stawka")
	_pokaz()

# ---------------------------------------------------------------- tura gracza
func _rzuc() -> void:
	if zajety or not KosciPartia.rzuc():
		return
	_zajmij("Kości w kubku...")
	await _rzut(ja, KosciPartia.stan()["gracz1"], [])
	_pokaz()

func _przelacz(i: int) -> void:
	if zajety or KosciPartia.etap() != "wybor":
		return
	ja[i].zachowana = not ja[i].zachowana
	ja[i].queue_redraw()
	Audio.play("ui_wybor")
	_opis_przerzutu()

func _zachowane() -> Array:
	return range(5).filter(func(i): return ja[i].zachowana)

func _opis_przerzutu() -> void:
	var b: Button = przyciski.get_node_or_null("btn_przerzuc")
	if b == null:
		return
	var n := 5 - _zachowane().size()
	b.disabled = n == 0
	b.text = "Przerzuć pozostałe" if n == 5 or n == 0 else "Przerzuć pozostałe (%d)" % n

func _przerzuc() -> void:
	_tura(_zachowane())

func _bez_przerzutu() -> void:
	_tura([0, 1, 2, 3, 4])

## Kończy turę gracza: stan i wypłata zapisane od razu, dalej tylko odtwarzanie wyników.
func _tura(zachowane: Array) -> void:
	if zajety or not KosciPartia.zakoncz(zachowane):
		return
	var s := KosciPartia.stan()
	_zajmij("Drugi rzut" if zachowane.size() < 5 else "Zostawiasz wszystkie kości")
	if zachowane.size() < 5:
		await _rzut(ja, s["gracz"], zachowane)
	_uklad_gracza(s["gracz"])
	await _czekaj(0.8)
	l_etap.text = "Tura przeciwnika"
	l_kom.text = "Pierwszy rzut"
	_mow("tura")
	await _czekaj(0.6)
	await _rzut(on, s["rywal1"], [])
	_uklad_rywala(s["rywal1"])
	await _czekaj(1.1)
	var rz: Array = s["rywal_zachowane"]
	if rz.size() < 5:
		l_kom.text = "Przeciwnik zostawia %s i przerzuca resztę" % ("%d z 5 kości" % rz.size()) if rz.size() > 0 else "Przeciwnik przerzuca wszystkie kości"
		for i in rz:
			on[i].zachowana = true
			on[i].queue_redraw()
			Audio.play("ui_wybor", 0.9)
		await _czekaj(1.2)
		await _rzut(on, s["rywal"], rz)
	else:
		l_kom.text = "Przeciwnik zostawia wszystkie kości"
	_uklad_rywala(s["rywal"])
	await _czekaj(0.9)
	var w := int(s["wynik"])
	_mow("wygrana" if w > 0 else ("przegrana" if w < 0 else "remis"))
	Audio.play("monety_przesun")
	if w > 0:
		Audio.play("monety")
	_pokaz()

func _zajmij(etap: String) -> void:
	zajety = true
	l_etap.text = etap
	l_kom.text = ""
	for i in 5:
		ja[i].aktywna = false
	for b in przyciski.get_children():
		b.disabled = b.name != "btn_do_karczmy"      # wyjście zawsze możliwe - partia jest zapisana

func _czekaj(s: float) -> void:
	await get_tree().create_timer(maxf(0.01, s / tempo)).timeout

## Potrząsanie kubkiem, wysypanie, toczenie. Kości z „zachowane” leżą nietknięte.
func _rzut(kosci: Array, wyniki: Array, zachowane: Array) -> void:
	for i in 5:
		if not zachowane.has(i):
			kosci[i].ustaw(0)
			kosci[i].zachowana = false
	kubek.pelny = true
	Audio.play("kosci_kubek")
	var tw := create_tween()
	for i in 7:                          # potrząsanie: kubek w ręce, nad blatem
		var z := 1.0 if i % 2 == 0 else -1.0
		tw.tween_property(kubek, "position", KUBEK + Vector2(13 * z, 7 * ((i % 3) - 1)), 0.11 / tempo)
		tw.parallel().tween_property(kubek, "wys", 0.75 + 0.25 * z, 0.11 / tempo)
		tw.parallel().tween_property(kubek, "rotation", 0.1 * z, 0.11 / tempo)
	var w_gore := kosci != ja            # kości przeciwnika lądują w górnym rzędzie
	var cel := KUBEK + Vector2(-6, -52 if w_gore else 62)
	var kat := 0.32 if w_gore else -0.32
	tw.tween_property(kubek, "position", cel, 0.18 / tempo)
	tw.parallel().tween_property(kubek, "wys", 0.45, 0.18 / tempo)
	tw.parallel().tween_property(kubek, "rotation", kat, 0.18 / tempo)
	tw.parallel().tween_property(kubek, "klatka", 3, 0.18 / tempo)
	await tw.finished
	Audio.play("kosci_rzut")
	kubek.pelny = false
	var wylot := srodek.global_position + cel + Kubek.WYLOT.rotated(kat)
	var naj := 0.0
	for i in 5:
		if not zachowane.has(i):
			var dl := (0.85 + 0.09 * i + randf() * 0.1) / tempo
			naj = maxf(naj, dl)
			kosci[i].rzuc(int(wyniki[i]), wylot, dl)
	var tp := create_tween()
	tp.tween_interval(0.35 / tempo)
	tp.tween_property(kubek, "position", KUBEK, 0.32 / tempo)
	tp.parallel().tween_property(kubek, "klatka", 0, 0.2 / tempo)
	tp.parallel().tween_property(kubek, "wys", 0.0, 0.32 / tempo)
	tp.parallel().tween_property(kubek, "rotation", 0.0, 0.32 / tempo)
	await get_tree().create_timer(naj + 0.12 / tempo).timeout

# ---------------------------------------------------------------- podsumowanie
func _buduj_podsumowanie() -> void:
	var s := KosciPartia.stan()
	s["obejrzane"] = 1
	var w := int(s["wynik"])
	var st := int(s["stawka"])
	podsumowanie = Gk.rama(14.0, 0.95)
	podsumowanie.name = "podsumowanie"
	podsumowanie.position = Vector2(382, 142)
	podsumowanie.custom_minimum_size = Vector2(600, 0)
	var v := Gk.vb(5)
	podsumowanie.add_child(v)
	var kol: Color = Gk.ZIELEN if w > 0 else (Gk.SZKARLAT_J if w < 0 else Gk.ZLOTO_J)
	var t := Gk.tytul("Wygrana!" if w > 0 else ("Przegrana" if w < 0 else "Remis"), 28, kol)
	t.name = "wynik"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 3)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for x in [["Ty", KosciUklad.nazwa(s["gracz"]), Gk.TEKST], [str(_dane().get("imie", "")), KosciUklad.nazwa(s["rywal"]), Gk.TEKST],
			["Wygrywasz" if w > 0 else ("Tracisz" if w < 0 else "Odzyskujesz"), "%s%d koron" % ["+" if w > 0 else ("−" if w < 0 else ""), st], kol],
			["Twoje korony", str(int(Game.state["korony"])), Gk.ZLOTO_J]]:
		g.add_child(Gk.tekst(str(x[0]), 17, Gk.PRZYG, false))
		g.add_child(Gk.gruby(str(x[1]), 18, x[2]))
	v.add_child(g)
	var bilans := Gk.tekst("Partie: %d  ·  wygrane %d  ·  przegrane %d  ·  remisy %d" % [int(s["partie"]), int(s["wygrane"]), int(s["przegrane"]), int(s["remisy"])], 14, Gk.PRZYG)
	bilans.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(bilans)
	srodek.add_child(podsumowanie)
	_przycisk("btn_ponownie", "Zagraj ponownie", func():
		if KosciPartia.nowa():
			_mow("powitanie" if int(Game.state["korony"]) > 0 else "bez_koron")
			_pokaz(), true)
	_przycisk("btn_do_karczmy", "Wróć do Karczmy", k.wroc)
