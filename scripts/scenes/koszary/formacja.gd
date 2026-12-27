class_name KFormacja
extends RefCounted
## 6. Koszary Szkarłatnej Gwardii: dwie zakładki.
##   Drużyna    - duża przewijana lista bohaterów (dotknięcie otwiera kartę postaci) i stół taktyczny z szykiem 2×5:
##                figurki bohaterów na polach, przeciąganie i dotknięcia, aury i kierunek buffów po najechaniu.
##   Zbrojownia - wspólny magazyn wyposażenia (KZbrojownia).
## p.tryb = "arena" ustawia osobny szyk areny (10 miejsc, bez limitu z kampanii) - wtedy bez zakładek.
## Instrukcje mówi Odetta przy pierwszej wizycie (TutorialManager, zdarzenie KOSZARY_OPENED); znak „?” powtarza je na żądanie.

const KOLOR_AURY := {"obrazenia": Color(1.0, 0.34, 0.26), "szybkosc": Color(1.0, 0.63, 0.19), "redukcja": Color(0.36, 0.6, 1.0),
	"redukcja_magii": Color(0.92, 0.92, 1.0), "regeneracja": Color(0.36, 0.9, 0.48), "zloto": Color(1.0, 0.83, 0.3),
	"odp_trucizna": Color(0.62, 0.95, 0.35)}
## Rozkaz dowódcy ma własny wygląd, żeby nie mylił się z aurami pól: proporzec i narożniki zamiast wypełnionego pola i strzałek.
const KOLOR_ROZKAZU := Color(0.78, 0.1, 0.07)
const KOLOR_ROZKAZU_OGOLNY := Color(0.95, 0.9, 0.76)

static func buduj(k: BarracksScene, c: Control, p: Dictionary) -> void:
	var kl := str(p.get("tryb", "formacja"))
	var v: VBoxContainer = k.pelny(Gk.vb(8), c)
	var zakladka := str(p.get("tab", "druzyna"))
	if kl != "arena":
		v.add_child(_zakladki(k, p, zakladka))
	var tresc := Control.new()
	tresc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tresc)
	if zakladka == "zbrojownia" and kl != "arena":
		KZbrojownia.buduj(k, tresc, p)
	else:
		_druzyna(k, tresc, p, kl)
	if kl != "arena":
		_samouczek(k, zakladka)

# ---------------------------------------------------------------- zakładki i pomoc
static func _zakladki(k: BarracksScene, p: Dictionary, akt: String) -> Control:
	var h := Gk.hb(6)
	for z in [["druzyna", "Drużyna", "formacja"], ["zbrojownia", "Zbrojownia", "miecze"]]:
		var b := Gk.przycisk(z[1], func():
			if akt == z[0]:
				return
			p["tab"] = z[0]
			p.erase("item")
			Audio.play("ui_tab")
			if z[0] == "zbrojownia":
				Audio.play("ui_zbrojownia")
			k.odswiez(), akt == z[0], 210.0, 44.0, z[2])
		b.name = "tab_" + z[0]
		b.add_theme_font_override("font", Gk.f_tytul())
		b.add_theme_font_size_override("font_size", 22)
		h.add_child(b)
	h.add_child(Gk.rozpor())
	var opis := Gk.tekst("Przeciągnij bohatera na stół albo dotknij przycisku szyku przy jego karcie." if akt == "druzyna"
		else "Wybierz przedmiot, potem bohatera, któremu go dasz.", 15, Gk.PRZYG, false)
	opis.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(opis)
	var pomoc := Gk.przycisk("?", func():
		TutorialManager.zdarzenie("KOSZARY_HELP", {"zakladka": akt}), false, 44.0, 44.0)
	pomoc.name = "btn_pomoc"
	pomoc.tooltip_text = "Pomoc: Odetta wyjaśni ten ekran"
	pomoc.add_theme_font_size_override("font_size", 24)
	h.add_child(pomoc)
	return h

static func _samouczek(k: BarracksScene, zakladka: String) -> void:
	TutorialManager.podlacz(k, func(cel: String, _kt: Dictionary):
		var w: Control = null
		match cel:
			"_chronione":
				return []
			"lista_bohaterow": w = k.find_child("lista_bohaterow", true, false)
			"stol": w = k.find_child("stol_taktyczny", true, false)
			"zbrojownia": w = k.find_child("tab_zbrojownia", true, false)
			"pomoc": w = k.find_child("btn_pomoc", true, false)
			"magazyn": w = k.find_child("magazyn", true, false)
		return w.get_global_rect() if w != null else Rect2())
	TutorialManager.zdarzenie("KOSZARY_OPENED" if zakladka == "druzyna" else "ZBROJOWNIA_OPENED", {"zakladka": zakladka})

