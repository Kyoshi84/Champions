class_name VfxManager
extends Node2D
## Efekty jednej sceny walki. Tylko czyta zdarzenia i jednostki - na wynik walki nie ma żadnego wpływu.
## Warstwy (od spodu): przyciemnienie tła, ziemia (kręgi, pierścienie), świat (razem z postaciami, sortowane po Y),
## cząstki, ekran (błysk, baner Ultimate). Magia trzymająca się postaci siedzi w VfxPostac.

var scena: Node2D
var swiat: Node2D
var ziemia: Node2D
var czastki: VfxCzastki
var mrok: ColorRect
var ekran: CanvasLayer
var _blysk_r: ColorRect
var _blysk: float = 0.0
var _mrok_cel: float = 0.0
var _drg: float = 0.0
var _drg_t: float = 0.0
var tempo: float = 1.0
var aktywne: Array = []              # działające VfxEfekt (świat i ziemia)
var _pula: Array = []
var _plan: Array = []                # [[za ile, Callable]]
var _pulsy: Dictionary = {}          # uid -> kiedy ostatnio pulsowała aura
var _pola: Dictionary = {}           # uid -> kiedy na jego polu ostatnio był krąg
var _czas: float = 0.0

## Wstawia warstwy do sceny. 'przed' = węzeł świata postaci (y_sort); ziemia trafia tuż pod niego.
static func dodaj(scena_: Node2D, swiat_: Node2D) -> VfxManager:
	VfxLib.wczytaj()
	var m := VfxManager.new()
	m.name = "vfx"
	m.scena = scena_
	m.swiat = swiat_
	m.mrok = ColorRect.new()
	m.mrok.color = Color(0.02, 0.0, 0.05, 0.0)
	m.mrok.position = Vector2(-40, -40)
	m.mrok.size = Vector2(1360, 800)
	m.mrok.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.mrok.visible = false
	m.ziemia = Node2D.new()
	m.ziemia.name = "vfx_ziemia"
	for w in [m.mrok, m.ziemia]:
		scena_.add_child(w)
		scena_.move_child(w, swiat_.get_index())
	scena_.add_child(m)
	m.czastki = VfxCzastki.new()
	m.czastki.limit = int(VfxLib.ustawienie("limit_czastek", 320.0) * (0.4 if Save.efekty == "ograniczone" else 1.0))
	scena_.add_child(m.czastki)
	m.ekran = CanvasLayer.new()
	m.ekran.layer = 30
	scena_.add_child(m.ekran)
	m._blysk_r = ColorRect.new()
	m._blysk_r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m._blysk_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m._blysk_r.visible = false
	var mt := CanvasItemMaterial.new()
	mt.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	m._blysk_r.material = mt
	m.ekran.add_child(m._blysk_r)
	return m

func _exit_tree() -> void:
	for e in _pula:
		if is_instance_valid(e) and e.get_parent() == null:
			e.free()
	_pula.clear()

func intensywnosc() -> float:
	return {"pelne": 1.0, "ograniczone": 0.45, "minimalne": 0.0}.get(Save.efekty, 1.0)

func ile(n: int) -> int:
	return roundi(n * intensywnosc())

