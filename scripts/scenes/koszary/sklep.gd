class_name KSklep
extends RefCounted
## 10. Sklep: kram Gottfrieda Siegla, według makiety „Kram Gottfrieda Siegla”.
## Po lewej kupiec stoi w swoim kramie (tło assets/ui/koszary/sklep.jpg), pod nim tabliczka z imieniem i pergamin
## z jego słowami; po prawej towar w złotej ramie - zawsze broń, pancerz i wstęga ochronna plus okazje z dostawy.
## Wszystkie napisy są tekstem gry (data/items.json -> sklep.kupiec i sklep.teksty), żadnego nie ma na obrazkach.
## Miniaturki przedmiotów (Gk.miniatura) są wspólne ze Sklepem, Ekwipunkiem i kartą postaci.

const TLO := "res://assets/ui/koszary/sklep.jpg"
const TLO_ROZMIAR := Vector2(1672, 941)
const TLO_KRAM_X := 470.0        # w tle kupiec stoi na lewo od tej linii (piksele obrazka)

static func tekst(klucz: String, domyslny: String = "") -> String:
	return str(Data.items.get("sklep", {}).get("teksty", {}).get(klucz, domyslny))

static func buduj(k: BarracksScene, c: Control, _p: Dictionary) -> void:
	var cfg: Dictionary = Data.items.get("sklep", {})
	var kupiec: Dictionary = cfg.get("kupiec", {})
	var oferta := Game.sklep_oferta()
	var h: HBoxContainer = k.pelny(Gk.hb(14), c)

	# ---- kupiec: w tle stoi w swoim kramie, tu tylko tabliczka i jego słowa
	var lewa := Gk.vb(10)
	lewa.name = "kupiec_kolumna"
	# szerokość kolumny = miejsce, które kupiec zajmuje na tle przy obecnym rozmiarze ekranu
	var ekran := k.get_viewport_rect().size
	var sk := maxf(ekran.x / TLO_ROZMIAR.x, ekran.y / TLO_ROZMIAR.y)
	lewa.custom_minimum_size = Vector2(clampf(TLO_KRAM_X * sk - 24.0, 300.0, 470.0), 0)
	if ResourceLoader.exists(TLO):
		lewa.add_child(Gk.rozpor(0, 10))
		lewa.get_child(0).size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:        # bez tła: sam portret kupca, jak dawniej
		var tex := Gk.tekstura(str(kupiec.get("grafika", "")))
		if tex != null:
			var obraz := TextureRect.new()
			obraz.name = "kupiec"
			obraz.texture = tex
			obraz.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			obraz.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			obraz.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			obraz.size_flags_vertical = Control.SIZE_EXPAND_FILL
			obraz.mouse_filter = Control.MOUSE_FILTER_IGNORE
			lewa.add_child(obraz)
		else:
			lewa.add_child(Gk.rozciagnij(Ikona.nowa("skrzynia", 120.0, Gk.ZLOTO_C), false, true))
	var tab := Gk.tabliczka(str(kupiec.get("imie", "Kupiec")), str(kupiec.get("tytul", "")))
	tab.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tab.custom_minimum_size = Vector2(minf(lewa.custom_minimum_size.x - 30.0, 330.0), 0)
	lewa.add_child(tab)
	var wszystko_kupione := true
	for id in oferta:
		if not Game.sklep_kupiony(str(id)):
			wszystko_kupione = false
	var slowa := Gk.pergamin_z_pieczecia(str(kupiec.get("wyprzedane" if wszystko_kupione else "powitanie", "")), 16)
	slowa.name = "slowa_kupca"
	var st: StyleBoxFlat = slowa.get_theme_stylebox("panel").duplicate()
	st.content_margin_right = 34
	st.content_margin_bottom = 22
	slowa.add_theme_stylebox_override("panel", st)
	lewa.add_child(slowa)
	h.add_child(lewa)

	# ---- towar
	var prawa := Gk.rama(14.0)
	prawa.name = "towar"
	prawa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pv := Gk.vb(10)
	prawa.add_child(Gk.przewijany(pv))
	var g := Gk.hb(16)
	var dost := Gk.tytul(tekst("dostawa", "Dostawa nr %d") % Game.sklep_dostawa(), 24, Gk.ZLOTO_J)
	dost.name = "sklep_dostawa"
	g.add_child(dost)
	var info := Gk.tekst(tekst("dostawa_opis"), 16, Gk.TEKST)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.add_child(info)
	pv.add_child(g)

	var stale: Array = cfg.get("stale", [])
	var na_kramie: Array = []
	var okazje: Array = []
	for id in oferta:
		(na_kramie if stale.has(str(Data.item(str(id)).get("slot", ""))) else okazje).append(str(id))
	pv.add_child(Gk.wstega(tekst("zawsze", "Zawsze na kramie")))
	for id in na_kramie:
		pv.add_child(_pozycja(k, id))
	if not okazje.is_empty():
		pv.add_child(Gk.wstega(tekst("okazje", "Okazje z tej dostawy")))
		for id in okazje:
			pv.add_child(_pozycja(k, id))
	h.add_child(prawa)

