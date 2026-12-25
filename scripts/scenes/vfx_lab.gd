class_name VfxLab
extends Node2D
## Podgląd efektów (menu -> Dźwięk i efekty -> Podgląd efektów). Pokazuje każdy efekt na prawdziwych postaciach przez ten sam
## VfxManager co walka i daje gotowy wpis "fx" do wklejenia w heroes.json / enemies.json.

var main: Node
var vfx: VfxManager
var world: Node2D
var szyk: Dictionary = {}       # uid -> CUnit (bohaterowie w formacji, do aur i Ultimate)
var aktorzy: Dictionary = {}    # uid -> Actor
var pozycje: Dictionary = {}
var cele: Array = []            # trzy cele: mały, wybrany, duży
var wybrany: Actor
var statusy: Dictionary = {}    # nazwa -> bool
var o_postac: OptionButton
var o_efekt: OptionButton
var o_kotw: OptionButton
var o_zasieg: OptionButton
var o_ult: OptionButton
var c_kolor: CheckBox
var kolor: ColorPickerButton
var c_petla: CheckBox
var suwaki: Dictionary = {}
var l_json: Label
var l_stan: Label
var _petla_t: float = 0.0
const KOTWICE := ["(domyślna)", "stopy", "srodek", "piers", "glowa", "nad_glowa"]
const ZASIEGI := ["ja", "sasiednie", "sasiednie_skos", "zasieg_2", "kolumna", "przed_mna", "za_mna", "rzad_przedni", "rzad_tylny", "druzyna"]

func _ready() -> void:
	var bg := LevelBg.new()
	add_child(bg)
	bg.setup("trakt")
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	vfx = VfxManager.dodaj(self, world)
	var ids := Data.hero_ids()
	for pole in mini(ids.size(), Formation.POLA):
		var u := Progression.bohater(str(ids[pole]), 12, "", {}, pole)
		u.uid = 100 + pole
		var a := _aktor(Data.hero(str(ids[pole])), false, Formation.pozycja(pole) + Vector2(60, 0))
		szyk[u.uid] = u
		aktorzy[u.uid] = a
		pozycje[u.uid] = a.position
	cele = [_aktor(Data.enemy("szczur"), true, Vector2(660, 560)), null, _aktor(Data.enemy("czempion_chaosu"), true, Vector2(900, 560))]
	_ui()
	_postac(0)

func _aktor(def: Dictionary, wrog: bool, p: Vector2) -> Actor:
	var a := Actor.new()
	world.add_child(a)
	a.setup(str(def.get("grafika", "")), "west" if wrog else "east", def.get("placeholder", {}), str(def.get("imie", def.get("nazwa", ""))), wrog, bool(def.get("boss", false)))
	a.zrodlo_vfx = vfx
	a.position = p
	return a

func _postac(i: int) -> void:
	if cele[1] != null:
		(cele[1] as Actor).queue_free()
	var id := o_postac.get_item_text(i)
	var wrog := not Data.enemy(id).is_empty()
	cele[1] = _aktor(Data.enemy(id) if wrog else Data.hero(id), wrog, Vector2(775, 430))
	wybrany = cele[1]
	_nadaj_statusy()