# ---------------------------------------------------------------- efekt z definicji
## Pokazuje efekt z data/vfx.json przy postaci (Actor) albo w punkcie (Vector2 na ziemi).
## fx = nadpisania z pola "fx" umiejętności. w_lewo = cios idzie w lewo (odbicie klatek).
func odtworz(nazwa: String, cel: Variant, fx: Dictionary = {}, w_lewo: bool = false) -> void:
	var opoznienie := float(fx.get("opoznienie", 0.0))
	if opoznienie > 0.0:
		var f2 := fx.duplicate()
		f2.erase("opoznienie")
		za(opoznienie, odtworz.bind(nazwa, cel, f2, w_lewo))
		return
	var e := VfxLib.efekt(nazwa)
	if e.is_empty():
		return
	var a: Actor = null
	if cel is Object:
		if not is_instance_valid(cel):
			return
		a = cel as Actor
	var stopy: Vector2 = a.position if a != null else cel
	var wys := a.wys if a != null else 0.0
	var szer := float(a.ph.get("w", 40)) if a != null else 20.0
	var i_moc := float(fx.get("intensywnosc", 1.0))
	var moc := intensywnosc() * i_moc
	var kol := VfxLib.kolor(fx.get("kolor", e.get("kolor", "#ffffff")))
	var zmiana_koloru := fx.has("kolor") and str(fx["kolor"]) != str(e.get("kolor", ""))
	var skala := float(fx.get("skala", 1.0))
	var krycie := float(fx.get("przezroczystosc", 1.0))
	var predkosc := float(fx.get("predkosc", 1.0))
	var kotw := str(fx.get("kotwica", e.get("kotwica", "stopy")))
	var prz: Array = fx.get("przesuniecie", [0, 0])
	var dod := Vector2(float(prz[0]) * (-1.0 if w_lewo else 1.0), float(prz[1]))
	var wzn := a._wznios if a != null else 0.0
	var gora := kotwica(kotw, wys) + dod - Vector2(0, wzn)
	var w_swiecie: Array = []
	var na_ziemi: Array = []
	if e.has("swiatlo") and moc > 0.0:
		var s: Dictionary = e["swiatlo"]
		na_ziemi.append(_cz("swiatlo", 0.0, float(s["czas"]), dod, kol, 0.75 * krycie, {"skala": float(s["skala"]) * skala, "plasko": 0.45}))
		w_swiecie.append(_cz("swiatlo", 0.0, float(s["czas"]) * 0.8, gora, kol, 0.60 * krycie, {"skala": float(s["skala"]) * skala * 0.8, "plasko": 1.0}))
	if e.has("fala"):
		for i in int(e.get("fale", 1)):
			na_ziemi.append(_cz("fala", -0.11 * i, 0.42 + 0.1 * float(e["fala"]), dod, kol, krycie, {"promien": 118.0 * float(e["fala"]) * skala * float(fx.get("promien_x", 1.0)), "plasko": 0.42}))
	if e.has("slup") and moc > 0.0:
		w_swiecie.append(_cz("slup", 0.0, 0.7, Vector2(0, -wys * 0.6) + dod, kol, 0.7 * krycie, {"skala": float(e["slup"]) * skala * maxf(0.7, wys / 110.0)}))
	if e.has("wiatr"):          # podmuch gracza: zawsze od drużyny, czyli w prawo
		w_swiecie.append(_cz("wiatr", 0.0, 0.62, gora, kol, krycie, {"skala": float(e["wiatr"]) * skala * maxf(0.8, wys / 90.0), "kurz": VfxLib.kolor("kurz"), "ziarno": randi() % 1000}))
	for c in e.get("czesci", []):
		var ark := str(c["ark"])
		if Save.efekty == "minimalne" and bool(c.get("ziemia", false)):
			continue
		var petla := bool(VfxLib.arkusz(ark).get("petla", false))
		var barwi := bool(c.get("barwi", false)) or zmiana_koloru
		var p := (kotwica(str(c["kotwica"]), wys) + dod) if c.has("kotwica") else (dod if bool(c.get("ziemia", false)) else gora)
		var cz := _cz("ark", -float(c.get("opoznienie", 0.0)), float(c.get("czas", VfxLib.dlugosc(ark))) / predkosc, p, kol if barwi else Color.WHITE,
			float(c.get("krycie", 1.0)) * krycie, {"ark": ark, "petla": petla, "barwi": barwi, "swieci": bool(c.get("swieci", false)),
			"skala": float(c.get("skala", 1.0)) * skala, "odbij": w_lewo != bool(c.get("odbij", false)), "rosnie": float(c.get("rosnie", 0.0)), "faza": randf() * 2.0 if petla else 0.0})
		(na_ziemi if bool(c.get("ziemia", false)) else w_swiecie).append(cz)
	if e.has("gwiazda") and Save.blyski:
		w_swiecie.append(_cz("gwiazda", 0.0, 0.20, gora, kol, krycie, {"skala": float(e["gwiazda"]) * skala}))
	if not na_ziemi.is_empty():
		_wstaw(ziemia, stopy, na_ziemi)
	if not w_swiecie.is_empty():
		_wstaw(swiat, stopy + Vector2(0, 1), w_swiecie, Vector2(0, -1))
	for c in e.get("czastki", []):
		var kc := VfxLib.kolor(c["kolor"]) if c.has("kolor") and not zmiana_koloru else kol
		var n := roundi(float(c["ile"]) * moc)
		var rozrzut := Vector2(szer, wys * (0.7 if kotw == "stopy" else 0.3)) if a != null else Vector2(20, 0)
		czastki.rozsyp(str(c["rodzaj"]), stopy + (dod if kotw == "stopy" else gora), n, float(c["sila"]), kc, rozrzut)
	if e.has("deszcz") and a != null:
		_deszcz(a, str(e.get("trafienie", "")), 0.16, roundi(float(e["deszcz"]) * maxf(0.35, moc)), 70.0 * skala)
	if e.has("drganie"):
		drgnij(float(e["drganie"]) * i_moc)
	if e.has("blysk"):
		blysk_ekranu(kol, float(e["blysk"]) * i_moc)
	if a != null and not a.martwy:
		var v := postac(a)
		if e.has("nakladka"):
			v.migaj(kol, float(e["nakladka"]))
		if e.has("wedrujaca"):
			v.fala_swiatla(kol, float(e["wedrujaca"]))

