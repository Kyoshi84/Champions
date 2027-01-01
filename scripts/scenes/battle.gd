class_name BattleScene
extends Node2D
## Ekran walki: pokazuje symulację Combat. Sam nie liczy żadnych zasad - tylko rysuje, gra dźwięki
## i przekazuje akcje gracza (Wsparcie Taktyczne, Ultimate). Obsługuje też prolog (ucieczka Borubara).

var main: Node
var adv_id: String = "piwnice_carroburga"
var arena_id: String = ""         # niepusty = pojedynek na arenie (obie drużyny idą na siebie, Ultimate same, bez lazaretu)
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
var wsparcie_id: String = ""      # Wsparcie Taktyczne: ustalone na starcie misji, nie zmienia się do jej końca
var panel_ws: PanelWsparcia = null
var dowodca_uid: int = 0         # kto dowodzi tą misją (0 = nikt); po jego śmierci sztandar i ikona Rozkazu znikają
var panel_rozkazu: PanelRozkazu = null
var panel_rozkazu_wroga: PanelRozkazu = null      # arena: Rozkaz dowódcy przeciwników
var _wskazany: Actor = null       # postać pod kursorem (obrys, gdy wsparcie celuje w jednostkę)
var _kursor: String = ""          # jaki kursor jest teraz ustawiony ("" = zwykły)
var _kursor_t: float = 0.0
var pasek_celu: Control
var tor_plansz: HBoxContainer
var start_plansza: int = -1       # od której planszy zacząć (prolog: 1 - karczmę gracz ma już za sobą)
var _widziani: Dictionary = {}    # uid wrogów, którzy już weszli na ekran (zdarzenia samouczka)
var _ranny_zgloszony: bool = false
const LICZNIK := Vector2(34, 30)  # dokąd lecą monety
var vfx: VfxManager               # czary, statusy na postaciach, aury, wstrząsy - sama warstwa obrazu
var liczby: Fx.Liczby             # jedna warstwa wszystkich liczb obrażeń i leczenia
var _dot: Dictionary = {}         # "uid:rodzaj" -> suma obrażeń od ognia / trucizny / krwawienia, zrzucana co 0,5 s
var _dot_t: float = 0.0
var polegli: Array = []           # [aktor, kałuża] poległych bohaterów - zostają na ziemi do końca przygody
const DOT := ["ogien", "trucizna", "krwawienie"]
const KOLOR_RODZAJU := {"wrecz": Color(1.0, 0.93, 0.62), "dystans": Color(1.0, 0.93, 0.62), "magia": Color(0.78, 0.55, 1.0),
	"ogien": Color(1.0, 0.56, 0.16), "trucizna": Color(0.55, 0.95, 0.32), "krwawienie": Color(0.9, 0.12, 0.12), "strzal": Color(0.72, 0.9, 1.0)}
var rng := RandomNumberGenerator.new()
var _plan: Array = []             # [[pozostały czas, Callable]] - skutki ciosów czekające na klatkę trafienia
var _umierajacy: Dictionary = {}  # uid -> Actor wroga, który nie żyje już w symulacji, a na ekranie czeka na cios albo pada
var _wrogowie: Dictionary = {}    # uid -> CUnit każdego pokazanego wroga: zabity znika z sim.enemies przed odczytem zdarzeń
var _czeka: Dictionary = {}       # uid -> czas, do którego pasek HP czeka na zadany cios
var _zegar: float = 0.0
var _hud_t: float = 0.0
var _opis_kregu: Dictionary = {}  # uid -> [premia aury, napis] - liczone tylko po zmianie aur
const HUD_CO := 0.1               # napisy HUD odświeżane 10 razy na sekundę, nie w każdej klatce

func _ready() -> void:
	rng.randomize()
	adv = Game.arena_przygoda(arena_id) if arena_id != "" else Data.adventure(adv_id)
	diff = Data.difficulty("normal" if arena_id != "" else trudnosc)
	bg = LevelBg.new()
	add_child(bg)
	bg.setup(str(adv.get("poziom_grafiki", "hufduhof")))
	_wczytaj_grafike_wrogow()
	slady = Fx.Krew.new()
	add_child(slady)
	podloze = Node2D.new()
	add_child(podloze)
	var cienie := Fx.Cienie.new()          # cienie kontaktowe: nad drogą i krwią, pod postaciami
	cienie.name = "cienie"
	add_child(cienie)
	world = Node2D.new()
	cienie.swiat = world
	world.y_sort_enabled = true
	add_child(world)
	liczby = Fx.Liczby.new()
	add_child(liczby)
	vfx = VfxManager.dodaj(self, world)
	heroes = Game.arena_druzyna() if arena_id != "" else Game.druzyna(adv)
	for h in heroes:
		h.uid = 100 + h.slot
		var a := Actor.new()
		world.add_child(a)
		a.setup(str(h.def.get("grafika", "")), "east", h.def.get("placeholder", {}), h.nazwa, false)
		a.zrodlo_vfx = vfx
		a.position = Vector2(h.x, h.y)
		aktorzy[h.uid] = a
		dom[h.uid] = a.position
		var k := Fx.Krag.new()
		k.position = a.position + Vector2(0, 4)
		podloze.add_child(k)
		kregi[h.uid] = k
	if arena_id != "":
		wsparcie_id = Game.wsparcie()
	else:
		wsparcie_id = str(adv.get("wsparcie", Game.wsparcie()))      # prolog narzuca Piorun, dalej wybór z ekranu misji
		if not heroes.is_empty():
			Game.rozpocznij_misje(adv_id, trudnosc, wsparcie_id, Game.dowodca_misji(adv))
	for h in heroes:
		if not h.rozkaz.is_empty():
			dowodca_uid = h.uid
			aktorzy[h.uid].ustaw_sztandar(true)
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

