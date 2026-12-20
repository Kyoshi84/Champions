class_name BattleScene
extends Node2D
## Ekran walki: pokazuje symulację Combat. Sam nie liczy żadnych zasad - tylko rysuje, gra dźwięki
## i przekazuje akcje gracza (strzał z nieba, Ultimate). Obsługuje też prolog (ucieczka Borubara).

var main: Node
var adv_id: String = "piwnice_carroburga"
var arena_id: String = ""         # niepusty = potyczka na arenie (bez strzału gracza, Ultimate same, bez lazaretu)
var trudnosc: String = "normal"
var adv: Dictionary = {}
var diff: Dictionary = {}
var heroes: Array = []
var sim: Combat
var plansza: int = 0
var faza: String = "pauza"      # walka | pauza
var _t: float = 0.0
var tempo: float = 1.0
var bg: LevelBg
var world: Node2D
var aktorzy: Dictionary = {}    # uid -> Actor
var hud: Control
var lbl_cel: Label
var lbl_korony: Label
var lbl_podp: Label
var panel_podp: PanelContainer
var boss_bar: ProgressBar
var lbl_boss: Label
var ult_btns: Dictionary = {}   # uid -> Button
var btn_tempo: Button
var _podp_t: float = 0.0
var _zebrane: float = 0.0
var slady: Fx.Krew                # plamy krwi na ziemi
var podloze: Node2D               # kręgi pod bohaterami (pod postaciami)
var kregi: Dictionary = {}        # uid -> Fx.Krag
var dom: Dictionary = {}          # uid -> pole bohatera w formacji (tam wraca po doskoku)
var _scroll_t: float = 0.0        # marsz na następną planszę - tło jedzie, walka trwa
var _w_locie: float = 0.0         # korony w monetach, które jeszcze nie doleciały do licznika
var panel_celu: PanelPrzygody
var lbl_nazwa: Label
var pasek_celu: Control
var tor_plansz: HBoxContainer
var start_plansza: int = -1       # od której planszy zacząć (prolog: 1 - karczmę gracz ma już za sobą)
var _widziani: Dictionary = {}    # uid wrogów, którzy już weszli na ekran (zdarzenia samouczka)
var _ranny_zgloszony: bool = false
const LICZNIK := Vector2(34, 30)  # dokąd lecą monety
var liczby: Fx.Liczby             # jedna warstwa wszystkich liczb obrażeń i leczenia
var _dot: Dictionary = {}         # "uid:rodzaj" -> suma obrażeń od ognia / trucizny / krwawienia, zrzucana co 0,5 s
var _dot_t: float = 0.0
var polegli: Array = []           # [aktor, kałuża] poległych bohaterów - zostają na ziemi do końca przygody
const DOT := ["ogien", "trucizna", "krwawienie"]
const KOLOR_RODZAJU := {"wrecz": Color(1.0, 0.93, 0.62), "dystans": Color(1.0, 0.93, 0.62), "magia": Color(0.78, 0.55, 1.0),
	"ogien": Color(1.0, 0.56, 0.16), "trucizna": Color(0.55, 0.95, 0.32), "krwawienie": Color(0.9, 0.12, 0.12), "strzal": Color(0.72, 0.9, 1.0)}
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	adv = Game.arena_przygoda(arena_id) if arena_id != "" else Data.adventure(adv_id)
	diff = Data.difficulty("normal" if arena_id != "" else trudnosc)
	bg = LevelBg.new()
	add_child(bg)
	bg.setup(str(adv.get("poziom_grafiki", "hufduhof")))
	slady = Fx.Krew.new()
	add_child(slady)
	podloze = Node2D.new()
	add_child(podloze)
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child(world)
	liczby = Fx.Liczby.new()
	add_child(liczby)
	heroes = Game.arena_druzyna() if arena_id != "" else Game.druzyna(adv)
	for h in heroes:
		h.uid = 100 + h.slot
		var a := Actor.new()
		world.add_child(a)
		a.setup(str(h.def.get("grafika", "")), "east", h.def.get("placeholder", {}), h.nazwa, false)
		a.position = Vector2(h.x, h.y)
		aktorzy[h.uid] = a
		dom[h.uid] = a.position
		var k := Fx.Krag.new()
		k.position = a.position + Vector2(0, 4)
		podloze.add_child(k)
		kregi[h.uid] = k
	_buduj_hud()
	if arena_id != "":           # na arenie nie ma monet - licznik koron zbędny
		for c in hud.get_children():
			if c == lbl_korony or (c is Ikona and c.nazwa == "korona"):
				c.visible = false
	if heroes.is_empty():
		faza = "pauza"
		if arena_id != "":
			_nakladka("Brak drużyny", "Ustaw drużynę areny.", [["Arena", func(): main.go("koszary", {"ekran": "arena"})]])
			return
		_nakladka("Brak drużyny", "Ustaw w formacji przynajmniej jednego zdrowego bohatera.", [["Koszary", func(): main.go("koszary")]])
		return
	TutorialManager.podlacz(self, _cel_samouczka)
	var od := start_plansza
	if od < 0:                   # pierwsza plansza walki (plansza "karczma" rozgrywa się na osobnym ekranie)
		od = 0
		var pl: Array = adv.get("plansze", [])
		while od < pl.size() - 1 and str(pl[od].get("typ", "")) == "karczma":
			od += 1
	_start(od)

