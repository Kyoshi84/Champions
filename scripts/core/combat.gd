class_name Combat
extends RefCounted
## Symulacja walki na jednej planszy. Jeden wspólny zegar: stały krok (tick) z data/balance.json,
## wszystkie jednostki liczą swoje czasy w tym samym kroku - żadnych niezależnych timerów.
## Symulacja nie zna grafiki: widok woła step(delta), czyta listy heroes/enemies i opróżnia 'events'.
## Przy tym samym ziarnie i tych samych akcjach gracza wynik jest identyczny (testy).

var B: Dictionary = {}
var heroes: Array = []          # Array[CUnit] - żyją między planszami przygody
var enemies: Array = []         # Array[CUnit]
var events: Array = []
var time: float = 0.0
var rng := RandomNumberGenerator.new()
var _aury_wrogow_byly: bool = false   # były aury wrogów w poprzednim kroku - trzeba je wyzerować, gdy źródło padnie
var board: Dictionary = {}
var adv: Dictionary = {}
var diff: Dictionary = {}
var result: String = ""         # "" | "wygrana" | "przegrana"
var powod: String = ""
var zloto: float = 0.0
var lup: int = 0
var zabici: int = 0
var favor: float = 0.0
var mnoznik_zlota: float = 1.0
var wsparcie: Dictionary = {}    # Wsparcie Taktyczne gracza (data/wsparcie.json) wybrane na całą misję; puste = brak (arena)
var wsparcie_cd: float = 0.0     # ile sekund walki do ponownego użycia; przy zmianie planszy przenosi je BattleScene
var strzal_mnoznik: float = 1.0  # mnożnik obrażeń wsparcia w tej przygodzie (prolog)
var _acc: float = 0.0
var _uid: int = 1000
var _seria: int = 0            # numer cyklu ataku - ciosy jednego cyklu (cecha A) widok łączy w „18 ×3”
var _akt_seria: int = 0
var _kolejka: Array = []       # [{t, id}] - wrogowie czekający na wejście, w kolejności
var _lacznie: int = 0          # ilu wrogów ma plansza (bez pętli)
var _furia_t: float = 0.0
var _skala_hp: float = 1.0
var _skala_obr: float = 1.0
var _boss_pojawil_sie: bool = false
var arena: bool = false        # potyczka dwóch drużyn: obie strony idą na siebie (_ruch_areny); w misjach drużyna stoi na polach
## Podsumowanie starcia: [0] = drużyna gracza, [1] = przeciwnicy. Liczy naprawdę odebrane i przywrócone punkty życia.
var statystyki: Dictionary = {"zadane": [0.0, 0.0], "leczenie": [0.0, 0.0], "polegli": [0, 0], "dowodca": ["", ""],
	"dowodca_padl": [-1.0, -1.0], "wsparcie_uzycia": 0, "wsparcie_skutek": 0.0}

func setup(hero_units: Array, adventure: Dictionary, board_idx: int, difficulty: Dictionary, seed_: int, favor_: float = 0.0, wsparcie_id: String = "piorun") -> void:
	B = Data.walka()
	heroes = hero_units
	adv = adventure
	board = adventure.get("plansze", [])[board_idx]
	diff = difficulty
	favor = favor_
	rng.seed = seed_
	strzal_mnoznik = float(adventure.get("strzal_mnoznik", 1.0))
	arena = bool(adventure.get("arena", false))
	wsparcie = Data.wsparcie_def(str(adventure.get("wsparcie", wsparcie_id)), adventure.get("wsparcie_pola", {}))
	_skala_hp = float(adventure.get("skala_hp", 1.0)) * float(board.get("skala_hp", 1.0)) * float(diff.get("hp", 1.0))
	_skala_obr = float(adventure.get("skala_obrazen", 1.0)) * float(board.get("skala_obrazen", 1.0)) * float(diff.get("obrazenia", 1.0))
	_kolejka = []
	_lacznie = 0
	if board.has("sklad"):
		_ustaw_druzyne_przeciwnika()
	else:
		_zbuduj_kolejke(0.0)
	var i := 0
	for h in heroes:
		if h.uid == 0:
			_uid += 1
			h.uid = _uid
		h.cd = 1.0 + 0.35 * i
		h.cd_max = h.cd
		if adventure.has("ult_ladowanie_start") and not h.ult.is_empty():      # arena: Ultimate nie jest gotowy od pierwszej sekundy
			h.ult_cd = float(h.ult.get("odnowienie", 60.0)) * (1.0 - float(adventure["ult_ladowanie_start"]))
		h.cel = null
		h.statusy = []
		i += 1
	if arena:
		_ustaw_druzyne_gracza()
	Formation.przelicz_aury(heroes)
	_przelicz_zloto()
	_aury_wrogow()
	for t in 2:
		var d := Rozkaz.dowodzacy(heroes if t == 0 else enemies)
		statystyki["dowodca"][t] = d.nazwa if d != null else ""

func step(delta: float) -> void:
	var tick: float = float(B.get("tick", 0.1))
	_acc += delta
	var guard := 0
	while _acc >= tick and guard < 50:
		_acc -= tick
		guard += 1
		for e in enemies:
			e.px = e.x
			e.py = e.y
		if arena:
			for h in heroes:
				h.px = h.x
				h.py = h.y
		_tick(tick)

## Ile bieżącego kroku już minęło (0..1). Widok rysuje wroga między pozycją z poprzedniego i ostatniego kroku.
func ulamek_kroku() -> float:
	return clampf(_acc / float(B.get("tick", 0.1)), 0.0, 1.0)

func _tick(dt: float) -> void:
	if result != "":
		return
	time += dt
	wsparcie_cd = maxf(0.0, wsparcie_cd - dt)
	_spawn()
	for u in heroes:
		_tick_statusy(u, dt)
	for u in enemies:
		_tick_statusy(u, dt)
	if arena:
		for u in heroes + enemies:
			if u.alive:
				_ruch_areny(u, dt)
		_rozsun(heroes, dt)
		_rozsun(enemies, dt)
	else:
		for h in heroes:
			if h.alive:
				_ruch_bohatera(h, dt)
		for e in enemies:
			if e.alive:
				_ruch_wroga(e, dt)
	_furia(dt)
	_aury_wrogow()
	if bool(adv.get("auto_ult", false)):
		_auto_ult()
	enemies = enemies.filter(func(e): return e.alive)
	_sprawdz_koniec()