## Klatki wszystkich wrogów tej przygody wczytane przed walką - wejście nowego wroga nie zacina gry.
func _wczytaj_grafike_wrogow() -> void:
	var ids := {}
	for p in adv.get("plansze", []):
		for id in p.get("sklad", []):
			ids[str(id)] = true
		for f in p.get("fale", []):
			for id in f.get("wrogowie", {}):
				ids[str(id)] = true
	for id in ids:
		var def := Data.enemy(id)
		for g in Data.grafiki_wroga(def):
			Art.animacje(str(g), "west")
			Art.sprite_meta(str(g))
		Art.tex(str(def.get("atak", {}).get("pocisk", "")))

# ---------------------------------------------------------------- skutki w chwili trafienia
## Symulacja liczy cios od razu, a widok pokazuje jego skutek (liczba, błysk, krew, śmierć) dopiero wtedy,
## gdy broń albo pocisk dosięga celu. Kolejka idzie z zegarem sceny, więc staje razem z samouczkiem.
func _za(czas: float, f: Callable) -> void:
	if czas <= 0.0:
		f.call()
	else:
		_plan.append([czas, f])

func _wykonaj_plan(delta: float) -> void:
	if _plan.is_empty():
		return
	var teraz: Array = []
	var potem: Array = []
	for p in _plan:
		p[0] -= delta
		(teraz if p[0] <= 0.0 else potem).append(p)
	_plan = potem
	for p in teraz:
		p[1].call()

## Aktor na ekranie - także ten, który już zginął w symulacji, ale cios jeszcze do niego leci.
func _aktor(uid: int) -> Actor:
	var a = _umierajacy.get(uid)
	if a == null:
		a = aktorzy.get(uid)
	return a if is_instance_valid(a) else null

# ---------------------------------------------------------------- przebieg
func _start(idx: int) -> void:
	plansza = idx
	for uid in aktorzy.keys():
		if uid >= 1000:          # niedobitki z poprzedniej planszy rozpierzchają się
			var stary: Actor = aktorzy[uid]
			stary.pokaz_hp = false
			if stary.vfx != null:
				stary.vfx.wyczysc()
			var tw := stary.create_tween()
			tw.set_parallel(true)
			tw.tween_property(stary, "position:x", stary.position.x + 260.0, 0.6)
			tw.tween_property(stary, "modulate:a", 0.0, 0.6)
			tw.chain().tween_callback(stary.queue_free)
			aktorzy.erase(uid)
	_widziani.clear()
	_czeka.clear()
	for uid in _umierajacy.keys():
		if not is_instance_valid(_umierajacy[uid]):
			_umierajacy.erase(uid)
	_hud_t = 0.0
	var numer := sim._uid if sim != null else 1000
	var cd := sim.wsparcie_cd if sim != null else -1.0
	sim = Combat.new()
	sim._uid = numer               # numeracja biegnie dalej: spóźniony cios z poprzedniej planszy nie trafi w nowego wroga
	sim.setup(heroes, adv, idx, diff, int(rng.randi()), float(Game.state.get("favor", 0.0)), wsparcie_id)
	# odnowienie wsparcia trwa dalej: na kolejnej planszy, po „Spróbuj ponownie” i po wczytaniu gry
	sim.wsparcie_cd = cd if cd >= 0.0 else Game.wsparcie_pozostalo(float(sim.wsparcie.get("odnowienie", 0.0)))
	if sim.arena:                # drużyna stoi na linii startu areny, a nie na polach z misji
		for h in heroes:
			aktorzy[h.uid].position = Vector2(h.x, h.y)
			dom[h.uid] = aktorzy[h.uid].position
	var b: Dictionary = sim.board
	Audio.play_track("boss" if bool(b.get("boss", false)) else str(adv.get("muzyka", "walka")))
	Audio.play_ambient(str(adv.get("poziom_grafiki", "")))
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
	_pokaz_rozkaz()
	_pokaz_rozkaz_wroga()
	faza = "walka"
	_samouczek("STAGE_STARTED", {"cel": str(b.get("cel", ""))})

## Rozkaz na początku planszy: krótka aura na objętych nim bohaterach (oddział w barwie Rozkazu, reszta słabiej), bez stałych efektów.
func _pokaz_rozkaz() -> void:
	var d := Rozkaz.dowodzacy(heroes)
	if panel_rozkazu != null:
		panel_rozkazu.visible = d != null
	if d == null:
		return
	var dow: Actor = aktorzy[d.uid]
	dow.ustaw_sztandar(true)      # „Spróbuj ponownie” stawia dowódcę na nogi razem z drużyną
	if dow.ma_klatki("order"):    # gest dowódcy, jeśli ma na niego klatki; w marszu na kolejną planszę dopiero po dojściu
		_za(maxf(_scroll_t, 0.0), func():
			if is_instance_valid(dow) and not dow.martwy and not dow.w_ciosie() and not dow.w_doskoku:
				dow.play("order", false, dow.czas_animacji("order")))
	if arena_id == "":
		Game.dowodca_polegl(false)
	var kol := "furia" if d.oddzial == "szkarlatna_gwardia" else "tempo"
	var i := 0
	for h in heroes:
		for z in h.aury_zrodla:
			if str(z.get("rodzaj", "")) == "rozkaz":
				var pelna := str(z.get("grupa", "")) == "oddzial"
				vfx.odtworz("rozkaz" if pelna else "puls_aury", aktorzy[h.uid], {"kolor": kol if pelna else "stal", "opoznienie": 0.25 + 0.07 * i})
				i += 1
				break
	Fx.tekst(self, aktorzy[d.uid].position + Vector2(0, -aktorzy[d.uid].wys - 34), str(d.rozkaz["nazwa"]), UiKit.GOLD, 20)
	Audio.play("blogoslawienstwo", 0.85, -8.0)