## Jeden przedmiot na kramie: miniaturka, nazwa, rodzaj, cechy, dla kogo i opis, cena i przycisk zakupu.
static func _pozycja(k: BarracksScene, item_id: String) -> Control:
	var it := Data.item(item_id)
	var kupiony := Game.sklep_kupiony(item_id)
	var cena := Game.cena(item_id)
	var stac := int(Game.state["korony"]) >= cena
	var kol: Color = Gk.RZADKOSC.get(str(it.get("rzadkosc", "common")), Gk.ZLOTO_C)
	var p := PanelContainer.new()
	p.name = "oferta_" + item_id
	var s := Gk.sb(Color(0.15, 0.065, 0.055, 0.6 if kupiony else 0.96), Gk.ZLOTO_C if kupiony else Gk.ZLOTO.darkened(0.15), 2, 8.0, 3)
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 4
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.draw.connect(func(): p.draw_rect(Rect2(Vector2(4, 4), p.size - Vector2(8, 8)), Color(Gk.ZLOTO.r, Gk.ZLOTO.g, Gk.ZLOTO.b, 0.18), false, 1.0))
	var h := Gk.hb(14)
	p.add_child(h)
	h.add_child(Gk.miniatura(it, Vector2(128, 88), kupiony))
	var v := Gk.vb(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var gl := Gk.hb(10)
	var n := Gk.tytul(str(it.get("nazwa", item_id)), 24, Gk.PRZYG if kupiony else Gk.TEKST)
	n.name = "nazwa"
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gl.add_child(n)
	var od := Gk.odznaka(str(Data.items.get("nazwy_slotow", {}).get(str(it.get("slot", "")), "")), Gk.ZLOTO_C if kupiony else Gk.ZLOTO)
	od.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gl.add_child(od)
	v.add_child(gl)
	var cechy := Gk.gruby(KW.opis_cech(it), 18, Gk.PRZYG if kupiony else Color(0.98, 0.78, 0.30))
	cechy.name = "cechy"
	v.add_child(cechy)
	var op := Gk.tekst(_dla_kogo(it) + "  ·  " + str(it.get("opis", "")), 15, Gk.PRZYG if kupiony else Gk.TEKST.darkened(0.08))
	op.name = "opis"
	v.add_child(op)
	h.add_child(v)

	var pr := Gk.vb(6)
	pr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pr.custom_minimum_size = Vector2(150, 0)
	var c := Gk.waluta("korona", str(cena), Gk.PRZYG if (kupiony or not stac) else Gk.ZLOTO_J, 22)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	pr.add_child(c)
	if kupiony:
		var ok := Gk.odznaka(tekst("kupione", "Kupione"), Gk.ZIELEN)
		ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pr.add_child(ok)
	else:
		var b := Gk.przycisk(tekst("kup", "Kup"), func():
			if Game.kup_przedmiot(item_id):
				Audio.play("coin")
				k.odswiez(tekst("kupiono", "Kupiono: %s.") % str(it.get("nazwa", ""))), stac, 150.0, 46.0, "korona")
		b.name = "btn_kup_" + item_id
		b.add_theme_font_size_override("font_size", 22)
		b.disabled = not stac
		if not stac:
			b.tooltip_text = tekst("brakuje", "Brakuje %d koron") % (cena - int(Game.state["korony"]))
		pr.add_child(b)
	h.add_child(pr)
	return p

## "Dla każdego" albo imiona bohaterów, którzy mogą to nosić (nieobecni w Gwardii - w nawiasie).
static func _dla_kogo(it: Dictionary) -> String:
	var tylko: Array = it.get("tylko", [])
	if tylko.is_empty():
		return tekst("dla_kazdego", "Dla każdego")
	var imiona: Array = []
	for id in tylko:
		var im := str(Data.hero(str(id)).get("imie", id))
		imiona.append(im if Game.ma(str(id)) else "(%s)" % im)
	return tekst("dla", "Dla: ") + ", ".join(imiona)