static func kotwica(n: String, wys: float) -> Vector2:
	match n:
		"srodek": return Vector2(0, -wys * 0.5)
		"piers": return Vector2(0, -wys * 0.65)
		"glowa": return Vector2(0, -wys * 0.9)
		"nad_glowa": return Vector2(0, -wys - 26.0)
	return Vector2.ZERO

func _cz(rodzaj: String, t: float, koniec: float, p: Vector2, kol: Color, krycie: float, reszta: Dictionary) -> Dictionary:
	var c := {"rodzaj": rodzaj, "t": t, "koniec": koniec, "p": p, "kol": kol, "krycie": krycie}
	c.merge(reszta)
	return c

func _wstaw(rodzic: Node2D, gdzie: Vector2, czesci: Array, dod: Vector2 = Vector2.ZERO) -> void:
	if aktywne.size() >= int(VfxLib.ustawienie("limit_efektow", 64.0)):          # najstarszy ustępuje nowemu
		var stary: VfxEfekt = aktywne[0]
		stary.stop()
		_oddaj(stary)
	var e: VfxEfekt = _pula.pop_back() if not _pula.is_empty() else null
	if e == null:
		e = VfxEfekt.new()
		e.material = VfxLib.material()
	if dod != Vector2.ZERO:
		for c in czesci:
			c["p"] += dod
	rodzic.add_child(e)
	aktywne.append(e)
	e.start(gdzie, czesci, clampf(tempo, 1.0, 2.0), _oddaj)

func _oddaj(e: VfxEfekt) -> void:
	aktywne.erase(e)
	if e.get_parent() != null:
		e.get_parent().remove_child(e)
	_pula.append(e)

## Warstwa magii danej postaci (tworzona przy pierwszym użyciu).
func postac(a: Actor) -> VfxPostac:
	if a.vfx == null:
		a.vfx = VfxPostac.new(a, self)
		a.move_child(a.nakladka, -1)          # pasek życia zostaje na wierzchu
	return a.vfx

# ---------------------------------------------------------------- ekran
func drgnij(px: float) -> void:
	if Save.drgania and Save.efekty != "minimalne":
		_drg = maxf(_drg, minf(px, 7.0))

func blysk_ekranu(kol: Color, moc: float) -> void:
	if not Save.blyski or Save.efekty == "minimalne":
		moc *= 0.35
	if moc > _blysk:
		_blysk = moc
		_blysk_r.color = kol

