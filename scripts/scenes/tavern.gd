class_name TavernScene
extends Node2D
## Prolog „Upadek Hufduhofu”, plansza 1: karczma "Pod Złotym Kuflem". Nauka strzelania.
## Borubar sam biega po kufle (TavernSim), gracz dotyka ekranu, żeby odepchnąć gości.
## Fabuła w ramce z przyciskiem; podpowiedzi mówi Odetta (TutorialManager) - na ich czas gra stoi.
## Po karczmie gracz od razu trafia na drogę z Hufduhofu (plansza 2 tej samej przygody).

var main: Node
var sim := TavernSim.new()
var cfg: Dictionary = {}
var bg: LevelBg
var world: Node2D
var borubar: Actor
var barman: Actor             # karczmarz (assets/characters/karczmarz): idle, attack = rzut kuflem
var barman_rzuca: bool = false
var _karczmarz_meta: Dictionary = {}
var goscie: Array = []        # Array[Actor] - goście (assets/characters/goscie): idle, walk (bieg), catch (łapanie kufla)
var kufel: Sprite2D
var lbl_licznik: Label
var panel_przygody: PanelPrzygody
var aktywna: bool = false
var vfx: VfxManager
var _etap: int = -1
const PRZYGODA := "prolog_wies"   # karczma to plansza 0 tej przygody
var py: float = 600.0

func _ready() -> void:
	cfg = Data.adventures.get("prolog_karczma", {})
	py = float(cfg.get("podloga_y", 600))
	sim.setup(cfg, int(Time.get_ticks_usec()))
	Audio.play_track(str(cfg.get("muzyka", "karczma")))
	Audio.play_ambient("karczma")
	bg = LevelBg.new()
	add_child(bg)
	bg.setup(str(cfg.get("poziom_grafiki", "karczma")))
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	vfx = VfxManager.dodaj(self, world)
	var folder := "res://assets/levels/karczma/props"
	# karczmarz za ladą (lada zasłania go od pasa w dół)
	barman = Actor.new()
	world.add_child(barman)
	barman.setup("res://assets/characters/karczmarz", "east", {"w": 70, "h": 120, "kolor": "#6b4a2a"}, "Karczmarz", false)
	barman.pokaz_hp = false
	_karczmarz_meta = Art.sprite_meta("res://assets/characters/karczmarz")
	barman.position = Vector2(float(cfg.get("barman_x", 1140)), float(cfg.get("barman_stopy_y", 544)))
	var lada := Art.tex(folder + "/lada.png")
	if lada != null:
		var s := Sprite2D.new()
		s.texture = lada
		s.centered = false
		s.position = Vector2(1280 - lada.get_width(), py + 40 - lada.get_height())
		s.z_index = 5
		add_child(s)
	else:
		# placeholder lady (rysowany przed barmanem, tak jak docelowa grafika)
		for r in [[Rect2(1040, py - 96, 240, 136), Color(0.24, 0.14, 0.08)], [Rect2(1030, py - 108, 250, 18), Color(0.42, 0.27, 0.14)]]:
			var c := ColorRect.new()
			c.position = r[0].position
			c.size = r[0].size
			c.color = r[1]
			c.z_index = 5
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(c)
	# goście: animowane postacie (mieszczanie i chłopi)
	var postacie: Array = cfg.get("klienci_postacie", ["chlop_miotla", "mieszczka", "chlop_kij"])
	for i in sim.klienci.size():
		var k: Dictionary = sim.klienci[i]
		var g := Actor.new()
		world.add_child(g)
		g.setup("res://assets/characters/goscie/" + str(postacie[i % postacie.size()]), "east", {"w": 40, "h": 104, "kolor": "#6b5a4a"}, "Gość", false)
		g.pokaz_hp = false
		g.position = Vector2(float(k["x"]), py)
		g.zwrot(float(k["x"]) > float(sim.borubar_x))    # na start patrzą w stronę sali
		goscie.append(g)
	borubar = Actor.new()
	world.add_child(borubar)
	borubar.setup("res://assets/characters/borubar", "east", Data.hero("borubar").get("placeholder", {}), "Borubar", false)
	borubar.pokaz_hp = false
	borubar.position = Vector2(sim.borubar_x, py)
	kufel = _sprite(folder + "/kufel.png", Vector2(-100, -100))
	kufel.z_index = 60
	kufel.visible = false
	add_child(kufel)
	_hud()
	TutorialManager.podlacz(self, _cel_samouczka)
	main.opowiesc(self, "Pod Złotym Kuflem", [
		"Hufduhof, wieczór. W karczmie Borubara tłok jak nigdy - barman rzuca kufle przez całą salę, a kto pierwszy złapie, ten pije."
	], func():
		aktywna = true
		_samouczek("STAGE_STARTED"), "Zaczynamy", true)

