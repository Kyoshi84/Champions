class_name KZbrojownia
extends RefCounted
## Zakładka Zbrojownia w Koszarach: kategorie po lewej, magazyn (siatka) pośrodku, szczegóły i przydział po prawej.
## Dane: Zbrojownia (scripts/core/zbrojownia.gd) - ten sam magazyn i ekwipunek co w całej grze, bez kopii przedmiotów.
## p.kat - kategoria, p.item - klucz wybranej pozycji, p.dla - bohater wybrany do porównania i przydziału.

const KAFEL := Vector2(96, 116)

static func buduj(k: BarracksScene, c: Control, p: Dictionary) -> void:
	var kat := str(p.get("kat", "wszystkie"))
	var pozycje := Zbrojownia.pozycje(kat)
	var wybrana: Dictionary = {}
	for poz in pozycje:
		if str(poz["klucz"]) == str(p.get("item", "")):
			wybrana = poz
	if wybrana.is_empty() and not pozycje.is_empty():
		wybrana = pozycje[0]
		p["item"] = wybrana["klucz"]
	var h: HBoxContainer = k.pelny(Gk.hb(12), c)

	# ---- kategorie
	var lewa := Gk.rama(10.0)
	lewa.custom_minimum_size = Vector2(236, 0)
	var lv := Gk.vb(4)
	lewa.add_child(lv)
	lv.add_child(Gk.naglowek("Kategorie", 18))
	for w in Zbrojownia.KATEGORIE:
		var ile := Zbrojownia.liczba(str(w[0]))
		var b := Gk.przycisk("%s  (%d)" % [w[1], ile], func():
			p["kat"] = w[0]
			p.erase("item")
			Audio.play("ui_tab")
			k.odswiez(), kat == str(w[0]), 0.0, 40.0, str(w[2]))
		b.name = "kat_" + str(w[0])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 15)
		if ile == 0 and kat != str(w[0]):
			b.modulate = Color(0.7, 0.66, 0.62)
		lv.add_child(b)
	var odstep := Control.new()
	odstep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(odstep)
	lv.add_child(Gk.tekst("Przedmioty zdobyte w przygodach i kupione na kramie trafiają tutaj. Zdjęte z bohatera wracają do Zbrojowni.", 13, Gk.PRZYG))
	h.add_child(lewa)

	# ---- magazyn
	var srodek := Gk.rama(10.0)
	srodek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sv := Gk.vb(8)
	srodek.add_child(sv)
	sv.add_child(Gk.naglowek("%s  ·  %d" % [Zbrojownia.nazwa_kategorii(kat), Zbrojownia.liczba(kat)], 18))
	var siatka := HFlowContainer.new()
	siatka.add_theme_constant_override("h_separation", 8)
	siatka.add_theme_constant_override("v_separation", 8)
	siatka.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var przew := Gk.przewijany(siatka)
	przew.name = "magazyn"
	sv.add_child(przew)
	if pozycje.is_empty():
		siatka.add_child(Gk.tekst("Pusto. Łup wypada z bossów na końcu przygód, a kram ma nowy towar po każdej misji.", 16, Gk.PRZYG))
	for poz in pozycje:
		siatka.add_child(_kafel(k, p, poz, str(poz["klucz"]) == str(wybrana.get("klucz", ""))))
	h.add_child(srodek)

	# ---- szczegóły i przydział
	var prawa := Gk.rama(12.0)
	prawa.custom_minimum_size = Vector2(410, 0)
	var pv := Gk.vb(8)
	prawa.add_child(Gk.przewijany(pv))
	if wybrana.is_empty():
		pv.add_child(Gk.tekst("Wybierz przedmiot z magazynu.", 16, Gk.PRZYG))
	else:
		_szczegoly(k, p, pv, wybrana)
	h.add_child(prawa)