# ---------------------------------------------------------------- przebieg
func _start(idx: int) -> void:
	plansza = idx
	for uid in aktorzy.keys():
		if uid >= 1000:          # niedobitki z poprzedniej planszy rozpierzchają się
			var stary: Actor = aktorzy[uid]
			stary.pokaz_hp = false
			var tw := stary.create_tween()
			tw.set_parallel(true)
			tw.tween_property(stary, "position:x", stary.position.x + 260.0, 0.6)
			tw.tween_property(stary, "modulate:a", 0.0, 0.6)
			tw.chain().tween_callback(stary.queue_free)
			aktorzy.erase(uid)
	_widziani.clear()              # każda plansza numeruje wrogów od nowa
	sim = Combat.new()
	sim.setup(heroes, adv, idx, diff, int(rng.randi()), float(Game.state.get("favor", 0.0)))
	var b: Dictionary = sim.board
	Audio.play_track("boss" if bool(b.get("boss", false)) else str(adv.get("muzyka", "walka")))
	_odswiez_tor()
	var podp := str(b.get("podpowiedz", ""))
	if podp == "":
		podp = str(b.get("opis", ""))
	_podpowiedz(podp, 7.0 if b.has("podpowiedz") else 3.0)
	_odswiez_hud()
	for h in heroes:
		if not h.alive:          # polegli nie wracają do końca przygody - ich ciała leżą tam, gdzie padli
			continue
		aktorzy[h.uid].pokaz_hp = true
		aktorzy[h.uid].martwy = false
		aktorzy[h.uid].modulate = Color(1, 1, 1, 1)
		aktorzy[h.uid].play("idle")
		kregi[h.uid].visible = true
	faza = "walka"
	_samouczek("STAGE_STARTED", {"cel": str(b.get("cel", ""))})

## Tło, krew i ciała poległych przesuwają się razem z drogą (marsz na kolejną planszę, ucieczka w prologu).
func _przesun_ziemie(dx: float) -> void:
	bg.przesun(dx)
	slady.przesun(dx)
	for p in polegli:
		var akt: Actor = p[0]
		var kal: Fx.Kaluza = p[1]
		if is_instance_valid(akt):
			akt.position.x -= dx
		if is_instance_valid(kal):
			kal.przesun(dx)
	polegli = polegli.filter(func(p): return is_instance_valid(p[1]) and p[1].position.x > -200.0)

## Liczba nad postacią, z uwzględnieniem ustawienia (wszystkie / krytyki i leczenie / brak).
func _liczba(a: Actor, txt: String, kol: Color, rozmiar: int, krytyk: bool = false, leczenie: bool = false) -> void:
	match Save.liczby:
		"brak":
			return
		"krytyki":
			if not krytyk and not leczenie:
				return
	liczby.dodaj(a.position + Vector2(0, -a.wys - (16.0 if krytyk else 4.0)), txt, kol, rozmiar, krytyk)

## Obrażenia od statusów (ogień, trucizna, krwawienie) zebrane z ostatnich 0,5 s - jedna liczba na cel.
func _zrzuc_dot() -> void:
	for klucz in _dot:
		var czesci: PackedStringArray = str(klucz).split(":")
		var akt: Actor = aktorzy.get(int(czesci[0]))
		var ile := roundi(float(_dot[klucz]))
		if akt != null and ile >= 1:
			_liczba(akt, str(ile), KOLOR_RODZAJU.get(czesci[1], Color.WHITE), 17)
	_dot.clear()