## Rozkaz przeciwników na początku pojedynku: znak dowódcy, aura w barwach spaczenia na całym oddziale i panel po prawej.
func _pokaz_rozkaz_wroga() -> void:
	var d := Rozkaz.dowodzacy(sim.enemies)
	if d == null:
		return
	if panel_rozkazu_wroga == null:
		panel_rozkazu_wroga = PanelRozkazu.nowy(d.rozkaz, "Dowódca: " + d.nazwa, true)
		hud.add_child(panel_rozkazu_wroga)
	var kol := str(d.rozkaz.get("kolor", "spaczen"))
	var i := 0
	for e in sim.enemies:
		var a := _aktor_wroga(e)
		if e == d:
			a.ustaw_sztandar(true)
			vfx.odtworz("rozkaz", a, {"kolor": kol, "skala": 1.4, "opoznienie": 0.5})
		elif e.aury_zrodla.any(func(z): return str(z.get("rodzaj", "")) == "rozkaz"):
			vfx.odtworz("puls_aury", a, {"kolor": kol, "opoznienie": 0.7 + 0.07 * i})
			i += 1
	Fx.tekst(self, Vector2(minf(d.x, 1000.0), d.y - float(d.def.get("placeholder", {}).get("h", 90)) - 34), str(d.rozkaz["nazwa"]), VfxLib.kolor(kol), 20)

## Dowódca przeciwników padł: znak i panel gasną, premie zdjęła już symulacja.
func _koniec_rozkazu_wroga(komunikat: String) -> void:
	if panel_rozkazu_wroga != null:
		panel_rozkazu_wroga.visible = false
	_podpowiedz(komunikat if komunikat != "" else "Dowódca przeciwników padł!", 4.0)
	Audio.play("klatwa", 1.15, -4.0)

## Dowódca padł: sztandar i ikona Rozkazu znikają od razu, premie zdjęła już symulacja. Następcy nie ma.
func _koniec_rozkazu(uid: int) -> void:
	if arena_id == "":
		Game.dowodca_polegl()
	if panel_rozkazu != null:
		panel_rozkazu.visible = false
	var a: Actor = aktorzy.get(uid)
	if a != null and is_instance_valid(a):
		a.ustaw_sztandar(false)
	_podpowiedz("Dowódca padł! Rozkaz przestał działać!", 4.0)
	Audio.play("klatwa", 0.8, -4.0)

## Tło, krew i ciała poległych przesuwają się razem z drogą (marsz na kolejną planszę, ucieczka w prologu).
func _przesun_ziemie(dx: float) -> void:
	bg.przesun(dx)
	slady.przesun(dx)
	vfx.przesun(dx)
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
		var akt := _aktor(int(czesci[0]))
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
		var akt := _aktor(int(g["uid"]))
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
			Audio.play("trafienie_ciezkie", 1.0, -3.0)       # krytyk: cięższe, głębsze uderzenie pod zwykłym trafieniem
		_liczba(akt, txt, kol, 30 if kryt else (19 if wrog else 21), kryt)

func _process(delta: float) -> void:
	_zegar += delta
	vfx.tempo = tempo
	_wykonaj_plan(delta)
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
			_synchronizuj()
			_hud_t -= delta
			if _hud_t <= 0.0:
				_hud_t = HUD_CO
				_odswiez_hud()
			if bool(adv.get("ucieczka", false)):
				var kontakt := false
				for e in sim.enemies:
					if e.w_kontakcie:
						kontakt = true
				if not kontakt:
					_przesun_ziemie(70.0 * delta * tempo)
				for h in heroes:
					if h.alive and not aktorzy[h.uid].w_ciosie():
						aktorzy[h.uid].play("idle" if kontakt else "walk")
			elif _scroll_t > 0.0:      # marsz na kolejną planszę w trakcie walki
				_scroll_t -= delta
				_przesun_ziemie(340.0 * delta)
				for h in heroes:
					if h.alive and not aktorzy[h.uid].w_ciosie():
						aktorzy[h.uid].play("walk" if _scroll_t > 0.0 else "idle")
			if panel_ws != null:
				panel_ws.ustaw(sim.wsparcie_cd)
			if sim.result != "":
				_koniec_planszy()
	_odswiez_kursor(delta)

func _unhandled_input(ev: InputEvent) -> void:
	if faza != "walka":
		return
	if TutorialManager.blokuje_klik():        # „OK” na panelu samouczka to nie użycie wsparcia
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		uzyj_wsparcia(_punkt(ev.position))

