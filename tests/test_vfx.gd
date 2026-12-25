extends GutTest
## Efekty wizualne: poprawność danych, statusy na postaciach, aury, limity, sprzątanie i brak wpływu na wynik walki.

var scena: Node2D
var swiat: Node2D
var vfx: VfxManager
var _efekty: String

func before_each():
	_efekty = Save.efekty
	Save.efekty = "pelne"
	scena = Node2D.new()
	add_child_autofree(scena)
	swiat = Node2D.new()
	scena.add_child(swiat)
	vfx = VfxManager.dodaj(scena, swiat)

func after_each():
	Save.efekty = _efekty
	Save.drgania = true

func aktor(id: String = "ivo") -> Actor:
	var a := Actor.new()
	swiat.add_child(a)
	var d := Data.hero(id) if not Data.hero(id).is_empty() else Data.enemy(id)
	a.setup(str(d["grafika"]), "east", d["placeholder"], id, false)
	a.zrodlo_vfx = vfx
	a.position = Vector2(400, 500)
	return a

func test_dane_efektow_poprawne():
	assert_eq(VfxLib.sprawdz(), [], "data/vfx.json i pola fx umiejętności")
	for s in ["podpalenie", "trucizna", "spowolnienie", "ogluszenie", "oslabienie", "wzmocnienie", "tarcza"]:
		assert_false(VfxLib.status(s).is_empty(), "status ma obraz: " + s)
	for id in Data.hero_ids():
		for s in Data.hero(id).get("umiejetnosci", []):
			if str(s.get("typ", "")) == "ultimate":
				assert_true(Data.vfx["ultimate"].has(str(s["efekt"])), "Ultimate ma obraz: " + str(s["nazwa"]))

func test_kazdy_efekt_da_sie_pokazac():
	var a := aktor()
	for n in Data.vfx["efekty"]:
		vfx.odtworz(n, a)
		vfx.odtworz(n, Vector2(600, 500), {"kolor": "klatwa", "skala": 1.3}, true)
		await wait_frames(2)
	assert_gt(vfx.aktywne.size(), 0)
	await wait_seconds(1.6)
	assert_eq(vfx.aktywne.size(), 0, "efekty jednorazowe kończą się same")

func test_nowa_umiejetnosc_tylko_z_danych():
	var um := {"id": "x", "fx": {"efekt": "wybuch", "kolor": "#7a3cff", "skala": 1.3}}
	assert_eq(VfxLib.lista_fx(um, "ciecie"), [{"efekt": "wybuch", "kolor": "#7a3cff", "skala": 1.3}])
	assert_eq(VfxLib.lista_fx({}, "ciecie"), [{"efekt": "ciecie"}], "bez pola fx - efekt domyślny")
	assert_eq(VfxLib.lista_fx({"fx": false}, "ciecie"), [], "fx: false wyłącza")
	assert_eq(VfxLib.lista_fx({"fx": [{"efekt": "mroz"}, {"kolor": "lod"}]}, "ciecie").size(), 2)

func test_status_jedna_instancja_i_wygasniecie():
	var a := aktor()
	a.ustaw(1.0, ["podpalenie"])
	var v := a.vfx
	a.ustaw(0.9, ["podpalenie"])
	assert_eq(a.vfx, v)
	assert_eq(v.statusy.size(), 1, "ponowne nałożenie nie dubluje")
	a.ustaw(0.9, ["podpalenie", "ogluszenie", "tarcza"])
	assert_eq(v.statusy.size(), 3, "kilka statusów naraz")
	assert_not_null(v._banka_p, "tarcza ma bańkę")
	a.ustaw(0.9, [])
	assert_eq(v.statusy.size(), 0)
	assert_true(v.gasnace.has("tarcza"), "tarcza pęka, a nie znika")
	await wait_seconds(0.6)
	assert_null(v._banka_p)
	assert_false(v.is_processing(), "bez magii postać nic nie liczy")

func test_smierc_i_wstanie_czyszcza_magie():
	var a := aktor()
	a.ustaw(1.0, ["podpalenie", "trucizna"])
	a.polegnij(func(): pass)
	assert_true(a.vfx.statusy.is_empty())
	a.wstan(Vector2(400, 500))
	assert_eq(a.get_child(a.get_child_count() - 1), a.nakladka, "pasek życia zostaje nad efektami")

