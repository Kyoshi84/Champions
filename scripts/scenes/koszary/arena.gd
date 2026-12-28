class_name KArena
extends RefCounted
## 12. Arena: karty drużyn przeciwników (buduj) i przygotowanie pojedynku (przygotowanie) - obie formacje naprzeciwko siebie,
## dowódca, szyk, wsparcie taktyczne i start. Wszystkie dane: data/arena.json; premie Rozkazów pokazujemy w całości.

const TRUDNOSC := ["", "Łatwa", "Wymagająca", "Trudna", "Bardzo trudna", "Zabójcza"]
const KADR_WROGA := Rect2(380, 190, 900, 460)
const KADR_OBU := Rect2(0, 200, 1280, 470)

## Drużyna przeciwnika jako jednostki bojowe, dokładnie tak, jak wystawi ją walka (skala, poziomy, dowódca, Rozkaz).
static func wrogowie(id: String) -> Array:
	var c := Combat.new()
	c.setup([], Game.arena_przygoda(id), 0, Data.difficulty("normal"), 1)
	return c.enemies

static func dowodca_wroga(units: Array) -> CUnit:
	return Rozkaz.dowodzacy(units)

# ---------------------------------------------------------------- lista drużyn
static func buduj(k: BarracksScene, c: Control, _p: Dictionary) -> void:
	var v: VBoxContainer = k.pelny(Gk.vb(10), c)
	if not Game.arena_odblokowana():
		v.add_child(_zamknieta(k))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	v.add_child(Gk.przewijany(g))
	for op in Data.arena_lista():
		g.add_child(_karta(k, op))

static func _zamknieta(k: BarracksScene) -> Control:
	var r := Gk.rama(12.0)
	var rh := Gk.hb(14)
	r.add_child(rh)
	rh.add_child(Ikona.nowa("klodka", 44.0, Gk.ZLOTO))
	var rv := Gk.vb(4)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_child(Gk.tytul("Arena jest zamknięta", 24))
	var ile: int = Game.state["bohaterowie"].size()
	rv.add_child(Gk.tekst("Na arenę wychodzi się drużyną dziesięciu. Otworzy się, gdy będzie was co najmniej %d. Teraz: %d." % [Game.arena_wymagani(), ile], 16))
	rv.add_child(Gk.pasek_postepu(float(ile) / float(Game.arena_wymagani()), Gk.ZLOTO, 10.0))
	rh.add_child(rv)
	var bt := Gk.przycisk("Karczma", func(): k.idz("tawerna"), true, 170.0, 48.0, "kufel")
	bt.name = "btn_do_tawerny"
	bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rh.add_child(bt)
	return r