## Aury wrogów (np. Sztandar Klanu Szczura Sztandarowego). Na arenie zasięg po polach szyku (jak u bohaterów),
## poza nią - po odległości ("promien" px), bo w falach wrogowie nie mają pól. "dla": tylko wrogowie o tych id.
## Do nich dochodzi Rozkaz dowódcy przeciwników (ta sama zasada co u bohaterów: oddział, nie pole).
## Liczone co krok, bo wrogowie się ruszają i giną; bez aur i dowódcy wśród wrogów nic się nie dzieje.
func _aury_wrogow() -> void:
	var zrodla: Array = []
	for e in enemies:
		if e.alive and not e.skills_of("aura").is_empty():
			zrodla.append(e)
	var dowodzi := Rozkaz.dowodzacy(enemies) != null
	if zrodla.is_empty() and not dowodzi and not _aury_wrogow_byly:
		return
	_aury_wrogow_byly = dowodzi or not zrodla.is_empty()
	for e in enemies:
		e.aury = {}
		e.aury_zrodla = []
	for src in zrodla:
		for s in src.skills_of("aura"):
			var zasieg := Wfrp.zasieg_cp(str(s.get("zasieg", "sasiednie")), src.cechy)
			var dla: Array = s.get("dla", [])
			for t in enemies:
				if t == src or not t.alive or (not dla.is_empty() and not dla.has(t.id)):
					continue
				var w := Formation.w_zasiegu(src.slot, t.slot, zasieg) if src.slot >= 0 and t.slot >= 0 \
					else Vector2(t.x - src.x, t.y - src.y).length() <= float(s.get("promien", 150.0))
				if not w:
					continue
				var ef: Dictionary = s.get("efekty", {})
				for k in ef:
					t.aury[k] = float(t.aury.get(k, 0.0)) + float(ef[k])
				t.aury_zrodla.append({"od": src.nazwa, "nazwa": str(s.get("nazwa", "")), "zasieg": zasieg, "rodzaj": "pozycja", "efekty": ef})
	Formation.dolicz_rozkaz(enemies)
	for e in enemies:
		if e.aury.has("redukcja"):
			e.aury["redukcja"] = minf(float(e.aury["redukcja"]), 0.75)

# ---------------------------------------------------------------- napływ wrogów
## Wrogowie nie wchodzą grupami, tylko płyną pojedynczo co 'naplyw_odstep' sekund. Wpis w "fale" planszy podaje,
## kto idzie w jakiej kolejności; jego "t" to najwcześniejszy moment wejścia. Na zwykłej planszy kolejna grupa
## rusza zaraz po poprzedniej (bez przerw), na planszy z bossem posiłki czekają na swoje "t".
func _odstep() -> float:
	return float(board.get("odstep", B.get("naplyw_odstep", 1.8)))

func _zbuduj_kolejke(baza: float) -> void:
	var odstep := _odstep()
	var z_bossem := bool(board.get("boss", false))
	var t := baza
	var pierwsza := true
	for f in board.get("fale", []):
		var lista: Array = []
		var ids: Array = f.get("wrogowie", {}).keys()
		ids.sort()
		for id in ids:
			var def := Data.enemy(str(id))
			if def.is_empty():
				push_error("Nieznany wróg w planszy: " + str(id))
				continue
			var ile := int(f["wrogowie"][id])
			if bool(def.get("boss", false)):
				for k in ile:
					lista.push_front(str(id))        # boss wchodzi pierwszy
				continue
			ile = ceili(ile * float(diff.get("liczba", 1.0)))
			for k in ile:
				lista.append(str(id))
		# przetasowanie zwykłych wrogów (deterministyczne - z ziarna walki), boss zostaje na czele
		var od := 0
		while od < lista.size() and bool(Data.enemy(lista[od]).get("boss", false)):
			od += 1
		for i in range(lista.size() - 1, od, -1):
			var j := rng.randi_range(od, i)
			var tmp: String = lista[i]
			lista[i] = lista[j]
			lista[j] = tmp
		var start := baza + float(f.get("t", 0.0))
		if not pierwsza and not z_bossem:
			start = minf(start, t)
		t = maxf(t, start)
		for id in lista:
			_kolejka.append({"t": t, "id": id})
			t += odstep
		pierwsza = false
	_lacznie += _kolejka.size() if baza == 0.0 else 0

func _spawn() -> void:
	var tory: Array = B.get("tory_y", [340, 410, 480, 550, 620])
	while not _kolejka.is_empty() and time >= float(_kolejka[0]["t"]):
		var id := str(_kolejka.pop_front()["id"])
		var e := Progression.wrog(id, _skala_hp, _skala_obr)
		_uid += 1
		e.uid = _uid
		e.tor = 2 if e.boss else rng.randi_range(0, tory.size() - 1)
		e.x = float(B.get("spawn_x", 1340)) + rng.randf_range(0.0, 30.0)
		e.y = float(tory[e.tor]) + rng.randf_range(-8.0, 8.0)
		e.cd = float(e.atak.get("czas", 3.0)) * rng.randf_range(0.3, 0.9)
		e.cd_max = maxf(e.cd, 0.1)
		e.px = e.x
		e.py = e.y
		e.niesmiertelny = board.get("niesmiertelni", []).has(id)
		if e.boss:
			_boss_pojawil_sie = true
		enemies.append(e)
		events.append({"typ": "spawn", "uid": e.uid})
	# plansze "przetrwaj" i "zbierz łup": napływ nie kończy się nigdy
	if _kolejka.is_empty() and float(board.get("petla_fal", 0.0)) > 0.0:
		_zbuduj_kolejke(time + _odstep() * 2.0 - float(board.get("fale", [{}])[0].get("t", 0.0)))

## Arena: bohaterowie startują przy lewej krawędzi i dostają prędkość marszu (w misjach stoją na polach, więc jej nie mają).
func _ustaw_druzyne_gracza() -> void:
	for h in heroes:
		var p := Formation.pozycja_areny(h.slot, 0)
		h.x = p.x
		h.y = p.y
		h.px = h.x
		h.py = h.y
		h.kierunek = 1
		h.w_kontakcie = false
		h.pchniecie = {}
		h.zachowanie = str(h.atak.get("typ", "wrecz"))
		h.predkosc = float(Data.arena.get("predkosc_na_sz", 16.0)) * float(h.cechy.get("Sz", 4))

