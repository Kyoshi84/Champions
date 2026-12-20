class_name Actor
extends Node2D
## Widok postaci: animowany sprite z folderu (anim/kierunek/N.png + sprite.json) albo placeholder (kolorowa sylwetka).
## Pasek życia i znaczniki statusów rysuje sam. Punkt (0,0) = stopy postaci.

var folder: String = ""
var dir: String = "east"
var ph: Dictionary = {}
var etykieta: String = ""
var wrog: bool = false
var boss: bool = false
var anims: Dictionary = {}
var fps: Dictionary = {}
var czasy: Dictionary = {}           # anim -> czasy klatek w ms (sprite.json "czasy"); ma pierwszeństwo przed fps
var _piv: Vector2 = Vector2.ZERO
var w_lewo: bool = false
var patrzy_zachod: bool = false      # sprite.json "patrzy": "west" - rysunek zwrócony w lewo, odbicie odwrotne
var spr: Sprite2D
var anim: String = ""
var _t: float = 0.0
var _petla: bool = true
var _czas_jednorazowy: float = 0.4
var hp: float = 1.0
var pokaz_hp: bool = true
var statusy: Array = []
var wys: float = 100.0
var _blysk: float = 0.0
var martwy: bool = false
var hp_akt: float = 0.0
var hp_max: float = 0.0
var pokaz_etykiete: bool = false     # wrogowie: nazwa i liczby HP pod stopami
var w_doskoku: bool = false
var _mat: ShaderMaterial = null

## Błysk trafienia (sila/barwa) i „tonięcie” poległego: piksele poniżej linii ziemi (współrzędne świata) znikają,
## a tuż nad nią ciało ciemnieje i czerwienieje od krwi.
const SHADER_BLYSK := """shader_type canvas_item;
uniform float sila = 0.0;
uniform vec3 barwa = vec3(1.0);
uniform float ziemia = 100000.0;
varying float wy;
void vertex() {
	wy = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}
void fragment() {
	if (wy > ziemia) {
		discard;
	}
	vec4 c = texture(TEXTURE, UV);
	vec3 k = mix(c.rgb, barwa, sila);
	float mokro = clamp(1.0 - (ziemia - wy) / 7.0, 0.0, 1.0);
	k = mix(k, vec3(0.32, 0.02, 0.03), mokro * 0.75);
	COLOR = vec4(k, c.a) * COLOR;
}
"""
static var _shader: Shader = null

func setup(folder_: String, dir_: String, placeholder: Dictionary, nazwa: String, wrog_: bool, boss_: bool = false) -> void:
	folder = folder_
	dir = dir_
	ph = placeholder
	etykieta = nazwa
	wrog = wrog_
	boss = boss_
	wys = float(ph.get("h", 100))
	var meta := Art.sprite_meta(folder)
	fps = meta.get("fps", {})
	czasy = meta.get("czasy", {})
	patrzy_zachod = str(meta.get("patrzy", "east")) == "west"
	for a in ["idle", "walk", "attack", "hurt", "death", "catch"]:
		var fr := Art.frames(folder, a, dir)
		if not fr.is_empty():
			anims[a] = fr
	if anims.has("idle"):
		spr = Sprite2D.new()
		spr.centered = false
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var piv: Array = meta.get("pivot", [0, 0])
		var t: Texture2D = anims["idle"][0]
		if meta.has("pivot"):
			_piv = Vector2(float(piv[0]), float(piv[1]))
		else:
			_piv = Vector2(t.get_width() * 0.5, t.get_height())
		spr.offset = -_piv
		_ustaw_odbicie()
		if _shader == null:
			_shader = Shader.new()
			_shader.code = SHADER_BLYSK
		_mat = ShaderMaterial.new()
		_mat.shader = _shader
		# trafiony wróg błyska na biało, trafiony bohater na czerwono
		_mat.set_shader_parameter("barwa", Vector3(1, 1, 1) if wrog else Vector3(1.0, 0.25, 0.2))
		spr.material = _mat
		add_child(spr)
	pokaz_etykiete = wrog
	play("idle")