# ---------------------------------------------------------------- panel
func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var lewa := Gk.rama(8.0, 0.92)
	lewa.theme = Gk.theme()
	lewa.position = Vector2(6, 6)
	lewa.custom_minimum_size = Vector2(262, 0)
	layer.add_child(lewa)
	var v := Gk.vb(3)
	lewa.add_child(v)
	o_postac = _wybor(v, "Postać", Data.hero_ids() + Data.enemies.get("wrogowie", {}).keys(), _postac)
	o_efekt = _wybor(v, "Efekt", Data.vfx.get("efekty", {}).keys(), func(_i): _odswiez())
	o_kotw = _wybor(v, "Kotwica", KOTWICE, func(_i): _odswiez())
	var hk := Gk.hb(6)
	c_kolor = CheckBox.new()
	c_kolor.text = "Własny kolor"
	c_kolor.toggled.connect(func(_b): _odswiez())
	hk.add_child(c_kolor)
	kolor = ColorPickerButton.new()
	kolor.color = Color("#9a3cf0")
	kolor.custom_minimum_size = Vector2(70, 28)
	kolor.color_changed.connect(func(_c):
		c_kolor.button_pressed = true
		_odswiez())
	hk.add_child(kolor)
	v.add_child(hk)
	_suwak(v, "skala", 0.4, 2.5, 1.0)
	_suwak(v, "predkosc", 0.3, 3.0, 1.0)
	_suwak(v, "intensywnosc", 0.0, 3.0, 1.0)
	_suwak(v, "przezroczystosc", 0.1, 1.0, 1.0)
	_suwak(v, "x", -100.0, 100.0, 0.0, 1.0)
	_suwak(v, "y", -100.0, 100.0, 0.0, 1.0)
	c_petla = CheckBox.new()
	c_petla.text = "Powtarzaj co sekundę"
	v.add_child(c_petla)
	var h1 := Gk.hb(4)
	h1.add_child(_btn("Odtwórz", odtworz))
	h1.add_child(_btn("Na wszystkich", func():
		for a in cele: vfx.odtworz(_efekt(), a, fx())))
	v.add_child(h1)
	v.add_child(Gk.gruby("Statusy (włącz / wygaś)", 14, Gk.ZLOTO_J))
	var siatka := GridContainer.new()
	siatka.columns = 2
	for s in Data.vfx.get("statusy", {}):
		var b := _btn(str(s), Callable())
		b.name = "status_" + str(s)
		b.toggle_mode = true
		b.toggled.connect(func(wl: bool):
			statusy[s] = wl
			_nadaj_statusy())
		siatka.add_child(b)
	v.add_child(siatka)

	var prawa := Gk.rama(8.0, 0.92)
	prawa.theme = Gk.theme()
	prawa.position = Vector2(1010, 6)
	prawa.custom_minimum_size = Vector2(264, 0)
	layer.add_child(prawa)
	var p := Gk.vb(5)
	prawa.add_child(p)
	l_stan = Gk.tekst("", 14, Gk.ZIELEN)
	p.add_child(l_stan)
	p.add_child(Gk.gruby("Wpis \"fx\" umiejętności", 14, Gk.ZLOTO_J))
	l_json = Gk.tekst("", 14, Gk.TEKST)
	l_json.custom_minimum_size = Vector2(240, 0)
	l_json.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	p.add_child(l_json)
	p.add_child(_btn("Kopiuj JSON", func(): DisplayServer.clipboard_set(json())))
	o_zasieg = _wybor(p, "Aura", ZASIEGI, func(_i): pass)
	p.add_child(_btn("Puls aury (środek przodu)", puls))
	o_ult = _wybor(p, "Ultimate", Data.vfx.get("ultimate", {}).keys(), func(_i): pass)
	p.add_child(_btn("Odpal Ultimate", ultimate))
	var h2 := Gk.hb(4)
	h2.add_child(_btn("Strzała", pocisk.bind("arrow.png")))
	h2.add_child(_btn("Ogień", pocisk.bind("fireball.png")))
	h2.add_child(_btn("Magia", pocisk.bind("magic_bolt.png")))
	p.add_child(h2)
	var h3 := Gk.hb(4)
	h3.add_child(_btn("Stres ×50", func():
		for i in 50:
			vfx.za(i * 0.02, func(): vfx.odtworz(_efekt(), Vector2(randf_range(300, 980), randf_range(330, 620)), fx()))))
	h3.add_child(_btn("Wyczyść", vfx.wyczysc))
	p.add_child(h3)
	var bt := _btn("Tempo ×1", Callable())
	bt.pressed.connect(func():
		vfx.tempo = fmod(vfx.tempo, 3.0) + 1.0
		bt.text = "Tempo ×%d" % int(vfx.tempo))
	p.add_child(bt)
	p.add_child(_btn("Wróć do menu", func(): main.go("menu")))
	_odswiez()

func _btn(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

func _wybor(v: Container, nazwa: String, lista: Array, cb: Callable) -> OptionButton:
	var h := Gk.hb(6)
	var l := Gk.tekst(nazwa, 14, Gk.PRZYG, false)
	l.custom_minimum_size = Vector2(62, 0)
	h.add_child(l)
	var o := OptionButton.new()
	o.add_theme_font_size_override("font_size", 14)
	o.fit_to_longest_item = false
	o.clip_text = true
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for x in lista:
		o.add_item(str(x))
	o.item_selected.connect(cb)
	h.add_child(o)
	v.add_child(h)
	return o

func _suwak(v: Container, nazwa: String, od: float, do_: float, start: float, krok: float = 0.05) -> void:
	var h := Gk.hb(6)
	var l := Gk.tekst(nazwa, 13, Gk.PRZYG, false)
	l.custom_minimum_size = Vector2(104, 0)
	var s := HSlider.new()
	s.min_value = od
	s.max_value = do_
	s.step = krok
	s.value = start
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(_x): _odswiez())
	h.add_child(l)
	h.add_child(s)
	v.add_child(h)
	s.set_meta("start", start)
	suwaki[nazwa] = s