# ---------------------------------------------------------------- drużyna
static func _druzyna(k: BarracksScene, c: Control, p: Dictionary, kl: String) -> void:
	var sel := str(p.get("sel", ""))
	if sel != "" and not Game.ma(sel):
		sel = ""
	var units := _jednostki(kl)
	var h: HBoxContainer = k.pelny(Gk.hb(14), c)

	# ---- lista bohaterów: dominujący element ekranu
	var lewa := Gk.rama(12.0)
	lewa.custom_minimum_size = Vector2(500, 0)
	lewa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lewa.size_flags_stretch_ratio = 0.8
	var lv := Gk.vb(8)
	lewa.add_child(lv)
	var ile := 0
	for id in Data.hero_ids():
		if Game.ma(id):
			ile += 1
	lv.add_child(Gk.naglowek("Bohaterowie Gwardii  ·  %d" % ile, 20))
	var lista := Gk.vb(8)
	var przew := Gk.przewijany(lista)
	przew.name = "lista_bohaterow"
	lv.add_child(przew)
	for id in Data.hero_ids():
		if Game.ma(id):
			lista.add_child(_karta_bohatera(k, p, id, kl, sel))
	h.add_child(lewa)

	# ---- stół taktyczny i opis aur
	var prawa := Gk.vb(8)
	prawa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(prawa)
	var info := Gk.rama(10.0)
	var stol := StolTaktyczny.nowy(k, p, kl, units, sel, info)
	stol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prawa.add_child(stol)
	info.custom_minimum_size = Vector2(0, 104)
	prawa.add_child(info)
	stol.opisz(sel)

## Karta bohatera: portret, imię, poziom, rola, HP z paskiem, stan zdrowia, miejsce w szyku, gotowość awansu.
static func _karta_bohatera(k: BarracksScene, p: Dictionary, id: String, kl: String, sel: String) -> Control:
	var def := Data.hero(id)
	var wiersz := Gk.hb(8)
	var karta := Gk.karta(func(): k.idz("bohater", {"id": id}), sel == id, 8.0)
	var pan: PanelContainer = karta[0]
	pan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	karta[1].name = "lawka_" + id
	karta[1].tooltip_text = "Karta postaci"
	karta[1].set_drag_forwarding(func(_poz): return _ciagnij(id, karta[1]), Callable(), Callable())
	karta[1].mouse_entered.connect(func():
		var s: StolTaktyczny = k.find_child("stol_taktyczny", true, false)
		if s != null:
			s.podswietl(id))
	karta[1].mouse_exited.connect(func():
		var s: StolTaktyczny = k.find_child("stol_taktyczny", true, false)
		if s != null:
			s.podswietl(""))
	var stan := "" if kl == "arena" else Gk.stan_bohatera(id)
	var rh := Gk.hb(12)
	rh.add_child(Gk.portret(id, Vector2(76, 76), stan))
	var rv := Gk.vb(2)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var g := Gk.hb(8)
	var n := Gk.gruby(str(def.get("imie", id)), 19, Gk.PRZYG if stan == "polegly" else Gk.ZLOTO_J)
	n.clip_text = true
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var oddz := Rozkaz.oddzial_bohatera(id)
	if oddz != "":
		g.add_child(Gk.znak_oddzialu(oddz, 22.0))
	if kl != "arena" and Game.dowodca() == id:
		var szt := Ikona.nowa("sztandar", 20.0, Gk.SZKARLAT_J)
		szt.name = "sztandar_" + id
		szt.tooltip_text = "Dowódca drużyny"
		g.add_child(szt)
	g.add_child(n)
	if kl != "arena" and Game.moze_awansowac(id):
		var aw := Gk.odznaka("Awans", Gk.ZIELEN)
		aw.name = "awans_" + id
		aw.tooltip_text = "Stać cię na trening: %d koron" % Game.koszt_awansu(id)
		g.add_child(aw)
	g.add_child(Gk.odznaka("poz. %d" % Game.poziom(id), Gk.ZLOTO))
	rv.add_child(g)
	var kim := KDowodca.przynaleznosc(id) if oddz != "" else str(def.get("tytul", def.get("profesja", "")))
	rv.add_child(Gk.tekst("%s  ·  %s" % [kim, ", ".join(def.get("role", []))], 14, Gk.PRZYG, false))
	if kl != "arena":
		var pasek := Gk.pasek_hp(id, 15.0)
		rv.add_child(pasek)
		k.zywe.append(func(): pasek.queue_redraw())
	var dol := Gk.hb(10)
	var st_txt := "Zdrowy"
	var st_kol := Gk.ZIELEN
	if kl == "arena":
		st_txt = "Na arenę z pełnym zdrowiem"
		st_kol = Gk.PRZYG
	elif stan == "polegly":
		st_txt = "Poległ  ·  lazaret %s" % Gk.czas(Game.czas_do_zdrowia(id))
		st_kol = Color(0.6, 0.6, 0.6)
	elif stan == "ranny":
		st_txt = "Ranny  ·  zdrowy za %s" % Gk.czas(Game.czas_do_zdrowia(id))
		st_kol = Gk.SZKARLAT_J
	var stl := Gk.tekst(st_txt, 14, st_kol, false)
	stl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dol.add_child(stl)
	var pole := Game.pole_bohatera(id, kl)
	var miejsce := "Rezerwa" if pole == -1 else "%s, tor %d" % ["Przednia linia" if Formation.rzad(pole) == 0 else "Tylna linia", Formation.tor(pole) + 1]
	dol.add_child(Gk.tekst(miejsce, 14, Gk.ZLOTO if pole != -1 else Gk.PRZYG, false))
	rv.add_child(dol)
	rh.add_child(rv)
	Gk.do_karty(karta, rh)
	wiersz.add_child(pan)
	var wyb := Gk.przycisk("", func():
		p["sel"] = "" if sel == id else id
		Audio.play("ui_wybor")
		k.odswiez(), sel == id, 46.0, 46.0, "formacja")
	wyb.name = "wybierz_" + id
	wyb.tooltip_text = "Wybierz do ustawienia w szyku"
	wyb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wyb.set_drag_forwarding(func(_poz): return _ciagnij(id, wyb), Callable(), Callable())
	wiersz.add_child(wyb)
	return wiersz