func ma_sprite() -> bool:
	return spr != null

func play(a: String, petla: bool = true, czas: float = 0.4) -> void:
	if a == anim and petla:
		return
	if not anims.has(a):
		if a == "walk" and anims.has("idle"):
			a = "idle"
		elif spr != null:
			return
	anim = a
	_t = 0.0
	_petla = petla
	_czas_jednorazowy = czas
	_klatka()

## Odbicie w poziomie (postać idzie w lewo). Sprite'y są rysowane w kierunku east (albo west, gdy sprite.json ma "patrzy": "west").
func zwrot(lewo: bool) -> void:
	if spr == null or lewo == w_lewo:
		return
	w_lewo = lewo
	_ustaw_odbicie()

func _ustaw_odbicie() -> void:
	var odbij := w_lewo != patrzy_zachod
	spr.flip_h = odbij
	var w := float(spr.texture.get_width()) if spr.texture != null else _piv.x * 2.0
	spr.offset = Vector2(-(w - _piv.x) if odbij else -_piv.x, -_piv.y)

## Trwa animacja jednorazowa (np. łapanie kufla) - nie przerywać jej chodem ani spoczynkiem.
func zajety() -> bool:
	return not _petla and _t < _czas_jednorazowy and anim != "death"

## Czas trwania animacji wg sprite.json (sekundy); 0, gdy brak czasów.
func czas_animacji(a: String) -> float:
	var suma := 0.0
	for m in czasy.get(a, []):
		suma += float(m)
	return suma / 1000.0

## Indeks klatki wg czasów z sprite.json (ms na klatkę). Pętla: czas rzeczywisty; jednorazowa: rozłożona na czas_jednorazowy proporcjonalnie.
func _klatka_wg_czasow(ms: Array, n: int) -> int:
	var suma := 0.0
	for m in ms:
		suma += float(m)
	if suma <= 0.0:
		return 0
	var t := fmod(_t * 1000.0, suma) if _petla else clampf(_t / maxf(_czas_jednorazowy, 0.05), 0.0, 0.999) * suma
	var acc := 0.0
	for i in mini(ms.size(), n):
		acc += float(ms[i])
		if t < acc:
			return i
	return mini(ms.size(), n) - 1

func _klatka() -> void:
	if spr == null or not anims.has(anim):
		return
	var fr: Array = anims[anim]
	var f := float(fps.get(anim, 6))
	var i := 0
	if czasy.has(anim) and czasy[anim] is Array and not (czasy[anim] as Array).is_empty():
		i = _klatka_wg_czasow(czasy[anim], fr.size())
	elif _petla:
		i = int(_t * maxf(f, 1.0)) % fr.size()
	else:
		i = mini(fr.size() - 1, int(_t / maxf(_czas_jednorazowy, 0.05) * fr.size()))
	spr.texture = fr[i]

func _process(delta: float) -> void:
	_t += delta
	if not _petla and _t >= _czas_jednorazowy and anim != "death":
		play("idle")
	_klatka()
	if _blysk > 0.0:
		_blysk = maxf(0.0, _blysk - delta * 7.0)
		if _mat != null:
			_mat.set_shader_parameter("sila", minf(1.0, _blysk * 1.6))
	if spr == null:
		queue_redraw()

func blysk() -> void:
	_blysk = 1.0

func ustaw(hp_: float, statusy_: Array, akt: float = 0.0, maks: float = 0.0) -> void:
	if absf(hp_ - hp) > 0.001 or statusy_ != statusy or absf(akt - hp_akt) > 0.4:
		hp = hp_
		statusy = statusy_
		hp_akt = akt
		hp_max = maks
		queue_redraw()

