class_name SalaKarczmy
extends Control
## Żywa sala karczmy: tło z kominkiem, meble, postacie na swoich miejscach, stół do kości. Sam widok - kto gdzie stoi,
## decyduje Karczma.rozstaw(), a co się dzieje po dotknięciu - KTawerna. Leży pod interfejsem (z_index), wypełnia cały ekran.

signal wybrano(id: String)          # dotknięto bohatera
signal kosci                        # dotknięto stołu do kości albo Mortimera
signal puste                        # dotknięto pustego miejsca

const KAT := "res://assets/levels/karczma/sala/"
const W := 1280.0
const H := 720.0

var swiat: Node2D                   # układ tła 1280x720, skalowany do okna
var ludzie: Node2D                  # postacie i meble, sortowane po y
var postacie: Dictionary = {}       # id -> {aktor, przycisk, znak}
var cisza: bool = false             # otwarty panel bohatera - bez dymków w tle
var _dymek: Control = null
var _do_rozmowy: float = 3.0
var _gwar: float = 5.0

static func nowa(rozstawienie: Dictionary) -> SalaKarczmy:
	var s := SalaKarczmy.new()
	s.name = "sala"
	s.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	s.z_index = -300                # razem ze światłami (z do 100) pod nagłówkiem i panelami
	s._zbuduj(rozstawienie)
	return s

func _zbuduj(rozstawienie: Dictionary) -> void:
	var d := Karczma.dane()
	swiat = Node2D.new()
	add_child(swiat)
	var bg := LevelBg.new()
	swiat.add_child(bg)
	bg.setup("karczma")
	var cienie := Fx.Cienie.new()
	swiat.add_child(cienie)
	ludzie = Node2D.new()
	ludzie.y_sort_enabled = true
	swiat.add_child(ludzie)
	cienie.swiat = ludzie
	for r in d.get("rekwizyty", []):
		var t := Art.tex(KAT + str(r["plik"]))
		if t == null:
			continue
		var m := Sprite2D.new()
		m.texture = t
		m.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		m.centered = false
		m.offset = Vector2(-t.get_width() * 0.5, -t.get_height()).round()
		m.position = Vector2(float(r["x"]), float(r["y"]))
		ludzie.add_child(m)
	for t in d.get("tlum", []):
		_aktor("res://assets/characters/" + str(t["postac"]), {"w": 44, "h": 108}, float(t["x"]), float(t["y"]), bool(t["lewo"]))
	for id in rozstawienie:
		var m: Dictionary = rozstawienie[id]
		var def := Data.hero(id)
		var a := _aktor(str(def.get("grafika", "")), def.get("placeholder", {}), m["x"], m["y"], m["lewo"])
		_interakcja(id, a, str(def.get("imie", id)), "" if m["gosc"] else "korona", func(): wybrano.emit(id))
	var h: Dictionary = d.get("kosci", {})
	var mh: Array = h.get("miejsce", [1150, 608, true])
	var am := _aktor(str(h.get("grafika", "")), {"w": 50, "h": 118}, float(mh[0]), float(mh[1]), bool(mh[2]))
	_interakcja("mortimer", am, "Kościany poker", "kosci", func(): kosci.emit())
	# stół z kubkiem i kośćmi też otwiera grę
	var st := _przycisk(Rect2(float(mh[0]) - 111, float(mh[1]) - 42, 222, 84), "stol_kosci", func(): kosci.emit(), am)
	swiat.add_child(st)
	for s in d.get("swiece", []):
		bg._dodaj_swiatlo({"x": s[0], "y": s[1], "promien": 110, "kolor": "#ffae4a", "sila": 0.25, "na_postaciach": 0.22, "migotanie": 0.16, "szybkosc": 1.2})
	if rozstawienie.has("shaily") and not rozstawienie["shaily"]["gosc"]:
		_opatrywanie(Vector2(float(rozstawienie["shaily"]["x"]) + 68, float(rozstawienie["shaily"]["y"]) - 52))
	gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			puste.emit())

func _aktor(folder: String, ph: Dictionary, x: float, y: float, lewo: bool) -> Actor:
	var a := Actor.new()
	ludzie.add_child(a)
	a.setup(folder, "east", ph, "", false)
	a.pokaz_hp = false
	a.position = Vector2(x, y)
	a.zwrot(lewo)
	a._t = randf() * 2.0             # oddechy nie w jednym takcie
	return a