## Moment (s od początku rzutu), w którym kufel opuszcza dłoń karczmarza.
func _wypuszczenie() -> float:
	return float(_karczmarz_meta.get("wypuszczenie_ms", 220)) / 1000.0

## Skąd wylatuje kufel: dłoń karczmarza (sprite.json "dlon" względem stóp).
func _dlon_karczmarza() -> Vector2:
	var d: Array = _karczmarz_meta.get("dlon", [-40, -96])
	return barman.position + Vector2(float(d[0]), float(d[1]))

func _sprite(path: String, pos: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	var t := Art.tex(path)
	if t == null:
		var img := Image.create(40, 96, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.45, 0.4, 0.5))
		t = ImageTexture.create_from_image(img)
	s.texture = t
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.centered = false
	s.offset = -Vector2(t.get_width() * 0.5, t.get_height())
	s.position = pos
	return s

func _hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.theme = UiKit.theme()
	UiKit.full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	lbl_licznik = UiKit.outlined(UiKit.label("", 30, UiKit.GOLD, false))
	lbl_licznik.position = Vector2(24, 16)
	root.add_child(lbl_licznik)
	# panel przygody jak w bitwie: karczma to pierwsza z plansz prologu
	var adv := Data.adventure(PRZYGODA)
	panel_przygody = PanelPrzygody.nowy(str(adv.get("nazwa", "")))
	panel_przygody.ustaw_tor(adv.get("plansze", []), 0)
	root.add_child(panel_przygody)
	var skip := UiKit.button("Pomiń", _koniec, 130.0, 46.0)
	skip.position = Vector2(1130, 664)
	root.add_child(skip)

func _unhandled_input(ev: InputEvent) -> void:
	if not aktywna or TutorialManager.blokuje_klik():     # „OK” na panelu samouczka to nie strzał
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * ev.position
		if sim.strzal(pos.x):
			Audio.play("lightning", 1.4)
			vfx.odtworz("piorun", Vector2(pos.x, py))

func _process(delta: float) -> void:
	if aktywna:
		sim.step(minf(delta, 0.05))
		for ev in sim.events:
			_zdarzenie(ev)
		sim.events.clear()
	var krok := sim.borubar_x - borubar.position.x
	if absf(krok) > 0.05:
		borubar.zwrot(krok < 0.0)
	borubar.position.x = sim.borubar_x
	borubar.play("walk" if sim.borubar_idzie else "idle")
	for i in goscie.size():
		var k: Dictionary = sim.klienci[i]
		var g: Actor = goscie[i]
		var cel_x := float(k["x"])
		var ruch := cel_x - g.position.x
		g.position.x = cel_x
		g.modulate = Color(0.6, 0.75, 1.0) if float(k["slow_t"]) > 0.0 else Color(1, 1, 1)
		g.z_index = 2 if g.zajety() else 0     # łapiący kufel na wierzchu, nie chowa się za Borubarem
		if g.zajety():
			continue                        # łapie kufel - nie przerywać
		if absf(ruch) > 0.05 and absf(float(k["odrzut"])) <= 0.5:
			g.zwrot(ruch < 0.0)             # odrzucony strzałem leci tyłem, nie odwraca się
		g.play("walk" if absf(ruch) > 0.05 else "idle")
	# karczmarz: zamach zaczyna się tak, by kufel opuścił dłoń w chwili rzutu
	if not sim.kufel.is_empty():
		barman_rzuca = false
	elif aktywna and not sim.koniec and not barman_rzuca and sim.przerwa_t <= _wypuszczenie():
		barman_rzuca = true
		barman.play("attack", false, barman.czas_animacji("attack"))
	if sim.kufel.is_empty():
		kufel.visible = false
	else:
		var u := clampf(float(sim.kufel["t"]) / float(sim.kufel["T"]), 0.0, 1.0)
		var a := _dlon_karczmarza()
		var b := Vector2(float(sim.kufel["x1"]), py - 96.0)
		kufel.visible = true
		kufel.position = a.lerp(b, u) - Vector2(0, sin(u * PI) * 330.0)
		kufel.rotation = u * TAU * 2.0
	# kolejny etap karczmy (więcej gości walczy o kufle) - Odetta tłumaczy, co robić; pierwszy, gdy poleci kufel
	var e := sim.etap_podpowiedzi()
	if aktywna and e != _etap and not sim.koniec and (e > 0 or not sim.kufel.is_empty()):
		_etap = e
		_samouczek("TAVERN_STAGE", {"etap": e})
	lbl_licznik.text = "Kufle w beczce: %d/%d      Zabrane przez gości: %d" % [sim.zlapane, sim.cel(), sim.skradzione]
	panel_przygody.ustaw_cel("Złap kufle do beczki: %d/%d" % [sim.zlapane, sim.cel()], float(sim.zlapane) / maxf(1.0, float(sim.cel())))
	queue_redraw()

