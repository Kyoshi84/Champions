extends SceneTree
## Symulacje balansu Areny (bez grafiki): referencyjna drużyna dziesięciu bohaterów kontra drużyny z data/arena.json.
## Prawdziwy silnik (Combat, Rozkazy z danych), ekwipunek startowy, bez specjalizacji, Ultimate same jak w grze.
## Użycie: godot --headless -s tools/balans/arena.gd -- macierz|wsparcia|szyk|progi|kapitan|siatka|proba [ile_ziaren] [id drużyny]
## proba = szybki przegląd na poziomie 1; po id można podać nadpisane premie Rozkazu: obrazenia,szybkosc,redukcja,ruch.
## siatka = szukanie skali jednostek: dla każdej pary (HP, obrażenia) wygrane z Rozkazem i bez niego.
## „Gracz” używa wsparcia 0,4 s po odnowieniu, tą samą logiką co tools/balans/dowodca.gd.

const Gracz := preload("res://tools/balans/wsparcie.gd")
const SZYK := {"thomas": 0, "artur": 1, "ivo": 2, "mortimer": 3, "slavko": 4, "ignacy": 5, "modraszka": 6, "ursa": 7, "ciern": 8, "pia": 9}
const ZLY_SZYK := {"modraszka": 1, "ursa": 2, "ciern": 3, "ignacy": 0, "pia": 4, "thomas": 5, "artur": 6, "ivo": 7, "mortimer": 8, "slavko": 9}
const POZIOMY := [1, 2, 3, 5, 8, 10]
const IMIE := {"ivo": "Ivo", "mortimer": "Mortimer", "ciern": "Cierń", "": "brak"}
const LIMIT := 400.0
var D: Node
var ziarna := 100
var nadpisz: Array = []
var skala: Array = []             # [HP, obrażenia] - tylko w trybie siatka

func _initialize() -> void:
	await process_frame
	D = root.get_node("Data")
	var arg := OS.get_cmdline_user_args()
	var tryb := str(arg[0]) if not arg.is_empty() else "proba"
	if arg.size() > 1:
		ziarna = int(arg[1])
	var ids: Array = D.arena_lista().filter(func(p): return not bool(p.get("wkrotce", false))).map(func(p): return str(p["id"]))
	if arg.size() > 2:
		ids = [str(arg[2])]
	if arg.size() > 3:
		nadpisz = Array(str(arg[3]).split(",")).map(func(x): return float(x))
	print("druzyna;poziom;dowodca_gracza;rozkaz_wroga;wsparcie;szyk;win%;czas;hp_gracza%;hp_po_wygranej%;hp_wroga%;padli_nasi;padli_wrogowie;dowodca_gracza_zyl;dowodca_wroga_zyl;dowodca_gracza_padl%;dowodca_wroga_padl%;remisy")
	for id in ids:
		match tryb:
			"macierz":
				for poz in POZIOMY:
					for d in ["ivo", "mortimer", "ciern", ""]:
						_wiersz(id, poz, d, true, "brak")
					_wiersz(id, poz, "ivo", false, "brak")
			"wsparcia":
				for poz in [1, 3, 5]:
					for w in ["piorun", "podmuch", "uleczenie"]:
						_wiersz(id, poz, "ivo", true, w)
			"szyk":
				for w in ["brak", "piorun"]:
					_wiersz(id, 1, "ivo", true, w)
					_wiersz(id, 1, "ivo", true, w, ZLY_SZYK, "zły")
			"kapitan":           # Kapitan pada w 8. sekundzie: ile kosztuje jego utrata
				_wiersz(id, 1, "ivo", true, "brak")
				_wiersz(id, 1, "ivo", true, "brak", SZYK, "Ivo pada", "ivo")
			"progi":
				for poz in range(1, 21):
					var s := _wiersz(id, poz, "ivo", true, "brak")
					if s["win"] >= 0.9:
						break
			"siatka":
				for hp in Array(str(arg[4]).split(",")):
					for ob in Array(str(arg[5]).split(",")):
						skala = [float(hp), float(ob)]
						print("--- HP x%s, obrażenia x%s" % [hp, ob])
						_wiersz(id, 1, "ivo", true, "brak")
						_wiersz(id, 1, "ivo", false, "brak")
						_wiersz(id, 1, "ivo", true, "piorun")
						_wiersz(id, 1, "ivo", true, "podmuch")
						_wiersz(id, 1, "ivo", true, "uleczenie")
						_wiersz(id, 5, "ivo", true, "brak")
			_:
				for w in ["brak", "piorun"]:
					_wiersz(id, 1, "ivo", true, w)
				_wiersz(id, 1, "ivo", false, "brak")
	quit()