## Liczby z jednej paczki zdarzeń: ciosy jednego cyklu (A) w ten sam cel łączą się w „18 ×3”.
func _pokaz_obrazenia(lista: Array) -> void:
	var grupy: Dictionary = {}
	var kolejnosc: Array = []
	for ev in lista:
		var uid := int(ev["uid"])
		var rodzaj := str(ev.get("rodzaj", "wrecz"))
		if rodzaj in DOT:
			var k := "%d:%s" % [uid, rodzaj]
			_dot[k] = float(_dot.get(k, 0.0)) + float(ev["ile"])
			continue
		var seria := int(ev.get("seria", 0))
		var klucz := "%d:%d" % [seria, uid] if seria > 0 else "x%d:%d" % [kolejnosc.size(), uid]
		if not grupy.has(klucz):
			grupy[klucz] = {"uid": uid, "rodzaj": rodzaj, "ciosy": [], "krytyk": false}
			kolejnosc.append(klucz)
		grupy[klucz]["ciosy"].append(maxi(1, roundi(float(ev["ile"]))))
		if bool(ev.get("krytyk", false)):
			grupy[klucz]["krytyk"] = true
	for klucz in kolejnosc:
		var g: Dictionary = grupy[klucz]
		var akt: Actor = aktorzy.get(int(g["uid"]))
		if akt == null:
			continue
		var ciosy: Array = g["ciosy"]
		var txt := str(ciosy[0])
		if ciosy.size() > 1:
			var rowne := ciosy.all(func(c): return c == ciosy[0])
			var suma := 0
			for c in ciosy:
				suma += int(c)
			txt = ("%d ×%d" % [ciosy[0], ciosy.size()]) if rowne else ("%d (×%d)" % [suma, ciosy.size()])
		var wrog := int(g["uid"]) >= 1000
		var kryt: bool = g["krytyk"]
		var kol: Color = KOLOR_RODZAJU.get(str(g["rodzaj"]), Color.WHITE)
		if not wrog and str(g["rodzaj"]) in ["wrecz", "dystans"]:
			kol = Color(1.0, 0.36, 0.3)                    # bohater obrywa: czerwień
		if kryt:
			kol = Color(1.0, 0.62, 0.1) if wrog else Color(1.0, 0.16, 0.1)
			txt += "!"
		_liczba(akt, txt, kol, 30 if kryt else (19 if wrog else 21), kryt)

func _process(delta: float) -> void:
	_dot_t += delta
	if _dot_t >= 0.5:
		_dot_t = 0.0
		_zrzuc_dot()
	_podp_t -= delta
	if _podp_t <= 0.0 and panel_podp.visible:
		panel_podp.visible = false
	match faza:
		"walka":
			sim.step(delta * tempo)
			_zdarzenia()
			_synchronizuj(delta)
			_odswiez_hud()
			if bool(adv.get("ucieczka", false)):
				var kontakt := false
				for e in sim.enemies:
					if e.w_kontakcie:
						kontakt = true
				if not kontakt:
					_przesun_ziemie(70.0 * delta * tempo)
				for h in heroes:
					if h.alive and aktorzy[h.uid].anim != "attack":
						aktorzy[h.uid].play("idle" if kontakt else "walk")
			elif _scroll_t > 0.0:      # marsz na kolejną planszę w trakcie walki
				_scroll_t -= delta
				_przesun_ziemie(340.0 * delta)
				for h in heroes:
					if h.alive and aktorzy[h.uid].anim != "attack":
						aktorzy[h.uid].play("walk" if _scroll_t > 0.0 else "idle")
			if sim.result != "":
				_koniec_planszy()

func _unhandled_input(ev: InputEvent) -> void:
	if faza != "walka" or arena_id != "":     # na arenie gracz nie strzela
		return
	if TutorialManager.blokuje_klik():        # „OK” na panelu samouczka to nie strzał
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * ev.position
		sim.strzal_gracza(pos.x, pos.y)