## Arena: cała drużyna przeciwnika stoi od początku w szyku 2x5, lustrzanym do szyku gracza.
## Konfiguracja planszy: sklad (10 pól), jednostki (nadpisania id -> pola), poziomy (id -> poziom), poziom, dowodca, rozkaz.
func _ustaw_druzyne_przeciwnika() -> void:
	var sklad: Array = board.get("sklad", [])
	for pole in mini(sklad.size(), Formation.POLA):
		var id := str(sklad[pole])
		if id == "" or Data.enemy(id).is_empty():
			continue
		var e := Progression.wrog(id, _skala_hp, _skala_obr, int(board.get("poziomy", {}).get(id, board.get("poziom", 1))), board.get("jednostki", {}).get(id, {}))
		_uid += 1
		e.uid = _uid
		if id == str(board.get("dowodca", "")) and Rozkaz.dowodzacy(enemies) == null:      # najwyżej jeden dowódca na drużynę
			e.rozkaz = Rozkaz.przeciwnika(str(board.get("rozkaz", "")), id)
		e.slot = pole
		e.tor = Formation.tor(pole)
		var p := Formation.pozycja_areny(pole, 1)
		e.x = p.x
		e.y = p.y
		e.kierunek = -1
		e.px = e.x
		e.py = e.y
		e.cd = float(e.atak.get("czas", 3.0)) * rng.randf_range(0.4, 0.9)
		e.cd_max = maxf(e.cd, 0.1)
		enemies.append(e)
		events.append({"typ": "spawn", "uid": e.uid})
		_lacznie += 1

## Arena: bohaterowie sami używają Ultimate, gdy ma to sens (leczenie - gdy ktoś jest ranny, reszta - gdy są wrogowie).
func _auto_ult() -> void:
	for h in heroes:
		if not ult_gotowy(h):
			continue
		var sens := false
		match str(h.ult.get("efekt", "")):
			"leczenie_druzyny":
				for o in heroes:
					if o.alive and o.hp_ulamek() < 0.6:
						sens = true
			"tarcza_druzyny":
				for e in enemies:
					if e.alive and e.w_kontakcie:
						sens = true
			_:
				sens = enemies.filter(func(e): return e.alive and e.x <= float(B.get("ekran_x", 1260))).size() >= mini(3, enemies.size())
		if sens:
			uzyj_ult(h)

func fale_skonczone() -> bool:
	return _kolejka.is_empty()

# ---------------------------------------------------------------- statusy
func _tick_statusy(u: CUnit, dt: float) -> void:
	if not u.alive:
		return
	u.odporny_t = maxf(0.0, u.odporny_t - dt)
	var ogien := 0.0
	var jad := 0.0
	if not u.statusy.is_empty():
		ogien = u.status("podpalenie")
		jad = u.status("trucizna")        # obrażenia na sekundę, omija pancerz; kolejne trafienia przedłużają, nie kumulują
		jad *= 1.0 - float(u.aury.get("odp_trucizna", 0.0))   # np. Kadzidło oczyszczenia Kapłanki Shaily
		for s in u.statusy:
			s["czas"] = float(s["czas"]) - dt
		u.statusy = u.statusy.filter(func(s): return float(s["czas"]) > 0.0)
	if ogien > 0.0:
		u._acc += ogien * dt
		if u._acc >= 1.0:
			var d := floorf(u._acc)
			u._acc -= d
			_zadaj(u, d, "ogien")
	if jad > 0.0 and u.alive:
		u._acc_trucizna += jad * dt
		if u._acc_trucizna >= 1.0:
			var dj := floorf(u._acc_trucizna)
			u._acc_trucizna -= dj
			_zadaj(u, dj, "trucizna")
	var reg := float(u.aury.get("regeneracja", 0.0))
	if reg > 0.0 and u.alive:
		u.hp = minf(u.max_hp, u.hp + reg * dt)

func _status(t: CUnit, typ: String, wartosc: float, czas: float, wyglad: String = "") -> void:
	if not t.alive or czas <= 0.0:
		return
	if typ == "trucizna" and float(t.aury.get("odp_trucizna", 0.0)) >= 1.0:
		return                            # pełna odporność na jad - status w ogóle się nie nakłada
	if typ == "ogluszenie":
		if t.odporny_t > 0.0:
			return
		czas = Wfrp.czas_ogluszenia(czas, t.cechy, t.odp_ogluszenie)
		t.odporny_t = czas + float(B.get("odpornosc_na_ogluszenie_po", 1.5))
	t.dodaj_status(typ, wartosc, czas, wyglad)
	events.append({"typ": "status", "uid": t.uid, "status": typ, "czas": czas})

# ---------------------------------------------------------------- bohaterowie
func _ruch_bohatera(h: CUnit, dt: float) -> void:
	h.ult_cd = maxf(0.0, h.ult_cd - dt)
	if h.ma_status("ogluszenie"):
		return
	_lecz_swoich(h, dt)
	var tempo := (1.0 + float(h.aury.get("szybkosc", 0.0))) * (1.0 - h.status("spowolnienie"))
	h.cd -= dt * tempo
	if h.cd > 0.0:
		return
	var cel := _cel_bohatera(h)
	if cel == null:
		h.cd = 0.0
		return
	_atak(h, cel)
	h.cd = Wfrp.czas_ataku(float(h.atak.get("czas", 5.0)), h.cechy)
	h.cd_max = h.cd

## Umiejętność typu "leczenie": co kilka sekund najbardziej ranny z własnej drużyny.
func _lecz_swoich(h: CUnit, dt: float) -> void:
	for s in h.skills_of("leczenie"):
		h.leczenie_cd -= dt
		if h.leczenie_cd <= 0.0:
			var ranny := _najbardziej_ranny(heroes if h.team == 0 else enemies)
			if ranny != null:
				h.leczenie_cd = float(s.get("co_s", 8.0))
				_ulecz(ranny, Wfrp.leczenie(float(s.get("moc", 5.0)), h.cechy), h)
			else:
				h.leczenie_cd = 0.0

func _cel_bohatera(h: CUnit) -> CUnit:
	var kand: Array = []
	var wrecz := str(h.atak.get("typ", "wrecz")) == "wrecz"
	var zasieg := float(h.atak.get("zasieg", 200))
	var ekran := float(B.get("ekran_x", 1260))
	for e in enemies:
		if not e.alive or e.x > ekran:
			continue
		if wrecz and Vector2(e.x - h.x, (e.y - h.y) * 0.5).length() > zasieg:
			continue
		kand.append(e)
	if kand.is_empty():
		return null
	var wybor := str(h.atak.get("cel", "najblizszy"))
	if wybor == "losowy":
		return kand[rng.randi_range(0, kand.size() - 1)]
	return _najlepszy(h, kand, wybor)