## Wizualizacja ataku wręcz: szybki doskok do celu, cios, jeszcze szybszy powrót na pole. Zasad walki nie zmienia.
func doskok(cel: Vector2, dom: Vector2, skala_czasu: float = 1.0) -> void:
	if martwy:
		return
	var k := 1.0 / maxf(skala_czasu, 0.1)
	w_doskoku = true
	z_index = 5
	var tw := create_tween()
	tw.tween_property(self, "position", cel, 0.13 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): play("attack", false, 0.3 * k))
	tw.tween_interval(0.3 * k)
	tw.tween_property(self, "position", dom, 0.1 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		w_doskoku = false
		z_index = 0)

## Śmierć bohatera: przewraca się (animacja śmierci albo obrót na plecy), pod nim rozlewa się kałuża,
## a ciało powoli tonie w niej i znika. ziemia_y = linia ziemi w świecie; po_upadku woła się, gdy ciało leży.
func polegnij(po_upadku: Callable, tonie_s: float = 5.0) -> void:
	martwy = true
	pokaz_hp = false
	queue_redraw()
	var ma_smierc := anims.has("death")
	var grubosc := float(ph.get("w", 46))
	var tw := create_tween()
	if ma_smierc:
		play("death", false, 0.9)
		tw.tween_interval(0.95)
		grubosc = 56.0
	else:
		play("idle")
		tw.tween_property(self, "rotation", -PI * 0.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(self, "position:y", position.y - grubosc * 0.45, 0.45)
		tw.tween_property(self, "position:y", position.y - grubosc * 0.38, 0.08)          # lekkie odbicie od ziemi
	tw.tween_callback(func():
		if _mat != null:
			_mat.set_shader_parameter("ziemia", global_position.y + (3.0 if ma_smierc else grubosc * 0.38 + 3.0))
		po_upadku.call())
	tw.tween_interval(0.8)
	if _mat != null:
		tw.tween_property(self, "position:y", position.y + grubosc + 8.0 - (0.0 if ma_smierc else grubosc * 0.38), tonie_s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		tw.tween_property(self, "modulate:a", 0.0, tonie_s)          # placeholder bez obrazka: po prostu zanika
	tw.tween_callback(func(): visible = false)

func umrzyj() -> void:
	martwy = true
	pokaz_hp = false
	play("death", false, 0.6)
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(self, "modulate:a", 0.0, 0.5)
	queue_redraw()

func _draw() -> void:
	var w := float(ph.get("w", 40))
	if spr == null:
		# placeholder: sylwetka w kolorze postaci
		var c := Art.col(str(ph.get("kolor", "#777777")))
		var bob := sin(_t * (9.0 if anim == "walk" else 2.5)) * (3.0 if anim == "walk" else 1.0)
		var body := Rect2(-w * 0.5, -wys + bob + w * 0.45, w, wys - w * 0.45)
		draw_rect(body.grow(2), Color(0.05, 0.03, 0.03))
		draw_rect(body, c)
		draw_circle(Vector2(0, -wys + bob + w * 0.3), w * 0.36 + 2, Color(0.05, 0.03, 0.03))
		draw_circle(Vector2(0, -wys + bob + w * 0.3), w * 0.36, c.lightened(0.25))
		var kier := -1.0 if wrog else 1.0
		draw_rect(Rect2(kier * w * 0.5 - (6 if kier < 0 else 0), -wys * 0.62 + bob, 6, wys * 0.3), c.darkened(0.3))
		if _blysk > 0.0:
			var b := Color(1, 1, 1, minf(1.0, _blysk * 1.6)) if wrog else Color(1.0, 0.25, 0.2, minf(1.0, _blysk))
			draw_rect(body, b)
			draw_circle(Vector2(0, -wys + bob + w * 0.3), w * 0.36, b)
		if anim == "attack":
			draw_line(Vector2(kier * w * 0.5, -wys * 0.6), Vector2(kier * (w * 0.5 + 46), -wys * 0.75), Color(0.9, 0.9, 0.85), 4)
	if pokaz_hp:
		var bw := 86.0 if boss else 46.0
		var by := -wys - (22.0 if spr == null else 14.0)
		draw_rect(Rect2(-bw * 0.5 - 1, by - 1, bw + 2, 8), Color(0.03, 0.02, 0.02))
		draw_rect(Rect2(-bw * 0.5, by, bw * clampf(hp, 0.0, 1.0), 6), Color(0.75, 0.16, 0.13) if wrog else Color(0.35, 0.72, 0.28))
		var sx := -bw * 0.5
		for s in statusy:
			var kol := Color(1, 0.9, 0.2)
			match str(s):
				"spowolnienie": kol = Color(0.35, 0.6, 1.0)
				"podpalenie": kol = Color(1.0, 0.5, 0.1)
				"oslabienie": kol = Color(0.7, 0.3, 0.9)
				"wzmocnienie": kol = Color(1.0, 0.3, 0.3)
				"tarcza": kol = Color(0.8, 0.8, 0.9)
				"trucizna": kol = Color(0.45, 0.95, 0.25)
			if str(s) == "trucizna":          # zielona kropla jadu, większa od zwykłych znaczników
				var c := Vector2(sx + 5, by - 7)
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(4.5, -1), c + Vector2(-4.5, -1)]), Color(0.05, 0.12, 0.03))
				draw_circle(c + Vector2(0, 1), 5.5, Color(0.05, 0.12, 0.03))
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6.5), c + Vector2(3.6, -0.5), c + Vector2(-3.6, -0.5)]), kol)
				draw_circle(c + Vector2(0, 1), 4.2, kol)
				draw_circle(c + Vector2(-1.4, 0), 1.2, Color(0.85, 1.0, 0.7))
				sx += 12.0
				continue
			draw_rect(Rect2(sx, by - 10, 8, 8), kol)
			sx += 10.0
	if pokaz_etykiete and pokaz_hp and hp_max > 0.0:
		var f := Gk.f_gruby()
		var n := etykieta
		var nw := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string_outline(f, Vector2(-nw * 0.5, 15), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0.02, 0.01, 0.01, 0.9))
		draw_string(f, Vector2(-nw * 0.5, 15), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.88, 0.75))
		var t := "%d / %d" % [ceili(hp_akt), roundi(hp_max)]
		var tw2 := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string_outline(f, Vector2(-tw2 * 0.5, 29), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0.02, 0.01, 0.01, 0.9))
		draw_string(f, Vector2(-tw2 * 0.5, 29), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.45, 0.4))

