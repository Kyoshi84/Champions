extends SceneTree
## Symulacje balansu dowódców (bez grafiki): te same misje i składy z różnym dowódcą. Rozkaz idzie przez prawdziwy silnik
## (CUnit.rozkaz -> Formation.przelicz_aury), poziom całej drużyny = poziom dowódcy, tylko ekwipunek startowy, bez specjalizacji.
## Użycie: godot --headless -s tools/balans/dowodca.gd -- macierz|progi|smierc|wsparcia|ochrona [ile_ziaren] [skład]
## ochrona = próba innych wartości redukcji Mortimera (tylko w symulacji, danych gry nie zmienia).

const Gracz := preload("res://tools/balans/wsparcie.gd")
const SKLADY := {
	"Gwardia": [["borubar", 2], ["ivo", 1], ["mortimer", 3], ["pia", 0], ["thomas", 4]],
	"Cech": [["artur", 2], ["borubar", 1], ["ciern", 7], ["modraszka", 6], ["shaily", 8]],
	"Cech i Ivo": [["artur", 2], ["ivo", 1], ["ciern", 7], ["modraszka", 6], ["shaily", 8]],
	"mieszana": [["borubar", 2], ["ivo", 1], ["mortimer", 3], ["ciern", 7], ["ursa", 6], ["shaily", 8]],
}
const DOWODCY := {"Gwardia": ["", "ivo", "mortimer"], "Cech": ["", "ciern"], "Cech i Ivo": ["", "ivo", "ciern"], "mieszana": ["", "ivo", "mortimer", "ciern"]}
const MISJE := ["piwnice_carroburga", "trakt_do_hufduhofu", "odbicie_hufduhofu"]
const KROTKO := {"piwnice_carroburga": "Piwnice", "trakt_do_hufduhofu": "Trakt", "odbicie_hufduhofu": "Odbicie", "": "brak"}
const TRUDNOSCI := ["normal", "hard", "hardcore"]
var D: Node
var ziarna := 8

func _initialize() -> void:
	await process_frame
	D = root.get_node("Data")
	var arg := OS.get_cmdline_user_args()
	var tryb := str(arg[0]) if not arg.is_empty() else "macierz"
	if arg.size() > 1:
		ziarna = int(arg[1])
	match tryb:
		"macierz": _macierz(str(arg[2]) if arg.size() > 2 else "")
		"progi": _progi()
		"smierc": _smierc()
		"wsparcia": _wsparcia()
		"ochrona": _ochrona()
	quit()

func _druzyna(sklad: Array, poz: int, dowodca: String) -> Array:
	var P = load("res://scripts/core/progression.gd")
	var R = load("res://scripts/core/rozkaz.gd")
	var out: Array = sklad.map(func(x): return P.bohater(x[0], poz, "", D.hero(x[0])["ekwipunek"], x[1]))
	for u in out:
		if u.id == dowodca:
			u.rozkaz = R.aktywny(dowodca, poz)
	return out

## Średnie z prób: win, czas, hp, padli, zadane, otrzymane, korony. ginie = kto pada na początku planszy 3 (test śmierci dowódcy).
func misja(adv_id: String, trud: String, poz: int, sklad: Array, dowodca: String, w: String = "piorun", ginie: String = "") -> Dictionary:
	var adv: Dictionary = D.adventure(adv_id)
	var dif: Dictionary = D.difficulty(trud)
	var ile: int = adv["plansze"].size()
	var s := {"win": 0.0, "czas": 0.0, "hp": 0.0, "padli": 0.0, "zadane": 0.0, "otrzymane": 0.0, "korony": 0.0}
	for z in ziarna:
		var hs := _druzyna(sklad, poz, dowodca)
		var cd := 0.0
		for i in ile:
			var c = load("res://scripts/core/combat.gd").new()
			c.setup(hs, adv, i, dif, 100 * z + i, 0.0, w)
			c.wsparcie_cd = cd
			if ginie != "" and i == 2:
				for h in hs:
					if h.id == ginie and h.alive:
						c._zadaj(h, 99999.0, "test")
			var nasi := {}
			for h in hs:
				nasi[h.uid] = true
			var gotowe := 0.0
			while c.result == "" and c.time < 400.0:
				c.step(0.1)
				for e in c.events:
					if e["typ"] == "obrazenia" and e["rodzaj"] != "test":
						s["otrzymane" if nasi.has(e["uid"]) else "zadane"] += float(e["ile"])
				c.events.clear()
				gotowe = gotowe + 0.1 if c.wsparcie_gotowe() else 0.0
				if gotowe >= Gracz.REAKCJA:
					_uzyj(c, w)
				for h in hs:
					c.uzyj_ult(h)
			cd = c.wsparcie_cd
			s["czas"] += c.time
			s["korony"] += c.zloto
			if c.result != "wygrana":
				break
			if i == ile - 1:
				s["win"] += 1.0
				s["korony"] += roundf(float(adv.get("nagroda_korony", 0)) * float(dif.get("zloto", 1.0)) * (1.0 + c.premia_koron()))
			else:
				c.odpoczynek()
		for h in hs:
			s["hp"] += h.hp_ulamek() / hs.size()
			s["padli"] += 0.0 if h.alive else 1.0
	for k in s:
		s[k] /= ziarna
	return s

