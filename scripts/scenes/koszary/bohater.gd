class_name KBohater
extends RefCounted
## 3. Karta postaci - dwustronicowa księga wzorowana na papierowej karcie WFRP.
## Strona I  - lewa: Postać (zdrowie nad pełną sylwetką, sloty wyposażenia po bokach), Szczegóły osobiste, Służba;
##             prawa: Profil postaci, Doświadczenie, Walka.
## Strona II - lewa: lista umiejętności, talentów i gałęzi specjalizacji (nawigacja, własne przewijanie);
##             prawa: panel szczegółów zaznaczonego elementu - wartości liczone z danych i wzorów walki (KOpisUm).
## Pod stronami: poprzedni / ekwipunek / następny bohater i przełącznik stron. Trening, ekwipunek i formacja to osobne ekrany.
## Ta sama karta służy w Tawernie jako podgląd najemnika (bohater jeszcze nie w Gwardii): pokazuje go na poziomie 1
## z ekwipunkiem startowym, zamiast treningu i ekwipunku ma przycisk werbunku, strzałki przechodzą po najemnikach.

## Sloty wyposażenia rozstawione wokół postaci jak lokacje trafień na karcie WFRP.
const LEWE := ["helm", "bron", "rekawice", "eliksir"]
const PRAWE := ["zbroja", "dodatek", "amulet", "wstega"]
const RODZAJ_ATAKU := {"wrecz": "Wręcz", "dystans": "Dystansowy", "magia": "Magiczny"}
const KOLOR_ULT := Color(0.86, 0.20, 0.15)
const KOLOR_TALENT := Color(0.55, 0.78, 0.86)

static func buduj(k: BarracksScene, c: Control, p: Dictionary) -> void:
	var id := str(p.get("id", ""))
	var wolny := not Game.ma(id)
	if Data.hero(id).is_empty():
		k.pelny(Gk.tekst("Nie ma takiego bohatera.", 20), c)
		return
	var strona := int(p.get("strona", 1))
	var ramka: VBoxContainer = k.pelny(Gk.vb(8), c)
	var strony := Gk.hb(0)
	strony.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lewa := Gk.hb(8)
	var prawa := Gk.vb(6)
	for v in [lewa, prawa]:
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lewa.name = "strona_lewa"
	prawa.name = "strona_prawa"
	strony.add_child(lewa)
	strony.add_child(_grzbiet())
	strony.add_child(prawa)
	if strona == 2:
		ramka.add_child(strony)
		_umiejetnosci(k, p, id, lewa, prawa)
	else:
		var przew := Gk.przewijany(strony)      # na niskich ekranach strona I przewija się w całości
		przew.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ramka.add_child(przew)
		_strona_lewa(k, lewa, id)
		_strona_prawa(k, prawa, id)
	ramka.add_child(_dol(k, p, id, strona))
	if wolny:
		ramka.add_child(_werbunek(k, id))

## Grzbiet księgi między stronami: podwójna złota linia z rombami.
static func _grzbiet() -> Control:
	var g := Control.new()
	g.name = "grzbiet"
	g.custom_minimum_size = Vector2(18, 0)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.draw.connect(func():
		var x := g.size.x * 0.5
		var h := g.size.y
		g.draw_rect(Rect2(x - 3, 6, 6, h - 12), Color(0, 0, 0, 0.55))
		g.draw_line(Vector2(x - 3, 6), Vector2(x - 3, h - 6), Gk.ZLOTO_C, 1.0)
		g.draw_line(Vector2(x + 3, 6), Vector2(x + 3, h - 6), Gk.ZLOTO_C, 1.0)
		for f in [0.08, 0.5, 0.92]:
			var r := Vector2(x, h * f)
			g.draw_colored_polygon(PackedVector2Array([r + Vector2(0, -6), r + Vector2(5, 0), r + Vector2(0, 6), r + Vector2(-5, 0)]), Gk.ZLOTO))
	return g

static func _poziom(id: String) -> int:
	return Game.poziom(id) if Game.ma(id) else 1

## Ekwipunek bohatera; najemnik z Tawerny pokazuje ten, z którym przyjdzie do Gwardii.
static func ekwipunek(id: String) -> Dictionary:
	return Game.ekwipunek(id) if Game.ma(id) else Data.hero(id).get("ekwipunek", {})

static func zestaw(id: String) -> Dictionary:
	return Game.zestaw(id) if Game.ma(id) else Progression.zbuduj(Data.hero(id), 1, "", ekwipunek(id))

## Przycisk „Formacja” z karty: gdy kartę otwarto z ekranu formacji, wraca tam z tym bohaterem wybranym
## (zamiast dokładać kolejny ekran na stos), inaczej otwiera formację.
static func do_formacji(k: BarracksScene, id: String) -> void:
	if k.stos.size() >= 2 and str(k.stos[k.stos.size() - 2][0]) in ["formacja", "formacja_areny"]:
		k.stos[k.stos.size() - 2][1]["sel"] = id
		k.wroc()
	else:
		k.idz("formacja", {"sel": id})

## Pasek pod stronami: poprzedni bohater, ekwipunek, następny bohater | przełącznik stron.
static func _dol(k: BarracksScene, p: Dictionary, id: String, strona: int) -> Control:
	var dol := Gk.hb(8)
	var wolny := not Game.ma(id)
	var moi: Array = KTawerna.do_wynajecia() if wolny else []
	if not wolny:
		for hid in Data.hero_ids():
			if Game.ma(hid):
				moi.append(hid)
	if not moi.has(id):
		moi = [id]
	var i := moi.find(id)
	var poprz: String = moi[(i - 1 + moi.size()) % moi.size()]
	var nast: String = moi[(i + 1) % moi.size()]
	var lewa := Gk.hb(8)
	lewa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bp := Gk.przycisk("", func():
		p["id"] = poprz
		p.erase("wybor")
		k.odswiez(), false, 52.0, 40.0, "wstecz")
	bp.name = "btn_poprzedni"
	bp.disabled = moi.size() < 2
	lewa.add_child(bp)
	if wolny:
		var wy := Gk.tekst("Ekwipunek startowy  (%d/%d)" % [ekwipunek(id).size(), Data.items.get("sloty", []).size()], 16, Gk.PRZYG, false)
		wy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lewa.add_child(wy)
	else:
		var be := Gk.przycisk("Ekwipunek  (%d/%d)" % [Game.ekwipunek(id).size(), Data.items.get("sloty", []).size()],
			func(): k.idz("ekwipunek", {"id": id}), false, 0.0, 40.0, "sakwa")
		be.name = "btn_ekwipunek"
		be.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lewa.add_child(be)
	var bn := Gk.przycisk("", func():
		p["id"] = nast
		p.erase("wybor")
		k.odswiez(), false, 52.0, 40.0, "dalej")
	bn.name = "btn_nastepny"
	bn.disabled = moi.size() < 2
	lewa.add_child(bn)
	dol.add_child(lewa)
	var odstep := Control.new()
	odstep.custom_minimum_size = Vector2(18, 0)
	dol.add_child(odstep)
	var b := Gk.przycisk("Strona I: karta postaci" if strona == 2 else "Strona II: umiejętności i talenty", func():
		p["strona"] = 1 if strona == 2 else 2
		k.odswiez(), false, 0.0, 40.0, "wstecz" if strona == 2 else "ksiega")
	b.name = "btn_strona"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dol.add_child(b)
	return dol

