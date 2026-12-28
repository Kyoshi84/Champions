class_name KDowodca
extends RefCounted
## Dowódca drużyny: sekcja na ekranie przygotowania misji i ekran wyboru (Bez dowódcy + trzej uprawnieni: Ivo, Mortimer, Cierń).
## Zasady i dane: Rozkaz (data/rozkazy.json), wybór i jego sprawdzanie: Game (dowodca, dowodca_powod, wybierz_dowodce, sprawdz_dowodce).

## Bohaterowie z szyku, którzy naprawdę wyruszą (polegli zostają w lazarecie).
static func druzyna(kl: String = "formacja") -> Array:
	if kl == "arena":
		return Game.w_formacji(kl)
	return Game.w_formacji().filter(func(id): return Game.ma(str(id)) and not Game.polegly(str(id)))

static func funkcja(id: String) -> String:
	return str(Data.hero(id).get("funkcja", ""))

## "Szkarłatna Gwardia - Kapitan" dla kart i list; pusty tekst, gdy bohater nie ma oddziału.
static func przynaleznosc(id: String) -> String:
	var o := Rozkaz.oddzial(Rozkaz.oddzial_bohatera(id))
	return "" if o.is_empty() else "%s  ·  %s" % [funkcja(id), str(o.get("nazwa", ""))]

## Kto korzysta z Rozkazu: "5 z Gwardii, 2 pozostałych".
static func ilu(r: Dictionary, kl: String = "formacja") -> String:
	var kto := Rozkaz.objeci(r, druzyna(kl))
	var t := "%d %s %s" % [kto["oddzial"].size(), "ze" if str(Rozkaz.oddzial(str(r["oddzial"])).get("dopelniacz", "")).begins_with("Sm") else "z", str(Rozkaz.oddzial(str(r["oddzial"])).get("dopelniacz", ""))]
	if not kto["pozostali"].is_empty():
		t += ", pozostali: %d" % kto["pozostali"].size()
	return t

## Wiersze premii Rozkazu: [nazwa grupy, premie, kolor].
static func wiersze(r: Dictionary) -> Array:
	var out: Array = []
	for g in [["oddzial", Gk.TEKST], ["podwladni", Gk.TEKST], ["pozostali", Gk.PRZYG], ["misja", Gk.ZLOTO_J]]:
		var o := Rozkaz.opis_grupy(r, g[0])
		if o != "":
			out.append([Rozkaz.nazwa_grupy(r, g[0]), o, g[1]])
	return out

static func imie_z_funkcja(id: String) -> String:
	var f := funkcja(id)
	var imie := str(Data.hero(id).get("imie", id))
	return "%s %s" % [f, imie] if f in ["Kapitan", "Porucznik"] else imie

# ---------------------------------------------------------------- sekcja na ekranie misji
static func sekcja(k: BarracksScene, p: Dictionary, adv: Dictionary, info: Control, kl: String = "formacja") -> Control:
	var v := Gk.vb(6)
	v.name = "dowodca"
	var ng := Gk.hb(12)
	var nn := Gk.naglowek("Dowódca drużyny")
	nn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ng.add_child(nn)
	ng.add_child(info)
	v.add_child(ng)
	var id := Game.dowodca_misji(adv, kl)
	var r := Rozkaz.aktywny(id, Game.poziom(id)) if id != "" else {}
	var ram := Gk.rama(9.0)
	ram.custom_minimum_size = Vector2(0, 132)          # ta sama wysokość z dowódcą i bez
	var h := Gk.hb(14)
	ram.add_child(h)
	var s := Gk.vb(1)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if r.is_empty():
		var sz := Ikona.nowa("sztandar_pusty", 84.0, Gk.PRZYG)
		sz.name = "pusty_sztandar"
		h.add_child(sz)
		var t := Gk.tekst(str(Data.rozkazy.get("bez_dowodcy", "")), 17, Gk.TEKST)
		t.name = "bez_dowodcy"
		s.add_child(t)
	else:
		h.add_child(Gk.portret(id, Vector2(92, 92), "" if kl == "arena" else Gk.stan_bohatera(id)))
		var g := Gk.hb(8)
		g.add_child(Gk.tytul(imie_z_funkcja(id), 22))
		g.add_child(Gk.znak_oddzialu(str(r["oddzial"]), 24.0))
		s.add_child(g)
		var g2 := Gk.hb(7)
		g2.add_child(Ikona.nowa(str(r["ikona"]), 20.0, Gk.ZLOTO_J))
		g2.add_child(Gk.gruby("%s  ·  stopień %s" % [str(r["nazwa"]), Rozkaz.rzymska(int(r["stopien"]))], 16, Gk.ZLOTO))
		s.add_child(g2)
		for w in wiersze(r):
			s.add_child(Gk.tekst("%s: %s" % [w[0], w[1]], 14, w[2], false))
		var il := Gk.tekst("Korzysta: " + ilu(r, kl), 14, Gk.ZIELEN, false)
		il.name = "ilu_objetych"
		s.add_child(il)
	h.add_child(s)
	var uwaga := str(p.get("_dowodca_info", ""))
	if uwaga != "":                          # zapamiętany dowódca nie może iść na tę misję
		var u := Gk.tekst(uwaga, 14, Gk.SZKARLAT_J)
		u.name = "dowodca_info"
		s.add_child(u)
	var wymuszona: bool = not adv.get("druzyna_wymuszona", []).is_empty()
	var b := Gk.przycisk("Zmień dowódcę", func(): k.idz("dowodca", {"misja": str(p.get("id", "")), "tryb": kl}), false, 176.0, 46.0, "sztandar")
	b.name = "btn_dowodca"
	b.disabled = wymuszona
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	v.add_child(ram)
	return v

