class_name VfxLib
extends RefCounted
## Biblioteka efektów: czyta data/vfx.json, trzyma wspólne tekstury i materiały, scala definicję efektu z polem "fx" umiejętności
## i rysuje klatki. Nie wie nic o walce - to robi VfxManager.

const FOLDER := "res://assets/vfx/"
static var _mat_efekt: ShaderMaterial = null
static var _sh_banka: Shader = null

static func cfg() -> Dictionary:
	return Data.vfx

static func arkusz(n: String) -> Dictionary:
	return Data.vfx.get("arkusze", {}).get(n, {})

static func efekt(n: String) -> Dictionary:
	return Data.vfx.get("efekty", {}).get(n, {})

static func status(n: String) -> Dictionary:
	return Data.vfx.get("statusy", {}).get(n, {})

static func ustawienie(n: String, def: float) -> float:
	return float(Data.vfx.get("ustawienia", {}).get(n, def))

## Kolor z palety (nazwa) albo hex.
static func kolor(k: Variant, def: Color = Color.WHITE) -> Color:
	if k is Color:
		return k
	var s := str(k)
	return Color.from_string(str(Data.vfx.get("paleta", {}).get(s, s)), def)

static func tex(n: String) -> Texture2D:
	return Art.tex(FOLDER + n + ".png")

## Wszystko, co efekty mogą pokazać, wczytane przed walką - pierwszy wybuch nie zacina gry.
static func wczytaj() -> void:
	for n in Data.vfx.get("arkusze", {}):
		tex(n)
	tex("poswiata")
	tex("szum")
	material()
	shader_banki()

static func material() -> ShaderMaterial:
	if _mat_efekt == null:
		_mat_efekt = ShaderMaterial.new()
		_mat_efekt.shader = load(FOLDER + "efekt.gdshader")
	return _mat_efekt

static func shader_banki() -> Shader:
	if _sh_banka == null:
		_sh_banka = load(FOLDER + "banka.gdshader")
	return _sh_banka

static func dlugosc(n: String) -> float:
	var a := arkusz(n)
	return float(a.get("klatki", 1)) / maxf(float(a.get("fps", 12)), 1.0)

static func klatka(n: String, t: float, petla: bool) -> int:
	var a := arkusz(n)
	var ile := int(a.get("klatki", 1))
	var i := int(t * float(a.get("fps", 12)))
	return posmod(i, ile) if petla else clampi(i, 0, ile - 1)

## Barwa i sposób mieszania w jednym kolorze wierzchołka (patrz efekt.gdshader).
static func kod(kol: Color, krycie: float, swieci: bool = false, barwi: bool = false) -> Color:
	return Color(kol.r, kol.g, kol.b, clampf(krycie, 0.0, 1.0) + (2.0 if swieci else 0.0) + (4.0 if barwi else 0.0))

## Jedna klatka arkusza z pivotem w 'poz'. gora < 1 rysuje tylko dolną część (płomień wyrasta z ziemi).
static func rysuj(ci: CanvasItem, n: String, nr: int, poz: Vector2, kol: Color, odbij: bool = false, skala: float = 1.0, gora: float = 1.0) -> void:
	var a := arkusz(n)
	var t := tex(n)
	if t == null or a.is_empty():
		return
	var w := float(a["w"])
	var h := float(a["h"])
	var kolumny := int(a["kolumny"])
	var piv: Array = a["pivot"]
	var px := (w - float(piv[0])) if odbij else float(piv[0])
	var src := Rect2((nr % kolumny) * w, (nr / kolumny) * h, w, h)
	var ciach := 0.0
	if gora < 1.0:
		ciach = floorf(float(piv[1]) * (1.0 - clampf(gora, 0.0, 1.0)))
		src.position.y += ciach
		src.size.y -= ciach
	var cel := Rect2((poz - Vector2(px, float(piv[1]) - ciach) * skala).round(), (src.size * skala).round())
	if odbij:
		src.size.x = -src.size.x
	ci.draw_texture_rect_region(t, cel, src, kol)

## Poświata: rozmiar w wielokrotnościach 96 px, spłaszczenie dla światła leżącego na ziemi.
static func swiatlo(ci: CanvasItem, poz: Vector2, skala: float, kol: Color, moc: float, plasko: float = 1.0) -> void:
	var t := tex("poswiata")
	if t == null or moc <= 0.01:
		return
	var r := Vector2(96.0 * skala, 96.0 * skala * plasko)
	ci.draw_texture_rect(t, Rect2((poz - r * 0.5).round(), r.round()), false, kod(kol, moc, true))

