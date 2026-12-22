class_name KMisje
extends RefCounted
## 7. Lista misji i kampanii: status każdej misji (ukończona / dostępna / zablokowana) i postęp trudności.

static func status(adv_id: String) -> String:
	if Game.ukonczona(adv_id):
		return "ukonczona"
	return "dostepna" if Game.dostepna(adv_id, "normal") else "zablokowana"

static func odznaka_statusu(adv_id: String) -> Control:
	match status(adv_id):
		"ukonczona": return Gk.odznaka("Ukończona", Gk.ZIELEN)
		"dostepna": return Gk.odznaka("Dostępna", Gk.ZLOTO_J, Color(0.3, 0.06, 0.05, 0.8))
	return Gk.odznaka("Zablokowana", Gk.PRZYG)

static func wymaganie(adv_id: String) -> String:
	var wym := str(Data.adventure(adv_id).get("wymaga", ""))
	return "" if wym == "" else "Wymaga ukończenia: %s" % str(Data.adventure(wym).get("nazwa", wym))

static func buduj(k: BarracksScene, c: Control, _p: Dictionary) -> void:
	# pełny ekran: kampanie zajmują całą wysokość, a pod nimi zostaje miejsce na przyszłe kampanie (bez fikcyjnych misji)
	var v: VBoxContainer = k.pelny(Gk.vb(12), c)
	for kamp in Data.campaigns():
		var lista: Array = kamp.get("przygody", [])
		var ukonczone := 0
		for id in lista:
			if Game.ukonczona(id):
				ukonczone += 1
		var r := Gk.rama(14.0)
		r.name = "kampania"
		r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		r.size_flags_stretch_ratio = 4.0
		var rv := Gk.vb(10)
		r.add_child(rv)
		var g := Gk.hb(12)
		var t := Gk.tytul(str(kamp.get("nazwa", "")), 30)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(t)
		g.add_child(Gk.gruby("Misje: %d z %d" % [ukonczone, lista.size()], 18, Gk.ZLOTO))
		var pp := Gk.pasek_postepu(float(ukonczone) / maxf(lista.size(), 1.0), Gk.ZIELEN, 12.0)
		pp.custom_minimum_size = Vector2(200, 12)
		pp.size_flags_horizontal = Control.SIZE_SHRINK_END
		pp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.add_child(pp)
		rv.add_child(g)
		rv.add_child(Gk.tekst(str(kamp.get("opis", "")), 17, Gk.TEKST))
		var rzad := Gk.hb(14)
		rzad.size_flags_vertical = Control.SIZE_EXPAND_FILL
		rv.add_child(rzad)
		var nr := 0
		for id in lista:
			nr += 1
			rzad.add_child(_karta_misji(k, str(id), nr))
		v.add_child(r)
	# miejsce na kolejne kampanie i przygody - celowo puste
	var przyszle := PanelContainer.new()
	przyszle.name = "przyszle_kampanie"
	przyszle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	przyszle.size_flags_stretch_ratio = 1.0
	przyszle.custom_minimum_size = Vector2(0, 56)
	przyszle.add_theme_stylebox_override("panel", Gk.sb(Color(0.05, 0.03, 0.03, 0.55), Color(0.32, 0.24, 0.17), 1, 10.0, 0))
	var ph := Gk.hb(14)
	ph.alignment = BoxContainer.ALIGNMENT_CENTER
	przyszle.add_child(ph)
	ph.add_child(Ikona.nowa("zwoj", 30.0, Color(0.45, 0.38, 0.3)))
	var pt := Gk.tekst("Kolejne kampanie i przygody pojawią się tutaj w następnych wersjach gry.", 17, Color(0.5, 0.44, 0.38), false)
	pt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ph.add_child(pt)
	v.add_child(przyszle)