func _punkt(ekran: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * ekran - position      # position = drganie ekranu

## Jedno wejście dla każdego rodzaju wsparcia: wskazana jednostka i punkt idą do symulacji, resztę robi konfiguracja.
func uzyj_wsparcia(pos: Vector2) -> bool:
	var cel := jednostka_pod(pos) if _celuje_w_jednostke() else null
	if not sim.uzyj_wsparcia(pos.x, pos.y, cel):
		return false
	Game.wsparcie_uzyte(sim.wsparcie_cd / maxf(tempo, 0.1))
	return true

func _celuje_w_jednostke() -> bool:
	return str(sim.wsparcie.get("celowanie", "")) == "jednostka"

## Jednostka wskazana na ekranie: ta, której narysowany piksel leży pod kursorem; przy nakładających się sylwetkach ta z przodu.
## Dopiero gdy pod kursorem nie ma nikogo, szukamy najbliżej wokół (palec jest mniej dokładny niż mysz).
## Bohater i wróg są równorzędni - Uleczenie trafi w tego, na kogo gracz naprawdę wskazał.
func jednostka_pod(pos: Vector2) -> CUnit:
	var kand: Array = []             # [aktor, jednostka], od przodu
	for u in sim.enemies + heroes:
		if not sim.wsparcie_dozwolone(u):
			continue
		var a: Actor = aktorzy.get(u.uid)
		if a != null and is_instance_valid(a) and not a.martwy and a.position.distance_to(pos) < a.wys * 1.6 + 40.0:
			kand.append([a, u])
	kand.sort_custom(func(x, y): return x[0].z_index > y[0].z_index or (x[0].z_index == y[0].z_index and x[0].position.y > y[0].position.y))
	var tol := float(Data.wsparcie.get("tolerancja_dotyku", 18.0))
	for r in [0.0, tol / 3.0, tol * 2.0 / 3.0, tol]:
		for k in kand:
			for i in (1 if r == 0.0 else 12):
				if (k[0] as Actor).trafiony(pos + Vector2.from_angle(TAU * i / 12.0) * r):
					return k[1]
	return null

## Kursor zmienia się w symbol wsparcia nad jednostką, na którą ono działa; nad przyciskami zostaje zwykły.
func _odswiez_kursor(delta: float) -> void:
	_kursor_t -= delta
	if _kursor_t > 0.0 or panel_ws == null:
		return
	_kursor_t = 0.06
	var nad_ui := get_viewport().gui_get_hovered_control() != null
	var u: CUnit = null
	if faza == "walka" and not nad_ui and not TutorialManager.czy_otwarty():
		u = jednostka_pod(_punkt(get_viewport().get_mouse_position()))
	var a: Actor = aktorzy.get(u.uid) if u != null and _celuje_w_jednostke() else null
	if a != _wskazany:
		if _wskazany != null and is_instance_valid(_wskazany):
			_wskazany.obrys(false)
		_wskazany = a
		if a != null:
			a.obrys(true, VfxLib.kolor(sim.wsparcie.get("kolor", "#ffd15c")))
	_ustaw_kursor(wsparcie_id if u != null else "")

func _ustaw_kursor(k: String) -> void:
	if k == _kursor:
		return
	_kursor = k
	Input.set_custom_mouse_cursor(PanelWsparcia.ikona_tex(k, true) if k != "" else null, Input.CURSOR_ARROW, Vector2(16, 16) if k != "" else Vector2.ZERO)

func _exit_tree() -> void:
	_ustaw_kursor("")

func _koniec_planszy() -> void:
	faza = "pauza"
	_zdarzenia()
	_odswiez_hud()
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
		Game.zakoncz_misje()
		Game.zapisz_zdrowie(heroes)
		var n := Game.ukoncz_przygode(adv_id, trudnosc, rng, sim.mnoznik_klejnotow(), sim.premia_koron())
		var wypite := Game.zuzyj_eliksiry()
		Game.sklep_nowa_dostawa(rng)
		var opis := "Zdobyte w walce: %d koron\nNagroda za przygodę: %d koron" % [roundi(_zebrane), int(n["korony"])]
		if sim.premia_koron() > 0.0:
			opis += "\n%s: +%d%% koron z misji" % [str(Rozkaz.dowodzacy(heroes).rozkaz["nazwa"]), roundi(sim.premia_koron() * 100.0)]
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
			Game.zakoncz_misje()
			Game.zapisz_zdrowie(heroes)
			main.go("koszary")])
		powod += "\nWzmocnij bohaterów, zmień formację, skład albo wsparcie taktyczne."
	_nakladka("Porażka", powod, przyciski)

## Bohater pada: przewraca się, pod nim rozlewa się kałuża krwi, a ciało powoli w niej tonie.
func _polegl(uid: int, a: Actor) -> void:
	if kregi.has(uid):
		kregi[uid].visible = false
	Audio.play("death", 0.8)
	var kal := Fx.Kaluza.new()
	kal.dl = a.wys * 0.55
	kal.position = a.position + Vector2(a.cialo_x, 4.0)
	kal.set_process(false)
	podloze.add_child(kal)
	polegli.append([a, kal])
	a.polegnij(func(): kal.set_process(true))

## „Spróbuj ponownie”: polegli wstają, ciała i kałuże znikają.
func _wskrzes_widok() -> void:
	_wykonaj_plan(INF)        # nic spóźnionego nie może dosięgnąć postaci, które właśnie wstały
	vfx.wyczysc()
	for p in polegli:
		if is_instance_valid(p[1]):
			p[1].queue_free()
	polegli.clear()
	for h in heroes:
		(aktorzy[h.uid] as Actor).wstan(dom[h.uid])

func _koniec_areny() -> void:
	_wykonaj_plan(INF)           # ostatni cios i komunikaty nie mogą wyskoczyć zza ekranu wyników
	_synchronizuj()
	panel_podp.visible = false
	var op := Data.arena_przeciwnik(arena_id)
	var wygrana := sim.result == "wygrana"
	var dopisek := "Arena nie rani na stałe: nikt nie trafia do lazaretu."
	Audio.play("levelup" if wygrana else "death")
	if wygrana:
		var n := Game.arena_wygrana(arena_id, sim.time)
		dopisek = "Najszybsze zwycięstwo z tą drużyną!" if bool(n["rekord"]) else ""
		if int(n["korony"]) > 0 or int(n["klejnoty"]) > 0:
			dopisek += "  Nagroda: %d koron, klejnoty: %d." % [int(n["korony"]), int(n["klejnoty"])]
	else:
		Game.arena_porazka(arena_id)
	var droga: Array = [["arena", {}], ["arena_przygotowanie", {"id": arena_id}]]
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	layer.add_child(PodsumowanieAreny.nowy(wygrana, str(op.get("nazwa", "")), dopisek, PodsumowanieAreny.wiersze(sim, sim.wsparcie), [
		["btn_ponownie", "Podejmij wyzwanie ponownie", func(): main.go("bitwa", {"arena": arena_id}), true],
		["btn_formacja", "Zmień formację", func(): main.go("koszary", {"stos": droga + [["formacja_areny", {"tryb": "arena"}]]}), false],
		["btn_arena", "Wróć do Areny", func(): main.go("koszary", {"ekran": "arena"}), false],
		["btn_miasto", "Wróć do miasta", func(): main.go("koszary"), false]]))

## Koniec prologu: chwila na upadek bohatera (i słowa Odetty), potem dotychczasowe zakończenie i Koszary.
func _koniec_prologu() -> void:
	Game.zakoncz_misje()
	Game.ukoncz_prolog()
	# ta sama kolejka co śmierć bohatera (1,2 s po upadku), więc Odetta zawsze mówi we właściwej kolejności
	_za(1.9, func():
		_samouczek("PROLOGUE_COMPLETED")
		TutorialManager.po_kolejce(func():
			main.opowiesc(self, "", adv.get("po_przegranej", ["..."]), func(): main.go("koszary"), "Do Koszar")))