func _samouczek(nazwa: String, k: Dictionary = {}) -> void:
	var kontekst := {"przygoda": PRZYGODA, "plansza": 0}
	kontekst.merge(k, true)
	TutorialManager.zdarzenie(nazwa, kontekst)

## Co wskazuje złota strzałka w karczmie (układ ekranu 1280x720).
func _cel_samouczka(cel: String, _k: Dictionary) -> Variant:
	match cel:
		"_chronione":
			var out: Array = [panel_przygody.get_global_rect(), lbl_licznik.get_global_rect(), borubar.rect_postaci()]
			for g in goscie:
				out.append((g as Actor).rect_postaci())
			return out
		"licznik":
			return lbl_licznik.get_global_rect()
		"borubar":
			return borubar.rect_postaci()
		"cien_kufla":
			if sim.kufel.is_empty():
				return borubar.rect_postaci()
			return Rect2(float(sim.kufel["x1"]) - 50.0, py - 14.0, 100.0, 34.0)
		"gosc":
			var x := float(sim.kufel["x1"]) if not sim.kufel.is_empty() else sim.borubar_x
			var best: Actor = null
			var aktywni := sim.klienci.any(func(kl): return bool(kl["aktywny"]))
			for i in goscie.size():
				if aktywni and not bool(sim.klienci[i]["aktywny"]):
					continue
				if best == null or absf(goscie[i].position.x - x) < absf(best.position.x - x):
					best = goscie[i]
			return best.rect_postaci() if best != null else Rect2()
		"tor_plansz":
			return panel_przygody.tor.get_global_rect()
		"cel_misji":
			return panel_przygody.rect_celu()
	return Rect2()

func _draw() -> void:
	# cień w miejscu, gdzie spadnie kufel
	if not sim.kufel.is_empty():
		var u := clampf(float(sim.kufel["t"]) / float(sim.kufel["T"]), 0.0, 1.0)
		var c := Vector2(float(sim.kufel["x1"]), py + 6.0)
		var r := 22.0 + 26.0 * u
		draw_set_transform(c, 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.25 + 0.35 * u))
		draw_arc(Vector2.ZERO, r, 0, TAU, 32, Color(1.0, 0.85, 0.3, 0.9), 3.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _zdarzenie(ev: Dictionary) -> void:
	var pos := Vector2(float(ev.get("x", 0.0)), py - 150.0)
	match str(ev["typ"]):
		"rzut":
			Audio.play("swing")
		"zlapany":
			Audio.play("mug_catch")
			Fx.tekst(self, pos, "Złapany!", Color(0.5, 1.0, 0.4), 28)
		"skradziony":
			Audio.play("miss")
			var kto := int(ev.get("kto", -1))
			if kto >= 0 and kto < goscie.size():
				var g: Actor = goscie[kto]
				g.play("catch", false, maxf(g.czas_animacji("catch"), 0.3))
			Fx.tekst(self, pos, "Gość zabrał kufel!", Color(1.0, 0.5, 0.3), 26)
		"rozbity":
			Audio.play("mug_break")
			var r := _sprite("res://assets/levels/karczma/props/kufel_rozbity.png", Vector2(float(ev["x"]), py + 8.0))
			add_child(r)
			var tw := r.create_tween()
			tw.tween_interval(1.2)
			tw.tween_property(r, "modulate:a", 0.0, 0.5)
			tw.tween_callback(r.queue_free)
			Fx.tekst(self, pos, "Rozbity...", Color(0.8, 0.8, 0.8), 26)
		"koniec":
			_koniec()

var _zakonczono: bool = false

func _koniec() -> void:
	if _zakonczono:
		return
	_zakonczono = true
	aktywna = false
	for l in get_children():        # otwarta ramka fabularna znika - zastępuje ją zakończenie
		if l is CanvasLayer and l.layer >= 40 and not l is TutorialPanel:
			l.queue_free()
	Audio.play("door")
	panel_przygody.ustaw_tor(Data.adventure(PRZYGODA).get("plansze", []), 1)
	# karczma ukończona - prosto na drogę z Hufduhofu, kolejna plansza tej samej przygody (bez menu i Koszar)
	main.opowiesc(self, "Szczury!", [
		"Drzwi wylatują z zawiasów. Do karczmy wpadają szczuroludzie, a za nimi - coś znacznie gorszego.",
		"Borubar zarzuca na plecy ostatnią pełną beczkę i ucieka przez wieś."
	], func(): main.go("bitwa", {"przygoda": PRZYGODA, "trudnosc": "normal", "plansza": 1}), "W nogi!", true)
