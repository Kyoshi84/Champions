class_name PodsumowanieAreny
extends RefCounted
## Ekran wyników pojedynku na arenie. Liczby pochodzą z Combat.statystyki, więc zgadzają się z przebiegiem walki.

## Wiersze [etykieta, wartość, kolor] - osobno od wyglądu, żeby dało się je sprawdzić w testach.
static func wiersze(sim: Combat, wsparcie: Dictionary) -> Array:
	var s := sim.statystyki
	var hp := 0.0
	var maks := 0.0
	for h in sim.heroes:
		hp += maxf(h.hp, 0.0)
		maks += h.max_hp
	var out: Array = [
		["Czas walki", "%s s" % KW._liczba(snappedf(sim.time, 0.1)), Gk.TEKST],
		["Pozostałe zdrowie bohaterów", "%d z %d  (%d%%)" % [ceili(hp), roundi(maks), roundi(100.0 * hp / maxf(maks, 1.0))], Gk.TEKST],
		["Polegli bohaterowie", "%d z %d" % [s["polegli"][0], sim.heroes.size()], Gk.SZKARLAT_J if s["polegli"][0] > 0 else Gk.ZIELEN],
		["Pokonani przeciwnicy", "%d z %d" % [s["polegli"][1], sim._lacznie], Gk.TEKST],
		["Zadane obrażenia", str(roundi(s["zadane"][0])), Gk.TEKST],
		["Otrzymane obrażenia", str(roundi(s["zadane"][1])), Gk.TEKST],
		["Przywrócone zdrowie", str(roundi(s["leczenie"][0])) + ("  (przeciwnikom: %d)" % roundi(s["leczenie"][1]) if s["leczenie"][1] >= 1.0 else ""), Gk.TEKST],
		["Wasz dowódca", los(s, 0), Gk.TEKST],
		["Dowódca przeciwników", los(s, 1), Gk.TEKST]]
	var uzycia := int(s["wsparcie_uzycia"])
	var ws := "%s: nieużyte" % str(wsparcie.get("nazwa", "—"))
	if uzycia > 0:
		ws = "%s: użyte %d×" % [str(wsparcie.get("nazwa", "")), uzycia]
		var skutek := roundi(s["wsparcie_skutek"])
		if skutek > 0:
			ws += ", " + ("przywrócone zdrowie %d" % skutek if float(wsparcie.get("leczenie_proc", 0)) > 0.0 else "obrażenia %d" % skutek)
	out.append(["Wsparcie taktyczne", ws, Gk.TEKST])
	return out

static func los(s: Dictionary, team: int) -> String:
	if str(s["dowodca"][team]) == "":
		return "brak"
	var t := float(s["dowodca_padl"][team])
	return "%s: %s" % [s["dowodca"][team], "przeżył" if t < 0.0 else "padł w %d. sekundzie" % ceili(t)]

## przyciski: [[id, napis, Callable, główny]]
static func nowy(wygrana: bool, druzyna: String, dopisek: String, lista: Array, przyciski: Array) -> Control:
	var root := UiKit.dim_root(0.6)
	root.name = "podsumowanie_areny"
	root.theme = Gk.theme()
	var c := CenterContainer.new()
	UiKit.full_rect(c)
	root.add_child(c)
	var r := Gk.rama(22.0, 0.97)
	r.custom_minimum_size = Vector2(760, 0)
	c.add_child(r)
	var v := Gk.vb(8)
	r.add_child(v)
	for x in [["Zwycięstwo!" if wygrana else "Porażka", 44, Gk.ZLOTO_J if wygrana else Gk.SZKARLAT_J],
			[("Pokonani: " if wygrana else "Górą byli: ") + druzyna, 24, Gk.TEKST]]:
		var l := Gk.tytul(x[0], x[1], x[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	if dopisek != "":
		var d := Gk.tekst(dopisek, 16, Gk.PRZYG)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(d)
	v.add_child(HSeparator.new())
	for w in lista:
		var h := Gk.hb(12)
		var e := Gk.tekst(w[0], 18, Gk.PRZYG)
		h.add_child(e)
		h.add_child(Gk.gruby(w[1], 18, w[2]))
		v.add_child(h)
	v.add_child(HSeparator.new())
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	for p in przyciski:
		var b := Gk.przycisk(p[1], p[2], p[3], 0.0, 48.0)
		b.name = p[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(b)
	v.add_child(g)
	return root