## Prostokąt (w układzie rodzica) paska życia - cel złotej strzałki samouczka.
func rect_paska_hp() -> Rect2:
	var bw := 86.0 if boss else 46.0
	var by := -wys - (22.0 if spr == null else 14.0)
	return Rect2(position + Vector2(-bw * 0.5 - 1, by - 1), Vector2(bw + 2, 8))

## Prostokąt znacznika statusu (np. trucizny) nad paskiem życia; pusty, gdy postać go nie ma.
func rect_statusu(typ: String) -> Rect2:
	var bw := 86.0 if boss else 46.0
	var by := -wys - (22.0 if spr == null else 14.0)
	var sx := -bw * 0.5
	for s in statusy:
		var w := 12.0 if str(s) == "trucizna" else 10.0
		if str(s) == typ:
			return Rect2(position + Vector2(sx - 1, by - 16), Vector2(w, 14))
		sx += w
	return Rect2()

## Prostokąt sylwetki postaci (w układzie rodzica). Poległy leży głową w lewo - wtedy prostokąt ciała na ziemi.
func rect_postaci() -> Rect2:
	var w := float(ph.get("w", 40))
	if martwy and not wrog:
		return Rect2(position + Vector2(-wys * 0.95, -w * 1.1), Vector2(wys * 1.1, w * 1.1 + 12.0))
	return Rect2(position + Vector2(-w * 0.75, -wys), Vector2(w * 1.5, wys))