func _wiersz(id: String, poz: int, dowodca: String, rozkaz_wroga: bool, w: String, szyk: Dictionary = SZYK, nazwa_szyku: String = "dobry", ginie: String = "") -> Dictionary:
	var s := seria(id, poz, dowodca, rozkaz_wroga, w, szyk, ginie)
	print("%s;%d;%s;%s;%s;%s;%.0f;%.0f;%.1f;%.1f;%.1f;%.1f;%.1f;%.0f;%.0f;%.0f;%.0f;%d" % [id, poz, IMIE[dowodca], "tak" if rozkaz_wroga else "nie", w, nazwa_szyku,
		s["win"] * 100, s["czas"], s["hp"] * 100, s["hp_win"] * 100, s["hp_w"] * 100, s["padli"], s["padli_w"], s["zyl"], s["zyl_w"], s["padl"] * 100, s["padl_w"] * 100, s["remisy"]])
	return s

func seria(id: String, poz: int, dowodca: String, rozkaz_wroga: bool, w: String, szyk: Dictionary, ginie: String) -> Dictionary:
	var G = root.get_node("Game")
	var P = load("res://scripts/core/progression.gd")
	var R = load("res://scripts/core/rozkaz.gd")
	var adv: Dictionary = G.arena_przygoda(id)
	if not skala.is_empty():
		adv["skala_hp"] = skala[0]
		adv["skala_obrazen"] = skala[1]
	var s := {"win": 0.0, "czas": 0.0, "hp": 0.0, "hp_win": 0.0, "hp_w": 0.0, "padli": 0.0, "padli_w": 0.0, "zyl": 0.0, "zyl_w": 0.0, "padl": 0.0, "padl_w": 0.0, "remisy": 0.0}
	for z in ziarna:
		var hs: Array = szyk.keys().map(func(x): return P.bohater(x, poz, "", D.hero(x)["ekwipunek"], szyk[x]))
		hs.sort_custom(func(a, b): return a.slot < b.slot)
		for u in hs:
			if u.id == dowodca:
				u.rozkaz = R.aktywny(dowodca, poz)
		var c = load("res://scripts/core/combat.gd").new()
		c.setup(hs, adv, 0, D.difficulty("normal"), 1000 + z, 0.0, w)
		var max_w := 0.0
		for e in c.enemies:
			max_w += e.max_hp
			if not e.rozkaz.is_empty():
				if not rozkaz_wroga:
					e.rozkaz = {}
				elif not nadpisz.is_empty():
					e.rozkaz = e.rozkaz.duplicate(true)
					e.rozkaz["premie"][0]["efekty"] = {"obrazenia": nadpisz[0], "szybkosc": nadpisz[1], "redukcja": nadpisz[2], "ruch": nadpisz[3]}
		var kto_w := str(adv["plansze"][0]["dowodca"])
		var wrogowie: Array = c.enemies.duplicate()
		var padl_w := -1.0
		var gotowe := 0.0
		while c.result == "" and c.time < LIMIT:
			c.step(0.1)
			c.events.clear()
			if ginie != "" and c.time >= 8.0:
				for h in hs:
					if h.id == ginie and h.alive:
						c._zadaj(h, 99999.0, "test")
			if padl_w < 0.0 and wrogowie.any(func(e): return e.id == kto_w and not e.alive):
				padl_w = c.time
			gotowe = gotowe + 0.1 if c.wsparcie_gotowe() else 0.0
			if gotowe >= Gracz.REAKCJA:
				_uzyj(c, w)
		var hp := 0.0
		var mhp := 0.0
		for h in hs:
			hp += h.hp
			mhp += h.max_hp
			s["padli"] += 0.0 if h.alive else 1.0
		var hp_w := 0.0
		for e in c.enemies:
			hp_w += e.hp
		s["win"] += 1.0 if c.result == "wygrana" else 0.0
		s["remisy"] += 1.0 if c.result == "" else 0.0
		s["hp_win"] += hp / mhp if c.result == "wygrana" else 0.0
		s["hp"] += hp / mhp
		s["hp_w"] += hp_w / max_w
		s["padli_w"] += c.statystyki["polegli"][1]
		s["czas"] += c.time
		var padl: float = c.statystyki["dowodca_padl"][0]
		s["zyl"] += padl if padl >= 0.0 else c.time
		s["zyl_w"] += padl_w if padl_w >= 0.0 else c.time
		s["padl"] += 1.0 if padl >= 0.0 else 0.0
		s["padl_w"] += 1.0 if padl_w >= 0.0 else 0.0
	var wygrane: float = s["win"]
	for k in s:
		if k != "remisy" and k != "hp_win":
			s[k] /= ziarna
	s["hp_win"] = s["hp_win"] / maxf(wygrane, 1.0)
	return s

func _uzyj(c, w: String) -> void:
	var zywi: Array = c.enemies.filter(func(e): return e.alive)
	var best = null
	match w:
		"piorun":
			var bn := 0
			for e in zywi:
				var n: int = zywi.filter(func(o): return Vector2(o.x - e.x, o.y - e.y).length() < 70.0).size()
				if n > bn:
					bn = n
					best = e
			if best != null:
				c.uzyj_wsparcia(best.x, best.y - 30.0)
		"podmuch":
			for e in zywi:
				if not e.w_kontakcie or e.cel == null or not e.zachowanie in ["wrecz", "skok"]:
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