# ---------------------------------------------------------------- widok
func _aktor_wroga(e: CUnit) -> Actor:
	var a := Actor.new()
	world.add_child(a)
	a.setup(Data.grafika_wroga(e.def, e.uid), "west", e.def.get("placeholder", {}), e.nazwa, true, e.boss)
	a.zrodlo_vfx = vfx
	a.position = Vector2(e.x, e.y)
	if e.def.has("odcien") and a.spr != null:      # wariant wroga na tej samej grafice (np. Szczur Truciciel)
		a.spr.modulate = Art.col(str(e.def["odcien"]))
	aktorzy[e.uid] = a
	_wrogowie[e.uid] = e
	return a

func _jednostka(uid: int) -> CUnit:
	for h in heroes:
		if h.uid == uid:
			return h
	return _wrogowie.get(uid)

func _chod(j: CUnit, a: Actor) -> void:
	var ruch: bool = absf(j.x - j.px) + absf(j.y - j.py) > 0.05
	a.play("walk" if ruch and not j.ma_status("ogluszenie") and j.pchniecie.is_empty() else "idle")

## Na arenie bohater naprawdę idzie, więc pozycję aktora prowadzi symulacja - tak samo jak u wrogów.
func _ruch_na_arenie(h: CUnit, a: Actor, u: float) -> void:
	a.position = Vector2(lerpf(h.px, h.x, u), lerpf(h.py, h.y, u))
	if not a.w_ciosie() and a.anim != "hurt":
		_chod(h, a)

const BEZ_STATUSOW: Array = []

func _typy_statusow(u: CUnit) -> Array:
	return BEZ_STATUSOW if u.statusy.is_empty() else u.statusy.map(func(s): return s.get("wyglad", s["typ"]))

func _synchronizuj() -> void:
	var u := sim.ulamek_kroku()
	for e in sim.enemies:
		var a: Actor = aktorzy.get(e.uid)
		if a == null:
			a = _aktor_wroga(e)
		# ruch: płynnie między dwoma ostatnimi krokami symulacji (krok 0,1 s), niezależnie od liczby klatek
		if not a.w_skoku:
			a.position = Vector2(lerpf(e.px, e.x, u), lerpf(e.py, e.y, u))
		a.tempo = tempo
		a.dryf = Vector2(e.x - e.px, e.y - e.py) / float(sim.B.get("tick", 0.1)) * tempo
		a.tempo_chodu = tempo * maxf(0.3, 1.0 - e.status("spowolnienie"))
		if sim.arena:
			a.zwrot(e.kierunek > 0)
		if a.anim != "attack" and a.anim != "hurt":
			_chod(e, a)
		if not e.pchniecie.is_empty():      # wleczony po drodze wzbija pył
			vfx.czastki.dodaj("kurz", a.position + Vector2(randf_range(-22, 10), randf_range(-6, 4)), Vector2(randf_range(20, 90), randf_range(-60, -10)), VfxLib.kolor("kurz"))
		if _zegar >= float(_czeka.get(e.uid, 0.0)):
			a.ustaw(e.hp_ulamek(), _typy_statusow(e), e.hp, e.max_hp)
		if not _widziani.has(e.uid) and e.alive and e.x < 1180.0:
			_widziani[e.uid] = true
			_wrog_na_ekranie(e)
	for h in heroes:
		var a: Actor = aktorzy[h.uid]
		a.tempo = tempo
		a.tempo_chodu = 1.3 if _scroll_t > 0.0 else tempo
		if sim.arena and h.alive:
			_ruch_na_arenie(h, a, u)
			a.zwrot(h.kierunek < 0)
			a.tempo_chodu = tempo * maxf(0.3, 1.0 - h.status("spowolnienie"))
			kregi[h.uid].position = a.position + Vector2(0, 4)
		if h.alive and _zegar >= float(_czeka.get(h.uid, 0.0)):
			a.ustaw(h.hp_ulamek(), _typy_statusow(h))
		kregi[h.uid].ustaw(_napis_kregu(h), 1.0 - clampf(h.cd / maxf(h.cd_max, 0.1), 0.0, 1.0), h.alive)

func _napis_kregu(h: CUnit) -> String:
	var premia := float(h.aury.get("obrazenia", 0.0))
	var o: Array = _opis_kregu.get(h.uid, [])
	if o.is_empty() or o[0] != premia:
		o = [premia, "%d obr." % roundi(_obrazenia(h))]
		_opis_kregu[h.uid] = o
	return o[1]

## Obrażenia jednego ciosu bohatera przed pancerzem celu (liczba w kręgu pod bohaterem).
func _obrazenia(h: CUnit) -> float:
	var mn := h.skala_obrazen * (1.0 + float(h.aury.get("obrazenia", 0.0)))
	for s in h.skills_of("atak_mnoznik"):
		mn *= float(s.get("mnoznik", 1.0))
	return Wfrp.obrazenia_srednie(str(h.atak.get("typ", "wrecz")), float(h.atak.get("bron", 1.0)), h.cechy, {}, 0.0, mn) * Wfrp.ataki(h.cechy)

