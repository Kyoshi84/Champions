class_name KTawerna
extends RefCounted
## 9. Karczma „Tłusty Prosiak”. Dwa widoki tego samego źródła (do_wynajecia):
##    sala  - SalaKarczmy: postacie na swoich miejscach, goście z Gwardii, stół do kościanego pokera; dotknięcie otwiera panel bohatera,
##    lista - klasyczny panel rekrutacji (przycisk „Lista najemników”).
##    Werbunek zawsze przez Game.kup(): sprawdza korony i posiadanie, pobiera kwotę, dodaje bohatera i zapisuje grę.

static func do_wynajecia() -> Array:
	var out: Array = []
	for id in Data.hero_ids():
		if not Game.ma(id) and str(Data.hero(id).get("odblokowanie", {}).get("typ", "")) == "sklep":
			out.append(str(id))
	return out

## Niespełniony warunek werbunku słowami; pusty tekst = można werbować, gdy starczy koron.
static func warunek(id: String) -> String:
	var w := Game.werbunek_wymaga(id)
	return "" if w == "" else "Najpierw ukończ misję „%s”." % str(Data.adventure(w).get("nazwa", w))

## Znak i nazwa oddziału bohatera; null, gdy nie należy do żadnego.
static func oddzial(id: String, rozmiar: float) -> Control:
	var o := Rozkaz.oddzial_bohatera(id)
	if o == "":
		return null
	var h := Gk.hb(6)
	h.name = "oddzial_" + id
	h.add_child(Gk.znak_oddzialu(o, rozmiar))
	h.add_child(Gk.tekst(KDowodca.przynaleznosc(id), 14, Gk.TEKST, false))
	return h

static func buduj(k: BarracksScene, c: Control, p: Dictionary) -> void:
	if w_sali(p):
		_sala(k, c, p)
	else:
		_lista(k, c, p)

static func w_sali(p: Dictionary) -> bool:
	return str(p.get("widok", "sala")) == "sala"