func test_puls_aury_na_polach_z_mechaniki():
	var h: Array = []
	var poz := {}
	for pole in Formation.POLA:
		var u := Progression.bohater("ivo", 1, "", {}, pole)
		u.uid = 100 + pole
		h.append(u)
		poz[u.uid] = Formation.pozycja(pole)
	for cp in [30, 40, 55]:
		for zasieg in ["ja", "sasiednie", "kolumna", "przed_mna", "rzad_tylny", "druzyna"]:
			var u: CUnit = h[7]
			u.cechy = u.cechy.duplicate()
			u.cechy["CP"] = cp
			u.skills = [{"typ": "aura", "zasieg": zasieg, "efekty": {"redukcja": 0.1}}]
			vfx._pulsy.clear()
			var pola := vfx.puls_aury(u, h, poz).map(func(p): return p[0])
			Formation.przelicz_aury(h)
			var z_mechaniki: Array = []
			for x in h:
				for zr in x.aury_zrodla:
					if zr["nazwa"] == "" and zr["efekty"].has("redukcja"):
						z_mechaniki.append(x.uid)
			pola.sort()
			z_mechaniki.sort()
			assert_eq(pola, z_mechaniki, "%s, CP %d" % [zasieg, cp])
	h[7].skills = [{"typ": "aura", "zasieg": "druzyna", "efekty": {"zloto": 0.1}}]
	vfx._pulsy.clear()
	assert_eq(vfx.puls_aury(h[7], h, poz), [], "aura złota nie pulsuje w walce")

func test_limity():
	for i in 300:
		vfx.odtworz("wybuch", Vector2(300 + i, 500))
	assert_lte(vfx.aktywne.size(), int(VfxLib.ustawienie("limit_efektow", 64)))
	assert_lte(vfx.czastki.lista.size(), vfx.czastki.limit)
	vfx.wyczysc()
	assert_eq(vfx.aktywne.size(), 0)
	assert_eq(vfx.czastki.lista.size(), 0)

func test_ustawienia_minimalne():
	Save.efekty = "minimalne"
	vfx.odtworz("wybuch", aktor())
	assert_eq(vfx.czastki.lista.size(), 0, "bez drobin")
	assert_eq(vfx._drg, 0.0, "bez drgań")
	Save.efekty = "pelne"
	Save.drgania = false
	vfx.drgnij(5.0)
	assert_eq(vfx._drg, 0.0, "drgania wyłączone przełącznikiem")

## Ta sama walka z obrazem i bez: identyczny przebieg.
func test_efekty_nie_zmieniaja_walki():
	var wyniki: Array = []
	for z_obrazem in [false, true]:
		var b1 := Progression.bohater("ursa", 12, "", {}, 6)
		var b2 := Progression.bohater("ivo", 12, "", {}, 1)
		b1.uid = 106
		b2.uid = 101
		var c := Combat.new()
		c.setup([b1, b2], Data.adventure("piwnice_carroburga"), 1, Data.difficulty("normal"), 77)
		var akt := {101: aktor(), 106: aktor("ursa")}
		var slad: Array = []
		for i in 250:
			c.step(0.1)
			if i == 60:
				c.uzyj_ult(b1)
			for ev in c.events:
				slad.append([ev["typ"], ev.get("uid", 0), snappedf(float(ev.get("ile", 0.0)), 0.001)])
				if z_obrazem and ev["typ"] == "atak" and akt.has(ev["od"]):
					vfx.puls_aury(b1 if ev["od"] == 106 else b2, [b1, b2], {101: Vector2.ZERO, 106: Vector2.ONE})
					vfx.odtworz("wybuch", akt[ev["od"]])
			if z_obrazem:
				for u in [b1, b2]:
					akt[u.uid].ustaw(u.hp_ulamek(), u.statusy.map(func(s): return s["typ"]))
			c.events.clear()
		wyniki.append([slad, c.result, c.zabici])
	assert_gt(wyniki[0][0].size(), 20)
	assert_eq(wyniki[0], wyniki[1])

func test_podglad_efektow_dziala():
	var main = load("res://scripts/main.gd").new()
	add_child_autofree(main)
	main.go("vfx_lab")
	var l: VfxLab = main.current
	await wait_frames(2)
	l.odtworz()
	l.puls()
	for i in l.o_ult.item_count:
		l.o_ult.select(i)
		l.ultimate()
	l.pocisk("fireball.png")
	l.statusy = {"tarcza": true, "trucizna": true}
	l._nadaj_statusy()
	await wait_seconds(0.8)
	assert_true(l.json().begins_with("\"fx\": {"))
	main.go("menu")
	await wait_frames(2)
	assert_true(main.current is MenuScene)