## Pokazuje atak i zwraca, za ile sekund cios albo pocisk dosięgnie celu.
func _pokaz_atak(ev: Dictionary, a: Actor) -> float:
	var id_od := int(ev["od"])
	var od := _aktor(id_od)
	var dzwiek := str(ev["dzwiek"])
	# dźwięk wykonania (zamach, cięciwa, rzucenie czaru) i dźwięk trafienia - osobno, każdy w swojej chwili
	var atakujacy := _jednostka(id_od)
	var dz := Audio.dzwieki_ataku(str(ev["rodzaj"]), dzwiek, str(ev["pocisk"]), atakujacy.atak.get("dzwieki", {}) if atakujacy != null else {})
	var cel_uid := int(ev.get("do", 0))
	if od == null:
		Audio.play(dz[0])
		return 0.0
	var k := 1.0 / maxf(tempo, 0.1)
	var wrecz := str(ev["rodzaj"]) == "wrecz"
	var od_boss := od.boss
	var trafi := 0.0
	od.tempo = tempo
	od.strzela = not wrecz
	var w_lewo := id_od >= 1000
	var bron_fx: Dictionary = atakujacy.atak.get("fx", {}) if atakujacy != null else {}
	var um := _umiejetnosc(atakujacy, str(ev.get("umiejetnosc", "")))
	if atakujacy != null and not w_lewo:
		vfx.puls_aury(atakujacy, heroes, dom)
	# klip ciosu: własny umiejętności (Super Cios), a zwykłe ciosy na przemian - seria zaczyna się od nowa po ciosie specjalnym
	var klip := str(um.get("animacja", ""))
	if klip != "" and od.ma_klatki(klip):
		od.nowa_seria()
	else:
		klip = od.nastepny_cios() if wrecz else "attack"
	if wrecz and id_od < 1000 and a != null and not od.w_doskoku and not sim.arena:
		# doskok bohatera do celu i powrót na pole - sama wizualizacja ciosu
		var przy := a.position + Vector2(-52, 2)
		Fx.smuga(self, od.position + Vector2(0, -od.wys * 0.5), przy + Vector2(0, -od.wys * 0.5))
		trafi = od.doskok(przy, dom[id_od], klip)
	else:
		var cios := od.czas_ciosu(klip)
		od.play(klip, false, cios)
		trafi = cios * od.moment_trafienia(klip) * k + (Actor.SKOK_S * k if od.w_skoku else 0.0)
	if a != null and wrecz:
		_za(maxf(0.0, trafi - 0.15 * k), func(): Audio.play(dz[0]))          # świst ostrza tuż przed klatką trafienia
		_za(trafi, func():
			_dzwiek_trafienia(str(dz[1]), cel_uid)
			if is_instance_valid(a) and um.is_empty():
				vfx.odtworz("ciecie" if not w_lewo else "cios", a, bron_fx if not w_lewo else {"skala": 1.3 if od_boss else 0.8}, w_lewo))
	elif a != null:
		# pocisk wylatuje w chwili wypuszczenia, skutek dopiero po dolocie
		var lot := 0.22 * k
		var luk := 70.0 if str(ev["pocisk"]).ends_with("bomb.png") else 0.0
		if luk > 0.0:
			lot = 0.34 * k
		var kol := Color(0.5, 1.0, 0.4) if str(ev["rodzaj"]) == "magia" else Color(0.9, 0.9, 0.8)
		var tex := str(ev["pocisk"])
		var magia := str(ev["rodzaj"]) == "magia"
		var poc: Dictionary = Data.vfx.get("pociski", {}).get(tex.get_file(), {})
		var kol_poc: Variant = bron_fx.get("kolor", poc.get("kolor", "stal"))
		_za(trafi, func():
			Audio.play(dz[0])                    # cięciwa / rzut / czar w chwili wypuszczenia
			if is_instance_valid(od) and is_instance_valid(a):
				if magia:
					vfx.odtworz("rzucenie", od, {"kolor": kol_poc})
				vfx.pocisk(od.position + Vector2(0, -od.wys * 0.6), a.position + Vector2(0, -a.wys * 0.5), tex, lot, luk, kol, bron_fx.get("kolor", null)))
		trafi += lot
		if um.is_empty() or float(ev["promien"]) <= 0.0:
			_za(trafi, func():
				if is_instance_valid(a):
					vfx.odtworz(str(bron_fx.get("efekt", poc.get("trafienie", "cios"))), a, {"kolor": kol_poc} if bron_fx.has("kolor") else {}, w_lewo))
		_za(trafi, func(): _dzwiek_trafienia(str(dz[1]), cel_uid))       # wbicie, wybuch, wyładowanie po dolocie
	if str(ev["specjalny"]) != "":
		Fx.tekst(self, od.position + Vector2(0, -od.wys - 30), str(ev["specjalny"]) + "!", UiKit.GOLD, 20)
		if a != null:
			# umiejętność: efekt z pola "fx" albo domyślny dla rodzaju ataku; obszar rośnie razem z promieniem z mechaniki
			var promien := float(ev["promien"])
			var domyslny := "wybuch_magii"
			if wrecz:
				domyslny = "ciecie_szerokie" if not w_lewo else "cios_bossa"
			elif str(ev["rodzaj"]) == "dystans":
				domyslny = "wybuch_bomby"
			for f in VfxLib.lista_fx(um, domyslny):
				if promien > 0.0:
					f["promien_x"] = promien / 118.0
				_za(trafi, func():
					if is_instance_valid(a):
						vfx.odtworz(str(f["efekt"]), a, f, w_lewo))
	return trafi

func _umiejetnosc(u: CUnit, id: String) -> Dictionary:
	if u == null or id == "":
		return {}
	for s in u.skills:
		if str(s.get("id", "")) == id:
			return s
	return {}

## Dźwięk trafienia; „auto” wybiera tarczę, pancerz metalowy albo ciało według celu.
func _dzwiek_trafienia(nazwa: String, cel_uid: int) -> void:
	if nazwa == "":
		return
	if nazwa == "auto":
		var c := _jednostka(cel_uid)
		nazwa = Audio.trafienie_wg_celu(c.pancerz if c != null else 0.0, c != null and c.status("tarcza") > 0.0)
	Audio.play(nazwa)

## Trafienie widoczne na ekranie: miganie barwą żywiołu, odrzut postaci, krew albo okrzyk bólu, krytyk z rozbłyskiem.
func _pokaz_trafienie(uid: int, rodzaj: String, kryt: bool) -> void:
	var a := _aktor(uid)
	if a == null:
		return
	var kol: Color = KOLOR_RODZAJU[rodzaj] if rodzaj in DOT or rodzaj in ["magia", "strzal"] else Color.TRANSPARENT
	if rodzaj in DOT:
		a.blysk(kol)       # ogień i trucizna tylko błyskają - postać nie zatacza się co sekundę
	else:
		a.oberwij(kryt, kol)
		if a.statusy.has("tarcza") and a.vfx != null:
			a.vfx.traf_tarcze(uid < 1000)
		elif rodzaj in ["wrecz", "dystans"] and (kryt or randf() < 0.6):
			vfx.odtworz("krew", a, {"skala": 1.5 if kryt else 1.0}, uid < 1000)
		if kryt:
			vfx.odtworz("krytyk", a, {}, uid < 1000)
	if uid < 1000:
		Audio.play("hurt")
		if not _ranny_zgloszony:
			_ranny_zgloszony = true
			_samouczek("HERO_DAMAGED", {"uid": uid})
	elif randf() < 0.5:
		slady.dodaj(a.position + Vector2(randf_range(-10, 24), randf_range(-4, 10)), randf_range(4.0, 7.0))