func przyciemnij(ile_: float, czas: float) -> void:
	_mrok_cel = ile_
	za(czas, func(): _mrok_cel = 0.0)

func za(czas: float, f: Callable) -> void:
	_plan.append([czas, f])

func _process(delta: float) -> void:
	_czas += delta
	if not _plan.is_empty():
		var teraz: Array = []
		for p in _plan:
			p[0] -= delta * clampf(tempo, 1.0, 2.0)
			if p[0] <= 0.0:
				teraz.append(p)
		for p in teraz:
			_plan.erase(p)
		for p in teraz:
			p[1].call()
	if _drg > 0.0:
		_drg_t -= delta
		if _drg_t <= 0.0:
			_drg_t = 0.033
			scena.position = Vector2(roundf(randf_range(-1.0, 1.0) * _drg), roundf(randf_range(-1.0, 1.0) * _drg * 0.7))
			_drg = _drg * 0.78 - 0.12
			if _drg <= 0.4:
				_drg = 0.0
				scena.position = Vector2.ZERO
	_blysk = maxf(0.0, _blysk - delta * 1.1)
	_blysk_r.visible = _blysk > 0.01
	_blysk_r.modulate.a = ceilf(_blysk * 24.0) / 24.0
	var m := mrok.color.a
	if m != _mrok_cel:
		mrok.color.a = move_toward(m, _mrok_cel, delta * (5.0 if _mrok_cel > m else 1.8))
		mrok.visible = mrok.color.a > 0.01

# ---------------------------------------------------------------- pociski
## Pocisk ze śladem: ogień ciągnie płomienie, magia wije się i sypie iskrami, strzała zostawia smugę.
func pocisk(od: Vector2, do_: Vector2, sciezka: String, czas: float, luk: float, kol_zast: Color, kolor_nad: Variant = null) -> void:
	var def: Dictionary = Data.vfx.get("pociski", {}).get(sciezka.get_file(), {})
	var kol := VfxLib.kolor(kolor_nad if kolor_nad != null else def.get("kolor", "#ffffff"))
	var slad := str(def.get("slad", "smuga"))
	var n := VfxPocisk.new()
	n.kol = kol
	n.slad = slad
	n.czastki = czastki
	n.gestosc = intensywnosc()
	n.leci(self, od, do_, Art.tex(sciezka), czas, luk, kol_zast)


# ---------------------------------------------------------------- aury
## Atak właściciela aury: krąg pod nim i na polach, które obejmuje mechanika (Formation.w_zasiegu + CP).
## pozycje: uid -> punkt na ziemi (pole bohatera w szyku).
func puls_aury(kto: CUnit, bohaterowie: Array, pozycje: Dictionary) -> Array:
	var pola: Array = []
	if Save.efekty == "minimalne" or _czas - float(_pulsy.get(kto.uid, -99.0)) < VfxLib.ustawienie("puls_aury_co_s", 1.4):
		return pola
	var nr := 0
	for s in kto.skills_of("aura"):
		var kol := kolor_aury(s)
		if kol == "":
			continue
		var zasieg := Wfrp.zasieg_cp(str(s.get("zasieg", "sasiednie")), kto.cechy)
		for h in bohaterowie:
			if not h.alive or not pozycje.has(h.uid) or not Formation.w_zasiegu(kto.slot, h.slot, zasieg):
				continue
			pola.append([h.uid, kol])
			# dziesięciu bohaterów to kilkanaście aur - jedno pole nie dostaje nowego kręgu częściej niż co 0,9 s
			if _czas - float(_pola.get(h.uid, -99.0)) < 0.9 and h.uid != kto.uid:
				continue
			_pola[h.uid] = _czas + 0.10
			odtworz("puls_aury", pozycje[h.uid], {"kolor": kol, "opoznienie": 0.10 + 0.16 * nr})
			if s.get("fx", {}) is Dictionary and s.get("fx", {}).has("symbol"):
				_symbol(pozycje[h.uid], str(s["fx"]["symbol"]), VfxLib.kolor(kol))
		nr += 1
	if not pola.is_empty():
		_pulsy[kto.uid] = _czas
		odtworz("puls_aury", pozycje.get(kto.uid, Vector2.ZERO), {"kolor": pola[0][1], "intensywnosc": 2.0})
	return pola