func _koniec_planszy() -> void:
	faza = "pauza"
	_zdarzenia()
	var b: Dictionary = sim.board
	var ostatnia: bool = plansza >= adv.get("plansze", []).size() - 1
	if arena_id != "":
		_koniec_areny()
		return
	if sim.result == "wygrana":
		_zebrane += sim.zloto
		Game.dodaj_korony(sim.zloto)
		Game.zapisz_ranking(adv_id, trudnosc, plansza + 1, sim.time, heroes.map(func(h): return h.id))
		Audio.play("levelup")
		if not ostatnia:
			sim.odpoczynek()
			Game.save()
			# bez zatrzymywania walki: napis przejeżdża przez ekran, drużyna rusza dalej, wrogowie już napływają
			_baner("Plansza ukończona")
			if not bool(adv.get("ucieczka", false)):
				_scroll_t = 1.2
			_samouczek("STAGE_COMPLETED", {"plansza": plansza})
			_start(plansza + 1)
			return
		if bool(adv.get("prolog", false)):
			_koniec_prologu()
			return
		Game.zapisz_zdrowie(heroes)
		var n := Game.ukoncz_przygode(adv_id, trudnosc, rng, sim.mnoznik_klejnotow())
		var wypite := Game.zuzyj_eliksiry()
		Game.sklep_nowa_dostawa(rng)
		var opis := "Zdobyte w walce: %d koron\nNagroda za przygodę: %d koron" % [roundi(_zebrane), int(n["korony"])]
		if not wypite.is_empty():
			opis += "\nWypite eliksiry: %s" % ", ".join(wypite)
		if int(n["klejnoty"]) > 0:
			opis += "\nKlejnoty: +%d" % int(n["klejnoty"])
		if str(n["przedmiot"]) != "":
			opis += "\nŁup z bossa: %s" % str(Data.item(str(n["przedmiot"])).get("nazwa", ""))
		if float(n["favor"]) > 0.0:
			opis += "\nFavor: +%d%% do wszystkich zdobywanych koron" % roundi(float(n["favor"]) * 100.0)
		_nakladka("Zwycięstwo!", opis, [["Do Koszar", func(): main.go("koszary")]])
		return
	# przegrana
	Audio.play("death")
	if bool(b.get("przegrana_fabularna", false)):
		_koniec_prologu()
		return
	if bool(adv.get("prolog", false)):
		Game.save()
	else:
		Game.zuzyj_eliksiry()             # eliksiry działają przez jedną misję
		Game.sklep_nowa_dostawa(rng)      # misja rozegrana (także przegrana) - kupiec przywozi nowy towar
	var powod := "Upłynął limit czasu." if sim.powod == "czas" else "Cała drużyna poległa."
	var przyciski: Array = [["Spróbuj ponownie", func():
		for h in heroes:
			h.alive = true
			h.hp = h.max_hp
		_wskrzes_widok()
		_start(plansza)]]
	if not bool(adv.get("prolog", false)):
		przyciski.append(["Koszary (drużyna trafi do lazaretu)", func():
			Game.zapisz_zdrowie(heroes)
			main.go("koszary")])
		powod += "\nWzmocnij bohaterów, zmień formację albo dobierz inny skład."
	_nakladka("Porażka", powod, przyciski)

## Bohater pada: przewraca się, pod nim rozlewa się kałuża krwi, a ciało powoli w niej tonie.
func _polegl(uid: int, a: Actor) -> void:
	if kregi.has(uid):
		kregi[uid].visible = false
	Audio.play("death", 0.8)
	var kal := Fx.Kaluza.new()
	kal.dl = a.wys * 0.55
	kal.position = a.position + Vector2(-a.wys * 0.42, 4.0)
	kal.set_process(false)
	podloze.add_child(kal)
	polegli.append([a, kal])
	a.polegnij(func(): kal.set_process(true))

## „Spróbuj ponownie”: polegli wstają, ciała i kałuże znikają.
func _wskrzes_widok() -> void:
	for p in polegli:
		if is_instance_valid(p[1]):
			p[1].queue_free()
	polegli.clear()
	for h in heroes:
		var akt: Actor = aktorzy[h.uid]
		akt.create_tween().kill()
		akt.visible = true
		akt.rotation = 0.0
		akt.position = dom[h.uid]
		if akt._mat != null:
			akt._mat.set_shader_parameter("ziemia", 100000.0)

func _koniec_areny() -> void:
	var op := Data.arena_przeciwnik(arena_id)
	var do_areny := func(): main.go("koszary", {"ekran": "arena"})
	if sim.result == "wygrana":
		Audio.play("levelup")
		var n := Game.arena_wygrana(arena_id, sim.time)
		var opis := "%s pokonana w %.1f s%s" % [str(op.get("nazwa", "")), sim.time, "  —  nowy rekord!" if bool(n["rekord"]) else ""]
		opis += "\nNagroda: %d koron" % int(n["korony"])
		if int(n["klejnoty"]) > 0:
			opis += ", klejnoty +%d" % int(n["klejnoty"])
		if bool(n["pierwszy_raz"]):
			var lista := Data.arena_lista()
			var i := lista.find(op)
			if i >= 0 and i + 1 < lista.size() and not bool(lista[i + 1].get("wkrotce", false)):
				opis += "\nOdblokowano kolejny szczebel drabinki."
			else:
				opis += "\nKolejny przeciwnik jeszcze nie przybył na arenę."
		_nakladka("Zwycięstwo na arenie!", opis, [["Do areny", do_areny]])
		return
	Audio.play("death")
	_nakladka("Porażka na arenie", "Cała drużyna padła. Arena nie rani na stałe — nikt nie trafia do lazaretu.\nZmień skład albo ustawienie drużyny areny, potrenuj bohaterów i wróć.", [
		["Spróbuj ponownie", func(): main.go("bitwa", {"arena": arena_id})],
		["Do areny", do_areny]])