static func _karta(k: BarracksScene, op: Dictionary) -> Control:
	var id := str(op.get("id", ""))
	var r := Gk.rama(14.0)
	r.name = "druzyna_" + id
	r.custom_minimum_size = Vector2(604, 0)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.size_flags_vertical = Control.SIZE_FILL
	var v := Gk.vb(8)
	r.add_child(v)
	var ng := Gk.hb(8)
	var t := Gk.tytul(str(op.get("nazwa", id)), 28)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ng.add_child(t)
	v.add_child(ng)
	if bool(op.get("wkrotce", false)):
		r.modulate = Color(0.65, 0.63, 0.6)
		ng.add_child(Gk.odznaka("Wkrótce", Gk.PRZYG))
		v.add_child(Gk.pergamin(str(op.get("opis", ""))))
		return r
	var tr := clampi(int(op.get("trudnosc", 1)), 1, 5)
	ng.add_child(Gk.odznaka(TRUDNOSC[tr], [Gk.ZIELEN, Gk.ZIELEN, Gk.ZLOTO_J, Gk.ZLOTO_J, Gk.SZKARLAT_J, Gk.SZKARLAT_J][tr]))
	v.add_child(Gk.tekst(str(op.get("opis", "")), 15, Gk.TEKST))
	var units := wrogowie(id)
	var dow := dowodca_wroga(units)
	var h := Gk.hb(12)
	h.add_child(_portret(op, dow))
	var podglad := PodgladAreny.nowy(units, str(op.get("poziom_grafiki", "arena")), KADR_WROGA)
	podglad.name = "formacja_" + id
	podglad.custom_minimum_size = Vector2(0, 210)
	podglad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(podglad)
	v.add_child(h)
	v.add_child(rozkaz_wroga(dow))
	v.add_child(_sklad(k, units))
	var dol := Gk.hb(12)
	var hist := Gk.tekst(historia(id), 15, Gk.ZIELEN if Game.arena_pokonany(id) else Gk.PRZYG)
	hist.name = "historia_" + id
	var info := Gk.vb(0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_child(_nagroda(op))
	info.add_child(hist)
	dol.add_child(info)
	var b := Gk.przycisk("Podejmij wyzwanie", func():
		if Game.w_formacji("arena").is_empty():
			Game.arena_auto()
		k.idz("arena_przygotowanie", {"id": id}), true, 250.0, 50.0, "miecze")
	b.name = "btn_wyzwanie_" + id
	b.disabled = not Game.arena_odblokowana()
	if b.disabled:
		b.tooltip_text = "Arena jest zamknięta."
	dol.add_child(b)
	v.add_child(dol)
	return r

## Ile da następne zwycięstwo: pełna nagroda za pierwsze, potem część koron.
static func _nagroda(op: Dictionary) -> Control:
	var id := str(op.get("id", ""))
	var n := Game.arena_nagroda(id)
	var h := Gk.hb(10)
	h.name = "nagroda_" + id
	h.add_child(Gk.gruby("Powtórka:" if Game.arena_pokonany(id) else "Nagroda:", 15, Gk.ZLOTO))
	h.add_child(Gk.waluta("korona", str(n[0]), Gk.ZLOTO_J, 15))
	if n[1] > 0:
		h.add_child(Gk.waluta("klejnot", str(n[1]), Color(0.92, 0.36, 0.42), 15))
	return h

static func historia(id: String) -> String:
	var a: Dictionary = Game.state["arena"]
	var walki := int(a["walki"].get(id, 0))
	if walki == 0 and not Game.arena_pokonany(id):
		return "Jeszcze z nimi nie walczyliście."
	var t := "Zwycięstwa: %d z %d" % [Game.arena_wygrane(id), maxi(walki, Game.arena_wygrane(id))]
	if a["rekordy"].has(id):
		t += "  ·  najszybciej: %s s" % KW._liczba(float(a["rekordy"][id]))
	return t

## Portret na karcie: pole "grafika" drużyny albo sam dowódca (pierwsza klatka).
static func _portret(op: Dictionary, dow: CUnit) -> Control:
	var v := Gk.vb(2)
	v.custom_minimum_size = Vector2(158, 0)
	var ob := TextureRect.new()
	ob.name = "portret_dowodcy"
	ob.custom_minimum_size = Vector2(158, 170)
	ob.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ob.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ob.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ob.texture = Gk.tekstura(str(op.get("grafika", "")))
	if ob.texture == null and dow != null:
		var kl := Art.frames(str(dow.def.get("grafika", "")), "idle", "west")
		if not kl.is_empty():
			var a := AtlasTexture.new()
			a.atlas = kl[0]
			a.region = KFormacja.Figurki.obszar(str(dow.def.get("grafika", "")), kl[0])
			ob.texture = a
	v.add_child(ob)
	if dow != null:
		var n := Gk.gruby(dow.nazwa, 15, Gk.ZLOTO_J)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
		var d := Gk.tekst("Boss i dowódca" if dow.boss else "Dowódca", 13, Gk.PRZYG, false)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(d)
	return v

## Rozkaz przeciwnika z pełnymi premiami - niczego nie ukrywamy.
static func rozkaz_wroga(dow: CUnit) -> Control:
	var h := Gk.hb(10)
	h.name = "rozkaz_wroga"
	if dow == null:
		h.add_child(Gk.tekst("Bez dowódcy, żaden Rozkaz nie działa.", 15, Gk.PRZYG))
		return h
	var ik := Ikona.nowa(str(dow.rozkaz["ikona"]), 30.0, Art.col("#7fc24a"))
	ik.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ik)
	var v := Gk.vb(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Gk.gruby("Rozkaz: " + str(dow.rozkaz["nazwa"]), 16, Gk.ZLOTO_J))
	for w in KDowodca.wiersze(dow.rozkaz):
		v.add_child(Gk.tekst("%s: %s" % [w[0], w[1]], 14, Gk.TEKST))
	v.add_child(Gk.tekst("Gaśnie od razu, gdy dowódca padnie.", 13, Gk.PRZYG))
	h.add_child(v)
	return h