func _pokaz_smierc(uid: int, a: Actor, team: int) -> void:
	if not is_instance_valid(a):
		return
	if team == 0:
		_polegl(uid, a)
		# Odetta odzywa się, gdy ciało już leży
		_za(1.2, func(): _samouczek("HERO_DIED", {"uid": uid}))
		return
	var j := _jednostka(uid)
	Audio.play(Audio.dzwiek_smierci(j.id if j != null else "", a.boss))
	slady.dodaj(a.position + Vector2(8, 4), 26.0 if a.boss else randf_range(11.0, 16.0))
	# ostatni status wybucha razem z wrogiem: płonący eksploduje, zatruty rozpływa się w chmurze
	if a.boss:
		vfx.odtworz("wybuch_magii", a, {"kolor": "krew", "skala": 1.3, "intensywnosc": 1.6})
	elif a.statusy.has("podpalenie"):
		vfx.odtworz("wybuch_maly", a)
	elif a.statusy.has("trucizna"):
		vfx.odtworz("wybuch_trucizny", a)
	else:
		vfx.czastki.rozsyp("lza", a.position + Vector2(0, -a.wys * 0.4), vfx.ile(9), 170.0, VfxLib.kolor("krew"), Vector2(20, 20))
	a.umrzyj()

func _zdarzenia() -> void:
	if sim.events.is_empty():
		return
	var kiedy: Dictionary = {}       # numer serii ciosów -> za ile sekund trafi
	var grupy: Dictionary = {}       # za ile sekund -> obrażenia do pokazania razem
	var ult := {}                    # trwające w tej paczce Ultimate: {efekt, start, cele, skad}
	var ulty: Array = []
	var k := 1.0 / clampf(tempo, 1.0, 2.0)
	var opoznienie := 0.0            # skutki trafienia (śmierć, złoto, status) idą zaraz po jego obrażeniach
	for ev in sim.events:
		var uid := int(ev.get("uid", ev.get("do", 0)))
		var a := _aktor(uid)
		match str(ev["typ"]):
			"atak":
				ult = {}
				opoznienie = _pokaz_atak(ev, a)
				kiedy[int(ev.get("seria", 0))] = opoznienie
			"obrazenia":
				opoznienie = float(kiedy.get(int(ev.get("seria", 0)), 0.0))
				if not ult.is_empty() and int(ev.get("seria", 0)) == 0 and not str(ev.get("rodzaj", "")) in DOT:
					opoznienie = _cel_ult(ult, uid, a, k)
				if not grupy.has(opoznienie):
					grupy[opoznienie] = []
				grupy[opoznienie].append(ev)
				if opoznienie > 0.0 and _zegar >= float(_czeka.get(uid, 0.0)):
					_czeka[uid] = _zegar + opoznienie
				_za(opoznienie, _pokaz_trafienie.bind(uid, str(ev.get("rodzaj", "")), bool(ev.get("krytyk", false))))
			"leczenie":
				if a != null and int(ev["od"]) == 0:            # Uleczenie gracza: efekt i dźwięk dał już "wsparcie"
					_liczba(a, "+%d" % roundi(float(ev["ile"])), Color(0.42, 1.0, 0.5), 23, false, true)
				elif a != null and float(ev["ile"]) >= 1.0:
					var od_ult := not ult.is_empty()
					opoznienie = _cel_ult(ult, uid, a, k) if od_ult else 0.0
					var ile_hp := "+%d" % roundi(float(ev["ile"]))
					_za(opoznienie, func():
						if is_instance_valid(a):
							_liczba(a, ile_hp, Color(0.42, 1.0, 0.5), 21, false, true)
							vfx.odtworz("leczenie", a, {"kolor": "zloto"} if od_ult else {})
						Audio.play("leczenie"))
			"status":
				if not ult.is_empty():
					opoznienie = _cel_ult(ult, uid, a, k)
				var dzs := str(Audio.cfg.get("statusy", {}).get(str(ev.get("status", "")), ""))
				if dzs != "":
					_za(opoznienie, func(): Audio.play(dzs))
				if uid < 1000 and str(ev.get("status", "")) == "trucizna":
					_za(opoznienie, func(): _samouczek("HERO_POISONED", {"uid": uid}))
			"smierc":
				if a != null:
					var team := int(ev["team"])
					if team == 1:
						aktorzy.erase(uid)
						_umierajacy[uid] = a
						a.skazany = true
					_za(opoznienie, _pokaz_smierc.bind(uid, a, team))
			"rozkaz_koniec":
				if int(ev.get("team", 0)) == 1:
					_za(opoznienie, _koniec_rozkazu_wroga.bind(str(ev.get("komunikat", ""))))
				else:
					_za(opoznienie, _koniec_rozkazu.bind(uid))
			"zloto":
				# monety wypadają z wroga i po chwili same lecą do licznika; licznik rośnie, gdy dolecą
				var ile := float(ev["ile"])
				var sztuk := clampi(1 + int(ile / 2.0), 2, 5)
				_w_locie += ile
				var czesc := ile / sztuk
				var skad := Vector2(float(ev.get("x", 640)), float(ev.get("y", 480)))
				_za(opoznienie, func():
					Fx.monety(self, skad, LICZNIK, sztuk, func():
						_w_locie = maxf(0.0, _w_locie - czesc)
						Audio.play("coin", 1.0 + randf() * 0.3), tempo))
			"wsparcie":
				opoznienie = 0.0
				ult = {}
				var ws := Data.wsparcie_def(str(ev["id"]))
				var na_kim := _aktor(int(ev["cel"]))
				vfx.odtworz(str(ws.get("vfx", "")), na_kim if na_kim != null else Vector2(float(ev["x"]), float(ev["y"])))
				Audio.play(str(ws.get("dzwiek", "")))
			"pchniecie":
				if a != null:
					a.oberwij(true, VfxLib.kolor("wiatr"))
					if float(ev["sila"]) < 0.99:       # boss po kolejnych podmuchach trzyma się ziemi mocniej
						Fx.tekst(self, a.position + Vector2(0, -a.wys - 34), "Zapiera się!", VfxLib.kolor("wiatr"), 20)
			"ultimate":
				var kto := _jednostka(uid)
				var ef := str(ev["efekt"])
				ult = {"efekt": ef, "start": 0.0, "cele": [], "skad": a.position if a != null else Vector2(400, 480), "fx": {}}
				if a != null and kto != null and str(kto.ult.get("animacja", "")) != "" and a.ma_klatki(str(kto.ult["animacja"])) and not a.w_doskoku:
					a.play(str(kto.ult["animacja"]), false, a.czas_animacji(str(kto.ult["animacja"])) * k)
				if kto != null:
					ult["start"] = vfx.ultimate(kto, a, str(ev["nazwa"]), ef)
					var fxl := VfxLib.lista_fx(kto.ult, "")
					ult["fx"] = fxl[0] if not fxl.is_empty() else {}
				ulty.append(ult)
				Audio.play("ultimate")
			"furia":
				if a != null:
					vfx.odtworz("moc", a, {"skala": 1.4, "intensywnosc": 1.5})
					Fx.tekst(self, a.position + Vector2(0, -a.wys - 40), "FURIA %d" % int(ev["stopien"]), Color(1.0, 0.2, 0.2), 26)
			"skok":
				if a != null:
					var j := _jednostka(uid)
					a.tempo = tempo
					a.skocz(Vector2(j.x, j.y) if j != null else a.position)
					Fx.tekst(self, a.position + Vector2(0, -a.wys - 10), "Skok!", Color(1.0, 0.5, 0.4), 20)
	for o in grupy:
		_za(o, _pokaz_obrazenia.bind(grupy[o]))
	for u in ulty:
		_za(float(u["start"]) * k, func():
			for dz in Data.vfx.get("ultimate", {}).get(u["efekt"], {}).get("dzwieki", []):
				Audio.play(str(dz))
			vfx.skutek_ultimate(u["efekt"], u["skad"], u["cele"], u["fx"]))
	sim.events.clear()