## Koniec prologu: chwila na upadek bohatera (i słowa Odetty), potem dotychczasowe zakończenie i Koszary.
func _koniec_prologu() -> void:
	Game.ukoncz_prolog()
	get_tree().create_timer(1.8).timeout.connect(func():
		if not is_instance_valid(self) or not is_inside_tree():
			return
		_samouczek("PROLOGUE_COMPLETED")
		TutorialManager.po_kolejce(func():
			main.opowiesc(self, "Upadek Hufduhofu", adv.get("po_przegranej", ["..."]), func(): main.go("koszary"), "Do Koszar")))

# ---------------------------------------------------------------- widok
func _aktor_wroga(e: CUnit) -> Actor:
	var a := Actor.new()
	world.add_child(a)
	a.setup(str(e.def.get("grafika", "")), "west", e.def.get("placeholder", {}), e.nazwa, true, e.boss)
	a.position = Vector2(e.x, e.y)
	if e.def.has("odcien") and a.spr != null:      # wariant wroga na tej samej grafice (np. Szczur Truciciel)
		a.spr.modulate = Art.col(str(e.def["odcien"]))
	aktorzy[e.uid] = a
	return a

func _jednostka(uid: int) -> CUnit:
	for h in heroes:
		if h.uid == uid:
			return h
	for e in sim.enemies:
		if e.uid == uid:
			return e
	return null

func _synchronizuj(delta: float) -> void:
	for e in sim.enemies:
		var a: Actor = aktorzy.get(e.uid)
		if a == null:
			a = _aktor_wroga(e)
		var cel := Vector2(e.x, e.y)
		var ruch: bool = cel.distance_to(a.position) > 0.6
		a.position = a.position.lerp(cel, minf(1.0, delta * 14.0))
		if a.anim != "attack" and a.anim != "hurt":
			a.play("walk" if ruch and not e.ma_status("ogluszenie") else "idle")
		a.ustaw(e.hp_ulamek(), e.statusy.map(func(s): return s["typ"]), e.hp, e.max_hp)
		if not _widziani.has(e.uid) and e.alive and e.x < 1180.0:
			_widziani[e.uid] = true
			_wrog_na_ekranie(e)
	for h in heroes:
		var a: Actor = aktorzy[h.uid]
		if h.alive:
			a.ustaw(h.hp_ulamek(), h.statusy.map(func(s): return s["typ"]))
		kregi[h.uid].ustaw("%d obr." % roundi(_obrazenia(h)), 1.0 - clampf(h.cd / maxf(h.cd_max, 0.1), 0.0, 1.0), h.alive)

## Obrażenia jednego ciosu bohatera przed pancerzem celu (liczba w kręgu pod bohaterem).
func _obrazenia(h: CUnit) -> float:
	var mn := h.skala_obrazen * (1.0 + float(h.aury.get("obrazenia", 0.0)))
	for s in h.skills_of("atak_mnoznik"):
		mn *= float(s.get("mnoznik", 1.0))
	return Wfrp.obrazenia_srednie(str(h.atak.get("typ", "wrecz")), float(h.atak.get("bron", 1.0)), h.cechy, {}, 0.0, mn) * Wfrp.ataki(h.cechy)