## Pasek werbunku pod kartą najemnika: cena, stan sakiewki i przycisk.
static func _werbunek(k: BarracksScene, id: String) -> Control:
	var def := Data.hero(id)
	var pas := Gk.rama(8.0, 0.9)
	var dol := Gk.hb(12)
	pas.add_child(dol)
	var koszt := Game.koszt_zakupu(id)
	dol.add_child(Gk.waluta("korona", "%d koron" % koszt, Gk.ZLOTO_J, 20))
	var info := Gk.tekst("", 16, Gk.PRZYG, false)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dol.add_child(info)
	var b := Gk.przycisk("Zwerbuj · %d koron" % koszt, func():
		if Game.kup(id):
			Audio.play("coin")
			k.stos.pop_back()
			k.idz("bohater", {"id": id})
			k.odswiez("%s dołącza do Szkarłatnej Gwardii.%s" % [str(def["imie"]),
				"" if Game.pole_bohatera(id) != -1 else " Czeka w rezerwie — w szyku nie ma wolnego miejsca."]), true, 340.0, 54.0, "korona")
	b.name = "btn_rekrutuj"
	b.add_theme_font_size_override("font_size", 20)
	if not Game.moze_kupic(id):
		info.text = KTawerna.warunek(id) if KTawerna.warunek(id) != "" else "Brakuje %d koron. Korony zdobywasz w misjach." % maxi(0, koszt - int(Game.state["korony"]))
		info.add_theme_color_override("font_color", Gk.SZKARLAT_J)
		b.disabled = true
	else:
		info.text = "Po werbunku trafi do szyku, jeśli jest wolne miejsce — inaczej do rezerwy."
	dol.add_child(b)
	return pas