# ---------------------------------------------------------------- akcje
func _efekt() -> String:
	return o_efekt.get_item_text(o_efekt.selected)

## Tylko parametry różne od domyślnych - taki wpis trafia do danych.
func fx() -> Dictionary:
	var f := {"efekt": _efekt()}
	if c_kolor.button_pressed:
		f["kolor"] = "#" + kolor.color.to_html(false)
	if o_kotw.selected > 0:
		f["kotwica"] = o_kotw.get_item_text(o_kotw.selected)
	for n in ["skala", "predkosc", "intensywnosc", "przezroczystosc"]:
		var s: HSlider = suwaki[n]
		if not is_equal_approx(s.value, s.get_meta("start")):
			f[n] = snappedf(s.value, 0.01)
	if suwaki["x"].value != 0.0 or suwaki["y"].value != 0.0:
		f["przesuniecie"] = [int(suwaki["x"].value), int(suwaki["y"].value)]
	return f

func json() -> String:
	return "\"fx\": " + JSON.stringify(fx())

func _odswiez() -> void:
	if l_json != null:
		l_json.text = json()

func odtworz() -> void:
	vfx.odtworz(_efekt(), wybrany, fx())

func _nadaj_statusy() -> void:
	var l := statusy.keys().filter(func(s): return statusy[s])
	for a in cele:
		if a != null:
			a.ustaw(0.7, l, 7, 10)

func puls() -> void:
	var u: CUnit = szyk[102]
	var stare := u.skills
	u.skills = [{"typ": "aura", "zasieg": o_zasieg.get_item_text(o_zasieg.selected), "efekty": {"obrazenia": 0.1}}]
	if c_kolor.button_pressed:
		u.skills[0]["fx"] = {"kolor": "#" + kolor.color.to_html(false)}
	vfx._pulsy.clear()
	vfx.puls_aury(u, szyk.values(), pozycje)
	u.skills = stare

func ultimate() -> void:
	var ef := o_ult.get_item_text(o_ult.selected)
	var kto: CUnit = szyk[100]
	for u in szyk.values():
		if str(u.ult.get("efekt", "")) == ef:
			kto = u
	var a: Actor = aktorzy[kto.uid]
	var start := vfx.ultimate(kto, a, str(kto.ult.get("nazwa", "Ultimate")), ef)
	var na := aktorzy.values() if ef in ["leczenie_druzyny", "tarcza_druzyny"] else cele
	vfx.za(start, func():
		vfx.skutek_ultimate(ef, a.position, na)
		if ef == "leczenie_druzyny":
			for x in na: vfx.odtworz("leczenie", x, {"kolor": "zloto"}))
	var st: Array = {"tarcza_druzyny": ["tarcza", "wzmocnienie"], "ogluszenie_wszystkich": ["ogluszenie"], "status_wszystkich": ["spowolnienie"]}.get(ef, [])
	if not st.is_empty():
		vfx.za(start, func():
			for x in na: x.ustaw(0.7, st, 7, 10))
		vfx.za(start + 4.0, func():
			for x in na:
				if is_instance_valid(x): x.ustaw(0.7, [], 7, 10)
			_nadaj_statusy())

func pocisk(plik: String) -> void:
	var od: Actor = aktorzy[107]
	var p := "res://assets/fx/" + plik
	vfx.pocisk(od.position + Vector2(0, -od.wys * 0.6), wybrany.position + Vector2(0, -wybrany.wys * 0.5), p, 0.35, 0.0, Color.WHITE)
	vfx.za(0.35, func(): vfx.odtworz(str(Data.vfx["pociski"][plik]["trafienie"]), wybrany))

func _process(delta: float) -> void:
	l_stan.text = "FPS %d   efekty %d   cząstki %d" % [int(Engine.get_frames_per_second()), vfx.aktywne.size(), vfx.czastki.lista.size()]
	if c_petla.button_pressed:
		_petla_t -= delta
		if _petla_t <= 0.0:
			_petla_t = 1.0
			odtworz()