## Jeden przebieg zamiast sortowania; remis rozstrzyga niższy uid.
func _najlepszy(h: CUnit, kand: Array, wybor: String) -> CUnit:
	var best: CUnit = null
	var best_w := INF
	for e in kand:
		var w := 0.0
		match wybor:
			"najmniej_hp": w = e.hp
			"najwiecej_hp": w = -e.hp
			_: w = Vector2(e.x - h.x, (e.y - h.y) * 0.5).length()
		if w < best_w or (w == best_w and e.uid < best.uid):
			best = e
			best_w = w
	return best

func _najbardziej_ranny(kto: Array) -> CUnit:
	var best: CUnit = null
	for h in kto:
		if h.alive and h.hp < h.max_hp - 0.5:
			if best == null or h.hp_ulamek() < best.hp_ulamek():
				best = h
	return best

func _ulecz(t: CUnit, ile: float, src: CUnit) -> void:
	var przed := t.hp
	t.hp = minf(t.max_hp, t.hp + ile)
	statystyki["leczenie"][t.team] += t.hp - przed
	if src == null:
		statystyki["wsparcie_skutek"] += t.hp - przed
	events.append({"typ": "leczenie", "uid": t.uid, "ile": t.hp - przed, "od": src.uid if src != null else 0})      # 0 = wsparcie gracza

# ---------------------------------------------------------------- wrogowie
func _zywi_bohaterowie() -> Array:
	return heroes.filter(func(h): return h.alive)

func _cel_wrecz(e: CUnit) -> CUnit:
	var zywi := _zywi_bohaterowie()
	if zywi.is_empty():
		return null
	var front := zywi.filter(func(h): return Formation.rzad(h.slot) == 0)
	var kand: Array = front if not front.is_empty() else zywi
	var best: CUnit = null
	var best_s := 999.0
	for h in kand:
		var s := float(absi(h.tor - e.tor))
		for p in h.skills_of("prowokacja"):
			if absi(h.tor - e.tor) <= int(p.get("zasieg_torow", 1)):
				s -= 10.0
		if s < best_s:
			best_s = s
			best = h
	return best

func _cel_dystans(e: CUnit) -> CUnit:
	var zywi := _zywi_bohaterowie()
	if zywi.is_empty():
		return null
	if str(e.atak.get("cel", "losowy")) == "tyl":
		var tyl := zywi.filter(func(h): return Formation.rzad(h.slot) == 1)
		if not tyl.is_empty():
			zywi = tyl
	return zywi[rng.randi_range(0, zywi.size() - 1)]

## Odrzut wroga od drużyny o 'dystans' px, nigdy poza granicę planszy. czas 0 = natychmiast (Super Cios),
## czas > 0 = lot rozłożony na kroki; przez ten czas wróg nie idzie i nie atakuje, a potem robi swoje dalej.
func _odepchnij(e: CUnit, dystans: float, czas: float, granica: float) -> void:
	dystans = clampf(dystans, 0.0, maxf(0.0, granica - e.x))
	if czas <= 0.0:
		e.x += dystans
	else:
		e.pchniecie = {"dystans": dystans, "czas": czas, "t": 0.0}
		e.w_kontakcie = false

func _lot(e: CUnit, dt: float) -> void:
	var p := e.pchniecie
	var u0 := clampf(float(p["t"]) / float(p["czas"]), 0.0, 1.0)
	p["t"] = float(p["t"]) + dt
	var u1 := clampf(float(p["t"]) / float(p["czas"]), 0.0, 1.0)
	# najszybciej na początku, potem hamowanie
	e.x += float(p["dystans"]) * ((1.0 - (1.0 - u1) * (1.0 - u1)) - (1.0 - (1.0 - u0) * (1.0 - u0)))
	if u1 >= 1.0:
		e.pchniecie = {}

func _ruch_wroga(e: CUnit, dt: float) -> void:
	if not e.pchniecie.is_empty():
		_lot(e, dt)
		return
	if e.ma_status("ogluszenie"):
		return
	var slow := 1.0 - e.status("spowolnienie")
	var v := e.predkosc * slow * dt
	var kontakt: float = float(B.get("kontakt_wrecz", 78))
	var na_miejscu := false
	match e.zachowanie:
		"dystans", "magia":
			var stop_x := float(e.def.get("dystans_x", 930))
			if e.x > stop_x:
				e.x = maxf(stop_x, e.x - v)
			else:
				na_miejscu = true
			if na_miejscu and (e.cel == null or not e.cel.alive or e.cd <= 0.0):
				e.cel = _cel_dystans(e)
		"skok":
			if e.cel == null or not e.cel.alive:
				e.cel = _cel_wrecz(e)
			if e.cel != null:
				var front_x: float = float(B.get("linia_frontu_x", 430)) + kontakt + 60.0
				if not e.skok_wykonany and e.x <= front_x:
					e.skok_wykonany = true
					var tyl := _zywi_bohaterowie().filter(func(h): return Formation.rzad(h.slot) == 1)
					if not tyl.is_empty():
						e.cel = tyl[rng.randi_range(0, tyl.size() - 1)]
						e.x = e.cel.x + kontakt
						e.y = e.cel.y + 6.0
						events.append({"typ": "skok", "uid": e.uid})
				na_miejscu = _podejdz(e, v, kontakt)
		_:
			if e.cel == null or not e.cel.alive:
				e.cel = _cel_wrecz(e)
			if e.cel != null:
				na_miejscu = _podejdz(e, v, kontakt)
	e.w_kontakcie = na_miejscu
	if not na_miejscu or e.cel == null:
		return
	var tempo := slow * (1.0 + e.furia * float(Data.balance.get("boss", {}).get("furia_szybkosc", 0.06)))
	e.cd -= dt * tempo
	if e.cd <= 0.0:
		_atak(e, e.cel)
		e.cd = Wfrp.czas_ataku(float(e.atak.get("czas", 3.0)), e.cechy)