## Mały znak aury (np. tarcza Porucznikowskiego szeregu): pojawia się przy stopach, unosi i gaśnie w pół sekundy.
func _symbol(p: Vector2, nazwa: String, kol: Color) -> void:
	if not is_instance_valid(scena):
		return
	var i := Ikona.nowa(nazwa, 16.0, kol)
	i.position = p + Vector2(20, -26)
	i.size = Vector2(16, 16)
	i.z_index = 6
	i.modulate.a = 0.0
	scena.add_child(i)
	var tw := i.create_tween()
	tw.tween_property(i, "modulate:a", 0.85, 0.12)
	tw.parallel().tween_property(i, "position:y", i.position.y - 12.0, 0.6)
	tw.tween_property(i, "modulate:a", 0.0, 0.3)
	tw.tween_callback(i.queue_free)

## Nazwa koloru pulsu; pusty tekst = aura bez obrazu w walce (złoto, klejnoty albo "fx": false).
static func kolor_aury(s: Dictionary) -> String:
	var fx: Variant = s.get("fx", {})
	if fx is bool:
		return ""
	if fx is Dictionary and fx.has("kolor"):
		return str(fx["kolor"])
	for k in s.get("efekty", {}):
		var c: Variant = Data.vfx.get("aury", {}).get(k, null)
		if c != null:
			return str(c)
	return ""

# ---------------------------------------------------------------- Ultimate
## Baner, przyciemnienie i ładunek mocy. Zwraca, za ile sekund (przy tempie ×1) zaczynają się skutki.
func ultimate(h: CUnit, a: Actor, nazwa: String, efekt: String) -> float:
	var u: Dictionary = Data.vfx.get("ultimate", {}).get(efekt, {})
	var kol := VfxLib.kolor(u.get("kolor", "furia"))
	if ekran.is_inside_tree():
		VfxBaner.pokaz(ekran, h.id, h.nazwa, nazwa, kol)
	if Save.efekty != "minimalne":
		przyciemnij(0.55, 1.5)
	blysk_ekranu(kol, 0.14)
	if a != null:
		odtworz("moc", a, {"kolor": u.get("kolor", "furia"), "skala": 1.3, "intensywnosc": 1.6})
		czastki.rozsyp("wciagane", a.position, ile(24), 0.0, kol, Vector2(40, a.wys))
	return VfxLib.ustawienie("krok_ult_s", 0.42)

## Opóźnienie skutku Ultimate dla celu w punkcie x (fala ognia i salwa idą przez pole od lewej).
static func opoznienie_celu(efekt: String, x: float) -> float:
	match str(Data.vfx.get("ultimate", {}).get(efekt, {}).get("przebieg", "")):
		"sciana", "ryk":
			return clampf((x - 420.0) / 1500.0, 0.0, 0.6)
		"strzaly":
			return 0.22 + clampf((x - 420.0) / 2600.0, 0.0, 0.35)
		"natarcie":          # cięcie za cięciem od najbliższego wroga; drużyna dostaje wzmocnienie na końcu
			return clampf((x - 420.0) / 1800.0, 0.0, 0.45) if x > 500.0 else 0.5
	return 0.0