func _zdarzenia() -> void:
	_pokaz_obrazenia(sim.events.filter(func(e): return str(e["typ"]) == "obrazenia"))
	for ev in sim.events:
		var uid := int(ev.get("uid", ev.get("do", 0)))
		var a: Actor = aktorzy.get(uid)
		match str(ev["typ"]):
			"atak":
				var od: Actor = aktorzy.get(int(ev["od"]))
				if od != null:
					var id_od := int(ev["od"])
					if str(ev["rodzaj"]) == "wrecz" and id_od < 1000 and a != null and not od.w_doskoku:
						# doskok bohatera do celu i powrót na pole - sama wizualizacja ciosu
						var przy := a.position + Vector2(-52, 2)
						Fx.smuga(self, od.position + Vector2(0, -od.wys * 0.5), przy + Vector2(0, -od.wys * 0.5))
						od.doskok(przy, dom[id_od], tempo)
						var gdzie := a.position + Vector2(-6, -a.wys * 0.5)
						get_tree().create_timer(0.13 / tempo).timeout.connect(func(): Fx.ciecie(self, gdzie))
					else:
						od.play("attack", false, 0.4)
					if str(ev["rodzaj"]) != "wrecz" and a != null:
						Fx.pocisk(self, od.position + Vector2(0, -od.wys * 0.6), a.position + Vector2(0, -a.wys * 0.5), str(ev["pocisk"]),
							Color(0.5, 1.0, 0.4) if str(ev["rodzaj"]) == "magia" else Color(0.9, 0.9, 0.8))
					if str(ev["specjalny"]) != "":
						Fx.tekst(self, od.position + Vector2(0, -od.wys - 30), str(ev["specjalny"]) + "!", UiKit.GOLD, 20)
						if float(ev["promien"]) > 0.0 and a != null:
							Fx.ring(self, a.position + Vector2(0, -20), float(ev["promien"]), Color(1.0, 0.6, 0.2))
				Audio.play(str(ev["dzwiek"]))
			"obrazenia":
				if a != null:          # liczby pokazuje _pokaz_obrazenia (łączenie ciosów i statusów)
					a.blysk()
					var wrog: bool = uid >= 1000
					if not wrog:
						Audio.play("hurt")
						if not _ranny_zgloszony:
							_ranny_zgloszony = true
							_samouczek("HERO_DAMAGED", {"uid": uid})
					elif randf() < 0.5:
						slady.dodaj(a.position + Vector2(randf_range(-10, 24), randf_range(-4, 10)), randf_range(4.0, 7.0))
			"leczenie":
				if a != null and float(ev["ile"]) >= 1.0:
					_liczba(a, "+%d" % roundi(float(ev["ile"])), Color(0.42, 1.0, 0.5), 21, false, true)
			"status":
				if uid < 1000 and str(ev.get("status", "")) == "trucizna":
					_samouczek("HERO_POISONED", {"uid": uid})
			"smierc":
				if a != null and int(ev["team"]) == 0:
					_polegl(uid, a)
					# Odetta odzywa się, gdy ciało już leży
					get_tree().create_timer(1.6).timeout.connect(func():
						if is_instance_valid(self) and is_inside_tree():
							_samouczek("HERO_DIED", {"uid": uid}))
				elif a != null:
					a.umrzyj()
					if int(ev["team"]) == 1:
						Audio.play("skaven_die")
						slady.dodaj(a.position + Vector2(8, 4), 26.0 if a.boss else randf_range(11.0, 16.0))
						aktorzy.erase(uid)
						get_tree().create_timer(1.0).timeout.connect(a.queue_free)
			"zloto":
				# monety wypadają z wroga i po chwili same lecą do licznika; licznik rośnie, gdy dolecą
				var ile := float(ev["ile"])
				var sztuk := clampi(1 + int(ile / 2.0), 2, 5)
				_w_locie += ile
				var czesc := ile / sztuk
				Fx.monety(self, Vector2(float(ev.get("x", 640)), float(ev.get("y", 480))), LICZNIK, sztuk, func():
					_w_locie = maxf(0.0, _w_locie - czesc)
					Audio.play("coin", 1.0 + randf() * 0.3), tempo)
			"strzal":
				Fx.bolt(self, Vector2(float(ev["x"]), float(ev["y"])), float(Data.balance.get("strzal_gracza", {}).get("promien", 64)))
				Audio.play("lightning", 1.5)
			"ultimate":
				if a != null:
					Fx.tekst(self, a.position + Vector2(0, -a.wys - 40), str(ev["nazwa"]) + "!", UiKit.RED, 30)
					Fx.ring(self, a.position + Vector2(0, -40), 420.0, Color(1.0, 0.3, 0.2))
				Audio.play("levelup", 0.7)
			"furia":
				if a != null:
					Fx.tekst(self, a.position + Vector2(0, -a.wys - 40), "FURIA %d" % int(ev["stopien"]), Color(1.0, 0.2, 0.2), 26)
			"skok":
				if a != null:
					a.position = Vector2(_jednostka(uid).x, _jednostka(uid).y) if _jednostka(uid) != null else a.position
					Fx.tekst(self, a.position + Vector2(0, -a.wys - 10), "Skok!", Color(1.0, 0.5, 0.4), 20)
	sim.events.clear()

