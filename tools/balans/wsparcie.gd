extends SceneTree
## Symulacje balansu Wsparcia Taktycznego (bez grafiki): te same misje z różnym wsparciem i składem drużyny.
## Użycie: godot --headless -s tools/balans/wsparcie.gd [-- ile_ziaren]
## „Gracz” używa wsparcia 0,4 s po odnowieniu: piorun w największe skupisko, podmuch we wroga bijącego najsłabszego bohatera
## (albo w bossa), uleczenie w najbardziej rannego.

const REAKCJA := 0.4
var D: Node
var ziarna := 6

const SKLADY := {
	"bez medyka": [["borubar", 2], ["ivo", 1], ["artur", 3], ["ciern", 7]],
	"z medykiem": [["borubar", 2], ["ivo", 1], ["ciern", 7], ["shaily", 6]],
	"mała siła": [["borubar", 2], ["modraszka", 7], ["shaily", 6]],
	"dystans": [["ivo", 2], ["ciern", 7], ["modraszka", 6], ["ursa", 8]],
}
const MISJE := ["piwnice_carroburga", "trakt_do_hufduhofu", "odbicie_hufduhofu"]
const WSPARCIA := ["brak", "piorun", "podmuch", "uleczenie"]

func _initialize() -> void:
	await process_frame
	D = root.get_node("Data")
	var arg := OS.get_cmdline_user_args()
	if not arg.is_empty():
		ziarna = int(arg[0])
	print("Najniższy poziom drużyny, od którego wygrywa większość prób misji (mniej = wsparcie pomogło bardziej); w nawiasie zdrowie na koniec misji na poziomie progu bez wsparcia")
	for m in MISJE:
		for s in SKLADY:
			var progi := {}
			for w in WSPARCIA:
				progi[w] = _prog(m, SKLADY[s], w)
			var linia := "  %-20s %-12s" % [m, s]
			for w in WSPARCIA:
				linia += "  %s %s (%.0f%%)" % [w, str(progi[w]) if progi[w] <= 20 else ">20", 100.0 * _misja(m, mini(progi["brak"], 20), SKLADY[s], w)[1]]
			print(linia)
	_sam_gracz()
	_boss_i_podmuch()
	quit()

func _prog(m: String, sklad: Array, w: String) -> int:
	var lo := 1
	var hi := 21
	while lo < hi:
		var sr := (lo + hi) / 2
		if _misja(m, sr, sklad, w)[0] * 2 > ziarna:
			hi = sr
		else:
			lo = sr + 1
	return lo

func _druzyna(sklad: Array, poz: int) -> Array:
	return sklad.map(func(x): return load("res://scripts/core/progression.gd").bohater(x[0], poz, "", D.hero(x[0])["ekwipunek"], x[1]))

## [ile wygranych misji, średnie zdrowie drużyny na koniec]
func _misja(adv_id: String, poz: int, sklad: Array, w: String) -> Array:
	var adv: Dictionary = D.adventure(adv_id)
	var ile: int = adv["plansze"].size()
	var wygrane := 0
	var hp := 0.0
	for z in ziarna:
		var hs := _druzyna(sklad, poz)
		var cd := 0.0
		for i in ile:
			var c = load("res://scripts/core/combat.gd").new()
			c.setup(hs, adv, i, D.difficulty("normal"), 100 * z + i, 0.0, w)
			c.wsparcie_cd = cd
			var gotowe := 0.0
			while c.result == "" and c.time < 400.0:
				c.step(0.1)
				c.events.clear()
				gotowe = gotowe + 0.1 if c.wsparcie_gotowe() else 0.0
				if gotowe >= REAKCJA:
					_uzyj(c, w)
				for h in hs:
					c.uzyj_ult(h)
			cd = c.wsparcie_cd
			if c.result != "wygrana":
				break
			if i == ile - 1:
				wygrane += 1
			else:
				c.odpoczynek()
		for h in hs:
			hp += h.hp_ulamek() / hs.size()
	return [wygrane, hp / ziarna]

func _uzyj(c, w: String) -> void:
	var ekran: Array = c.enemies.filter(func(e): return e.alive and e.x < 1240.0)
	match w:
		"piorun":
			var best = null
			var bn := 0
			for e in ekran:
				var n: int = ekran.filter(func(o): return Vector2(o.x - e.x, o.y - e.y).length() < 70.0).size()
				if n > bn:
					bn = n
					best = e
			if best != null:
				c.uzyj_wsparcia(best.x, best.y - 30.0)
		"podmuch":
			var best = null
			for e in ekran:
				if not e.w_kontakcie or e.cel == null or e.x > 900.0:
					continue
				if best == null or (e.boss and not best.boss) or (e.boss == best.boss and e.cel.hp_ulamek() < best.cel.hp_ulamek()):
					best = e
			if best != null:
				c.uzyj_wsparcia(best.x, best.y - 30.0, best)
		"uleczenie":
			var best = null
			for h in c.heroes:
				if h.alive and h.hp_ulamek() < 0.93 and (best == null or h.hp_ulamek() < best.hp_ulamek()):
					best = h
			if best != null:
				c.uzyj_wsparcia(best.x, best.y - 30.0, best)

## Czy samo klikanie wygrywa? Drużyna stoi i nie bije (obrażenia ×0), gracz używa wsparcia w każdej możliwej chwili.
func _sam_gracz() -> void:
	print("\nDrużyna nie walczy, gracz klika bez przerwy (piwnice, plansza 1 i boss):")
	for w in ["piorun", "podmuch", "uleczenie"]:
		for i in [0, 4]:
			var hs := _druzyna([["borubar", 2]], 3)
			hs[0].skala_obrazen = 0.0
			var c = load("res://scripts/core/combat.gd").new()
			c.setup(hs, D.adventure("piwnice_carroburga"), i, D.difficulty("normal"), 5, 0.0, w)
			while c.result == "" and c.time < 600.0:
				c.step(0.1)
				c.events.clear()
				_uzyj(c, w)
			print("  %-10s plansza %d: %s po %.0f s" % [w, i + 1, c.result if c.result != "" else "bez rozstrzygnięcia", c.time])

## Ile czasu boss spędza przy bohaterze, gdy gracz odpycha go bez przerwy.
func _boss_i_podmuch() -> void:
	print("\nBoss odpychany przy każdej okazji - jaka część czasu przy bohaterze (bez podmuchu / z podmuchem):")
	for m in MISJE:
		var o: Array = []
		for w in ["brak", "podmuch"]:
			var hs := _druzyna([["borubar", 2]], 20)
			hs[0].max_hp = 100000.0
			hs[0].hp = 100000.0
			hs[0].skala_obrazen = 0.0
			var c = load("res://scripts/core/combat.gd").new()
			var adv: Dictionary = D.adventure(m)
			c.setup(hs, adv, 4, D.difficulty("normal"), 5, 0.0, w)
			var przy := 0
			var razem := 0
			while c.time < 90.0:
				c.step(0.1)
				c.events.clear()
				var b: Array = c.enemies.filter(func(e): return e.boss)
				if b.is_empty():
					continue
				if c.time > 25.0:
					razem += 1
					przy += 1 if b[0].w_kontakcie else 0
				if w == "podmuch" and b[0].w_kontakcie:
					c.uzyj_wsparcia(b[0].x, b[0].y, b[0])
			o.append(100.0 * przy / maxi(razem, 1))
		print("  %-22s %.0f%% / %.0f%%" % [m, o[0], o[1]])