func _podejdz(e: CUnit, v: float, kontakt: float) -> bool:
	var dest_x := e.cel.x + kontakt
	if e.x > dest_x:
		e.x = maxf(dest_x, e.x - v)
	var dy := e.cel.y + 6.0 - e.y
	e.y += clampf(dy, -v * 0.7, v * 0.7)
	return e.x <= dest_x + 0.5 and absf(dy) < 30.0

# ---------------------------------------------------------------- arena: dwie drużyny idą na siebie
## Jedna zasada ruchu i walki dla obu stron. Walczący wręcz idą do zwarcia z najbliższym przeciwnikiem, strzelcy i magowie
## podchodzą na zasięg strzału (arena.json "zasieg"), a jednostka "wsparcie" (sztandarowy) trzyma się za własną pierwszą linią.
func _ruch_areny(u: CUnit, dt: float) -> void:
	u.ult_cd = maxf(0.0, u.ult_cd - dt)
	if not u.pchniecie.is_empty():
		_lot(u, dt)
		return
	if u.ma_status("ogluszenie"):
		return
	_lecz_swoich(u, dt)
	var slow := 1.0 - u.status("spowolnienie")
	var v := u.predkosc * slow * (1.0 + float(u.aury.get("ruch", 0.0))) * dt
	var tempo := slow * (1.0 + float(u.aury.get("szybkosc", 0.0)))
	tempo *= 1.0 + u.furia * float(Data.balance.get("boss", {}).get("furia_szybkosc", 0.06))
	u.cd = maxf(0.0, u.cd - dt * tempo)
	var wrogowie: Array = (enemies if u.team == 0 else heroes).filter(func(o): return o.alive)
	if wrogowie.is_empty():
		return
	var gotowy := false
	match u.zachowanie:
		"dystans", "magia":
			gotowy = _strzelec_areny(u, wrogowie, v)
		"wsparcie":
			gotowy = _wsparcie_areny(u, wrogowie, v)
		_:
			gotowy = _wrecz_areny(u, wrogowie, v)
	u.w_kontakcie = gotowy
	if u.cel != null and absf(u.cel.x - u.x) > 6.0:
		u.kierunek = 1 if u.cel.x > u.x else -1
	if gotowy and u.cd <= 0.0 and u.cel != null:
		_atak(u, u.cel)
		u.cd = Wfrp.czas_ataku(float(u.atak.get("czas", 4.0)), u.cechy)
		u.cd_max = u.cd

func _w_zwarciu(u: CUnit, o: CUnit) -> bool:
	return absf(o.x - u.x) <= float(B.get("kontakt_wrecz", 78)) + 0.5 and absf(o.y - u.y) < 30.0

## Najbliższy przeciwnik; własny tor ma pierwszeństwo, a prowokacja (Borubar) przyciąga tak jak w misjach.
func _cel_areny(u: CUnit, wrogowie: Array) -> CUnit:
	var best: CUnit = null
	var best_w := INF
	for o in wrogowie:
		var w := absf(o.x - u.x) + 2.0 * absf(o.y - u.y)
		for p in o.skills_of("prowokacja"):
			if absi(o.tor - u.tor) <= int(p.get("zasieg_torow", 1)):
				w -= 250.0
		if w < best_w:
			best_w = w
			best = o
	return best

func _wrecz_areny(u: CUnit, wrogowie: Array, v: float) -> bool:
	if u.zachowanie == "skok" and not u.skok_wykonany:
		_skok_areny(u, wrogowie)
	if u.cel == null or not u.cel.alive:
		u.cel = _cel_areny(u, wrogowie)
	if not _w_zwarciu(u, u.cel):          # nie mija kogoś, kto już stoi na wyciągnięcie miecza
		for o in wrogowie:
			if _w_zwarciu(u, o):
				u.cel = o
				break
	return _podejdz_areny(u, u.cel, v)

func _podejdz_areny(u: CUnit, cel: CUnit, v: float) -> bool:
	var dx := cel.x - u.x
	var brak := absf(dx) - float(B.get("kontakt_wrecz", 78))
	if brak > 0.0:
		u.x += signf(dx) * minf(v, brak)
	var dy := cel.y - u.y
	if absf(dy) > 24.0:                    # kilku na jednego: każdy staje trochę wyżej albo niżej, a nie w tym samym punkcie
		u.y += signf(dy) * minf(v * 0.7, absf(dy) - 23.0)
	return _w_zwarciu(u, cel)

func _strzelec_areny(u: CUnit, wrogowie: Array, v: float) -> bool:
	var zasieg := float(Data.arena.get("zasieg", {}).get(u.zachowanie, 520.0))
	var w_zasiegu: Array = wrogowie.filter(func(o): return Vector2(o.x - u.x, (o.y - u.y) * 0.5).length() <= zasieg)
	if w_zasiegu.is_empty():
		u.cel = _cel_areny(u, wrogowie)
		u.x += signf(u.cel.x - u.x) * v
		return false
	if u.cd <= 0.0 or u.cel == null or not w_zasiegu.has(u.cel):      # przed każdym strzałem nowy wybór, jak w misjach
		var wybor := str(u.atak.get("cel", "najblizszy"))
		if wybor == "tyl":
			var tyl := w_zasiegu.filter(func(o): return Formation.rzad(o.slot) == 1)
			if not tyl.is_empty():
				w_zasiegu = tyl
			wybor = "losowy"
		u.cel = w_zasiegu[rng.randi_range(0, w_zasiegu.size() - 1)] if wybor == "losowy" else _najlepszy(u, w_zasiegu, wybor)
	return true

## Sztandarowy: idzie za swoimi wojownikami i bije tylko tych, którzy do niego dotrą. Bez wojowników walczy jak każdy.
func _wsparcie_areny(u: CUnit, wrogowie: Array, v: float) -> bool:
	for o in wrogowie:
		if _w_zwarciu(u, o):
			u.cel = o
			return true
	var linia: Array = (heroes if u.team == 0 else enemies).filter(func(o): return o.alive and o != u and o.zachowanie in ["wrecz", "skok"])
	if linia.is_empty():
		return _wrecz_areny(u, wrogowie, v)
	var przod := 1.0 if u.team == 0 else -1.0
	var srodek := 0.0
	for o in linia:
		srodek += o.x / linia.size()
	u.cel = _cel_areny(u, wrogowie)
	u.x += clampf(srodek - przod * float(Data.arena.get("odstep_wsparcia", 130.0)) - u.x, -v, v)
	return false