# ---------------------------------------------------------------- ekran wyboru
static func buduj(k: BarracksScene, c: Control, p: Dictionary) -> void:
	var kl := str(p.get("tryb", "formacja"))
	var adv := Data.adventure(str(p.get("misja", "")))
	var v: VBoxContainer = k.pelny(Gk.vb(8), c)
	v.add_child(Gk.pergamin("Rozkaz działa na całą drużynę, bez względu na pola w szyku, i obowiązuje do końca walki. Jeśli dowódca polegnie, Rozkaz gaśnie, a nikt nie przejmuje dowodzenia.", 16))
	var h := Gk.hb(10)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	h.add_child(_karta(k, "", adv, kl))
	for id in Rozkaz.dowodcy():
		h.add_child(_karta(k, str(id), adv, kl))

static func _karta(k: BarracksScene, id: String, adv: Dictionary, kl: String) -> Control:
	var wybrany := Game.dowodca_misji(adv, kl) == id
	var powod := "" if id == "" else Game.dowodca_powod(id, adv, kl)
	var karta := Gk.karta(func():
		if powod != "":
			Audio.play("ui_odmowa")
			return
		Game.wybierz_dowodce(id, kl)
		Audio.play("ui_ustaw")
		k.wroc(), wybrany, 12.0)
	var pan: PanelContainer = karta[0]
	pan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pan.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pan.custom_minimum_size = Vector2(292, 0)
	karta[1].name = "dowodca_" + (id if id != "" else "brak")
	karta[1].set_meta("powod", powod)
	var v := Gk.vb(5)
	var srodek := CenterContainer.new()
	v.add_child(srodek)
	if id == "":
		var sz := Ikona.nowa("sztandar_pusty", 150.0, Gk.PRZYG)
		srodek.add_child(sz)
		_srodek(v, Gk.tytul("Bez dowódcy", 24))
		_srodek(v, Gk.tekst("Żaden Rozkaz nie działa", 15, Gk.PRZYG))
		v.add_child(HSeparator.new())
		_srodek(v, Gk.tekst(str(Data.rozkazy.get("bez_dowodcy", "")), 16, Gk.TEKST))
		_srodek(v, Gk.tekst("Zwykłe umiejętności, talenty i aury bohaterów działają jak dotąd.", 15, Gk.PRZYG))
	else:
		var r := Rozkaz.aktywny(id, Game.poziom(id) if Game.ma(id) else 1)
		srodek.add_child(Gk.portret(id, Vector2(176, 150), "polegly" if powod != "" else ("" if kl == "arena" else Gk.stan_bohatera(id))))
		_srodek(v, Gk.tytul(str(Data.hero(id).get("imie", id)), 24, Gk.ZLOTO_J if powod == "" else Gk.PRZYG))
		var g := Gk.hb(7)
		g.alignment = BoxContainer.ALIGNMENT_CENTER
		g.add_child(Gk.znak_oddzialu(str(r["oddzial"]), 26.0))
		g.add_child(Gk.tekst(przynaleznosc(id), 15, Gk.TEKST, false))
		v.add_child(g)
		_srodek(v, Gk.tekst("Poziom %d" % Game.poziom(id) if Game.ma(id) else "Poziom 1 po werbunku", 15, Gk.PRZYG))
		v.add_child(HSeparator.new())
		var g2 := Gk.hb(8)
		g2.alignment = BoxContainer.ALIGNMENT_CENTER
		g2.add_child(Ikona.nowa(str(r["ikona"]), 26.0, Gk.ZLOTO_J))
		g2.add_child(Gk.gruby(str(r["nazwa"]), 18, Gk.ZLOTO_J))
		v.add_child(g2)
		_srodek(v, Gk.tekst("stopień %s z III" % Rozkaz.rzymska(int(r["stopien"])), 14, Gk.ZLOTO))
		for w in wiersze(r):
			var l := Gk.tekst("%s: %s" % [w[0], w[1]], 15, w[2])
			v.add_child(l)
		if Rozkaz.opis_grupy(r, "pozostali") == "":
			v.add_child(Gk.tekst("Pozostali: bez premii", 15, Gk.PRZYG))
		var il := Gk.tekst("Skorzysta w szyku: " + ilu(r, kl), 15, Gk.ZIELEN)
		il.name = "ilu_" + id
		v.add_child(il)
	var dol := Control.new()
	dol.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(dol)
	if powod != "":
		var pw := Gk.gruby(powod, 16, Gk.SZKARLAT_J)
		pw.name = "powod_" + id
		pw.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_srodek(v, pw)
		pan.modulate = Color(0.72, 0.7, 0.68)
	else:
		var o := Gk.odznaka("Wybrany" if wybrany and id != "" else ("Wybrane" if wybrany else "Wybierz"), Gk.ZLOTO_J if wybrany else Gk.ZLOTO)
		o.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(o)
	Gk.do_karty(karta, v)
	return pan

static func _srodek(v: VBoxContainer, l: Label) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