## Obraz skutków Ultimate na polu bitwy. cele = aktorzy, których dotyczy; skad = miejsce bohatera.
func skutek_ultimate(efekt: String, skad: Vector2, cele: Array, fx: Dictionary = {}) -> void:
	var u: Dictionary = Data.vfx.get("ultimate", {}).get(efekt, {})
	var nazwa := str(fx.get("efekt", u.get("efekt", "")))
	var f := {"kolor": fx.get("kolor", u.get("kolor", "furia"))}
	match str(u.get("przebieg", "")):
		"sciana":          # ściana ognia przetacza się przez całe pole, rzędami
			# czoło idzie od drużyny w prawo; słupy i mniejsze płomienie rozrzucone, żeby nie układały się w siatkę
			var krok := 58.0 if Save.efekty == "pelne" else 110.0
			var x := 545.0
			while x < 1300.0:
				for tor in 4:
					var p := Vector2(x + randf_range(-30, 30), 345.0 + tor * 84.0 + randf_range(-34, 34))
					var duzy := (int(x / krok) + tor) % 3 == 0
					odtworz(nazwa if duzy else "plomien_ziemi", p, {"kolor": f["kolor"], "opoznienie": opoznienie_celu(efekt, p.x) + randf() * 0.07 + 0.001, "intensywnosc": 0.6})
				x += krok
			drgnij(6.0)
			for k in 4:
				za(0.15 * k, drgnij.bind(4.0))
			for a in cele:
				if is_instance_valid(a):
					za(opoznienie_celu(efekt, a.position.x), func():
						if is_instance_valid(a):
							odtworz("wybuch_maly", a, {"skala": 1.3}))
		"ryk":
			odtworz(nazwa, skad + Vector2(0, -20), f)
		"strzaly":
			for a in cele:
				if is_instance_valid(a):
					_deszcz(a, nazwa, opoznienie_celu(efekt, a.position.x))
		"natarcie":        # każdy wróg dostaje cięcie z rozbłyskiem, drużyna - szkarłatno-złotą aurę
			for a in cele:
				if not is_instance_valid(a):
					continue
				var kiedy := opoznienie_celu(efekt, a.position.x) + 0.001
				if a.wrog:
					odtworz(nazwa, a, {"kolor": f["kolor"], "opoznienie": kiedy, "skala": 0.8, "intensywnosc": 0.8})
					odtworz("krytyk", a, {"kolor": "zloto", "opoznienie": kiedy + 0.06, "skala": 0.8, "intensywnosc": 0.7})
				else:
					odtworz("moc", a, {"kolor": "zloto", "opoznienie": kiedy + 0.12, "intensywnosc": 0.7})
			drgnij(5.0)
		_:
			if nazwa != "":
				var i := 0
				for a in cele:
					odtworz(nazwa, a, {"kolor": f["kolor"], "opoznienie": 0.07 * i + 0.001})
					i += 1

## Salwa: kilka strzał spada z góry w cel i wbija się wokół niego.
func _deszcz(a: Actor, nazwa: String, trafi: float, ile_: int = 0, rozrzut: float = 0.0) -> void:
	if ile_ <= 0:
		ile_ = maxi(2, ile(6))
	for i in ile_:
		var cel := a.position + Vector2(randf_range(-0.6, 0.6) * float(a.ph.get("w", 40)) + randf_range(-10, 10), -randf_range(0.0, 0.7) * a.wys)
		if rozrzut > 0.0:
			cel = a.position + Vector2(randf_range(-1.0, 1.0) * rozrzut, randf_range(-0.7, 0.4) * rozrzut * 0.6)
		var kiedy := maxf(0.001, trafi - 0.16 + i * 0.035)
		za(kiedy, func():
			pocisk(cel + Vector2(-150, -470), cel, "res://assets/fx/arrow.png", 0.16, 0.0, Color.WHITE)
			za(0.16, func(): odtworz(nazwa, cel, {"intensywnosc": 0.7})))

# ---------------------------------------------------------------- sprzątanie
func przesun(dx: float) -> void:
	for e in aktywne:
		e.position.x -= dx
	czastki.przesun(dx)

func wyczysc() -> void:
	for e in aktywne.duplicate():
		e.stop()
		_oddaj(e)
	_plan.clear()
	czastki.wyczysc()
	_mrok_cel = 0.0
	_drg = 0.0
	scena.position = Vector2.ZERO