func _skok_areny(u: CUnit, wrogowie: Array) -> void:
	var kontakt := float(B.get("kontakt_wrecz", 78))
	var najblizej := _cel_areny(u, wrogowie)
	if absf(najblizej.x - u.x) > kontakt + 60.0:
		return
	u.skok_wykonany = true
	var tyl := wrogowie.filter(func(o): return Formation.rzad(o.slot) == 1)
	if not tyl.is_empty():
		u.cel = tyl[rng.randi_range(0, tyl.size() - 1)]
		u.x = u.cel.x + (kontakt if u.team == 1 else -kontakt)
		u.y = u.cel.y + 6.0
		events.append({"typ": "skok", "uid": u.uid})

## Swoi nie stoją jeden w drugim: zbyt bliskie postacie powoli rozchodzą się w pionie.
func _rozsun(druzyna: Array, dt: float) -> void:
	var tory: Array = B.get("tory_y", [340, 410, 480, 550, 620])
	for i in druzyna.size():
		var a: CUnit = druzyna[i]
		if not a.alive:
			continue
		for j in range(i + 1, druzyna.size()):
			var b: CUnit = druzyna[j]
			if b.alive and absf(a.x - b.x) < 34.0 and absf(a.y - b.y) < 22.0:
				var s := (1.0 if a.y > b.y or (a.y == b.y and a.tor > b.tor) else -1.0) * 24.0 * dt
				a.y += s
				b.y -= s
		a.x = clampf(a.x, 40.0, 1240.0)
		a.y = clampf(a.y, float(tory[0]) - 8.0, float(tory[-1]) + 8.0)

func _furia(dt: float) -> void:
	var b: Dictionary = Data.balance.get("boss", {})
	var jest := false
	for e in enemies:
		if e.alive and e.boss and e.x <= float(B.get("ekran_x", 1260)):
			jest = true
	if not jest:
		return
	_furia_t += dt
	if _furia_t >= float(b.get("furia_co_s", 10.0)):
		_furia_t = 0.0
		for e in enemies:
			if e.alive and e.boss and e.furia < int(b.get("furia_max", 12)):
				e.furia += 1
				events.append({"typ": "furia", "uid": e.uid, "stopien": e.furia})

# ---------------------------------------------------------------- atak i obrażenia
func _atak(att: CUnit, cel: CUnit) -> void:
	att.licznik_atakow += 1
	var typ := str(att.atak.get("typ", "wrecz"))
	var mnoznik := att.skala_obrazen
	for s in att.skills_of("atak_mnoznik"):
		mnoznik *= float(s.get("mnoznik", 1.0))
	var specjalny: Dictionary = {}
	for s in att.skills_of("co_n_atak"):
		if att.licznik_atakow % maxi(1, int(s.get("n", 3))) == 0:
			specjalny = s
			break
	if not specjalny.is_empty():
		mnoznik *= float(specjalny.get("mnoznik", 1.0))
	mnoznik *= 1.0 + float(att.aury.get("obrazenia", 0.0)) + att.status("wzmocnienie")
	mnoznik *= 1.0 - att.status("oslabienie")
	if att.furia > 0:
		mnoznik *= 1.0 + att.furia * float(Data.balance.get("boss", {}).get("furia_obrazenia", 0.15))
	var cele: Array = [cel]
	var promien := Wfrp.promien_cp(float(specjalny.get("promien", 0.0)), att.cechy)      # CP poszerza obszar
	if promien > 0.0:
		var pula: Array = enemies if att.team == 0 else heroes
		for o in pula:
			if o != cel and o.alive and Vector2(o.x - cel.x, o.y - cel.y).length() <= promien:
				cele.append(o)
	events.append({"typ": "atak", "od": att.uid, "do": cel.uid, "rodzaj": typ, "specjalny": str(specjalny.get("nazwa", "")),
		"pocisk": str(att.atak.get("pocisk", "")), "dzwiek": str(att.atak.get("dzwiek", "hit")), "promien": promien, "seria": _seria + 1,
		"umiejetnosc": str(specjalny.get("id", ""))})
	# A ciosów w cyklu, każdy zawsze trafia i ma własny rzut na krytyk (WW / US / Op)
	_seria += 1
	_akt_seria = _seria
	for nr in Wfrp.ataki(att.cechy):
		var kryt := rng.randf() < Wfrp.szansa_krytyka(typ, att.cechy)
		for t in cele:
			if t.alive:
				_trafienie(att, t, typ, mnoznik, specjalny, kryt)
		if not cel.alive:
			break
	_akt_seria = 0

func _trafienie(att: CUnit, t: CUnit, typ: String, mnoznik: float, specjalny: Dictionary, kryt: bool = false) -> void:
	var dmg := Wfrp.obrazenia(typ, float(att.atak.get("bron", 1.0)), att.cechy, t.cechy, t.pancerz, mnoznik, kryt)
	dmg *= 1.0 - float(t.aury.get("redukcja", 0.0))
	if typ == "magia":
		dmg *= 1.0 - float(t.aury.get("redukcja_magii", 0.0))      # np. Płaszcz Ulryka
	dmg *= 1.0 - t.status("tarcza")
	_zadaj(t, dmg, typ, kryt)
	if not t.alive:
		return
	for s in att.skills_of("status_przy_trafieniu"):
		if rng.randf() <= float(s.get("szansa", 1.0)):
			_status(t, str(s.get("status", "")), float(s.get("wartosc", 0.0)), float(s.get("czas", 0.0)))
	if float(specjalny.get("ogluszenie", 0.0)) > 0.0:
		_status(t, "ogluszenie", 1.0, float(specjalny.get("ogluszenie", 0.0)))
	var odrzut := float(specjalny.get("odrzut", 0.0))
	if odrzut > 0.0 and t.team == 1 and not t.boss:
		_odepchnij(t, odrzut, 0.0, float(B.get("ekran_x", 1260)))
		events.append({"typ": "odrzut", "uid": t.uid})