static func _karta_misji(k: BarracksScene, id: String, nr: int) -> Control:
	var adv := Data.adventure(id)
	var st := status(id)
	var karta := Gk.karta(func(): k.idz("misja", {"id": id}), false, 12.0)
	var p: PanelContainer = karta[0]
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	karta[1].name = "misja_" + id
	var zamknieta := st == "zablokowana"
	var v := Gk.vb(6)
	v.add_child(_ilustracja(str(adv.get("poziom_grafiki", "")), zamknieta))
	var g := Gk.hb(8)
	g.add_child(Gk.gruby("Misja %d" % nr, 15, Gk.PRZYG))
	g.add_child(Gk.rozpor())
	if zamknieta:
		g.add_child(Ikona.nowa("klodka", 20.0, Gk.PRZYG))
	g.add_child(odznaka_statusu(id))
	v.add_child(g)
	var n := Gk.tytul(str(adv.get("nazwa", id)), 26, Gk.PRZYG if zamknieta else Gk.ZLOTO_J)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(n)
	# postęp trudności: trzy znaczniki
	var tr := Gk.hb(6)
	for t in Data.adventures.get("kolejnosc_trudnosci", ["normal"]):
		var zrobione := Game.ukonczona(id, t)
		var o := Gk.odznaka(KW.nazwa_trudnosci(t), Gk.ZIELEN if zrobione else (Gk.ZLOTO if Game.dostepna(id, t) else Color(0.4, 0.36, 0.32)))
		tr.add_child(o)
	v.add_child(tr)
	v.add_child(Gk.tekst(str(adv.get("opis", "")), 16, Gk.TEKST if not zamknieta else Gk.PRZYG))
	var odstep := Control.new()
	odstep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	odstep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(odstep)
	var boss := ""
	var plansze: Array = adv.get("plansze", [])
	for b in plansze:
		for f in b.get("fale", []):
			for e in f.get("wrogowie", {}):
				if bool(Data.enemy(e).get("boss", false)):
					boss = str(Data.enemy(e).get("nazwa", e))
	v.add_child(Gk.tekst("Plansze: %d   ·   Boss: %s" % [plansze.size(), boss], 15, Gk.SZKARLAT_J))
	if zamknieta:
		v.add_child(Gk.tekst(wymaganie(id), 15, Gk.SZKARLAT_J))
	else:
		v.add_child(Gk.waluta("korona", "Nagroda: %d koron" % int(adv.get("nagroda_korony", 0)), Gk.ZLOTO, 16))
	var r := Game.rekord(id)
	var rek := Gk.tekst("Rekord Hardcore: %.1f s" % float(r.get("czas", 0.0)) if not r.is_empty() else "Rekord Hardcore: —", 14,
		Gk.ZLOTO_J if not r.is_empty() else Color(0.5, 0.44, 0.38), false)
	rek.name = "rekord_" + id
	v.add_child(rek)
	Gk.do_karty(karta, v)
	return p

## Ilustracja misji z warstw jej poziomu (niebo, dalszy plan, zabudowa, droga) - bez osobnych grafik.
static func _ilustracja(poziom: String, zamknieta: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 128)
	c.clip_contents = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art: Dictionary = Data.art.get("poziomy", {}).get(poziom, {})
	var warstwy: Array = []
	for l in art.get("tyl", []):
		var t := Gk.tekstura(str(art.get("folder", "")) + "/" + str(l.get("plik", "")))
		if t != null:
			warstwy.append(t)
	c.draw.connect(func():
		var r := Rect2(Vector2.ZERO, c.size)
		c.draw_rect(r, Color(0.08, 0.05, 0.05))
		# okno 1280×360 ze środka sceny (budynki, las albo mury i początek drogi), dopasowane szerokością karty
		var sk := r.size.x / 1280.0
		var wys_okna := r.size.y / sk
		var y0 := clampf(330.0 - wys_okna * 0.62, 0.0, 720.0 - wys_okna)
		for t in warstwy:
			var tex: Texture2D = t
			var w := minf(1280.0, float(tex.get_width()))
			c.draw_texture_rect_region(tex, Rect2(0, 0, w * sk, r.size.y), Rect2(0, y0, w, wys_okna))
		c.draw_rect(Rect2(0, r.size.y - 18, r.size.x, 18), Color(0, 0, 0, 0.35))
		if zamknieta:          # zablokowana: przygaszona, ale nadal czytelna
			c.draw_rect(r, Color(0.07, 0.05, 0.05, 0.55))
		c.draw_rect(r, Gk.ZLOTO_C, false, 1.0))
	return c
