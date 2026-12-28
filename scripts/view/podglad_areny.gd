class_name PodgladAreny
extends Control
## Podgląd szyku na planszy areny: postacie w spoczynku na miejscach startu (Formation.pozycja_areny).
## Karta przeciwnika pokazuje samą prawą połowę, ekran przygotowania - obie drużyny naprzeciwko siebie.

var jednostki: Array = []        # Array[CUnit], obie strony
var poziom: String = "arena"     # plansza z data/levels_art.json
var kadr := Rect2(0, 200, 1280, 470)      # wycinek ekranu walki 1280x720

static func nowy(units: Array, plansza: String, kadr_: Rect2) -> PodgladAreny:
	var p := PodgladAreny.new()
	p.jednostki = units
	p.poziom = plansza
	p.kadr = kadr_
	p.clip_contents = true
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return p

func _draw() -> void:
	# kadr wypełnia kontrolkę: ta sama skala w obu osiach, nadmiar ucięty równo z boków, a w pionie od góry
	var sk := maxf(size.x / kadr.size.x, size.y / kadr.size.y)
	var pocz := Vector2((size.x - kadr.size.x * sk) * 0.5, size.y - kadr.size.y * sk) - kadr.position * sk
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.06, 0.05))
	var cfg: Dictionary = Data.art.get("poziomy", {}).get(poziom, {})
	for l in cfg.get("tyl", []):
		var t := Art.tex("%s/%s" % [str(cfg.get("folder", "")), str(l.get("plik", ""))])
		if t != null:
			draw_texture_rect(t, Rect2(pocz, t.get_size() * sk), false)
	var kolej := jednostki.duplicate()
	kolej.sort_custom(func(a, b): return a.y < b.y)
	for u in kolej:
		_postac(u, pocz + Vector2(u.x, u.y) * sk, sk)
	draw_rect(Rect2(Vector2.ZERO, size), Gk.ZLOTO_C, false, 2.0)

func _postac(u: CUnit, p: Vector2, sk: float) -> void:
	var folder := str(u.def.get("grafika", "")) if u.team == 0 else Data.grafika_wroga(u.def, u.slot)
	var w := float(u.def.get("placeholder", {}).get("w", 40)) * sk
	draw_set_transform(p, 0.0, Vector2(1.0, 0.28))
	draw_circle(Vector2.ZERO, w * 0.6, Color(0, 0, 0, 0.4))
	draw_set_transform(Vector2.ZERO)
	var kl := Art.frames(folder, "idle", "east" if u.team == 0 else "west")
	if kl.is_empty():
		var h := float(u.def.get("placeholder", {}).get("h", 90)) * sk
		draw_rect(Rect2(p - Vector2(w * 0.5, h), Vector2(w, h)), Art.col(str(u.def.get("placeholder", {}).get("kolor", "#777777"))))
	else:
		var t: Texture2D = kl[0]
		var meta := Art.sprite_meta(folder)
		var piv := Vector2(t.get_width() * 0.5, t.get_height())
		if meta.has("pivot"):
			piv = Vector2(float(meta["pivot"][0]), float(meta["pivot"][1]))
		var odbij := u.team == 0 and str(meta.get("patrzy", "east")) == "west"
		draw_set_transform(p, 0.0, Vector2(-sk if odbij else sk, sk))
		draw_texture(t, -piv)
		draw_set_transform(Vector2.ZERO)
	if not u.rozkaz.is_empty():
		var wys := float(u.def.get("placeholder", {}).get("h", 100)) * sk
		znak(self, p + Vector2(-9, -wys - 6), 1.0, u.team == 1)

## Proporzec dowódcy: szkarłatny u gracza, w barwie spaczenia u przeciwnika (jak nad paskiem życia w walce).
static func znak(ci: CanvasItem, p: Vector2, s: float, wrog: bool) -> void:
	var c := Color(0.03, 0.02, 0.02)
	ci.draw_rect(Rect2(p + Vector2(-2, -19) * s, Vector2(5, 24) * s), c)
	ci.draw_rect(Rect2(p + Vector2(1, -19) * s, Vector2(22, 15) * s), c)
	ci.draw_rect(Rect2(p + Vector2(-1, -18) * s, Vector2(3, 22) * s), Color(0.98, 0.78, 0.32))
	ci.draw_rect(Rect2(p + Vector2(3, -17) * s, Vector2(18, 11) * s), Color(0.34, 0.62, 0.16) if wrog else Color(0.86, 0.13, 0.1))
	ci.draw_rect(Rect2(p + Vector2(8, -13) * s, Vector2(7, 3) * s), Color(1.0, 0.83, 0.36))
