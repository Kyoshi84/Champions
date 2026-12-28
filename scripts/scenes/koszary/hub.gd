class_name KHub
extends RefCounted
## 1. Główny ekran gry - miasto Carroburg: nocny plac przy twierdzy Szkarłatnej Gwardii. Każdy budynek prowadzi do swojego ekranu:
##    brama i napis „Koszary” -> Koszary (zakładki Drużyna i Zbrojownia), tablica „Misje” -> Misje, brama Areny -> Arena,
##    kram „Sklep” -> Sklep, szyld „Tawerna Tłusty Prosiak” -> Tawerna, beczka w prawym dolnym rogu -> Osiągnięcia.
## Prostokąty miejsc są w pikselach obrazka assets/ui/koszary/plac.jpg (1672×941) - przy nowym obrazku popraw je tutaj.

const MIEJSCA := {
	"formacja":    {"obszar": Rect2(228, 222, 276, 412), "tabliczka": Vector2(366, 642)},
	"misje":       {"obszar": Rect2(585, 470, 300, 262), "tabliczka": Vector2(735, 738)},
	"arena":       {"obszar": Rect2(905, 376, 136, 192), "tabliczka": Vector2(973, 574)},
	"sklep":       {"obszar": Rect2(1082, 452, 288, 268), "tabliczka": Vector2(1226, 724)},
	"tawerna":     {"obszar": Rect2(1376, 292, 240, 212), "tabliczka": Vector2(1496, 512)},
	"osiagniecia": {"obszar": Rect2(1494, 728, 178, 213), "tabliczka": Vector2(1583, 672)},
}

static func buduj(k: BarracksScene, c: Control, _p: Dictionary) -> void:
	var plac := PlacKoszar.nowy()
	k.add_child(plac)
	k.move_child(plac, 0)        # pod nagłówkiem i dolnym paskiem

	# Koszary -> Formacja
	var ranni := 0
	var polegli := 0
	for id in Game.state["bohaterowie"]:
		if Game.polegly(id):
			polegli += 1
		elif Game.ranny(id):
			ranni += 1
	var opis := "W szyku %d z %d" % [Game.w_formacji().size(), Game.miejsca()]
	var kol := Gk.TEKST
	if ranni + polegli > 0:
		opis += ("  ·  ranni: %d" % ranni if ranni > 0 else "") + ("  ·  w lazarecie: %d" % polegli if polegli > 0 else "")
		kol = Gk.SZKARLAT_J
	elif Game.w_formacji().size() < mini(Game.miejsca(), Game.state["bohaterowie"].size()):
		opis += "  ·  wolne miejsce"
		kol = Gk.ZLOTO_J
	_miejsce(k, plac, "formacja", "Koszary", opis, kol)

	# Misje
	var ukonczone := 0
	var nastepna := ""
	for id in Data.adventure_ids():
		if Game.ukonczona(id):
			ukonczone += 1
		elif nastepna == "" and Game.dostepna(id, "normal"):
			nastepna = str(Data.adventure(id).get("nazwa", id))
	_miejsce(k, plac, "misje", "Misje", "Następna: %s" % nastepna if nastepna != "" else "Ukończone %d z %d" % [ukonczone, Data.adventure_ids().size()], Gk.ZLOTO_J)

	# Arena
	var arena_otw := Game.arena_odblokowana()
	var nast_arena := ""
	for op in Data.arena_lista():
		if Game.arena_status(str(op["id"])) == "dostepny":
			nast_arena = str(op.get("nazwa", ""))
			break
	_miejsce(k, plac, "arena", "Arena",
		(("Wyzwanie: " + nast_arena) if nast_arena != "" else "Wszystkie drużyny pokonane") if arena_otw
			else "Bohaterowie: %d z %d" % [Game.state["bohaterowie"].size(), Game.arena_wymagani()],
		Gk.ZLOTO_J if arena_otw else Gk.PRZYG, not arena_otw)

	# Sklep
	var w_ofercie := 0
	for it in Game.sklep_oferta():
		if not Game.sklep_kupiony(str(it)):
			w_ofercie += 1
	_miejsce(k, plac, "sklep", "Sklep", "Na kramie: %d" % w_ofercie if w_ofercie > 0 else "Wyprzedane — nowy towar po misji",
		Gk.ZLOTO_J if w_ofercie > 0 else Gk.PRZYG)

	# Tawerna
	var do_wynajecia := KTawerna.do_wynajecia().size()
	_miejsce(k, plac, "tawerna", "Karczma", "Do zwerbowania: %d" % do_wynajecia if do_wynajecia > 0 else "Wszyscy już w Gwardii",
		Gk.ZLOTO_J if do_wynajecia > 0 else Gk.PRZYG)

	# Beczka -> Osiągnięcia
	var do_odebrania := Game.osiagniecia_do_odebrania()
	var zdobyte := 0
	for o in Data.achievement_list():
		if Game.osiagniecie_zdobyte(o):
			zdobyte += 1
	_miejsce(k, plac, "osiagniecia", "Osiągnięcia",
		"Nagrody do odebrania: %d" % do_odebrania if do_odebrania > 0 else "Zdobyte %d z %d" % [zdobyte, Data.achievement_list().size()],
		Gk.ZIELEN if do_odebrania > 0 else Gk.TEKST)

	# dolny pasek: tylko lewa strona, żeby nie zasłaniać beczki w prawym dolnym rogu
	var v: VBoxContainer = k.pelny(Gk.vb(0), c)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var odstep := Control.new()
	odstep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	odstep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(odstep)
	var dol := Gk.hb(12)
	dol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var menu := Gk.przycisk("Menu główne", func(): k.main.go("menu"), false, 220.0, 54.0, "wstecz")
	menu.name = "btn_menu"
	dol.add_child(menu)
	var start := Gk.przycisk("Wybierz misję", func(): k.idz("misje"), true, 300.0, 54.0, "miecze")
	start.name = "btn_misje"
	start.add_theme_font_override("font", Gk.f_tytul())
	start.add_theme_font_size_override("font_size", 24)
	dol.add_child(start)
	v.add_child(dol)

static func _miejsce(k: BarracksScene, plac: PlacKoszar, ekran: String, tytul: String, opis: String, kolor: Color, zamkniete: bool = false) -> void:
	var m: Dictionary = MIEJSCA[ekran]
	plac.dodaj(ekran, m["obszar"], m["tabliczka"], tytul, opis, func(): k.idz(ekran), kolor, zamkniete)