## Pierścień z kwadratowych pikseli (elipsa leżąca na ziemi). Grubość i krycie maleją z postępem u = 0..1.
static func pierscien(ci: CanvasItem, poz: Vector2, promien: float, u: float, kol: Color, plasko: float = 0.42) -> void:
	var r := promien * (1.0 - pow(1.0 - u, 3.0))
	if r < 4.0:
		return
	var gr := 2.0 if u > 0.55 else (3.0 if u > 0.25 else 4.0)
	var n := clampi(int(r * TAU / (gr * 1.5)), 24, 190)
	var jasny := kod(kol.lerp(Color.WHITE, 0.75), 1.0 - u, true)
	var ciemny := kod(kol, (1.0 - u) * 0.75, true)
	for i in n:
		if u > 0.5 and i % 2 == 0 or u > 0.75 and i % 4 != 1:          # pod koniec pierścień się rwie
			continue
		var k := TAU * i / n
		var d := Vector2(cos(k), sin(k) * plasko)
		ci.draw_rect(Rect2((poz + d * r).snappedf(1.0), Vector2(gr, gr)), jasny)
		ci.draw_rect(Rect2((poz + d * (r - gr * 2.0)).snappedf(1.0), Vector2(gr, gr)), ciemny)

# ---------------------------------------------------------------- pole "fx" umiejętności
## Efekty umiejętności jako lista [{efekt, ...parametry}]. Brak pola "fx" = efekt domyślny; "fx": false = nic.
static func lista_fx(umiejetnosc: Dictionary, domyslny: String) -> Array:
	var fx: Variant = umiejetnosc.get("fx", null)
	if fx is bool and not fx:
		return []
	if fx is Dictionary:
		fx = [fx]
	if fx is Array and not (fx as Array).is_empty():
		var out: Array = []
		for f in fx:
			var d: Dictionary = (f as Dictionary).duplicate()
			if str(d.get("efekt", "")) == "":
				d["efekt"] = domyslny
			out.append(d)
		return out
	return [{"efekt": domyslny}] if domyslny != "" else []

## Błędy w konfiguracji (test). Pusta lista = wszystko się zgadza.
static func sprawdz() -> Array:
	var bledy: Array = []
	var v := Data.vfx
	for n in v.get("arkusze", {}):
		var t := tex(n)
		var a := arkusz(n)
		if t == null:
			bledy.append("brak pliku arkusza: " + n)
			continue
		var rzedy := ceili(float(a["klatki"]) / float(a["kolumny"]))
		if t.get_width() != int(a["w"]) * int(a["kolumny"]) or t.get_height() != int(a["h"]) * rzedy:
			bledy.append("zły rozmiar arkusza %s: %s" % [n, t.get_size()])
	for n in v.get("efekty", {}):
		var e := efekt(n)
		for c in e.get("czesci", []):
			if arkusz(str(c.get("ark", ""))).is_empty():
				bledy.append("%s: nieznany arkusz %s" % [n, c.get("ark", "")])
		_sprawdz_kolor(bledy, n, e.get("kolor", "#ffffff"))
		for c in e.get("czastki", []):
			if not VfxCzastki.RODZAJE.has(str(c.get("rodzaj", ""))):
				bledy.append("%s: nieznane cząstki %s" % [n, c.get("rodzaj", "")])
			_sprawdz_kolor(bledy, n, c.get("kolor", "#ffffff"))
	for s in v.get("statusy", {}):
		_sprawdz_kolor(bledy, s, status(s).get("kolor", "?"))
		_sprawdz_efekt(bledy, s, status(s).get("wejscie", ""))
	for p in v.get("pociski", {}):
		_sprawdz_efekt(bledy, p, v["pociski"][p].get("trafienie", ""))
		_sprawdz_kolor(bledy, p, v["pociski"][p].get("kolor", "?"))
	for u in v.get("ultimate", {}):
		_sprawdz_efekt(bledy, u, v["ultimate"][u].get("efekt", ""))
		_sprawdz_kolor(bledy, u, v["ultimate"][u].get("kolor", "?"))
	for a in v.get("aury", {}):
		_sprawdz_kolor(bledy, a, v["aury"][a])
	for id in Data.wsparcie_ids():
		_sprawdz_efekt(bledy, "wsparcie/" + str(id), Data.wsparcie_def(str(id)).get("vfx", "?"))
		_sprawdz_kolor(bledy, "wsparcie/" + str(id), Data.wsparcie_def(str(id)).get("kolor", "?"))
	for zbior in [Data.heroes.get("bohaterowie", {}), Data.enemies.get("wrogowie", {})]:
		for id in zbior:
			if not zbior[id] is Dictionary:
				continue
			for s in zbior[id].get("umiejetnosci", []):
				if not s.has("fx"):
					continue
				for f in lista_fx(s, "wybuch"):
					_sprawdz_efekt(bledy, "%s/%s" % [id, s.get("id", "")], f.get("efekt", ""))
					_sprawdz_kolor(bledy, "%s/%s" % [id, s.get("id", "")], f.get("kolor", "#ffffff"))
	return bledy

static func _sprawdz_kolor(bledy: Array, gdzie: String, k: Variant) -> void:
	var s := str(k)
	if not Data.vfx.get("paleta", {}).has(s) and not Color.html_is_valid(s):
		bledy.append("%s: zły kolor %s" % [gdzie, s])

static func _sprawdz_efekt(bledy: Array, gdzie: String, n: Variant) -> void:
	if str(n) != "" and efekt(str(n)).is_empty():
		bledy.append("%s: nieznany efekt %s" % [gdzie, n])