static func _kafel(k: BarracksScene, p: Dictionary, poz: Dictionary, wybrany: bool) -> Control:
	var it := Data.item(str(poz["przedmiot"]))
	var kol: Color = Gk.RZADKOSC.get(str(it.get("rzadkosc", "common")), Gk.ZLOTO_C)
	var karta := Gk.karta(func():
		p["item"] = poz["klucz"]
		Audio.play("ui_wybor")
		k.odswiez(), wybrany, 6.0)
	var pan: PanelContainer = karta[0]
	pan.custom_minimum_size = KAFEL
	var st: StyleBoxFlat = pan.get_theme_stylebox("panel").duplicate()
	st.border_color = Gk.ZLOTO_J if wybrany else kol.darkened(0.15)
	st.set_border_width_all(3 if wybrany else 2)
	pan.add_theme_stylebox_override("panel", st)
	karta[1].name = "przedmiot_" + str(poz["klucz"]).replace(":", "_").replace("#", "_")
	karta[1].tooltip_text = str(it.get("nazwa", ""))
	var v := Gk.vb(2)
	var ik := Control.new()
	ik.custom_minimum_size = Vector2(76, 58)
	ik.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mini := Gk.miniatura(it, Vector2(76, 58))
	mini.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ik.add_child(mini)
	var wl := str(poz["wlasciciel"])
	if wl != "":           # założony - portret właściciela w rogu
		var por := Gk.portret(wl, Vector2(26, 26))
		por.position = Vector2(-4, -4)
		por.tooltip_text = "Nosi: " + str(Data.hero(wl).get("imie", wl))
		ik.add_child(por)
	if int(poz["ile"]) > 1:
		var n := Gk.odznaka("×%d" % int(poz["ile"]), Gk.ZLOTO_J)
		n.position = Vector2(46, 34)
		ik.add_child(n)
	v.add_child(ik)
	var nazwa := Gk.tekst(str(it.get("nazwa", "")), 12, kol, true)
	nazwa.custom_minimum_size = Vector2(80, 30)
	nazwa.max_lines_visible = 2
	nazwa.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nazwa.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nazwa.add_theme_constant_override("line_spacing", -3)
	v.add_child(nazwa)
	Gk.do_karty(karta, v)
	return pan

