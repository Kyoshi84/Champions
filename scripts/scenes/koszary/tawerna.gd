class_name KTawerna
extends RefCounted
## 9. Tawerna „Tłusty Prosiak”: lista bohaterów do zwerbowania -> pełna karta postaci najemnika -> rekrutacja za korony.

static func do_wynajecia() -> Array:
	var out: Array = []
	for id in Data.hero_ids():
		if not Game.ma(id) and str(Data.hero(id).get("odblokowanie", {}).get("typ", "")) == "sklep":
			out.append(str(id))
	return out

static func buduj(k: BarracksScene, c: Control, _p: Dictionary) -> void:
	var v: VBoxContainer = k.pelny(Gk.vb(12), c)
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