# ---------------------------------------------------------------- sala
static func _sala(k: BarracksScene, c: Control, p: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if not p.has("rozstawienie"):                 # raz na wizytę; powrót z Karty Postaci zastaje tę samą salę
		p["rozstawienie"] = Karczma.rozstaw(rng)
	var roz: Dictionary = p["rozstawienie"]
	for id in roz.keys():                         # zwerbowany z listy lub karty zwalnia miejsce, poległy wychodzi
		if Karczma.dane().get("zawsze", []).has(id):
			roz[id]["gosc"] = Game.ma(id)
		elif (not roz[id]["gosc"] and Game.ma(id)) or (roz[id]["gosc"] and not Karczma.moze_byc_gosciem(id)):
			roz.erase(id)
	var sala := SalaKarczmy.nowa(roz)
	k.add_child(sala)
	k.move_child(sala, 0)
	var panel := Control.new()                    # miejsce na panel wybranego bohatera
	panel.name = "miejsce_panelu"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	k.pelny(panel, c)
	sala.wybrano.connect(func(id: String): _panel(k, panel, sala, p, id))
	sala.puste.connect(func(): _zamknij_panel(panel, sala, p))
	sala.kosci.connect(func(): k.idz("kosci"))
	var dol := Gk.hb(12)
	dol.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	dol.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(dol)
	var bl := Gk.przycisk("Lista najemników  (%d)" % do_wynajecia().size(), func():
		p["widok"] = "lista"
		p.erase("wybrany")
		k.odswiez(), false, 0.0, 44.0, "zwoj")
	bl.name = "btn_lista"
	dol.add_child(bl)
	var odst := Gk.rozpor()
	dol.add_child(odst)
	var bk := Gk.przycisk("Dokończ partię kości" if KosciPartia.trwa() else "Kościany poker", func(): k.idz("kosci"), KosciPartia.trwa(), 0.0, 44.0, "korona")
	bk.name = "btn_kosci"
	dol.add_child(bk)
	if roz.has(str(p.get("wybrany", ""))):
		_panel.call_deferred(k, panel, sala, p, str(p["wybrany"]))

static func _zamknij_panel(panel: Control, sala: SalaKarczmy, p: Dictionary) -> void:
	p.erase("wybrany")
	sala.cisza = false
	sala.zaznacz("")
	for n in panel.get_children():
		n.name = "stary"
		n.queue_free()

## Panel bohatera obok jego postaci: kim jest, co mówi, ile kosztuje; Karta Postaci i werbunek (z potwierdzeniem).
static func _panel(k: BarracksScene, panel: Control, sala: SalaKarczmy, p: Dictionary, id: String) -> void:
	if not is_instance_valid(sala) or not sala.postacie.has(id):
		return
	_zamknij_panel(panel, sala, p)
	p["wybrany"] = id
	sala.cisza = true
	sala.schowaj_dymek()
	sala.zaznacz(id)
	var def := Data.hero(id)
	var gosc := Game.ma(id)
	var r := Gk.rama(16.0, 0.96)
	r.name = "panel_bohatera"
	r.custom_minimum_size = Vector2(348, 0)
	var v := Gk.vb(8)
	r.add_child(v)
	var gora := Gk.hb(10)
	gora.add_child(Gk.portret(id, Vector2(76, 76), Gk.stan_bohatera(id) if gosc else ""))
	var gv := Gk.vb(1)
	gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var im := Gk.tytul(str(def.get("imie", id)), 21)
	im.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gv.add_child(im)
	gv.add_child(Gk.tekst(str(def.get("tytul", def.get("profesja", ""))), 15, Gk.SZKARLAT_J))
	var ow := oddzial(id, 20.0)
	if ow != null:
		gv.add_child(ow)
	gv.add_child(Gk.tekst("Poziom %d%s" % [Game.poziom(id) if gosc else 1, "  ·  może dowodzić" if Rozkaz.uprawniony(id) else ""], 15, Gk.TEKST, false))
	gora.add_child(gv)
	var x := Gk.przycisk("×", func(): _zamknij_panel(panel, sala, p), false, 34.0, 34.0)
	x.name = "btn_zamknij_panel"
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for st in ["normal", "hover", "pressed"]:
		var sb := Gk.theme().get_stylebox(st, "Button").duplicate()
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		x.add_theme_stylebox_override(st, sb)
	gora.add_child(x)
	v.add_child(gora)
	var rodzaj := "najemnik" if not gosc else ("ranny" if Game.ranny(id) or Game.polegly(id) else "gosc")
	var kw := Gk.pergamin("„%s”" % Karczma.kwestia(id, rodzaj), 16)
	kw.name = "wypowiedz"
	v.add_child(kw)
	if gosc:
		var o := Gk.hb(8)
		o.add_child(Gk.odznaka("W Szkarłatnej Gwardii", Gk.ZIELEN))
		if Game.polegly(id):
			o.add_child(Gk.odznaka("W lazarecie", Gk.SZKARLAT_J))
		elif Game.ranny(id):
			o.add_child(Gk.odznaka("Ranny", Gk.SZKARLAT_J))
		v.add_child(o)
	else:
		var koszt := Game.koszt_zakupu(id)
		var brak := koszt - int(Game.state["korony"])
		var ch := Gk.hb(10)
		ch.add_child(Gk.waluta("korona", "%d koron" % koszt, Gk.ZLOTO_J if brak <= 0 else Gk.PRZYG, 19))
		ch.add_child(Gk.tekst("stać cię" if brak <= 0 else "brakuje %d" % brak, 15, Gk.ZIELEN if brak <= 0 else Gk.SZKARLAT_J, false))
		v.add_child(ch)
		if warunek(id) != "":
			var wa := Gk.tekst(warunek(id), 15, Gk.SZKARLAT_J)
			wa.name = "warunek_werbunku"
			v.add_child(wa)
	if id == "mortimer":
		var bz := Gk.przycisk("Zagraj w kości", func(): k.idz("kosci"), false, 0.0, 40.0, "korona")
		bz.name = "btn_zagraj"
		v.add_child(bz)
	var ph := Gk.hb(8)
	var bk := Gk.przycisk("Karta postaci", func(): k.idz("bohater" if gosc else "najemnik", {"id": id}), gosc, 0.0, 44.0)
	bk.name = "btn_karta_postaci"
	bk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(bk)
	if not gosc:
		var stan := {"pewny": false, "b": null}
		var bw := Gk.przycisk("Werbuj", func():
			if not stan["pewny"]:                     # pierwsze dotknięcie pyta, drugie werbuje
				stan["pewny"] = true
				stan["b"].text = "Potwierdź"
				return
			_werbuj(k, panel, sala, p, id), true, 0.0, 44.0)
		stan["b"] = bw
		bw.name = "btn_werbuj"
		bw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bw.disabled = not Game.moze_kupic(id)
		ph.add_child(bw)
	v.add_child(ph)
	panel.add_child(r)
	# obok postaci, po stronie, gdzie jest więcej miejsca
	var ustaw := func():
		if not is_instance_valid(r) or not sala.postacie.has(id):
			return
		var pos: Vector2 = panel.get_global_transform().affine_inverse() * (sala.get_global_transform() * sala.na_ekran(sala.postacie[id]["aktor"].position))
		r.size = Vector2(348, 0)
		var lewy := pos.x > panel.size.x * 0.5
		r.position = Vector2(clampf(pos.x - 60.0 - r.size.x if lewy else pos.x + 60.0, 0.0, panel.size.x - r.size.x),
			clampf(pos.y - 130.0 - r.size.y * 0.5, 0.0, maxf(0.0, panel.size.y - r.size.y - 56.0)))
	# wysokość zawijanych tekstów jest znana dopiero po ułożeniu - do tego czasu panel jest niewidoczny
	r.minimum_size_changed.connect(ustaw, CONNECT_DEFERRED)
	r.modulate.a = 0.0
	ustaw.call_deferred()
	var tw := r.create_tween()
	tw.tween_interval(0.05)
	tw.tween_callback(ustaw)
	tw.tween_property(r, "modulate:a", 1.0, 0.1)

static func _werbuj(k: BarracksScene, panel: Control, sala: SalaKarczmy, p: Dictionary, id: String) -> void:
	if not Game.kup(id):                              # korony, dostępność i brak dubla sprawdza Game
		Audio.play("ui_odmowa")
		return
	_zamknij_panel(panel, sala, p)
	var zostaje: bool = Karczma.dane().get("zawsze", []).has(id)
	if zostaje:
		p["rozstawienie"][id]["gosc"] = true
	else:
		p["rozstawienie"].erase(id)
	k.odswiez_korony()
	Audio.play("coin")
	sala.toast(id, Karczma.kwestia(id, "zwerbowany"), zostaje)
	var bl := k.znajdz("btn_lista")
	if bl != null:
		bl.text = "Lista najemników  (%d)" % do_wynajecia().size()
	var info := Gk.rama(10.0, 0.95)
	info.name = "info_werbunku"
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(Gk.gruby("%s dołącza do Szkarłatnej Gwardii.%s" % [str(Data.hero(id).get("imie", id)),
		"" if Game.pole_bohatera(id) != -1 else " Czeka w rezerwie - w szyku nie ma wolnego miejsca."], 18, Gk.ZLOTO_J))
	panel.add_child(info)
	info.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	info.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var tw := info.create_tween()
	tw.tween_interval(3.4)
	tw.tween_property(info, "modulate:a", 0.0, 0.5)
	tw.tween_callback(info.queue_free)

# ---------------------------------------------------------------- lista
static func _lista(k: BarracksScene, c: Control, p: Dictionary) -> void:
	var v: VBoxContainer = k.pelny(Gk.vb(12), c)
	var bs := Gk.przycisk("Wróć do sali", func():
		p["widok"] = "sala"
		k.odswiez(), false, 220.0, 42.0, "kufel")
	bs.name = "btn_sala"
	bs.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(bs)
	v.add_child(Gk.pergamin("Karczmarz „Tłustego Prosiaka” zna każdego, kto w Carroburgu szuka zajęcia dla miecza, łuku albo zaklęcia. Postaw kolejkę, połóż korony na stół — a ktoś się przysiądzie."))
	var lista := do_wynajecia()
	if lista.is_empty():
		var r := Gk.rama(20.0)
		var rv := Gk.vb(10)
		r.add_child(rv)
		rv.add_child(Ikona.nowa("kufel", 64.0, Gk.ZLOTO_C))
		var t := Gk.tytul("Przy stołach pusto", 28)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rv.add_child(t)
		var o := Gk.tekst("Wszyscy, którzy szukali zajęcia, służą już w Gwardii. Nowi najemnicy pojawią się w kolejnych wersjach gry.", 17, Gk.PRZYG)
		o.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rv.add_child(o)
		v.add_child(r)
		return
	v.add_child(Gk.naglowek("Szukają zajęcia  (%d)" % lista.size()))
	var siatka := GridContainer.new()
	siatka.columns = 2
	siatka.add_theme_constant_override("h_separation", 12)
	siatka.add_theme_constant_override("v_separation", 12)
	v.add_child(Gk.przewijany(siatka))
	for id in lista:
		var def := Data.hero(id)
		var koszt := Game.koszt_zakupu(id)
		var stac := int(Game.state["korony"]) >= koszt
		var karta := Gk.karta(func(): k.idz("najemnik", {"id": id}), false, 12.0)
		karta[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		karta[1].name = "najemnik_" + id
		var h := Gk.hb(14)
		h.add_child(Gk.portret(id, Vector2(110, 110)))
		var w := Gk.vb(5)
		w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		w.add_child(Gk.tytul(str(def.get("imie", id)), 26))
		w.add_child(Gk.tekst(str(def.get("tytul", def.get("profesja", ""))), 16, Gk.SZKARLAT_J, false))
		var role := Gk.hb(6)
		for r in def.get("role", []):
			role.add_child(Gk.odznaka(str(r)))
		w.add_child(role)
		var ow := oddzial(id, 20.0)
		if ow != null:
			w.add_child(ow)
		if warunek(id) != "":
			w.add_child(Gk.tekst(warunek(id), 14, Gk.SZKARLAT_J))
		var cena := Gk.hb(10)
		cena.add_child(Gk.waluta("korona", "%d koron" % koszt, Gk.ZLOTO_J if stac else Gk.PRZYG, 18))
		cena.add_child(Gk.tekst("stać cię" if stac else "brakuje %d" % (koszt - int(Game.state["korony"])), 15, Gk.ZIELEN if stac else Gk.SZKARLAT_J, false))
		w.add_child(cena)
		h.add_child(w)
		h.add_child(Ikona.nowa("dalej", 26.0, Gk.ZLOTO_C))
		Gk.do_karty(karta, h)
		siatka.add_child(karta[0])

## Najemnik: ta sama pełna karta postaci co dla bohaterów Gwardii (KBohater), z paskiem werbunku na dole.
static func najemnik(k: BarracksScene, c: Control, p: Dictionary) -> void:
	var id := str(p.get("id", ""))
	if Data.hero(id).is_empty():
		k.pelny(Gk.tekst("Nie ma takiego najemnika.", 20), c)
		return
	KBohater.buduj(k, c, p)        # już zwerbowany pokaże się jak zwykły bohater Gwardii