# ---------------------------------------------------------------- HUD
func _buduj_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Control.new()
	hud.theme = UiKit.theme()
	UiKit.full_rect(hud)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	# licznik koron (tu lecą monety)
	var moneta := Ikona.nowa("korona", 34.0, Gk.ZLOTO_J)
	moneta.position = LICZNIK - Vector2(17, 17)
	hud.add_child(moneta)
	lbl_korony = Gk.tytul("", 28)
	lbl_korony.position = Vector2(60, 10)
	hud.add_child(lbl_korony)
	# panel przygody w rogu: nazwa, cel z paskiem postępu, tor plansz (ukończone / bieżąca / kłódki / boss)
	panel_celu = PanelPrzygody.nowy(str(adv.get("nazwa", "")) + ("" if trudnosc == "normal" else "  ·  %s" % str(diff.get("nazwa", trudnosc))))
	lbl_nazwa = panel_celu.lbl_nazwa
	lbl_cel = panel_celu.lbl_cel
	pasek_celu = panel_celu.pasek
	tor_plansz = panel_celu.tor
	hud.add_child(panel_celu)
	btn_tempo = UiKit.button("Tempo x1", _zmien_tempo, 130.0, 44.0)
	btn_tempo.position = Vector2(1000, 664)
	hud.add_child(btn_tempo)
	if arena_id != "":
		var wa := UiKit.button("Poddaj się", func(): main.go("koszary", {"ekran": "arena"}), 130.0, 44.0)
		wa.position = Vector2(1138, 664)
		hud.add_child(wa)
	elif not bool(adv.get("prolog", false)):
		var w := UiKit.button("Koszary", func():
			if sim != null:
				Game.zapisz_zdrowie(heroes)
			main.go("koszary"), 130.0, 44.0)
		w.position = Vector2(1138, 664)
		hud.add_child(w)
	panel_podp = PanelContainer.new()
	panel_podp.position = Vector2(200, 110)
	panel_podp.custom_minimum_size = Vector2(700, 0)
	panel_podp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(panel_podp)
	lbl_podp = UiKit.label("", 22)
	lbl_podp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_podp.custom_minimum_size = Vector2(670, 0)
	panel_podp.add_child(lbl_podp)
	lbl_boss = UiKit.outlined(UiKit.label("", 22, UiKit.RED))
	lbl_boss.position = Vector2(400, 8)
	lbl_boss.custom_minimum_size = Vector2(480, 0)
	hud.add_child(lbl_boss)
	boss_bar = ProgressBar.new()
	boss_bar.position = Vector2(400, 40)
	boss_bar.custom_minimum_size = Vector2(480, 22)
	boss_bar.show_percentage = false
	boss_bar.max_value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.7, 0.12, 0.1)
	boss_bar.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.08, 0.05, 0.05)
	back.border_color = Color(0.62, 0.48, 0.22)
	back.set_border_width_all(2)
	boss_bar.add_theme_stylebox_override("background", back)
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(boss_bar)
	var hb := HBoxContainer.new()
	hb.position = Vector2(16, 650)
	hb.add_theme_constant_override("separation", 10)
	hud.add_child(hb)
	for h in heroes:
		if h.ult.is_empty() or bool(adv.get("auto_ult", false)):      # na arenie Ultimate odpalają się same
			continue
		var b := UiKit.button("", func(): sim.uzyj_ult(h), 230.0, 56.0)
		b.add_theme_font_size_override("font_size", 18)
		hb.add_child(b)
		ult_btns[h.uid] = b

## Tor plansz: ukończone na zielono, bieżąca z numerem, kolejne z kłódką, ostatnia to boss.
func _odswiez_tor() -> void:
	panel_celu.ustaw_tor(adv.get("plansze", []), plansza)