## Ta sama logika „gracza”, co w tools/balans/wsparcie.gd.
func _uzyj(c, w: String) -> void:
	var ekran: Array = c.enemies.filter(func(e): return e.alive and e.x < 1240.0)
	var best = null
	match w:
		"piorun":
			var bn := 0
			for e in ekran:
				var n: int = ekran.filter(func(o): return Vector2(o.x - e.x, o.y - e.y).length() < 70.0).size()
				if n > bn:
					bn = n
					best = e
			if best != null:
				c.uzyj_wsparcia(best.x, best.y - 30.0)
		"podmuch":
			for e in ekran:
				if not e.w_kontakcie or e.cel == null or e.x > 900.0:
					continue
				if best == null or (e.boss and not best.boss) or (e.boss == best.boss and e.cel.hp_ulamek() < best.cel.hp_ulamek()):
					best = e
			if best != null:
				c.uzyj_wsparcia(best.x, best.y - 30.0, best)
		"uleczenie":
			for h in c.heroes:
				if h.alive and h.hp_ulamek() < 0.93 and (best == null or h.hp_ulamek() < best.hp_ulamek()):
					best = h
			if best != null:
				c.uzyj_wsparcia(best.x, best.y - 30.0, best)

func _w(s: Dictionary) -> String:
	return "%.0f;%.0f;%.0f;%.2f;%.0f;%.0f;%.0f" % [s["win"] * 100, s["czas"], s["hp"] * 100, s["padli"], s["zadane"], s["otrzymane"], s["korony"]]

func _macierz(tylko: String) -> void:
	print("sklad;dowodca;poziom;trudnosc;misja;win%;czas;hp%;padli;zadane;otrzymane;korony")
	for sk in SKLADY:
		if tylko != "" and sk != tylko:
			continue
		for d in DOWODCY[sk]:
			for poz in [1, 8, 15]:
				for t in TRUDNOSCI:
					for m in MISJE:
						print("%s;%s;%d;%s;%s;%s" % [sk, d if d != "" else "brak", poz, t, KROTKO[m], _w(misja(m, t, poz, SKLADY[sk], d))])

## Najniższy poziom drużyny, od którego wygrywa większość prób.
func _progi() -> void:
	print("sklad;misja;trudnosc;dowodca:prog")
	for sk in SKLADY:
		for t in TRUDNOSCI:
			for m in MISJE:
				var l := "%s;%s;%s" % [sk, KROTKO[m], t]
				for d in DOWODCY[sk]:
					var lo := 1
					var hi := 21
					while lo < hi:
						var sr := (lo + hi) / 2
						if misja(m, t, sr, SKLADY[sk], d)["win"] > 0.5:
							hi = sr
						else:
							lo = sr + 1
					l += ";%s:%s" % [d if d != "" else "brak", str(lo) if lo <= 20 else ">20"]
				print(l)

## Dowódca pada na początku planszy 3: porównanie z tym samym bohaterem bez dowodzenia i z jego przeżyciem.
func _smierc() -> void:
	print("sklad;misja;trudnosc;poziom;wariant;win%;czas;hp%;padli;zadane;otrzymane;korony")
	for x in [["Gwardia", "ivo"], ["Gwardia", "mortimer"], ["Cech", "ciern"]]:
		for y in [["piwnice_carroburga", "normal", 8], ["trakt_do_hufduhofu", "normal", 10], ["odbicie_hufduhofu", "normal", 15]]:
			for v in [["dowodzi i żyje", x[1], ""], ["dowódca pada", x[1], x[1]], ["pada, nikt nie dowodził", "", x[1]]]:
				print("%s+%s;%s;%s;%d;%s;%s" % [x[0], x[1], KROTKO[y[0]], y[1], y[2], v[0], _w(misja(y[0], y[1], y[2], SKLADY[x[0]], v[1], "piorun", v[2]))])

func _wsparcia() -> void:
	print("sklad;misja;poziom;wsparcie;dowodca;win%;czas;hp%;padli;zadane;otrzymane;korony")
	for sk in SKLADY:
		for y in [["trakt_do_hufduhofu", 8], ["odbicie_hufduhofu", 15]]:
			for w in ["piorun", "podmuch", "uleczenie"]:
				for d in DOWODCY[sk]:
					print("%s;%s;%d;%s;%s;%s" % [sk, KROTKO[y[0]], y[1], w, d if d != "" else "brak", _w(misja(y[0], "normal", y[1], SKLADY[sk], d, w))])

## Ile obrażeń dostaje Gwardia pod Ivo, pod Mortimerem i pod Mortimerem z większą redukcją (I / II / III).
func _ochrona() -> void:
	print("wariant;poziom;misja;trudnosc;win%;czas;hp%;padli;zadane;otrzymane;korony")
	var st: Array = D.rozkazy["rozkazy"]["trzymac_szereg"]["stopnie"]
	var dzis: Array = st.map(func(x): return x["premie"][0]["efekty"]["redukcja"])
	for v in [["brak", "", dzis], ["ivo", "ivo", dzis], ["mortimer dziś", "mortimer", dzis], ["mortimer 13/18/24", "mortimer", [0.13, 0.18, 0.24]], ["mortimer 15/21/28", "mortimer", [0.15, 0.21, 0.28]]]:
		for i in 3:
			st[i]["premie"][0]["efekty"]["redukcja"] = v[2][i]
		for y in [["piwnice_carroburga", "hard", 5], ["trakt_do_hufduhofu", "normal", 7], ["trakt_do_hufduhofu", "hard", 12], ["odbicie_hufduhofu", "normal", 14], ["odbicie_hufduhofu", "normal", 16], ["piwnice_carroburga", "hardcore", 15]]:
			print("%s;%d;%s;%s;%s" % [v[0], y[2], KROTKO[y[0]], y[1], _w(misja(y[0], y[1], y[2], SKLADY["Gwardia"], v[1]))])