func _interakcja(id: String, a: Actor, podpis: String, znak: String, cb: Callable) -> void:
	var w := maxf(62.0, float(a.ph.get("w", 44)) + 20.0)
	var h := float(a.ph.get("h", 110)) + 8.0
	var b := _przycisk(Rect2(a.position.x - w * 0.5, a.position.y - h, w, h), "postac_" + id, cb, a)
	swiat.add_child(b)
	var z := Control.new()           # znak nad głową: korona = do zwerbowania, kości = gra
	z.mouse_filter = Control.MOUSE_FILTER_IGNORE
	z.position = a.position + Vector2(0, -h - 14.0)
	if znak == "korona":
		var i := Ikona.nowa("korona", 18.0, Gk.ZLOTO_J)
		i.position = Vector2(-9, -9)
		z.add_child(i)
	elif znak == "kosci":
		var tk := TextureRect.new()
		tk.texture = Art.tex("res://assets/ui/kosci/kosc_5.png")
		tk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tk.size = Vector2(22, 22)
		tk.position = Vector2(-11, -11)
		tk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		z.add_child(tk)
	var l := Gk.gruby(podpis, 15, Gk.ZLOTO_J)
	l.add_theme_font_override("font", Gk.f_gruby())
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.01, 0.01))
	l.add_theme_constant_override("outline_size", 6)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(220, 20)
	l.position = Vector2(-110, -32)
	l.visible = false
	z.add_child(l)
	swiat.add_child(z)
	postacie[id] = {"aktor": a, "przycisk": b, "znak": z, "podpis": l}

func _przycisk(r: Rect2, nazwa: String, cb: Callable, a: Actor) -> Button:
	var b := Button.new()
	b.name = nazwa
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = r.position
	b.size = r.size
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	b.mouse_entered.connect(func():
		podswietl(a, true)
		Audio.play("ui_najechanie"))
	b.mouse_exited.connect(func(): podswietl(a, false))
	b.pressed.connect(func():
		Audio.play("ui_wybor")
		cb.call())
	return b

# ---------------------------------------------------------------- podświetlenie
class Obwodka extends Sprite2D:
	var za: Sprite2D
	func _process(_d: float) -> void:
		if za == null:
			return
		texture = za.texture
		flip_h = za.flip_h
		offset = za.offset
		position = za.position
		rotation = za.rotation
		scale = za.scale

func podswietl(a: Actor, tak: bool) -> void:
	if not is_instance_valid(a) or a.spr == null:
		return
	var o: Obwodka = a.get_node_or_null("obwodka")
	if o == null and tak:
		o = Obwodka.new()
		o.name = "obwodka"
		o.za = a.spr
		o.centered = false
		o.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/vfx/poswiata_postaci.gdshader")
		o.material = m
		a.add_child(o)
		o._process(0.0)
	if o != null:
		o.visible = tak or bool(a.get_meta("wybrany", false))
	for id in postacie:
		if postacie[id]["aktor"] == a:
			postacie[id]["podpis"].visible = o != null and o.visible

func zaznacz(id: String) -> void:
	for k in postacie:
		var a: Actor = postacie[k]["aktor"]
		a.set_meta("wybrany", k == id)
		podswietl(a, k == id)

# ---------------------------------------------------------------- układ
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and swiat != null:
		# szerszy ekran: obraz rośnie, a z góry ucieka sufit - podłoga z postaciami zawsze jest cała
		var s := maxf(size.x / W, size.y / H)
		swiat.scale = Vector2(s, s)
		swiat.position = Vector2((size.x - W * s) * 0.5, size.y - H * s)

## Punkt sali (układ 1280x720) w układzie tego widoku.
func na_ekran(p: Vector2) -> Vector2:
	return swiat.transform * p

# ---------------------------------------------------------------- życie sali
func _process(delta: float) -> void:
	_gwar -= delta
	if _gwar <= 0.0:                 # ktoś odstawia albo przesuwa kufel
		_gwar = randf_range(5.0, 11.0)
		Audio.play("kufel_przesun" if randf() < 0.6 else "kufel_lap", 1.0, -8.0)
	for id in postacie:
		var z: Control = postacie[id]["znak"]
		z.position.y = postacie[id]["aktor"].position.y - float(postacie[id]["przycisk"].size.y) - 14.0 + sin(Time.get_ticks_msec() / 420.0 + z.position.x) * 2.0
	if cisza:
		return
	_do_rozmowy -= delta
	if _do_rozmowy > 0.0:
		return
	_do_rozmowy = randf_range(6.5, 10.0)
	var ids := postacie.keys()
	var id: String = ids[randi() % ids.size()]
	var t := ""
	if id == "mortimer":
		t = kwestia_mortimera("sala")
	else:
		t = Karczma.kwestia(id, "gosc" if Game.ma(id) else "najemnik")
	dymek(id, t, 4.5)