static func _szczegoly(k: BarracksScene, p: Dictionary, pv: VBoxContainer, poz: Dictionary) -> void:
	var item_id := str(poz["przedmiot"])
	var it := Data.item(item_id)
	var kol: Color = Gk.RZADKOSC.get(str(it.get("rzadkosc", "common")), Gk.ZLOTO_C)
	var wl := str(poz["wlasciciel"])
	var slot := str(it.get("slot", ""))
	var duza := Gk.miniatura(it, Vector2(380, 84))
	duza.name = "duza_ikona"
	pv.add_child(duza)
	var n := Gk.tytul(str(it.get("nazwa", "")), 25, kol)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pv.add_child(n)
	var od := Gk.hb(6)
	od.add_child(Gk.odznaka(str(Gk.RZADKOSC_NAZWA.get(str(it.get("rzadkosc", "common")), "")), kol))
	od.add_child(Gk.odznaka(Zbrojownia.nazwa_kategorii(Zbrojownia.kategoria(it)), Gk.ZLOTO))
	od.add_child(Gk.odznaka(str(Data.items.get("nazwy_slotow", {}).get(slot, slot)), Gk.PRZYG))
	pv.add_child(od)
	if str(it.get("opis", "")) != "":
		pv.add_child(Gk.tekst(str(it.get("opis", "")), 15, Gk.PRZYG))
	# wymagania
	var tylko: Array = it.get("tylko", [])
	var dla: Array = []
	for h in tylko:
		dla.append(str(Data.hero(str(h)).get("imie", h)))
	pv.add_child(Gk.tekst("Wymagania: %s%s" % ["tylko " + ", ".join(dla) if not dla.is_empty() else "każdy bohater",
		("  ·  poziom przedmiotu %d" % int(it.get("poziom", 1))) if it.has("poziom") else ""], 14, Gk.TEKST))
	# statystyki i efekty specjalne
	var staty: Array = []
	var specjalne: Array = []
	for c in it.get("cechy", {}):
		var w := float(it["cechy"][c])
		if str(c).begins_with("odp_"):
			specjalne.append(_opis(str(c), w))
		else:
			staty.append(_opis(str(c), w))
	if bool(it.get("jednorazowy", false)):
		specjalne.append("jednorazowy: wypijany po misji")
	pv.add_child(Gk.tekst("Statystyki: " + (",  ".join(staty) if not staty.is_empty() else "—"), 15, Gk.ZLOTO_J))
	if not specjalne.is_empty():
		pv.add_child(Gk.tekst("Efekty specjalne: " + ",  ".join(specjalne), 15, Gk.ZIELEN))
	var wlasc := Gk.tekst("Właściciel: %s (%s)" % [str(Data.hero(wl).get("imie", wl)), str(Data.items.get("nazwy_slotow", {}).get(slot, slot))] if wl != ""
		else "W Zbrojowni  ·  sztuk: %d" % Zbrojownia.w_magazynie(item_id), 15, Gk.TEKST)
	wlasc.name = "wlasciciel"
	pv.add_child(wlasc)
	if wl != "":
		var zd := Gk.przycisk("Zdejmij z %s" % str(Data.hero(wl).get("imie", wl)), func():
			if Zbrojownia.zdejmij(wl, slot):
				Audio.play("zaloz_" + Zbrojownia.material(it))
				p["item"] = "m:" + item_id
				k.odswiez("%s wraca do Zbrojowni." % str(it.get("nazwa", ""))), false, 0.0, 40.0, "wstecz")
		zd.name = "btn_zdejmij_zbr"
		pv.add_child(zd)

	# przydział: kto może to nosić
	pv.add_child(Gk.naglowek("Przydziel bohaterowi", 17))
	var chetni: Array = []
	for h in Data.hero_ids():
		if Game.ma(h) and Zbrojownia.moze_nosic(item_id, h):
			chetni.append(h)
	if chetni.is_empty():
		pv.add_child(Gk.tekst("Nikt w Gwardii nie może tego nosić.", 15, Gk.PRZYG))
		return
	var dla_id := str(p.get("dla", ""))
	if not chetni.has(dla_id):
		dla_id = ""
	var rzad := HFlowContainer.new()
	rzad.add_theme_constant_override("h_separation", 6)
	rzad.add_theme_constant_override("v_separation", 6)
	for h in chetni:
		var kb := Gk.karta(func():
			p["dla"] = h
			Audio.play("ui_wybor")
			k.odswiez(), dla_id == h, 3.0)
		kb[1].name = "dla_" + h
		kb[1].tooltip_text = str(Data.hero(h).get("imie", h)) + (" (nosi)" if h == wl else "")
		Gk.do_karty(kb, Gk.portret(h, Vector2(40, 40), Gk.stan_bohatera(h)))
		rzad.add_child(kb[0])
	pv.add_child(rzad)
	if dla_id == "":
		pv.add_child(Gk.tekst("Wybierz bohatera, żeby porównać z jego obecnym wyposażeniem.", 14, Gk.PRZYG))
		return
	var obecny_id := str(Game.ekwipunek(dla_id).get(slot, ""))
	var obecny := Data.item(obecny_id)
	var por := Gk.gruby("Porównanie: %s  ·  teraz %s" % [str(Data.hero(dla_id).get("imie", dla_id)), str(obecny.get("nazwa", "pusty slot"))], 15, Gk.ZLOTO)
	por.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # długie imiona nie rozpychają panelu
	pv.add_child(por)
	var tab := GridContainer.new()
	tab.name = "porownanie"
	tab.columns = 4
	tab.add_theme_constant_override("h_separation", 14)
	for t in ["Cecha", "Teraz", "Po zmianie", "Różnica"]:
		tab.add_child(Gk.tekst(t, 13, Gk.PRZYG, false))
	for w in Zbrojownia.porownanie(item_id, dla_id):
		var roz := float(w[3])
		var kl := Gk.ZIELEN if roz > 0.001 else (Color(0.95, 0.3, 0.26) if roz < -0.001 else Gk.PRZYG)
		tab.add_child(Gk.tekst(_nazwa(str(w[0])), 14, Gk.TEKST, false))
		tab.add_child(Gk.tekst(_liczba(str(w[0]), float(w[2])), 14, Gk.TEKST, false))
		tab.add_child(Gk.tekst(_liczba(str(w[0]), float(w[1])), 14, Gk.TEKST, false))
		tab.add_child(Gk.gruby(("+" if roz > 0.001 else "") + _liczba(str(w[0]), roz) if absf(roz) > 0.001 else "=", 14, kl))
	pv.add_child(tab)
	if dla_id == wl:
		pv.add_child(Gk.tekst("%s już to nosi." % str(Data.hero(dla_id).get("imie", dla_id)), 14, Gk.PRZYG))
		return
	var napis := ("Przenieś od %s do %s" % [str(Data.hero(wl).get("imie", wl)), str(Data.hero(dla_id).get("imie", dla_id))]) if wl != "" \
		else "Wyposaż: %s" % str(Data.hero(dla_id).get("imie", dla_id))
	var akcja := Gk.przycisk(napis, func():
		if Zbrojownia.wyposaz(item_id, dla_id, wl):
			Audio.play("zaloz_" + Zbrojownia.material(it))
			p["item"] = "h:%s:%s" % [dla_id, slot]
			k.odswiez("%s nosi teraz: %s." % [str(Data.hero(dla_id).get("imie", dla_id)), str(it.get("nazwa", ""))])
		else:
			Audio.play("ui_odmowa"), true, 0.0, 46.0, "dalej")
	akcja.name = "btn_przenies" if wl != "" else "btn_wyposaz"
	akcja.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if napis.length() > 34:
		akcja.custom_minimum_size.y = 64.0
	pv.add_child(akcja)

static func _nazwa(c: String) -> String:
	match c:
		"bron": return "Obrażenia broni"
		"pancerz": return "Pancerz"
		"odp_ogluszenie": return "Odporność na ogłuszenie"
	return KW.cecha(c)

static func _liczba(c: String, w: float) -> String:
	if c.begins_with("odp_"):
		return "%d%%" % roundi(w * 100.0)
	return str(roundi(w)) if is_equal_approx(w, roundf(w)) else "%.1f" % w

static func _opis(c: String, w: float) -> String:
	if c.begins_with("odp_"):
		return "%s %d%%" % [_nazwa(c).to_lower(), roundi(w * 100.0)]
	return "%s +%s" % [_nazwa(c), _liczba(c, w)]