## Skutek Ultimate dla jednego celu: za ile sekund go dosięgnie. Do tego czasu pasek HP i statusy czekają.
func _cel_ult(u: Dictionary, uid: int, a: Actor, k: float) -> float:
	var x := a.position.x if a != null else 640.0
	var t := (float(u["start"]) + VfxManager.opoznienie_celu(u["efekt"], x)) * k
	if a != null and not (u["cele"] as Array).has(a):
		u["cele"].append(a)
	_czeka[uid] = maxf(float(_czeka.get(uid, 0.0)), _zegar + t)
	return t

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
	tor_plansz.visible = arena_id == ""      # pojedynek to jedna plansza
	hud.add_child(panel_celu)
	panel_celu.mouse_filter = Control.MOUSE_FILTER_STOP      # dotknięcie paneli to nie użycie wsparcia
	panel_ws = PanelWsparcia.nowy(Data.wsparcie_def(wsparcie_id, adv.get("wsparcie_pola", {})))
	hud.add_child(panel_ws)
	var d := Rozkaz.dowodzacy(heroes)
	if d != null:
		panel_rozkazu = PanelRozkazu.nowy(d.rozkaz, d.nazwa)
		hud.add_child(panel_rozkazu)
	btn_tempo = UiKit.button("Tempo x1", _zmien_tempo, 130.0, 44.0)
	btn_tempo.position = Vector2(1000, 664)
	hud.add_child(btn_tempo)
	if arena_id != "":
		var wa := UiKit.button("Poddaj się", func(): main.go("koszary", {"ekran": "arena"}), 130.0, 44.0)
		wa.position = Vector2(1120, 664)
		btn_tempo.position.x = 970.0
		hud.add_child(wa)
	elif not bool(adv.get("prolog", false)):
		var w := UiKit.button("Koszary", func():
			if sim != null:
				Game.opusc_misje(heroes, rng)
			else:
				Game.zakoncz_misje()
			main.go("koszary"), 130.0, 44.0)
		w.position = Vector2(1138, 664)
		hud.add_child(w)
	panel_podp = PanelContainer.new()
	panel_podp.position = Vector2(256, 110)
	panel_podp.custom_minimum_size = Vector2(700, 0)
	panel_podp.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(panel_podp)
	lbl_podp = UiKit.label("", 22)
	lbl_podp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_podp.custom_minimum_size = Vector2(670, 0)
	if arena_id != "":           # miejsce na panel Rozkazu przeciwników po prawej
		panel_podp.custom_minimum_size.x = 640.0
		lbl_podp.custom_minimum_size.x = 610.0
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
	boss_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(boss_bar)
	var hb := HBoxContainer.new()
	hb.position = Vector2(16, 650)
	hb.add_theme_constant_override("separation", 10)
	hud.add_child(hb)
	# pasek kończy się przed przyciskami „Tempo” i „Koszary” (x = 1000), ilu by nie było bohaterów z Ultimate
	var ile_ult := maxi(1, heroes.filter(func(x): return not x.ult.is_empty()).size())
	var szer := minf(230.0, floorf((974.0 - 10.0 * (ile_ult - 1)) / ile_ult))
	for h in heroes:
		if h.ult.is_empty() or bool(adv.get("auto_ult", false)):      # na arenie Ultimate odpalają się same
			continue
		var b := UiKit.button("", func(): sim.uzyj_ult(h), szer, 56.0)
		b.add_theme_font_size_override("font_size", 18 if szer > 200.0 else 14)
		b.clip_text = true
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