static func kwestia_mortimera(rodzaj: String) -> String:
	var w: Array = Karczma.dane().get("kosci", {}).get("wypowiedzi", {}).get(rodzaj, [])
	return "" if w.is_empty() else str(w[randi() % w.size()])

## Dymek z wypowiedzią nad postacią.
func dymek(id: String, t: String, czas: float) -> void:
	schowaj_dymek()
	if t == "" or not postacie.has(id):
		return
	var a: Actor = postacie[id]["aktor"]
	var p := Gk.pergamin(t, 14)
	p.theme = Gk.theme()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.get_child(0).mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = Vector2(230, 0)
	p.size = Vector2(230, 0)
	p.modulate.a = 0.0
	p.z_index = 120
	swiat.add_child(p)
	_dymek = p
	var ustaw := func():
		p.size = Vector2(230, 0)
		p.position = Vector2(clampf(a.position.x - 115.0, 8.0, W - 238.0), maxf(108.0, a.position.y - float(postacie[id]["przycisk"].size.y) - 46.0 - p.size.y))
	ustaw.call_deferred()
	var tw := p.create_tween()
	tw.tween_interval(0.05)
	tw.tween_callback(ustaw)
	tw.tween_property(p, "modulate:a", 1.0, 0.25)
	tw.tween_interval(czas)
	tw.tween_property(p, "modulate:a", 0.0, 0.4)
	tw.tween_callback(p.queue_free)

func schowaj_dymek() -> void:
	if _dymek != null and is_instance_valid(_dymek):
		_dymek.queue_free()
	_dymek = null

func _opatrywanie(p: Vector2) -> void:
	var c := CPUParticles2D.new()
	c.position = p
	c.amount = 7
	c.lifetime = 1.8
	c.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	c.emission_rect_extents = Vector2(16, 20)
	c.gravity = Vector2(0, -16)
	c.spread = 30.0
	c.initial_velocity_max = 6.0
	c.scale_amount_min = 2.0
	c.scale_amount_max = 3.0
	c.color = Color(0.75, 0.95, 0.5, 0.75)
	swiat.add_child(c)

## Toast po werbunku: dwa kufle zderzają się nad bohaterem, pada kwestia, po chwili bohater wychodzi i zwalnia miejsce.
func toast(id: String, tekst: String) -> void:
	if not postacie.has(id):
		return
	var e: Dictionary = postacie[id]
	var a: Actor = e["aktor"]
	e["przycisk"].disabled = true
	e["przycisk"].mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in e["znak"].get_children():
		k.visible = false
	a.set_meta("wybrany", false)
	podswietl(a, false)
	_do_rozmowy = 9.0
	var gora := a.position + Vector2(0, -float(e["przycisk"].size.y) - 8.0)
	for strona in [-1.0, 1.0]:
		var s := Sprite2D.new()
		s.texture = Art.tex("res://assets/levels/karczma/props/kufel.png")
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.scale = Vector2(1.6 * -strona, 1.6)
		s.position = gora + Vector2(70.0 * strona, 26)
		s.z_index = 110
		s.modulate.a = 0.0
		swiat.add_child(s)
		var tw := s.create_tween()
		tw.tween_property(s, "modulate:a", 1.0, 0.12)
		tw.parallel().tween_property(s, "position", gora + Vector2(17.0 * strona, 0), 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(s, "rotation", 0.22 * strona, 0.32)
		tw.tween_property(s, "position", gora + Vector2(26.0 * strona, 3), 0.18)
		tw.tween_interval(1.5)
		tw.tween_property(s, "modulate:a", 0.0, 0.3)
		tw.tween_callback(s.queue_free)
	var tp := create_tween()
	tp.tween_interval(0.3)
	tp.tween_callback(func():
		Audio.play("toast")
		var p := CPUParticles2D.new()
		p.position = gora + Vector2(0, -14)
		p.z_index = 111
		p.one_shot = true
		p.explosiveness = 0.95
		p.amount = 26
		p.lifetime = 0.8
		p.spread = 70.0
		p.direction = Vector2(0, -1)
		p.initial_velocity_min = 60.0
		p.initial_velocity_max = 150.0
		p.gravity = Vector2(0, 420)
		p.scale_amount_min = 2.0
		p.scale_amount_max = 4.0
		p.color = Color(0.98, 0.93, 0.78)
		swiat.add_child(p)
		p.emitting = true)
	dymek(id, tekst, 2.6)
	tp.tween_interval(2.7)
	tp.tween_property(a, "modulate:a", 0.0, 0.7)
	tp.tween_callback(func():
		for k in ["aktor", "przycisk", "znak"]:
			e[k].queue_free()
		postacie.erase(id))