## Pas z napisem przejeżdża przez ekran i znika; niczego nie blokuje.
func _baner(t: String) -> void:
	var pas := ColorRect.new()
	pas.color = Color(0.04, 0.02, 0.02, 0.72)
	pas.size = Vector2(1280, 64)
	pas.position = Vector2(-1280, 250)
	pas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := Gk.hb(18)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Gk.tytul(t.to_upper(), 46, Gk.TEKST)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	h.add_child(Ikona.nowa("dalej", 44.0, Gk.ZLOTO_J))
	pas.add_child(h)
	hud.add_child(pas)
	var tw := pas.create_tween()
	tw.tween_property(pas, "position:x", 0.0, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_interval(1.3)
	tw.tween_property(pas, "modulate:a", 0.0, 0.4)
	tw.tween_callback(pas.queue_free)

func _zmien_tempo() -> void:
	tempo = 2.0 if tempo < 1.5 else (3.0 if tempo < 2.5 else 1.0)
	btn_tempo.text = "Tempo x%d" % int(tempo)

func _podpowiedz(t: String, czas: float) -> void:
	if t == "":
		panel_podp.visible = false
		return
	lbl_podp.text = t
	panel_podp.visible = true
	panel_podp.reset_size()
	_podp_t = czas

func _odswiez_hud() -> void:
	var cel := sim.opis_celu()
	var limit := float(diff.get("limit_czasu", 0))
	if limit > 0.0:
		cel += "     Czas: %d/%d s" % [int(sim.time), int(limit)]
	panel_celu.ustaw_cel(cel, sim.postep_celu())
	lbl_korony.text = "%d" % maxi(0, int(Game.state["korony"]) + roundi(sim.zloto - _w_locie))
	var boss: CUnit = null
	for e in sim.enemies:
		if e.boss and e.alive:
			boss = e
	boss_bar.visible = boss != null
	lbl_boss.visible = boss != null
	if boss != null:
		boss_bar.value = boss.hp_ulamek()
		lbl_boss.text = boss.nazwa + ("" if boss.furia == 0 else "   furia %d" % boss.furia)
	for h in heroes:
		if not ult_btns.has(h.uid):
			continue
		var b: Button = ult_btns[h.uid]
		b.disabled = not sim.ult_gotowy(h)
		var nazwa := str(h.ult.get("nazwa", "Ultimate"))
		if not h.alive:
			b.text = "%s\n(poległ)" % h.nazwa
		elif h.ult_cd > 0.0:
			b.text = "%s\n%s (%d s)" % [h.nazwa, nazwa, ceili(h.ult_cd)]
		else:
			b.text = "%s\n%s" % [h.nazwa, nazwa]

func _nakladka(tytul: String, opis: String, przyciski: Array) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var opak: Array = []
	for p in przyciski:
		var cb: Callable = p[1]
		opak.append([p[0], func():
			layer.queue_free()
			cb.call()])
	layer.add_child(UiKit.overlay(tytul, opis, opak))

# ---------------------------------------------------------------- samouczek
## Zdarzenie dla TutorialManagera z kontekstem bitwy (przygoda, plansza, czy drużyna ma Ultimate).
func _samouczek(nazwa: String, k: Dictionary = {}) -> void:
	var kontekst := {"przygoda": adv_id if arena_id == "" else "arena", "plansza": plansza, "ma_ult": not ult_btns.is_empty()}
	kontekst.merge(k, true)
	TutorialManager.zdarzenie(nazwa, kontekst)

func _wrog_na_ekranie(e: CUnit) -> void:
	var k := {"uid": e.uid, "wrog": e.id, "boss": e.boss}
	_samouczek("ENEMY_SPAWNED", k)
	for s in e.skills_of("status_przy_trafieniu"):
		if str(s.get("status", "")) == "trucizna":
			_samouczek("POISON_ENEMY_SPAWNED", k)
			break
	if e.boss:
		_samouczek("BOSS_SPAWNED", k)

## Co wskazuje złota strzałka (układ ekranu 1280x720; HUD i świat gry mają tu te same współrzędne).
func _cel_samouczka(cel: String, k: Dictionary) -> Variant:
	var uid := int(k.get("uid", -1))
	match cel:
		"_chronione":
			var out: Array = [panel_celu.get_global_rect()]
			for a in aktorzy.values():
				if is_instance_valid(a) and a.visible:
					out.append((a as Actor).rect_postaci())
			if boss_bar.visible:
				out.append(boss_bar.get_global_rect())
			return out
		"przeciwnik", "boss":
			var a: Actor = aktorzy.get(uid)
			if a == null or not is_instance_valid(a):
				for e in sim.enemies:
					if e.alive and aktorzy.has(e.uid) and (cel != "boss" or e.boss):
						a = aktorzy[e.uid]
						break
			return a.rect_postaci() if a != null and is_instance_valid(a) else Rect2()
		"bohater", "pasek_hp", "ikona_zatrucia":
			var a: Actor = aktorzy.get(uid)
			if a == null and not heroes.is_empty():
				a = aktorzy.get(heroes[0].uid)
			if a == null or not is_instance_valid(a):
				return Rect2()
			if cel == "pasek_hp":
				return a.rect_paska_hp()
			if cel == "ikona_zatrucia":
				var r := a.rect_statusu("trucizna")
				return r if r.has_area() else a.rect_paska_hp()
			return a.rect_postaci()
		"umiejetnosc":
			for b in ult_btns.values():
				return (b as Control).get_global_rect()
		"tor_plansz":
			return tor_plansz.get_global_rect()
		"nastepna_plansza":
			return panel_celu.rect_planszy(plansza)
		"cel_misji":
			return panel_celu.rect_celu()
	return Rect2()