static func _jednostki(kl: String) -> Array:
	var out: Array = []
	for pole in Formation.POLA:
		var id := str(Game.szyk(kl)[pole])
		if id != "" and Game.ma(id):
			out.append(Progression.bohater(id, Game.poziom(id), Game.spec(id), Game.ekwipunek(id), pole))
	var d := Game.dowodca_misji() if kl != "arena" else ""       # arena nie ma dowódcy
	for u in out:
		if u.id == d:
			u.rozkaz = Rozkaz.aktywny(d, u.poziom)
	Formation.przelicz_aury(out)
	return out

static func _ciagnij(id: String, zrodlo: Control):
	var podglad := Gk.portret(id, Vector2(64, 64))
	zrodlo.set_drag_preview(podglad)
	return {"bohater": id}

static func _brak_miejsc(kl: String = "formacja") -> String:
	if kl == "arena":
		return "Drużyna areny jest pełna (10). Zdejmij kogoś, żeby zrobić miejsce."
	return "Brak wolnych miejsc w drużynie (%d). Wykup kolejne pole szyku za %d koron." % [Game.miejsca(), Game.koszt_pola()]

static func _dotknij(k: BarracksScene, p: Dictionary, pole: int) -> void:
	var kl := str(p.get("tryb", "formacja"))
	var sel := str(p.get("sel", ""))
	var kto := str(Game.szyk(kl)[pole])
	var info := ""
	if sel == "" or not Game.ma(sel):
		p["sel"] = kto
		if kto != "":
			Audio.play("ui_wybor")
	elif kto == sel:
		Game.zdejmij(sel, kl)
		Audio.play("ui_click")
	elif not Game.ustaw(sel, pole, kl):
		info = _brak_miejsc(kl)
		Audio.play("ui_odmowa")
	else:
		Audio.play("ui_ustaw")
	k.odswiez(info)

static func _upusc(k: BarracksScene, p: Dictionary, id: String, pole: int) -> void:
	var kl := str(p.get("tryb", "formacja"))
	p["sel"] = id
	var ok := Game.ustaw(id, pole, kl)
	Audio.play("ui_ustaw" if ok else "ui_odmowa")
	k.odswiez("" if ok else _brak_miejsc(kl))