## Skład: rodzaj jednostki, liczba i HP. Dotknięcie otwiera kartę wroga.
static func _sklad(k: BarracksScene, units: Array) -> Control:
	var ile := {}
	var wzor := {}
	for u in units:
		ile[u.id] = int(ile.get(u.id, 0)) + 1
		wzor[u.id] = u
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for id in ile:
		var u: CUnit = wzor[id]
		var b := Gk.przycisk("%d × %s  ·  %d HP" % [ile[id], u.nazwa, roundi(u.max_hp)], func():
			k.idz("wrog", {"id": id, "nazwa": u.nazwa, "skala_hp": u.max_hp / Wfrp.max_hp(u.cechy), "skala_obr": u.skala_obrazen}), false, 0.0, 34.0)
		b.name = "wrog_" + id
		b.tooltip_text = "Karta wroga"
		b.add_theme_font_size_override("font_size", 14)
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(b)
	return g

# ---------------------------------------------------------------- przygotowanie pojedynku
static func przygotowanie(k: BarracksScene, c: Control, p: Dictionary) -> void:
	var id := str(p.get("id", ""))
	var op := Data.arena_przeciwnik(id)
	if op.is_empty():
		k.pelny(Gk.tekst("Nie ma takiej drużyny.", 20), c)
		return
	var zmiana := Game.sprawdz_dowodce({}, "arena")
	if zmiana != "":
		p["_dowodca_info"] = zmiana
	elif Game.dowodca("arena") != "":
		p.erase("_dowodca_info")
	var h: HBoxContainer = k.pelny(Gk.hb(12), c)
	var lewa := Gk.vb(8)
	lewa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lewa.size_flags_stretch_ratio = 1.55
	h.add_child(lewa)

	# ---- obie formacje naprzeciwko siebie
	var nasi := Game.arena_druzyna()
	for u in nasi:
		var poz := Formation.pozycja_areny(u.slot, 0)
		u.x = poz.x
		u.y = poz.y
	var oni := wrogowie(id)
	var ng := Gk.hb(8)
	ng.add_child(Gk.tytul("Wasza drużyna  (%d/10)" % nasi.size(), 20, Gk.ZLOTO_J))
	ng.add_child(Gk.rozpor())
	var bf := Gk.przycisk("Zmień skład i szyk", func(): k.idz("formacja_areny", {"tryb": "arena"}), false, 0.0, 40.0, "formacja")
	bf.name = "btn_druzyna_areny"
	ng.add_child(bf)
	ng.add_child(Gk.rozpor())
	ng.add_child(Gk.tytul(str(op.get("nazwa", id)), 20, Gk.SZKARLAT_J))
	lewa.add_child(ng)
	var podglad := PodgladAreny.nowy(nasi + oni, str(op.get("poziom_grafiki", "arena")), KADR_OBU)
	podglad.name = "podglad_formacji"
	podglad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	podglad.custom_minimum_size = Vector2(0, 220)
	lewa.add_child(podglad)
	var rw := Gk.rama(9.0)
	rw.add_child(rozkaz_wroga(dowodca_wroga(oni)))
	lewa.add_child(rw)
	var powod := "" if Game.arena_odblokowana() else "Arena jest zamknięta."
	if powod == "" and nasi.is_empty():
		powod = "Drużyna areny jest pusta."
	var info := Gk.tekst(powod if powod != "" else "Wszyscy startują z pełnym zdrowiem, a rany z areny nie zostają.", 14, Gk.SZKARLAT_J if powod != "" else Gk.PRZYG, false)
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lewa.add_child(KDowodca.sekcja(k, p, {}, info, "arena"))

	# ---- wsparcie taktyczne i start
	var bok := Gk.vb(8)
	bok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(bok)
	bok.add_child(KMisja._wsparcie(k, p, {"arena": true}))
	var start := Gk.przycisk("Rozpocznij pojedynek", func(): k.main.go("bitwa", {"arena": id}), true, 320.0, 56.0, "miecze")
	start.name = "btn_arena_start"
	start.add_theme_font_override("font", Gk.f_tytul())
	start.add_theme_font_size_override("font_size", 26)
	start.disabled = not Game.arena_moze_walczyc(id)
	bok.add_child(start)
