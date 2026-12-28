class_name KWrog
extends RefCounted
## Karta wroga (otwierana z listy przeciwników na Arenie): wygląd, opis, cechy, walka i umiejętności.
## Wszystkie liczby pochodzą z data/enemies.json i tych samych wzorów co walka (Wfrp, Formation),
## z mnożnikami szczebla areny (skala_hp, skala_obr), jeśli karta otwarta z jego składu.

const RODZAJ := {"wrecz": "wręcz", "dystans": "dystans", "magia": "magia", "skok": "skok na tylny rząd"}

static func buduj(k: BarracksScene, c: Control, p: Dictionary) -> void:
	var id := str(p.get("id", ""))
	var def := Data.enemy(id)
	var skala_hp := float(p.get("skala_hp", 1.0))
	var skala_obr := float(p.get("skala_obr", 1.0))
	var h: HBoxContainer = k.pelny(Gk.hb(12), c)
	if def.is_empty():
		h.add_child(Gk.tekst("Nieznany wróg: %s" % id))
		return
	var prof: Dictionary = def.get("profil", {})
	var atak: Dictionary = def.get("atak", {})

	# ---- lewa kolumna: wygląd (każdy wariant)
	var lewa := KKarta.sekcja("Wygląd", 8)
	lewa[0].custom_minimum_size = Vector2(330, 0)
	for nr in Data.grafiki_wroga(def).size():
		var g: String = Data.grafiki_wroga(def)[nr]
		var ob := TextureRect.new()
		ob.name = "wyglad_%d" % nr
		ob.custom_minimum_size = Vector2(300, 220 if Data.grafiki_wroga(def).size() > 1 else 420)
		ob.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ob.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ob.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var kl := Art.frames(g, "idle", "west")
		if not kl.is_empty():
			ob.texture = kl[0]
		lewa[1].add_child(ob)
	if Data.grafiki_wroga(def).size() > 1:
		lewa[1].add_child(Gk.tekst("%d wyglądy o tych samych cechach - każdy wróg na polu bitwy dostaje jeden z nich." % Data.grafiki_wroga(def).size(), 14, Gk.PRZYG))
	h.add_child(lewa[0])

	# ---- prawa kolumna: opis, cechy, walka, umiejętności
	var prawa := Gk.vb(10)
	prawa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(Gk.przewijany(prawa))

	var s0 := KKarta.sekcja(str(p.get("nazwa", def.get("nazwa", id))), 6)
	if bool(def.get("boss", false)):
		s0[1].add_child(Gk.gruby("Boss", 16, Gk.SZKARLAT_J))
	s0[1].add_child(Gk.tekst(str(def.get("opis", "Brak opisu.")), 16))
	prawa.add_child(s0[0])

	var s1 := KKarta.sekcja("Cechy", 4)
	var g1 := GridContainer.new()
	var kol := ["WW", "US", "K", "Odp", "Zr", "Int", "SW", "Op", "CP", "Zyw", "Sz", "A"]
	g1.columns = kol.size()
	g1.add_theme_constant_override("h_separation", 0)
	g1.add_theme_constant_override("v_separation", 0)
	for kc in kol:
		g1.add_child(KKarta.komorka(KW.cecha(kc), Gk.ZLOTO_J, 14, true, Color(0.30, 0.04, 0.03, 0.9), str(KW.CECHY_OPIS.get(kc, ""))))
	for kc in kol:
		var w := float(prof.get(kc, 0))
		g1.add_child(KKarta.komorka(KW._liczba(w), Gk.ZLOTO_J, 16, true, Color(0.12, 0.07, 0.04, 0.8)))
	s1[1].add_child(g1)
	prawa.add_child(s1[0])

	var s2 := KKarta.sekcja("Walka", 4)
	var hp := Wfrp.max_hp(prof) * skala_hp
	var czas := float(atak.get("czas", 3.0))
	s2[1].add_child(KKarta.dwa_pola(KKarta.pole("Punkty życia", str(roundi(hp)), Gk.ZLOTO_J, 17),
		KKarta.pole("Pancerz", "%d%%" % roundi(Wfrp.redukcja(Wfrp.pancerz(prof, float(def.get("pancerz", 0.0)))) * 100.0))))
	s2[1].add_child(KKarta.dwa_pola(KKarta.pole("Atak", str(atak.get("nazwa", "—"))),
		KKarta.pole("Rodzaj", str(RODZAJ.get(str(atak.get("typ", "wrecz")), "")))))
	s2[1].add_child(KKarta.dwa_pola(KKarta.pole("Broń", KW._liczba(float(atak.get("bron", 1.0)) * skala_obr)),
		KKarta.pole("Cykl ataku", "%s s" % KW._liczba(Wfrp.czas_ataku(czas, prof)))))
	s2[1].add_child(KKarta.dwa_pola(KKarta.pole("Zachowanie", str(RODZAJ.get(str(def.get("zachowanie", "wrecz")), ""))),
		KKarta.pole("Łup", "%s koron" % KW._liczba(float(def.get("zloto", 0))))))
	prawa.add_child(s2[0])

	var um: Array = def.get("umiejetnosci", [])
	var s3 := KKarta.sekcja("Umiejętności", 6)
	if um.is_empty():
		s3[1].add_child(Gk.tekst("Brak - walczy samym atakiem.", 15, Gk.PRZYG))
	for s in um:
		var w := Gk.vb(2)
		var nag := Gk.hb(8)
		nag.add_child(Ikona.nowa(KOpisUm.ikona(s), 22.0, Gk.ZLOTO))
		nag.add_child(Gk.gruby(str(s.get("nazwa", "")), 17, Gk.ZLOTO_J))
		nag.add_child(Gk.tekst("· " + KOpisUm.rodzaj(s), 14, Gk.PRZYG, false))
		w.add_child(nag)
		w.add_child(Gk.tekst(str(s.get("opis", "")), 15))
		if str(s.get("typ", "")) == "aura":
			var kto := "wszyscy sojusznicy"
			var dla: Array = s.get("dla", [])
			if not dla.is_empty():
				var n: Array = []
				for d in dla:
					n.append(str(Data.enemy(str(d)).get("nazwa", d)))
				kto = ", ".join(n)
			var zasieg := Wfrp.zasieg_cp(str(s.get("zasieg", "sasiednie")), prof)
			w.add_child(Gk.tekst("Zasięg na arenie: %s.  Kogo chroni: %s." % [Formation.nazwa_zasiegu(zasieg), kto], 14, Gk.PRZYG))
		s3[1].add_child(w)
	prawa.add_child(s3[0])