func _zadaj(t: CUnit, dmg: float, rodzaj: String, kryt: bool = false) -> void:
	if not t.alive:
		return
	statystyki["zadane"][1 - t.team] += minf(dmg, t.hp)
	if rodzaj == "strzal":
		statystyki["wsparcie_skutek"] += minf(dmg, t.hp)
	t.hp -= dmg
	events.append({"typ": "obrazenia", "uid": t.uid, "ile": dmg, "rodzaj": rodzaj, "krytyk": kryt, "seria": _akt_seria})
	if t.hp > 0.0:
		return
	if t.niesmiertelny:
		t.hp = 1.0
		return
	t.hp = 0.0
	t.alive = false
	statystyki["polegli"][t.team] += 1
	events.append({"typ": "smierc", "uid": t.uid, "team": t.team})
	if not t.rozkaz.is_empty():                 # dowódca padł: Rozkaz gaśnie od razu, nikt go nie przejmuje (po obu stronach)
		statystyki["dowodca_padl"][t.team] = time
		events.append({"typ": "rozkaz_koniec", "uid": t.uid, "team": t.team, "komunikat": str(t.rozkaz.get("komunikat_smierci", ""))})
		if t.team == 1:
			_aury_wrogow()
	if t.team == 1 and bool(board.get("bez_lupu", false)):
		zabici += 1
	elif t.team == 1:
		zabici += 1
		lup += 1
		var z := t.zloto * mnoznik_zlota * float(diff.get("zloto", 1.0))
		zloto += z
		events.append({"typ": "zloto", "uid": t.uid, "ile": z, "x": t.x, "y": t.y})
	else:
		Formation.przelicz_aury(heroes)
		_przelicz_zloto()

func _przelicz_zloto() -> void:
	var m := 1.0 + favor
	for h in heroes:
		if not h.alive:
			continue
		for s in h.skills_of("aura"):          # pasywki złota rosną z Ogładą właściciela
			m += float(s.get("efekty", {}).get("zloto", 0.0)) * Wfrp.mnoznik_ogd(h.cechy)
	mnoznik_zlota = m + premia_koron()       # Rozkaz Porucznika: raz na drużynę, bez Ogłady; korony już zebrane zostają

## Premia ekonomiczna Rozkazu żyjącego dowódcy (ułamek) - do łupów w walce i nagrody za misję.
func premia_koron() -> float:
	return Rozkaz.korony(heroes)

## Mnożnik klejnotów z pasywek „klejnoty” (też skalowanych Ogładą) - do nagród za bossa.
func mnoznik_klejnotow() -> float:
	var m := 1.0
	for h in heroes:
		if h.alive:
			for s in h.skills_of("aura"):
				m += float(s.get("efekty", {}).get("klejnoty", 0.0)) * Wfrp.mnoznik_ogd(h.cechy)
	return m

# ---------------------------------------------------------------- akcje gracza
## Wsparcie Taktyczne: jedna funkcja dla wszystkich rodzajów. Punkt (px, py) = miejsce dotknięcia, cel = jednostka wskazana
## przez gracza (potrzebna przy celowaniu w jednostkę). Zwraca true, gdy wsparcie zostało użyte i ruszyło odnowienie.
func uzyj_wsparcia(px: float, py: float, cel: CUnit = null) -> bool:
	if not wsparcie_gotowe():
		return false
	var s := wsparcie
	var cele: Array = []
	if str(s.get("celowanie", "obszar")) == "jednostka":
		if cel == null or not wsparcie_dozwolone(cel):
			return false
		cele.append(cel)
	else:
		for u in heroes + enemies:
			if not wsparcie_dozwolone(u):
				continue
			var h := float(u.def.get("placeholder", {}).get("h", 70))
			if Vector2(px, py).distance_to(Vector2(u.x, u.y - h * 0.5)) <= float(s.get("promien", 64)) + h * 0.3:
				cele.append(u)
	wsparcie_cd = float(s.get("odnowienie", 1.0))
	statystyki["wsparcie_uzycia"] += 1
	events.append({"typ": "wsparcie", "id": str(s.get("id", "")), "x": px, "y": py, "trafieni": cele.size(),
		"cel": cel.uid if cel != null and cele.has(cel) else 0})
	for u in cele:
		_skutek_wsparcia(u, s)
	enemies = enemies.filter(func(e): return e.alive)
	_sprawdz_koniec()
	return true

func wsparcie_gotowe() -> bool:
	return result == "" and wsparcie_cd <= 0.0 and not wsparcie.is_empty()

## Czy wsparcie może objąć tę jednostkę: żywa i po właściwej stronie. Uleczenie obejmuje obie strony - celowo.
func wsparcie_dozwolone(u: CUnit) -> bool:
	return u.alive and (wsparcie.get("cele", []) as Array).has("bohaterowie" if u.team == 0 else "wrogowie")

func _skutek_wsparcia(u: CUnit, s: Dictionary) -> void:
	var boss: Dictionary = s.get("boss", {}) if u.boss else {}
	if float(s.get("leczenie_proc", 0.0)) > 0.0:
		_ulecz(u, u.max_hp * float(s["leczenie_proc"]), null)
	if float(s.get("obrazenia", 0.0)) > 0.0:
		_zadaj(u, float(s["obrazenia"]) * strzal_mnoznik, "strzal")
	if not u.alive:
		return
	_status(u, "ogluszenie", 1.0, float(s.get("ogluszenie", 0.0)) * float(boss.get("ogluszenie", 1.0)))
	var slow := float(s.get("spowolnienie", 0.0)) * float(boss.get("spowolnienie", 1.0))
	if slow > 0.0:
		_status(u, "spowolnienie", slow, float(s.get("spowolnienie_czas", 0.0)), str(s.get("spowolnienie_wyglad", "")))
	if float(s.get("odpychanie", 0.0)) > 0.0 and u.team == 1:
		var ile := float(s["odpychanie"]) * float(boss.get("odpychanie", 1.0))
		var sila := 1.0
		if boss.has("odpychanie_kolejne"):      # boss zapiera się przy podmuchach raz za razem, ale każdy go przesuwa
			u.pchniecia_seria = u.pchniecia_seria + 1 if time - u.pchniecie_kiedy <= float(boss.get("odpychanie_pamiec", 10.0)) else 0
			sila = maxf(float(boss.get("odpychanie_min", 0.25)), pow(float(boss["odpychanie_kolejne"]), u.pchniecia_seria))
		u.pchniecie_kiedy = time
		_odepchnij(u, ile * sila, float(s.get("odpychanie_czas", 0.0)), float(Data.wsparcie.get("odpychanie_granica_x", 1200)))
		events.append({"typ": "pchniecie", "uid": u.uid, "sila": sila})

func ult_gotowy(h: CUnit) -> bool:
	return result == "" and h.alive and not h.ult.is_empty() and h.ult_cd <= 0.0 and not h.ma_status("ogluszenie")