# ================================================================ STRONA I
# ---------------------------------------------------------------- lewa strona: Postać | Szczegóły osobiste, Służba
static func _strona_lewa(k: BarracksScene, lewa: HBoxContainer, id: String) -> void:
	var def := Data.hero(id)
	var kol_a := Gk.vb(6)
	var kol_b := Gk.vb(6)
	for kol in [[kol_a, 0.92, 270.0], [kol_b, 1.08, 290.0]]:
		var v: VBoxContainer = kol[0]
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_stretch_ratio = kol[1]
		v.custom_minimum_size = Vector2(kol[2], 0)
		lewa.add_child(v)

	# Postać: zdrowie bezpośrednio nad sylwetką, sloty wyposażenia po bokach postaci
	var s := KKarta.sekcja("Postać", 6)
	s[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	s[1].size_flags_vertical = Control.SIZE_EXPAND_FILL
	s[1].add_child(_zdrowie(k, id))
	var fig := Gk.sylwetka(id, Vector2(200, 250), Gk.stan_bohatera(id))
	fig.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fig.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s[1].add_child(fig)
	s[1].add_child(_sloty(k, id, LEWE))
	s[1].add_child(_sloty(k, id, PRAWE))
	kol_a.add_child(s[0])

	# Szczegóły osobiste: imię, rasa i profesje oraz dane z karty WFRP
	var kd: Dictionary = def.get("karta", {})
	var s2 := KKarta.sekcja("Szczegóły osobiste")
	s2[1].add_child(KKarta.pole("Imię", str(def.get("imie", id)), Gk.ZLOTO_J, 18))
	s2[1].add_child(KKarta.pole("Rasa", str(kd.get("rasa", "—"))))
	s2[1].add_child(KKarta.pole("Obecna profesja", str(def.get("tytul", def.get("profesja", "")))))
	s2[1].add_child(KKarta.pole("Poprzednia profesja", str(kd.get("profesja_poprzednia", "—"))))
	s2[1].add_child(KKarta.dwa_pola(KKarta.pole("Wiek", str(kd.get("wiek", "—"))), KKarta.pole("Płeć", str(kd.get("plec", "—")))))
	s2[1].add_child(KKarta.dwa_pola(KKarta.pole("Oczy", str(kd.get("oczy", "—"))), KKarta.pole("Waga", str(kd.get("waga", "—")))))
	s2[1].add_child(KKarta.dwa_pola(KKarta.pole("Włosy", str(kd.get("wlosy", "—"))), KKarta.pole("Wzrost", str(kd.get("wzrost", "—")))))
	s2[1].add_child(KKarta.pole("Znak gwiezdny", str(kd.get("znak", "—"))))
	s2[1].add_child(KKarta.pole("Rodzeństwo", str(kd.get("rodzenstwo", "—"))))
	s2[1].add_child(KKarta.pole("Miejsce urodzenia", str(kd.get("urodzony", "—"))))
	s2[1].add_child(KKarta.pole("Znaki szczególne", str(kd.get("znaki", "—"))))
	kol_b.add_child(s2[0])

	# Służba
	var wolny := not Game.ma(id)
	var s3 := KKarta.sekcja("Służba")
	s3[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	var kamp := "—"
	for kp in Data.campaigns():
		kamp = str(kp.get("nazwa", "—"))
		var reszta := kamp.split(": ", false, 1)
		if reszta.size() == 2:
			kamp = reszta[1]
		break
	# oddział ze znakiem, stopień lub funkcja, prawo do dowodzenia
	var oddz := Rozkaz.oddzial_bohatera(id)
	var ow := Gk.hb(6)
	ow.add_child(KKarta.pole("Oddział", str(Rozkaz.oddzial(oddz).get("nazwa", "bez oddziału")), Gk.ZLOTO_J if oddz != "" else Gk.PRZYG))
	ow.name = "pole_oddzial"
	if oddz != "":
		ow.add_child(Gk.znak_oddzialu(oddz, 24.0))
	s3[1].add_child(ow)
	var dow := KKarta.pole("Dowodzenie", "tak" if Rozkaz.uprawniony(id) else "nie", Gk.ZIELEN if Rozkaz.uprawniony(id) else Gk.PRZYG)
	dow.name = "pole_dowodzenie"
	dow.tooltip_text = "Może zostać wybrany na dowódcę drużyny" if Rozkaz.uprawniony(id) else "Nie może zostać dowódcą drużyny"
	s3[1].add_child(KKarta.dwa_pola(KKarta.pole("Stopień" if KDowodca.funkcja(id) in ["Kapitan", "Porucznik", "Gwardzista", "Gwardzistka"] else "Funkcja", KDowodca.funkcja(id) if oddz != "" else "—"), dow))
	var pk := KKarta.pole("Kampania", kamp, Gk.TEKST, 15)
	pk.size_flags_stretch_ratio = 2.3
	s3[1].add_child(KKarta.dwa_pola(pk, KKarta.pole("Rok", "2522", Gk.TEKST, 15)))
	s3[1].add_child(KKarta.pole("Rola", ", ".join(def.get("role", []))))
	var szyk := Gk.hb(8)
	szyk.add_child(KKarta.pole("Miejsce w szyku", "Czeka w Tawernie" if wolny else KW.miejsce(id), Gk.ZLOTO if Game.pole_bohatera(id) != -1 else Gk.PRZYG))
	if not wolny:
		var bf := Gk.przycisk("Formacja", func(): do_formacji(k, id), false, 112.0, 30.0)
		bf.name = "btn_formacja"
		bf.add_theme_font_size_override("font_size", 15)
		szyk.add_child(bf)
	s3[1].add_child(szyk)
	kol_b.add_child(s3[0])

## Stan zdrowia nad sylwetką: pasek z aktualnym i maksymalnym HP, stan (ranny / lazaret) i leczenie za korony.
static func _zdrowie(k: BarracksScene, id: String) -> Control:
	var def := Data.hero(id)
	var v := Gk.vb(3)
	v.name = "zdrowie"
	var pasek := Gk.pasek_hp(id, 22.0)
	pasek.name = "pasek_zdrowia"
	pasek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(pasek)
	var zdr := Gk.hb(8)
	var st := Gk.tekst(_status(id), 13, KW.kolor_zdrowia(id), false)
	st.clip_text = true
	st.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	zdr.add_child(st)
	var lecz: Button = null
	if Game.ma(id) and (Game.polegly(id) or Game.ranny(id)):
		lecz = Gk.przycisk("", func():
			if Game.ulecz(id):
				Audio.play("coin")
				k.odswiez("%s wraca do pełni sił." % str(def.get("imie", id))), false, 108.0, 28.0, "krzyz")
		lecz.name = "btn_ulecz"
		lecz.add_theme_font_size_override("font_size", 14)
		zdr.add_child(lecz)
	v.add_child(zdr)
	var odswiez := func():
		pasek.queue_redraw()
		st.text = _status(id)
		if lecz != null:
			lecz.text = "%s · %d" % ["Postaw" if Game.polegly(id) else "Lecz", Game.koszt_leczenia(id)]
			lecz.tooltip_text = "%s za %d koron" % ["Postaw na nogi" if Game.polegly(id) else "Opatrz rany", Game.koszt_leczenia(id)]
			lecz.disabled = not Game.moze_uleczyc(id)
	odswiez.call()
	k.zywe.append(odswiez)
	return v

static func _status(id: String) -> String:
	if Game.polegly(id):
		return "Poległy · lazaret " + Gk.czas(Game.czas_do_zdrowia(id))
	if Game.ranny(id):
		return "Ranny · zdrowy za " + Gk.czas(Game.czas_do_zdrowia(id))
	return "Zdrowy"

## Rząd slotów wyposażenia pod sylwetką: ikona przedmiotu (lub slotu), nazwa w podpowiedzi; dotknięcie otwiera ekwipunek.
static func _sloty(k: BarracksScene, id: String, lista: Array) -> HBoxContainer:
	var v := Gk.hb(4)
	var nazwy: Dictionary = Data.items.get("nazwy_slotow", {})
	var ekw := ekwipunek(id)
	var wolny := not Game.ma(id)
	for slot in lista:
		var it := Data.item(str(ekw.get(slot, "")))
		var nazwa_slotu := str(nazwy.get(slot, slot)).split(" /")[0]
		var krotka := nazwa_slotu.split(" ")[0]
		var karta := Gk.karta(func():
			if not wolny:
				k.idz("ekwipunek", {"id": id, "slot": slot}), false, 4.0)
		karta[1].name = "karta_slot_" + slot
		karta[1].tooltip_text = "%s: %s" % [nazwa_slotu, ("%s\n%s" % [str(it.get("nazwa", "")), KW.opis_cech(it)]) if not it.is_empty() else "pusty - dotknij, żeby coś założyć"]
		karta[0].custom_minimum_size = Vector2(58, 0)
		karta[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var w := Gk.vb(1)
		var n := Gk.gruby(krotka.to_upper(), 10, Gk.ZLOTO if not it.is_empty() else Gk.PRZYG)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.clip_text = true
		w.add_child(n)
		var ik: Control = Ikona.nowa(slot, 30.0, Color(0.35, 0.3, 0.26)) if it.is_empty() else Gk.miniatura(it, Vector2(48, 34))
		ik.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		w.add_child(ik)
		Gk.do_karty(karta, w)
		v.add_child(karta[0])
	return v

# ---------------------------------------------------------------- prawa strona: Profil postaci, Doświadczenie, Walka
static func _strona_prawa(k: BarracksScene, v: VBoxContainer, id: String) -> void:
	var def := Data.hero(id)
	var wolny := not Game.ma(id)
	var z := zestaw(id)

	var s1 := KKarta.sekcja("Profil postaci", 6)
	var start := Progression.zbuduj(def, 1, "", {})
	var c0: Dictionary = start["cechy"]
	var c1: Dictionary = z["cechy"]
	var glowne: Array = []
	for kc in ["WW", "US", "K", "Odp", "Zr", "Int", "SW", "Op", "CP", "Ogd"]:
		glowne.append([KW.cecha(kc), str(KW.CECHY_OPIS[kc]), roundf(float(c0.get(kc, 0))), roundf(float(c1.get(kc, 0))), "%d", true])
	s1[1].add_child(KKarta.tabela_profilu("Główne", glowne))
	var typ := str(def.get("atak", {}).get("typ", "wrecz"))
	var czas := float(def.get("atak", {}).get("czas", 5.0))
	var dodatkowe := [
		["Żyw", "Żywotność", float(c0.get("Zyw", 0)), float(c1.get("Zyw", 0)), "%.1f", true],
		["HP", "Punkty życia = Żyw × 10", roundf(Wfrp.max_hp(c0)), roundf(Wfrp.max_hp(c1)), "%d", true],
		["S", "Siła = K / 5, dodawana do obrażeń", Wfrp.sila(c0), Wfrp.sila(c1), "%.1f", true],
		["Sz", "Szybkość: cykl ataku = czas broni × 4 / Sz", roundf(float(c0.get("Sz", 4))), roundf(float(c1.get("Sz", 4))), "%d", true],
		["A", "Ataki: ciosów w jednym cyklu", float(Wfrp.ataki(c0)), float(Wfrp.ataki(c1)), "%d", true],
		["Panc.", "Pancerz = Wt + zbroja; zatrzymuje ten procent obrażeń fizycznych",
			roundf(Wfrp.redukcja(Wfrp.pancerz(c0, float(start["pancerz"]))) * 100.0), roundf(Wfrp.redukcja(Wfrp.pancerz(c1, float(z["pancerz"]))) * 100.0), "%d%%", true],
		["Kryt.", "Szansa krytyka (%s/3)" % Wfrp.cecha_krytyka(typ), roundf(Wfrp.szansa_krytyka(typ, c0) * 100.0), roundf(Wfrp.szansa_krytyka(typ, c1) * 100.0), "%d%%", true],
		["×Kryt", "Siła krytyka = 1,5 + Zr/100", Wfrp.sila_krytyka(c0), Wfrp.sila_krytyka(c1), "%.2f", true],
		["Cykl", "Sekundy między cyklami ataku (mniej = szybciej)", Wfrp.czas_ataku(czas, c0), Wfrp.czas_ataku(float(z["atak"].get("czas", czas)), c1), "%.1f", false]]
	s1[1].add_child(KKarta.tabela_profilu("Dodatkowe", dodatkowe))
	v.add_child(s1[0])

	var dw := Gk.hb(8)
	dw.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(dw)

	# Doświadczenie: poziom z paskiem postępu, wydane korony, koszt kolejnego poziomu i awans
	var s2 := KKarta.sekcja("Doświadczenie")
	s2[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s2[0].size_flags_stretch_ratio = 0.85
	var poz := _poziom(id)
	var maks := Progression.max_poziom()
	var wydane := 0
	for i in range(1, poz):
		wydane += Progression.koszt_poziomu(i)
	s2[1].add_child(KKarta.pole("Poziom", "%d / %d" % [poz, maks], Gk.ZLOTO_J))
	s2[1].add_child(_postep(poz, maks))
	s2[1].add_child(KKarta.pole("Wydano", "%d koron" % wydane))
	s2[1].add_child(KKarta.pole("Kolejny poziom", "poziom maksymalny" if poz >= maks else "%d koron" % Game.koszt_awansu(id),
		Gk.ZIELEN if Game.moze_awansowac(id) else Gk.TEKST))
	var sp: Dictionary = def.get("specjalizacja", {})
	if not sp.is_empty() and not wolny:
		var gal := Progression.galaz(def, Game.spec(id))
		var wyb := Progression.moze_wybrac_spec(def, poz, Game.spec(id))
		s2[1].add_child(KKarta.pole("Specjalizacja", str(gal["nazwa"]) if not gal.is_empty() else ("do wyboru" if wyb else "od poziomu %d" % int(sp.get("prog", 10))),
			Gk.ZIELEN if not gal.is_empty() or wyb else Gk.PRZYG))
	if not wolny:
		var moze := Game.moze_awansowac(id) or Progression.moze_wybrac_spec(def, poz, Game.spec(id))
		var bt := Gk.przycisk("Awans i trening", func(): k.idz("rozwoj", {"id": id}), moze, 0.0, 34.0, "awans")
		bt.name = "btn_rozwoj"
		bt.add_theme_font_size_override("font_size", 15)
		s2[1].add_child(bt)
	dw.add_child(s2[0])

	# Walka: parametry z tych samych wzorów co symulacja walki
	var s3 := KKarta.sekcja("Walka")
	s3[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s3[0].size_flags_stretch_ratio = 1.15
	var atak: Dictionary = z["atak"]
	var rodzaj := str(atak.get("typ", "wrecz"))
	var mn := 1.0
	for s in z["wszystkie"]:
		if s["odblokowana"] and str(s.get("typ", "")) == "atak_mnoznik":
			mn *= float(s.get("mnoznik", 1.0))
	var obr := Wfrp.obrazenia(rodzaj, float(atak.get("bron", 1.0)), c1, {}, 0.0, mn)
	var ile := Wfrp.ataki(c1)
	var panc := Wfrp.pancerz(c1, float(z["pancerz"]))
	s3[1].add_child(KKarta.pole("Atak", "%s  (%s)" % [str(atak.get("nazwa", "")), str(RODZAJ_ATAKU.get(rodzaj, rodzaj)).to_lower()]))
	s3[1].add_child(KKarta.pole("Obrażenia", "%d  (krytyk %d)" % [roundi(obr), roundi(obr * Wfrp.sila_krytyka(c1))], Gk.ZLOTO_J))
	s3[1].add_child(KKarta.pole("Czas między atakami", "%.1f s%s" % [Wfrp.czas_ataku(float(atak.get("czas", 5.0)), c1), "  ×%d ciosy" % ile if ile > 1 else ""]))
	var p_t := KKarta.pole("Pancerz", "%s PP  (−%d%% obrażeń fiz.)" % [KW._liczba(panc), roundi(Wfrp.redukcja(panc) * 100.0)])
	p_t.tooltip_text = "Pancerz = Wt + zbroja; zatrzymuje ten procent obrażeń fizycznych (magia, ogień i trucizna go omijają)"
	s3[1].add_child(p_t)
	s3[1].add_child(KKarta.pole("Krytyk", "%d%% szans (z %s), ×%.2f (ze Zr)" % [roundi(Wfrp.szansa_krytyka(rodzaj, c1) * 100.0), Wfrp.cecha_krytyka(rodzaj), Wfrp.sila_krytyka(c1)]))
	s3[1].add_child(KKarta.pole("Zasięg", "tylko z przedniego rzędu" if rodzaj == "wrecz" else ("każdy wróg; omija pancerz, chroni SW" if rodzaj == "magia" else "każdy wróg na polu")))
	if float(z.get("odp_ogluszenie", 0.0)) > 0.0:
		s3[1].add_child(KKarta.pole("Odporność", "ogłuszenie krótsze o %d%%" % roundi(float(z["odp_ogluszenie"]) * 100.0)))
	dw.add_child(s3[0])

## Pasek postępu poziomów (1…maks).
static func _postep(poz: int, maks: int) -> Control:
	var c := Control.new()
	c.name = "postep_poziomu"
	c.custom_minimum_size = Vector2(0, 12)
	c.tooltip_text = "Poziom %d z %d" % [poz, maks]
	c.draw.connect(func():
		var r := Rect2(Vector2(0, 2), Vector2(c.size.x, 8))
		c.draw_rect(r, Color(0, 0, 0, 0.55))
		c.draw_rect(Rect2(r.position, Vector2(r.size.x * float(poz) / float(maxi(1, maks)), r.size.y)), Gk.ZLOTO)
		for i in range(1, maks):
			var x := r.size.x * float(i) / float(maks)
			c.draw_line(Vector2(x, r.position.y), Vector2(x, r.end.y), Color(0, 0, 0, 0.5), 1.0)
		c.draw_rect(r, Gk.ZLOTO_C, false, 1.0))
	return c

# ================================================================ STRONA II
## Elementy listy: umiejętności, talenty i gałęzie specjalizacji - [klucz, grupa, dane].
static func elementy(id: String) -> Array:
	var def := Data.hero(id)
	var z := zestaw(id)
	var out: Array = []
	if Rozkaz.uprawniony(id):               # osobna kategoria tylko u trzech dowódców
		var r := Rozkaz.bohatera(id).duplicate()
		r["typ"] = "rozkaz"
		out.append(["r:" + str(def["rozkaz"]), "rozkaz", r])
	for grupa in ["umiejetnosci", "talenty"]:
		for s in z["wszystkie"]:
			if KOpisUm.talent(s) == (grupa == "talenty"):
				out.append(["u:" + str(s.get("id", "")), grupa, s])
	var sp: Dictionary = def.get("specjalizacja", {})
	for g in sp.get("galezie", []):
		out.append(["s:" + str(g.get("id", "")), "specjalizacja", g])
	return out

static func _odblokowany(id: String, e: Array) -> bool:
	if str(e[1]) == "specjalizacja":
		return Game.spec(id) == str(e[2].get("id", ""))
	if str(e[1]) == "rozkaz":
		return true
	return bool(e[2]["odblokowana"])

static func _prog(id: String, e: Array) -> int:
	if str(e[1]) == "specjalizacja":
		return int(Data.hero(id).get("specjalizacja", {}).get("prog", 10))
	return int(e[2].get("prog", 1))

static func _umiejetnosci(k: BarracksScene, p: Dictionary, id: String, lewa: HBoxContainer, prawa: VBoxContainer) -> void:
	var lista_e := elementy(id)
	# zaznaczenie: zapamiętane albo pierwsza odblokowana umiejętność (albo pierwszy element)
	var wybor := str(p.get("wybor", ""))
	if lista_e.filter(func(e): return str(e[0]) == wybor).is_empty():
		wybor = ""
		for e in lista_e:
			if _odblokowany(id, e) and str(e[1]) != "rozkaz":
				wybor = str(e[0])
				break
		if wybor == "" and not lista_e.is_empty():
			wybor = str(lista_e[0][0])
	p["wybor"] = wybor

	var s := KKarta.sekcja("Umiejętności i talenty", 4)
	s[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	s[1].size_flags_vertical = Control.SIZE_EXPAND_FILL
	lewa.add_child(s[0])
	var lista := Gk.vb(5)
	var sc := Gk.przewijany(lista)
	sc.name = "lista_umiejetnosci"
	s[1].add_child(sc)
	s[1].add_child(_legenda())

	var sd := KKarta.sekcja("Szczegóły", 6)
	sd[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	sd[1].size_flags_vertical = Control.SIZE_EXPAND_FILL
	var panel := Gk.vb(8)
	panel.name = "panel_szczegolow"
	var sp_sc := Gk.przewijany(panel)
	sd[1].add_child(sp_sc)
	prawa.add_child(sd[0])

	var karty := {}
	var pokaz := func(klucz: String) -> void:
		p["wybor"] = klucz
		for kk in karty:
			_styl_elementu(karty[kk], kk == klucz, id, lista_e.filter(func(e): return str(e[0]) == kk)[0])
		for n in panel.get_children():
			n.queue_free()
		for e in lista_e:
			if str(e[0]) == klucz:
				_szczegoly(panel, id, e)
		sp_sc.scroll_vertical = 0
	var nazwy_grup := {"rozkaz": "Rozkaz dowódczy", "umiejetnosci": "Umiejętności", "talenty": "Talenty", "specjalizacja": "Specjalizacja"}
	var ostatnia := ""
	for e in lista_e:
		if str(e[1]) != ostatnia:
			ostatnia = str(e[1])
			lista.add_child(_naglowek_grupy(str(nazwy_grup[ostatnia]), ostatnia == "specjalizacja", id))
		var klucz := str(e[0])
		var karta := _element(id, e, func(): pokaz.call(klucz))
		karty[klucz] = karta
		lista.add_child(karta[0])
	if lista_e.is_empty():
		lista.add_child(Gk.tekst("Ten bohater nie ma umiejętności.", 16, Gk.PRZYG))
	pokaz.call(wybor)

static func _naglowek_grupy(t: String, spec: bool, id: String) -> Control:
	var h := Gk.hb(8)
	var l := Gk.gruby(t.to_upper(), 13, Gk.ZLOTO)
	h.add_child(l)
	if spec:
		var sp: Dictionary = Data.hero(id).get("specjalizacja", {})
		h.add_child(Gk.tekst("jedna gałąź do wyboru od poz. %d" % int(sp.get("prog", 10)), 12, Gk.PRZYG, false))
	var linia := ColorRect.new()
	linia.color = KKarta.LINIA
	linia.custom_minimum_size = Vector2(0, 1)
	linia.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linia.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(linia)
	return h

## Element listy: ikona, nazwa, rodzaj, wymagany poziom i status. Zablokowane przyciemnione z kłódką, ale klikalne.
static func _element(id: String, e: Array, cb: Callable) -> Array:
	var karta := Gk.karta(cb, false, 6.0)
	var klucz := str(e[0])
	karta[1].name = "umiejetnosc_" + klucz.replace(":", "_")
	var odb := _odblokowany(id, e)
	var d: Dictionary = e[2]
	var spec := str(e[1]) == "specjalizacja"
	var ult := not spec and str(d.get("typ", "")) == "ultimate"
	var tal := not spec and KOpisUm.talent(d)
	var h := Gk.hb(8)
	h.add_child(_ikona(KOpisUm.ikona(d) if not spec else "zwoj", 36.0, odb, ult, tal))
	var srodek := Gk.vb(0)
	srodek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srodek.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var n := Gk.gruby(str(d.get("nazwa", "")), 16, (KOLOR_ULT if ult else Gk.ZLOTO_J) if odb else Gk.PRZYG)
	n.clip_text = true
	n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	srodek.add_child(n)
	var rodz := "Specjalizacja" if spec else KOpisUm.rodzaj(d)
	srodek.add_child(Gk.tekst(rodz, 12, (KOLOR_ULT if ult else (KOLOR_TALENT if tal else Gk.PRZYG)) if odb else Color(0.5, 0.46, 0.4), false))
	h.add_child(srodek)
	var prawo := Gk.vb(0)
	prawo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pz := Gk.tekst("poz. %d" % _prog(id, e) if str(e[1]) != "rozkaz" else "stopień %s" % Rozkaz.rzymska(Rozkaz.stopien(d, _poziom(id))), 13, Gk.TEKST if odb else Gk.PRZYG, false)
	pz.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prawo.add_child(pz)
	var st_t := "✓ odblokowana" if odb else "zablokowana"
	if str(e[1]) == "rozkaz":
		st_t = "✓ dowodzi" if Game.dowodca() == id else "nieaktywny"
		odb = Game.dowodca() == id
	elif spec:
		var wyb := Game.spec(id)
		st_t = "✓ wybrana" if odb else ("zamknięta" if wyb != "" else ("do wyboru" if Progression.moze_wybrac_spec(Data.hero(id), _poziom(id), wyb) else "zablokowana"))
	var st := Gk.tekst(st_t, 12, Gk.ZIELEN if odb else Gk.PRZYG, false)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prawo.add_child(st)
	h.add_child(prawo)
	Gk.do_karty(karta, h)
	karta[0].modulate = Color(1, 1, 1, 1) if odb or str(e[1]) == "rozkaz" else Color(0.78, 0.74, 0.7, 1)
	return karta

## Styl elementu listy: zaznaczony - złota ramka i podświetlenie; Ultimate - szkarłatna ramka; talent - chłodniejsza.
static func _styl_elementu(karta: Array, zaznaczony: bool, id: String, e: Array) -> void:
	var d: Dictionary = e[2]
	var spec := str(e[1]) == "specjalizacja"
	var ult := not spec and str(d.get("typ", "")) == "ultimate"
	var odb := _odblokowany(id, e)
	var ramka: Color = Gk.ZLOTO_J if zaznaczony else ((Color(0.55, 0.12, 0.09) if ult else Gk.ZLOTO_C) if odb else Color(0.28, 0.24, 0.2))
	var st := Gk.sb(Color(0.24, 0.08, 0.06, 0.96) if zaznaczony else Color(Gk.PANEL_J.r, Gk.PANEL_J.g, Gk.PANEL_J.b, 0.95 if odb else 0.7),
		ramka, 3 if zaznaczony else (2 if ult and odb else 1), 6.0, 3)
	if zaznaczony:
		st.shadow_color = Color(1.0, 0.8, 0.4, 0.25)
		st.shadow_size = 6
	(karta[0] as PanelContainer).add_theme_stylebox_override("panel", st)
	(karta[1] as Button).set_meta("zaznaczony", zaznaczony)

## Ikona umiejętności: koło (umiejętność), romb (talent pasywny), szkarłatne koło (Ultimate); zablokowana - szara z kłódką.
static func _ikona(nazwa: String, r: float, odb: bool, ult: bool, talent: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(r, r)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kol: Color = (KOLOR_ULT if ult else (KOLOR_TALENT if talent else Gk.ZLOTO)) if odb else Color(0.36, 0.32, 0.28)
	var ik := Ikona.nowa(nazwa, r * 0.56, kol)
	ik.position = Vector2(r * 0.22, r * 0.22)
	c.add_child(ik)
	c.draw.connect(func():
		var s := Vector2(r, r) * 0.5
		var tlo := Color(0.36, 0.07, 0.05) if ult and odb else Color(0.1, 0.06, 0.05)
		if talent:
			var pts := PackedVector2Array([s + Vector2(0, -r * 0.5), s + Vector2(r * 0.5, 0), s + Vector2(0, r * 0.5), s + Vector2(-r * 0.5, 0)])
			c.draw_colored_polygon(pts, tlo)
			pts.append(pts[0])
			c.draw_polyline(pts, kol, 1.5)
		else:
			c.draw_circle(s, r * 0.48, tlo)
			c.draw_arc(s, r * 0.48, 0.0, TAU, 28, kol, 1.5 if not ult else 2.5))
	if not odb:
		var kl := Ikona.nowa("klodka", r * 0.42, Gk.ZLOTO)
		kl.name = "klodka"
		kl.position = Vector2(r * 0.6, r * 0.58)
		c.add_child(kl)
	return c

static func _legenda() -> Control:
	var h := HFlowContainer.new()
	h.add_theme_constant_override("h_separation", 12)
	for w in [["miecze", "Umiejętność", false, false, true], ["gwiazda", "Ultimate", true, false, true], ["bron", "Talent pasywny", false, true, true],
			["miecze", "Zablokowana", false, false, false]]:
		var e := Gk.hb(4)
		e.add_child(_ikona(str(w[0]), 20.0, bool(w[4]), bool(w[2]), bool(w[3])))
		var t := Gk.tekst(str(w[1]), 12, Gk.PRZYG, false)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		e.add_child(t)
		h.add_child(e)
	return h

## Panel szczegółów zaznaczonego elementu - tylko pola, które dotyczą tej umiejętności.
static func _szczegoly(panel: VBoxContainer, id: String, e: Array) -> void:
	if str(e[1]) == "rozkaz":
		_szczegoly_rozkazu(panel, id, e[2])
		return
	var def := Data.hero(id)
	var z := zestaw(id)
	var d: Dictionary = e[2]
	var spec := str(e[1]) == "specjalizacja"
	var odb := _odblokowany(id, e)
	var ult := not spec and str(d.get("typ", "")) == "ultimate"
	var tal := not spec and KOpisUm.talent(d)
	var prog := _prog(id, e)

	var gora := Gk.hb(14)
	gora.add_child(_ikona(KOpisUm.ikona(d) if not spec else "zwoj", 84.0, odb, ult, tal))
	var gv := Gk.vb(4)
	gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tyt := Gk.tytul(str(d.get("nazwa", "")), 26, KOLOR_ULT if ult else Gk.ZLOTO_J)
	tyt.name = "nazwa_umiejetnosci"
	tyt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gv.add_child(tyt)
	gv.add_child(Gk.tekst("Specjalizacja - gałąź rozwoju bohatera" if spec else KOpisUm.typ(d), 15, KOLOR_ULT if ult else (KOLOR_TALENT if tal else Gk.ZLOTO)))
	var odz := Gk.hb(6)
	odz.add_child(Gk.odznaka("Wymagany poziom %d" % prog))
	var status := "Odblokowana" if odb else "Zablokowana"
	if spec:
		var wyb := Game.spec(id)
		status = "Wybrana" if odb else ("Zamknięta - wybrano inną gałąź" if wyb != "" else ("Do wyboru na Treningu" if Progression.moze_wybrac_spec(def, _poziom(id), wyb) else "Zablokowana"))
	odz.add_child(Gk.odznaka(status, Gk.ZIELEN if odb else Gk.PRZYG))
	gv.add_child(odz)
	gora.add_child(gv)
	panel.add_child(gora)

	if not odb and _poziom(id) < prog:
		var bl := Gk.tekst("%s zostanie %s na poziomie %d." % ["Specjalizacja" if spec else ("Talent" if tal else "Umiejętność"), "dostępna" if spec else "odblokowany" if tal else "odblokowana", prog], 16, Gk.SZKARLAT_J)
		bl.name = "info_blokady"
		panel.add_child(bl)

	var zr: Array = [] if spec else KOpisUm.zrodla_zmian(d, z, def, Game.spec(id), _poziom(id))
	var opis := str(d.get("opis", ""))
	if opis != "":
		panel.add_child(Gk.pergamin(opis, 16))
		if not zr.is_empty() and odb:       # opis z danych dotyczy wersji podstawowej - aktualne liczby są w parametrach
			var uw := Gk.tekst("Opis dotyczy wersji podstawowej. Aktualne działanie, zmienione przez: %s - w parametrach poniżej." % ", ".join(zr), 13, Gk.ZLOTO)
			uw.name = "uwaga_zmian"
			panel.add_child(uw)

	var w: Array = KOpisUm.wiersze_galezi(d, def) if spec else KOpisUm.wiersze(d, z, def)
	if not spec:
		if not zr.is_empty() and odb:
			w.append(["Wartości uwzględniają", ", ".join(zr)])
		if spec == false and str(d.get("typ", "")) != "modyfikacja":
			var gal_p := _powiazanie_spec(def, str(d.get("id", "")))
			if gal_p != "" and zr.is_empty():
				w.append(["Specjalizacja", gal_p])
	var g := GridContainer.new()
	g.name = "parametry"
	g.columns = 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 6)
	for r in w:
		var et := Gk.gruby(str(r[0]).to_upper() + ":", 12, Gk.PRZYG)
		et.custom_minimum_size = Vector2(150, 0)
		et.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		g.add_child(et)
		var wt := Gk.tekst(str(r[1]), 16, Gk.TEKST if odb else Gk.PRZYG)
		wt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(wt)
	panel.add_child(g)

	if not spec and str(d.get("typ", "")) == "aura":
		panel.add_child(_schemat_aury(id, d, z))

## Rozkaz dowódczy: opis fabularny, trzy stopnie z wymaganym poziomem (obecny w złotej ramce) i zasady aktywacji.
static func _szczegoly_rozkazu(panel: VBoxContainer, id: String, r: Dictionary) -> void:
	var akt := Rozkaz.stopien(r, _poziom(id))
	var gora := Gk.hb(14)
	gora.add_child(_ikona(str(r.get("ikona", "sztandar")), 84.0, true, false, false))
	var gv := Gk.vb(4)
	gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tyt := Gk.tytul(str(r.get("nazwa", "")), 26)
	tyt.name = "nazwa_umiejetnosci"
	gv.add_child(tyt)
	gv.add_child(Gk.tekst(str(r.get("charakter", "")), 14, Gk.TEKST))
	var odz := Gk.hb(6)
	odz.add_child(Gk.znak_oddzialu(str(r.get("oddzial", "")), 24.0))
	odz.add_child(Gk.odznaka("Aura dowódcza"))
	odz.add_child(Gk.odznaka("Stopień %s" % Rozkaz.rzymska(akt), Gk.ZLOTO_J))
	odz.add_child(Gk.odznaka("Dowodzi drużyną" if Game.dowodca() == id else "Nie dowodzi", Gk.ZIELEN if Game.dowodca() == id else Gk.PRZYG))
	gv.add_child(odz)
	gora.add_child(gv)
	panel.add_child(gora)
	panel.add_child(Gk.pergamin("„%s”" % str(r.get("opis", "")), 16))
	var stopnie: Array = r.get("stopnie", [])
	for i in stopnie.size():
		var poz := int(stopnie[i].get("poziom", 1))
		var teraz := i == akt
		var osiagniety := i <= akt
		var ram := PanelContainer.new()
		ram.name = "stopien_%d" % (i + 1)
		ram.set_meta("obecny", teraz)
		ram.add_theme_stylebox_override("panel", Gk.sb(Color(0.24, 0.08, 0.06, 0.96) if teraz else Color(0, 0, 0, 0.35), Gk.ZLOTO_J if teraz else Color(0.3, 0.25, 0.19), 3 if teraz else 1, 8.0, 3))
		var v := Gk.vb(1)
		ram.add_child(v)
		var h := Gk.hb(8)
		var n := Gk.gruby("Stopień %s" % Rozkaz.rzymska(i), 17, Gk.ZLOTO_J if osiagniety else Gk.PRZYG)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		h.add_child(Gk.odznaka("obecny" if teraz else ("poziom %d" % poz if osiagniety else "od poziomu %d" % poz), Gk.ZLOTO_J if teraz else Gk.PRZYG))
		v.add_child(h)
		for g in ["oddzial", "pozostali", "misja"]:
			var o := Rozkaz.opis_grupy({"premie": stopnie[i].get("premie", [])}, g)
			if o == "" and g == "misja":
				continue
			var nazwa: String = {"oddzial": str(Rozkaz.oddzial(str(r.get("oddzial", ""))).get("nazwa", "")), "pozostali": "Pozostali", "misja": "Cała misja"}[g]
			v.add_child(Gk.tekst("%s: %s" % [nazwa, o if o != "" else "bez premii"], 15, Gk.TEKST if osiagniety and o != "" else Gk.PRZYG))
		panel.add_child(ram)
	var z := Gk.gruby(str(Data.rozkazy.get("zasada", "")), 16, Gk.ZLOTO_J)
	z.name = "zasada_rozkazu"
	z.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(z)
	panel.add_child(Gk.tekst("Obejmuje drużynę bez względu na pola w szyku, także samego dowódcę, i sumuje się ze zwykłymi aurami (redukcja najwyżej 75%). Stopień rośnie sam z poziomem dowódcy; CP go nie zmienia. Gaśnie, gdy dowódca polegnie - do końca misji nikt go nie zastąpi.", 14, Gk.PRZYG))

## Gałęzie specjalizacji, które zmieniają tę umiejętność (gdy żadna nie jest jeszcze wybrana).
static func _powiazanie_spec(def: Dictionary, sid: String) -> String:
	var out: Array = []
	for g in def.get("specjalizacja", {}).get("galezie", []):
		for m in g.get("modyfikacje", []):
			if str(m.get("umiejetnosc", "")) == sid:
				out.append("„%s”" % str(g.get("nazwa", "")))
				break
	return ("Wzmacnia ją gałąź " + " i ".join(out)) if not out.is_empty() else ""

## Mały schemat formacji 2×5 z zasięgiem aury: pole bohatera i pola objęte efektem (z poszerzeniem przez CP).
static func _schemat_aury(id: String, s: Dictionary, z: Dictionary) -> Control:
	var zas := Wfrp.zasieg_cp(str(s.get("zasieg", "sasiednie")), z["cechy"])
	var zrodlo := Game.pole_bohatera(id) if Game.ma(id) else -1
	var przykladowe := zrodlo == -1
	if przykladowe:
		zrodlo = 7 if zas in ["przed_mna", "rzad_tylny"] else 2
	var ef: Dictionary = s.get("efekty", {})
	var kol: Color = Gk.ZIELEN
	for kk in ef:
		kol = KFormacja.KOLOR_AURY.get(str(kk), kol)
		break
	var v := Gk.vb(4)
	v.name = "schemat_aury"
	v.add_child(Gk.gruby("ZASIĘG W FORMACJI", 12, Gk.PRZYG))
	var c := Control.new()
	c.custom_minimum_size = Vector2(420, 5 * 30 + 22)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var bok := 26.0
		var x0 := 4.0
		var y0 := 4.0
		var odst := 4.0
		var f := Gk.f_tekst()
		for kol_i in 2:                   # kolumna 0 = tylny rząd (pola 5-9), 1 = przedni rząd (0-4)
			for tor in 5:
				var pole := tor + (Formation.RZAD if kol_i == 0 else 0)
				var r := Rect2(x0 + kol_i * (bok + odst), y0 + tor * (bok + odst), bok, bok)
				var w_zas := Formation.w_zasiegu(zrodlo, pole, zas)
				c.draw_rect(r, Color(kol.r, kol.g, kol.b, 0.45) if w_zas else Color(0, 0, 0, 0.45))
				c.draw_rect(r, kol if w_zas else Gk.ZLOTO_C, false, 1.0)
				if pole == zrodlo:
					c.draw_rect(r.grow(-5), Gk.ZLOTO_J)
		var dol := y0 + 5 * (bok + odst) + 12
		c.draw_string(f, Vector2(x0 + 2, dol), "tył", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Gk.PRZYG)
		c.draw_string(f, Vector2(x0 + bok + odst, dol), "przód", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Gk.PRZYG)
		var ax := x0 + 2 * (bok + odst) + 8           # wrogowie nadchodzą z prawej
		for tor in 5:
			var y := y0 + tor * (bok + odst) + bok * 0.5
			c.draw_line(Vector2(ax + 24, y), Vector2(ax + 6, y), Color(0.75, 0.22, 0.16, 0.7), 2.0)
			c.draw_colored_polygon(PackedVector2Array([Vector2(ax, y), Vector2(ax + 8, y - 4), Vector2(ax + 8, y + 4)]), Color(0.75, 0.22, 0.16, 0.7))
		var lx := ax + 44
		var ly := y0 + 16
		c.draw_rect(Rect2(lx, ly - 10, 12, 12), Gk.ZLOTO_J)
		c.draw_string(f, Vector2(lx + 18, ly), "pole bohatera" + (" (przykładowe - nie stoi w szyku)" if przykladowe else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Gk.TEKST)
		c.draw_rect(Rect2(lx, ly + 16, 12, 12), Color(kol.r, kol.g, kol.b, 0.6))
		c.draw_string(f, Vector2(lx + 18, ly + 26), "pola objęte aurą", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Gk.TEKST)
		c.draw_line(Vector2(lx, ly + 48), Vector2(lx + 12, ly + 48), Color(0.75, 0.22, 0.16, 0.8), 2.0)
		c.draw_string(f, Vector2(lx + 18, ly + 52), "kierunek wrogów", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Gk.TEKST)
		c.draw_string(f, Vector2(lx, ly + 84), Formation.nazwa_zasiegu(zas), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Gk.ZLOTO_J))
	v.add_child(c)
	return v