## Stół taktyczny dowódcy: plan bitwy na pergaminie rozłożonym na dębowym stole. Dwie kolumny (tylna i przednia linia)
## i pięć torów jak w walce; wrogowie nadciągają z prawej. Na polach stoją figurki bohaterów (klatka z gry na podstawce).
## Najechanie albo wybór bohatera podświetla pola w zasięgu jego aur (z CP, jak w walce), rysuje strzałki do
## wzmacnianych bohaterów i opisuje efekt w panelu pod stołem. Zasady formacji bez zmian - to tylko widok.
class StolTaktyczny extends Control:
	var k: BarracksScene
	var p: Dictionary
	var kl: String
	var units: Array = []
	var sel: String = ""
	var info: PanelContainer
	var hover: String = ""
	var _pola: Dictionary = {}        # pole -> Rect2 (lokalnie)
	var _nakladka: Control
	var _t: float = 0.0

	static func nowy(k_: BarracksScene, p_: Dictionary, kl_: String, units_: Array, sel_: String, info_: PanelContainer) -> StolTaktyczny:
		var s := StolTaktyczny.new()
		s.name = "stol_taktyczny"
		s.k = k_
		s.p = p_
		s.kl = kl_
		s.units = units_
		s.sel = sel_
		s.info = info_
		s.custom_minimum_size = Vector2(560, 380)
		s.mouse_filter = Control.MOUSE_FILTER_PASS
		s.resized.connect(s._uloz)
		return s

	func _ready() -> void:
		for pole in Formation.POLA:
			add_child(_pole(pole))
		_nakladka = Control.new()
		_nakladka.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_nakladka.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nakladka.draw.connect(_rysuj_strzalki)
		add_child(_nakladka)
		_uloz()

	func _process(d: float) -> void:
		if _aktywny() != "":
			_t += d
			queue_redraw()
			_nakladka.queue_redraw()

	func _aktywny() -> String:
		return hover if hover != "" else sel

	func _unit(id: String) -> CUnit:
		for u in units:
			if u.id == id:
				return u
		return null

	# geometria: margines stołu, pergamin, kolumny (tylna po lewej, przednia po prawej), pas wrogów po prawej
	func _pergamin() -> Rect2:
		return Rect2(Vector2(16, 14), size - Vector2(32, 28))

	func _uloz() -> void:
		var r := _pergamin()
		var naglowek := 34.0
		var legenda := 26.0
		var lewy := 34.0
		var wrogowie := 64.0
		var szer := (r.size.x - lewy - wrogowie - 18.0) / 2.0
		var wys := (r.size.y - naglowek - legenda - 8.0) / Formation.RZAD
		for tor in Formation.RZAD:
			for kol in 2:
				var pole := (Formation.RZAD + tor) if kol == 0 else tor
				var rr := Rect2(r.position + Vector2(lewy + kol * (szer + 18.0), naglowek + tor * wys + 3.0), Vector2(szer, wys - 6.0))
				_pola[pole] = rr
		for c in get_children():
			if c.has_meta("pole"):
				var rr: Rect2 = _pola[int(c.get_meta("pole"))]
				c.position = rr.position
				c.size = rr.size
		queue_redraw()

	func _pole(pole: int) -> Control:
		var odbl := Game.pole_odblokowane(pole, kl)
		var id := str(Game.szyk(kl)[pole])
		if not odbl:
			var z := Control.new()
			z.name = "zamkniete_%d" % pole
			z.set_meta("pole", pole)
			z.mouse_filter = Control.MOUSE_FILTER_PASS
			var h := Gk.hb(8)
			h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			h.alignment = BoxContainer.ALIGNMENT_CENTER
			h.add_child(Ikona.nowa("klodka", 26.0, Color(0.36, 0.28, 0.2)))
			var stac := Game.moze_kupic_pole(pole)
			var b := Gk.przycisk("%d" % Game.koszt_pola(), func():
				var ok := Game.kup_pole(pole)
				Audio.play("monety" if ok else "ui_odmowa")
				k.odswiez("Pole odblokowane." if ok else "Za mało koron — potrzeba %d." % Game.koszt_pola()), stac, 86.0, 38.0, "korona")
			b.name = "odblokuj_pole_%d" % pole
			b.tooltip_text = "Wykup to pole szyku"
			b.disabled = not stac
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(b)
			z.add_child(h)
			return z
		var btn := Button.new()
		btn.name = "pole_%d" % pole
		btn.set_meta("pole", pole)
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		btn.pressed.connect(func(): KFormacja._dotknij(k, p, pole))
		btn.mouse_entered.connect(func():
			if id != "":
				podswietl(id))
		btn.mouse_exited.connect(func(): podswietl(""))
		btn.set_drag_forwarding(
			func(_poz): return KFormacja._ciagnij(id, btn) if id != "" else null,
			func(_poz, d): return d is Dictionary and d.has("bohater"),
			func(_poz, d): KFormacja._upusc(k, p, str(d["bohater"]), pole))
		var fig := Control.new()
		fig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fig.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fig.draw.connect(func(): _rysuj_pole(fig, pole, id))
		btn.add_child(fig)
		var u := _unit(id)
		if u != null and not u.rozkaz.is_empty():         # sztandar na polu dowódcy
			var szt := Ikona.nowa("sztandar", 26.0, KOLOR_ROZKAZU)
			szt.name = "sztandar_dowodcy"
			szt.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			szt.position = Vector2(-30, 2)
			btn.add_child(szt)
		if id != "" and kl != "arena":
			k.zywe.append(func(): fig.queue_redraw())
		return btn

	func podswietl(id: String) -> void:
		if hover == id:
			return
		hover = id
		opisz(_aktywny())
		queue_redraw()
		if _nakladka != null:
			_nakladka.queue_redraw()

	## Pola w zasięgu aur bohatera: pole -> [kolor, nazwa aury].
	func _zasieg(id: String) -> Dictionary:
		var out: Dictionary = {}
		var u := _unit(id)
		if u == null:
			return out
		for s in u.skills_of("aura"):
			var ef: Dictionary = s.get("efekty", {})
			if ef.has("zloto") and ef.size() == 1:
				continue        # aura Koszar (korony) nie działa w walce na pola
			var kol: Color = KOLOR_AURY.get(str(ef.keys()[0]) if not ef.is_empty() else "", Gk.ZIELEN)
			var zas := Wfrp.zasieg_cp(str(s.get("zasieg", "")), u.cechy)
			for pole in Formation.POLA:
				if pole != u.slot and Formation.w_zasiegu(u.slot, pole, zas) and Game.pole_odblokowane(pole, kl):
					if not out.has(pole):
						out[pole] = [kol, str(s.get("nazwa", ""))]
		return out

	## Pola objęte Rozkazem, gdy zaznaczony jest dowodzący: pole -> "oddzial" | "pozostali".
	func _zasieg_rozkazu(id: String) -> Dictionary:
		var out: Dictionary = {}
		var d := _unit(id)
		if d == null or d.rozkaz.is_empty():
			return out
		for u in units:
			for z in u.aury_zrodla:
				if str(z.get("rodzaj", "")) == "rozkaz":
					out[u.slot] = str(z.get("grupa", ""))
		return out

	func _narozniki(r: Rect2, kol: Color, grubosc: float) -> void:
		var d := minf(r.size.y * 0.34, 18.0)
		for sx in [0, 1]:
			for sy in [0, 1]:
				var c := Vector2(r.position.x + r.size.x * sx, r.position.y + r.size.y * sy)
				var kx := Vector2(d if sx == 0 else -d, 0)
				var ky := Vector2(0, d if sy == 0 else -d)
				draw_polyline(PackedVector2Array([c + kx, c, c + ky]), kol, grubosc)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# dębowy stół: deski, słoje, ciemny brzeg
		draw_rect(r, Color(0.2, 0.11, 0.06))
		var deska := 46.0
		var y := 0.0
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		while y < r.size.y:
			draw_rect(Rect2(0, y, r.size.x, deska - 2), Color(0.27, 0.15, 0.08).lerp(Color(0.31, 0.18, 0.1), rng.randf()))
			for i in 4:
				var yy := y + rng.randf_range(6, deska - 8)
				draw_line(Vector2(0, yy), Vector2(r.size.x, yy + rng.randf_range(-3, 3)), Color(0.15, 0.08, 0.04, 0.5), 1.0)
			draw_line(Vector2(0, y + deska - 2), Vector2(r.size.x, y + deska - 2), Color(0.08, 0.04, 0.02), 2.0)
			y += deska
		draw_rect(r, Color(0.06, 0.03, 0.02), false, 4.0)
		draw_rect(r.grow(-3), Gk.ZLOTO_C, false, 1.0)
		# pergamin z planem bitwy
		var pg := _pergamin()
		draw_rect(Rect2(pg.position + Vector2(4, 5), pg.size), Color(0, 0, 0, 0.45))
		draw_rect(pg, Color(0.44, 0.35, 0.23))
		draw_rect(pg.grow(-6), Color(0.48, 0.38, 0.25))
		for i in 18:            # plamy i przetarcia
			var c := pg.position + Vector2(rng.randf() * pg.size.x, rng.randf() * pg.size.y)
			draw_circle(c, rng.randf_range(10, 40), Color(0.3, 0.22, 0.13, 0.12))
		draw_rect(pg, Color(0.24, 0.16, 0.09), false, 2.0)
		var atrament := Color(0.2, 0.12, 0.07, 0.85)
		var f := Gk.f_tytul()
		var fg := Gk.f_gruby()
		# nagłówki kolumn
		var p0: Rect2 = _pola.get(Formation.RZAD, Rect2())
		var p1: Rect2 = _pola.get(0, Rect2())
		for kol in 2:
			var rr: Rect2 = p0 if kol == 0 else p1
			var t := "TYLNA LINIA" if kol == 0 else "PRZEDNIA LINIA"
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
			draw_string(f, Vector2(rr.get_center().x - w * 0.5, pg.position.y + 25), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, atrament)
		# linia frontu między kolumnami
		var xf := (p0.end.x + p1.position.x) * 0.5
		for yy in range(int(p0.position.y), int(_pola.get(Formation.RZAD * 2 - 1, p0).end.y), 12):
			draw_line(Vector2(xf, yy), Vector2(xf, yy + 6), Color(0.3, 0.18, 0.1, 0.6), 2.0)
		# numery torów
		for tor in Formation.RZAD:
			var rr: Rect2 = _pola[tor]
			var nr: String = ["I", "II", "III", "IV", "V"][tor]
			draw_string(f, Vector2(pg.position.x + 8, rr.get_center().y + 7), nr, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, atrament)
		# wrogowie nadciągają z prawej: czerwone strzałki atramentem
		var xw := pg.end.x - 30.0
		for tor in Formation.RZAD:
			var cy: float = (_pola[tor] as Rect2).get_center().y
			var kol := Color(0.55, 0.08, 0.06, 0.85)
			draw_line(Vector2(xw + 18, cy), Vector2(xw - 14, cy), kol, 3.0)
			draw_colored_polygon(PackedVector2Array([Vector2(xw - 22, cy), Vector2(xw - 10, cy - 7), Vector2(xw - 10, cy + 7)]), kol)
		var tw := "WRÓG"
		draw_string(fg, Vector2(xw - 16, pg.position.y + 25), tw, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.55, 0.08, 0.06))
		# podświetlenie pól w zasięgu aury aktywnego bohatera
		var akt := _aktywny()
		var zas := _zasieg(akt)
		var puls := 0.55 + 0.45 * sin(_t * 4.0)
		for pole in zas:
			var rr: Rect2 = _pola[pole]
			var kol: Color = zas[pole][0]
			draw_rect(rr.grow(2), Color(kol, 0.18 + 0.12 * puls))
			draw_rect(rr.grow(2), Color(kol, 0.75), false, 2.0)
		# Rozkaz: członkowie oddziału w szkarłatnych narożnikach z proporcem, reszta (słabsza premia) w szarych, cieńszych
		var rozk := _zasieg_rozkazu(akt)
		for pole in rozk:
			var rr: Rect2 = _pola[pole]
			var pelna: bool = rozk[pole] == "oddzial"
			if pelna:
				draw_rect(rr, Color(KOLOR_ROZKAZU, 0.10 + 0.06 * puls))
			_narozniki(rr.grow(-1), KOLOR_ROZKAZU if pelna else KOLOR_ROZKAZU_OGOLNY, 3.5 if pelna else 2.0)
		var u := _unit(akt)
		if u != null and _pola.has(u.slot):
			draw_rect((_pola[u.slot] as Rect2).grow(3), Color(Gk.ZLOTO_J, 0.9), false, 3.0)
		# legenda
		var ly := pg.end.y - 20.0
		var lx := pg.position.x + 12.0
		var poz := [["podstawka", Color(0.75, 0.6, 0.35), "bohater"], ["krag", Color(0.3, 0.2, 0.12), "wolne pole"],
			["klodka", Color(0.36, 0.28, 0.2), "zamknięte"], ["aura", Gk.ZIELEN, "w zasięgu aury"], ["rozkaz", KOLOR_ROZKAZU, "Rozkaz"], ["wrog", Color(0.55, 0.08, 0.06), "kierunek wroga"]]
		for e in poz:
			var cc := Vector2(lx + 7, ly + 6)
			match str(e[0]):
				"podstawka": draw_circle(cc, 6, e[1])
				"krag": draw_arc(cc, 6, 0, TAU, 16, e[1], 1.5)
				"klodka": draw_rect(Rect2(cc - Vector2(5, 3), Vector2(10, 8)), e[1])
				"rozkaz": _narozniki(Rect2(cc - Vector2(6, 5), Vector2(12, 10)), e[1], 2.0)
				"aura": draw_rect(Rect2(cc - Vector2(6, 5), Vector2(12, 10)), Color(e[1], 0.6), false, 2.0)
				"wrog": draw_colored_polygon(PackedVector2Array([cc + Vector2(-6, 0), cc + Vector2(5, -5), cc + Vector2(5, 5)]), e[1])
			draw_string(fg, Vector2(lx + 18, ly + 11), str(e[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, atrament)
			lx += 26.0 + fg.get_string_size(str(e[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14.0

	## Pole: podstawka z figurką bohatera, imię, HP; puste - wyrysowany atramentem krąg.
	func _rysuj_pole(c: Control, pole: int, id: String) -> void:
		var r := Rect2(Vector2.ZERO, c.size)
		var atrament := Color(0.22, 0.14, 0.08, 0.8)
		if id == "" or not Game.ma(id):
			var cc := Vector2(r.size.x * 0.5, r.size.y * 0.5)
			var rad := minf(r.size.y * 0.36, 24.0)
			draw_dashed_circle(c, cc, rad, atrament)
			return
		var def := Data.hero(id)
		var stan := "" if kl == "arena" else Gk.stan_bohatera(id)
		# podstawka figurki
		var baza := Vector2(minf(r.size.y * 0.62, 46.0), r.size.y - 9.0)
		c.draw_set_transform(baza, 0.0, Vector2(1.0, 0.36))
		c.draw_circle(Vector2.ZERO, 26.0, Color(0.1, 0.06, 0.03, 0.8))
		c.draw_circle(Vector2(0, -3), 23.0, Color(0.5, 0.08, 0.06) if stan != "polegly" else Color(0.3, 0.3, 0.3))
		c.draw_arc(Vector2(0, -3), 23.0, 0, TAU, 28, Gk.ZLOTO, 2.0)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# figurka: pierwsza klatka postaci z gry, przeskalowana do wysokości pola (bez wygładzania)
		var fr := Art.frames(str(def.get("grafika", "")), "idle", "east")
		if not fr.is_empty():
			var tex: Texture2D = fr[0]
			var obsz := Figurki.obszar(str(def.get("grafika", "")), tex)
			var wys_cel := r.size.y - 6.0
			var sk := minf(wys_cel / maxf(obsz.size.y, 1.0), 1.4)
			var dst := Rect2(baza + Vector2(-obsz.size.x * sk * 0.5, -obsz.size.y * sk - 2.0), obsz.size * sk)
			var mod := Color(0.45, 0.45, 0.45) if stan == "polegly" else Color.WHITE
			c.draw_texture_rect_region(tex, dst, obsz, mod)
		# imię i zdrowie
		var x := baza.x + 38.0
		var fg := Gk.f_gruby()
		var n := str(def.get("imie", id))
		c.draw_string(fg, Vector2(x + 1, r.size.y * 0.42 + 1), n, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - x - 6, 17, Color(0, 0, 0, 0.5))
		c.draw_string(fg, Vector2(x, r.size.y * 0.42), n, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - x - 6, 17, Color(0.16, 0.08, 0.04))
		c.draw_string(fg, Vector2(x, r.size.y * 0.42 + 17), "poz. %d" % Game.poziom(id), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.3, 0.18, 0.1))
		Gk.rysuj_znak(c, Rozkaz.oddzial_bohatera(id), Vector2(x + 62, r.size.y * 0.42 + 12), 18.0)
		if kl != "arena":
			var bw := minf(r.size.x - x - 10.0, 150.0)
			var by := r.size.y * 0.42 + 24.0
			c.draw_rect(Rect2(x, by, bw, 7), Color(0.12, 0.05, 0.04))
			c.draw_rect(Rect2(x + 1, by + 1, (bw - 2) * Game.hp_proc(id), 5), Color(0.75, 0.12, 0.1) if stan != "polegly" else Color(0.4, 0.4, 0.4))
			if stan == "ranny":
				var s := Vector2(x + bw + 2, by - 8)
				c.draw_rect(Rect2(s.x - 2, s.y - 6, 4, 12), Gk.SZKARLAT)
				c.draw_rect(Rect2(s.x - 6, s.y - 2, 12, 4), Gk.SZKARLAT)

	static func draw_dashed_circle(c: Control, cc: Vector2, rad: float, kol: Color) -> void:
		var n := 16
		for i in n:
			if i % 2 == 0:
				c.draw_arc(cc, rad, TAU * i / n, TAU * (i + 1) / n, 4, kol, 1.5)

	## Strzałki od bohatera do wzmacnianych bohaterów (kierunek działania buffów).
	func _rysuj_strzalki() -> void:
		var akt := _aktywny()
		var u := _unit(akt)
		if u == null or not _pola.has(u.slot):
			return
		var zas := _zasieg(akt)
		var a: Vector2 = (_pola[u.slot] as Rect2).get_center()
		for pole in zas:
			var kto := str(Game.szyk(kl)[pole])
			if kto == "":
				continue
			var b: Vector2 = (_pola[pole] as Rect2).get_center()
			var kol: Color = zas[pole][0]
			var srodek := (a + b) * 0.5 + (b - a).orthogonal().normalized() * 18.0
			var pts := PackedVector2Array()
			for i in 13:
				var t := i / 12.0
				pts.append(a.lerp(srodek, t).lerp(srodek.lerp(b, t), t))
			_nakladka.draw_polyline(pts, Color(0, 0, 0, 0.5), 5.0)
			_nakladka.draw_polyline(pts, Color(kol, 0.95), 2.5)
			var kier := (pts[12] - pts[10]).normalized()
			var g := b - kier * 14.0
			_nakladka.draw_colored_polygon(PackedVector2Array([g + kier * 8.0, g - kier * 4.0 + kier.orthogonal() * 7.0, g - kier * 4.0 - kier.orthogonal() * 7.0]), kol)

	## Panel pod stołem: co daje i co otrzymuje aktywny bohater.
	func opisz(id: String) -> void:
		if info == null:
			return
		for ch in info.get_children():
			ch.queue_free()
		var v := Gk.vb(4)
		info.add_child(v)
		if id == "" or not Game.ma(id):
			v.add_child(Gk.gruby("Szyk  ·  %d z %d miejsc" % [Game.w_formacji(kl).size(), Game.limit_szyku(kl)], 17, Gk.ZLOTO_J))
			v.add_child(Gk.tekst("Najedź na bohatera albo go wybierz, żeby zobaczyć zasięg jego aur. Walczący wręcz dosięgają wroga tylko z przedniej linii.", 15, Gk.PRZYG))
			return
		var g := Gk.hb(10)
		var t := Gk.gruby(str(Data.hero(id).get("imie", id)), 18, Gk.ZLOTO_J)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(t)
		var u := _unit(id)
		if u != null and id == sel:
			var zd := Gk.przycisk("Zdejmij z szyku", func():
				Game.zdejmij(id, kl)
				Audio.play("ui_click")
				k.odswiez(), false, 0.0, 34.0)
			zd.name = "btn_zdejmij_z_szyku"
			g.add_child(zd)
		v.add_child(g)
		if u == null:
			v.add_child(Gk.tekst("W rezerwie. Dotknij pola na stole, żeby go wstawić." if id == sel else "W rezerwie.", 15, Gk.TEKST))
			if Game.polegly(id) and kl != "arena":
				v.add_child(Gk.tekst("Leży w lazarecie — nie wyruszy na misję, dopóki nie wróci.", 15, Gk.SZKARLAT_J))
			return
		var daje: Array = []
		for s in u.skills_of("aura"):
			var ef: Array = []
			for e in s.get("efekty", {}):
				ef.append(Formation.nazwa_efektu(e, float(s["efekty"][e])))
			daje.append("%s: %s (%s)" % [str(s.get("nazwa", "")), ", ".join(ef), Formation.nazwa_zasiegu(Wfrp.zasieg_cp(str(s.get("zasieg", "")), u.cechy))])
		if not u.rozkaz.is_empty():
			var tr: Array = []
			for w in KDowodca.wiersze(u.rozkaz):
				tr.append("%s %s" % [w[0], w[1]])
			var tl := Gk.tekst("%s (stopień %s): %s" % [str(u.rozkaz["nazwa"]), Rozkaz.rzymska(int(u.rozkaz["stopien"])), "; ".join(tr)], 14, Gk.ZLOTO_J)
			tl.name = "opis_rozkazu"
			v.add_child(tl)
		elif kl != "arena" and Rozkaz.uprawniony(id):
			v.add_child(Gk.tekst("Może dowodzić (%s). Dowódcę wybierasz przed misją." % str(Rozkaz.bohatera(id)["nazwa"]), 14, Gk.ZLOTO))
		v.add_child(Gk.tekst("Daje: " + ("; ".join(daje) if not daje.is_empty() else "brak aur"), 14, Gk.TEKST))
		var otrz: Array = []
		for z in u.aury_zrodla:
			var ef2: Array = []
			for e in z["efekty"]:
				ef2.append(Formation.nazwa_efektu(e, float(z["efekty"][e])))
			otrz.append("%s %s: %s" % [", ".join(ef2), "z Rozkazu" if str(z.get("rodzaj", "")) == "rozkaz" else "od", z["od"]])
		v.add_child(Gk.tekst("Otrzymuje: " + ("; ".join(otrz) if not otrz.is_empty() else "żadnych buffów pozycyjnych"), 14, Gk.ZIELEN if not otrz.is_empty() else Gk.PRZYG))


## Obszar nieprzezroczysty pierwszej klatki postaci (figurka bez pustych marginesów płótna).
class Figurki:
	static var _cache: Dictionary = {}

	static func obszar(folder: String, tex: Texture2D) -> Rect2:
		if _cache.has(folder):
			return _cache[folder]
		var r := Rect2(Vector2.ZERO, tex.get_size())
		var img := tex.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var u := img.get_used_rect()
			if u.size.x > 0:
				r = Rect2(u)
		_cache[folder] = r
		return r