func uzyj_ult(h: CUnit) -> bool:
	if not ult_gotowy(h):
		return false
	var u := h.ult
	h.ult_cd = float(u.get("odnowienie", 60.0))
	events.append({"typ": "ultimate", "uid": h.uid, "nazwa": str(u.get("nazwa", "")), "efekt": str(u.get("wyglad", u.get("efekt", ""))), "umiejetnosc": str(u.get("id", ""))})
	match str(u.get("efekt", "")):
		"ogluszenie_wszystkich":
			for e in enemies:
				if e.alive and e.x <= float(B.get("ekran_x", 1260)):
					e.odporny_t = 0.0
					_status(e, "ogluszenie", 1.0, float(u.get("czas", 3.0)) * (0.5 if e.boss else 1.0))
			if float(u.get("wzmocnienie", 0.0)) > 0.0:
				for o in heroes:
					_status(o, "wzmocnienie", float(u.get("wzmocnienie", 0.0)), float(u.get("wzmocnienie_czas", 6.0)))
		"leczenie_druzyny":
			for o in heroes:
				if o.alive:
					_ulecz(o, o.max_hp * float(u.get("moc", 0.3)), h)
		"status_wszystkich":
			for e in enemies:
				if e.alive:
					_status(e, str(u.get("status", "spowolnienie")), float(u.get("wartosc", 0.5)), float(u.get("czas", 5.0)))
		"obrazenia_wszystkich":
			for e in enemies.duplicate():
				if e.alive and e.x <= float(B.get("ekran_x", 1260)):
					var kryt := rng.randf() < Wfrp.szansa_krytyka("magia", h.cechy)
					var czar := Wfrp.obrazenia("magia", float(u.get("moc", 10.0)), h.cechy, e.cechy, e.pancerz, 1.0, kryt)
					_zadaj(e, czar * (1.0 - float(e.aury.get("redukcja", 0.0))), "magia", kryt)
		"tarcza_druzyny":
			for o in heroes:
				_status(o, "tarcza", float(u.get("moc", 0.5)), float(u.get("czas", 5.0)))
				if float(u.get("wzmocnienie", 0.0)) > 0.0:
					_status(o, "wzmocnienie", float(u.get("wzmocnienie", 0.0)), float(u.get("wzmocnienie_czas", 6.0)))
		"salwa_wszystkich":
			# każdy wróg na polu dostaje strzałę albo - przy "rodzaj": "wrecz" - cios bohatera (obrażenia fizyczne, pancerz działa)
			var rodzaj := str(u.get("rodzaj", "dystans"))
			var bron := float(h.atak.get("bron", 1.0))
			for e in enemies.duplicate():
				if e.alive and e.x <= float(B.get("ekran_x", 1260)):
					var kryt := rng.randf() < Wfrp.szansa_krytyka(rodzaj, h.cechy)
					var dmg := Wfrp.obrazenia(rodzaj, bron, h.cechy, e.cechy, e.pancerz, float(u.get("mnoznik", 1.5)), kryt)
					_zadaj(e, dmg * (1.0 - float(e.aury.get("redukcja", 0.0))), rodzaj, kryt)
			if float(u.get("wzmocnienie", 0.0)) > 0.0:
				for o in heroes:
					_status(o, "wzmocnienie", float(u.get("wzmocnienie", 0.0)), float(u.get("wzmocnienie_czas", 6.0)))
	enemies = enemies.filter(func(e): return e.alive)
	_sprawdz_koniec()
	return true

# ---------------------------------------------------------------- cel planszy
func opis_celu() -> String:
	match str(board.get("cel", "pokonaj_wszystkich")):
		"zabij_bossa":
			return "Pokonaj bossa"
		"przetrwaj":
			return "Przetrwaj: %d s" % maxi(0, ceili(float(board.get("czas", 30)) - time))
		"zbierz_lup":
			return "Zbierz łup: %d/%d" % [mini(lup, int(board.get("ile", 5))), int(board.get("ile", 5))]
	if board.has("sklad"):
		return "Pokonaj drużynę przeciwnika (%d)" % _pozostalo()
	return "Pokonaj wszystkich wrogów (%d)" % _pozostalo()

func _pozostalo() -> int:
	return enemies.size() + _kolejka.size()

## Postęp celu planszy 0..1 (do paska w rogu ekranu).
func postep_celu() -> float:
	match str(board.get("cel", "pokonaj_wszystkich")):
		"zabij_bossa":
			for e in enemies:
				if e.boss:
					return 1.0 - e.hp_ulamek()
			return 1.0 if _boss_pojawil_sie else 0.0
		"przetrwaj":
			return clampf(time / maxf(float(board.get("czas", 30)), 1.0), 0.0, 1.0)
		"zbierz_lup":
			return clampf(float(lup) / maxf(float(board.get("ile", 5)), 1.0), 0.0, 1.0)
	return 1.0 - float(_pozostalo()) / maxf(float(_lacznie), 1.0)

func _sprawdz_koniec() -> void:
	if result != "":
		return
	if _zywi_bohaterowie().is_empty():
		_koniec("przegrana", "druzyna")
		return
	var limit := float(diff.get("limit_czasu", 0))
	if limit > 0.0 and time >= limit:
		_koniec("przegrana", "czas")
		return
	match str(board.get("cel", "pokonaj_wszystkich")):
		"zabij_bossa":
			if _boss_pojawil_sie and enemies.filter(func(e): return e.boss).is_empty():
				_koniec("wygrana", "boss")
		"przetrwaj":
			if time >= float(board.get("czas", 30)):
				_koniec("wygrana", "czas")
		"zbierz_lup":
			if lup >= int(board.get("ile", 5)):
				_koniec("wygrana", "lup")
		_:
			if fale_skonczone() and enemies.is_empty():
				_koniec("wygrana", "wszyscy")

func _koniec(r: String, p: String) -> void:
	result = r
	powod = p
	events.append({"typ": "koniec", "wynik": r, "powod": p})

## Po wygranej planszy: żywi odzyskują część zdrowia. Polegli nie wstają aż do końca przygody
## (leczenie i odpoczynek działają tylko na żywych).
func odpoczynek() -> void:
	var u := float(B.get("leczenie_miedzy_planszami", 0.3))
	for h in heroes:
		if not h.alive:
			continue
		h.statusy = []
		h.hp = minf(h.max_hp, maxf(h.hp, 0.0) + h.max_hp * u)
