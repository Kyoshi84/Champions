class_name TutorialPanel
extends CanvasLayer
## Panel samouczka: szeroka ramka na dole ekranu (ciemna skóra, złote okucia, szkarłatne pasy, herb Gwardii),
## portret narratora po lewej, imię nad tekstem, „OK” po prawej. Do tego złota strzałka nad wskazywanym elementem.
## Działa także wtedy, gdy scena pod spodem stoi (process_mode ALWAYS). Treść i zachowanie: TutorialManager.

const MARGINES := 8.0
const PORTRET := 104.0

var szer: float = 1000.0         # wpis z "uklad": "lewy" ma węższy panel przy lewej krawędzi (prawa kolumna ekranu zostaje widoczna)
var lewy: bool = false
var ramka: PanelContainer
var tekst: Label
var imie: Label
var btn_ok: Button
var btn_pomin: Button
var strzalka: ZlotaStrzalka
var herb: Control
var _ok: Callable
var _pomin: Callable
var _wiek: float = 0.0
var _gora: bool = false           # panel u góry ekranu, gdy na dole zasłaniałby wskazywany element albo postacie
var _wjazd: float = 0.0           # 0..1 - animacja pojawienia się
var _schodzi: bool = false

func setup(wpis: Dictionary, narrator: Dictionary, ok: Callable, pomin: Callable, mozna_pominac: bool) -> void:
	_ok = ok
	_pomin = pomin
	layer = 60
	lewy = str(wpis.get("uklad", "")) == "lewy"
	if lewy:
		szer = 764.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "samouczek_" + str(wpis.get("id", ""))
	var root := Control.new()
	root.theme = Gk.theme()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	strzalka = ZlotaStrzalka.new()
	root.add_child(strzalka)

	ramka = PanelContainer.new()
	ramka.name = "samouczek_ramka"
	ramka.mouse_filter = Control.MOUSE_FILTER_STOP
	ramka.custom_minimum_size = Vector2(szer, 128)
	var sb := StyleBoxEmpty.new()
	sb.content_margin_left = 16
	sb.content_margin_right = 18
	sb.content_margin_top = 16
	sb.content_margin_bottom = 14
	ramka.add_theme_stylebox_override("panel", sb)
	ramka.draw.connect(_rysuj_ramke)
	root.add_child(ramka)

	var h := Gk.hb(16)
	ramka.add_child(h)
	# portret narratora w złotej oprawie
	var oprawa := Control.new()
	oprawa.custom_minimum_size = Vector2(PORTRET, PORTRET)
	oprawa.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	oprawa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := Gk.tekstura(str(wpis.get("portret", narrator.get("portret", ""))))
	oprawa.draw.connect(func():
		var r := Rect2(Vector2.ZERO, oprawa.size)
		oprawa.draw_rect(r.grow(3), Color(0.02, 0.01, 0.01))
		oprawa.draw_rect(r.grow(1), Gk.ZLOTO)
		oprawa.draw_rect(r.grow(-1), Gk.SZKARLAT)
		oprawa.draw_rect(r.grow(-3), Color(0.16, 0.05, 0.04))
		if tex != null:
			oprawa.draw_texture_rect(tex, r.grow(-3), false)
		oprawa.draw_rect(r.grow(-3), Gk.ZLOTO_C, false, 1.0))
	oprawa.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	oprawa.name = "portret"
	h.add_child(oprawa)

	var srodek := Gk.vb(4)
	srodek.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srodek.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(srodek)
	var naglowek := Gk.hb(10)
	naglowek.mouse_filter = Control.MOUSE_FILTER_IGNORE
	imie = Gk.tytul(str(narrator.get("imie", "")), 22, Gk.ZLOTO_J)
	imie.name = "imie"
	naglowek.add_child(imie)
	var tyt := Gk.tekst(str(narrator.get("tytul", "")), 14, Gk.PRZYG, false)
	tyt.size_flags_vertical = Control.SIZE_SHRINK_END
	naglowek.add_child(tyt)
	srodek.add_child(naglowek)
	var kreska := ColorRect.new()
	kreska.color = Color(Gk.ZLOTO_C, 0.9)
	kreska.custom_minimum_size = Vector2(0, 1)
	kreska.mouse_filter = Control.MOUSE_FILTER_IGNORE
	srodek.add_child(kreska)
	tekst = Gk.tekst(str(wpis.get("tekst", "")), 18, Gk.TEKST)
	tekst.name = "tekst"
	tekst.custom_minimum_size = Vector2(szer - PORTRET - 16 * 2 - 34 - 150, 0)
	srodek.add_child(tekst)

	var prawa := Gk.vb(6)
	prawa.alignment = BoxContainer.ALIGNMENT_CENTER
	prawa.custom_minimum_size = Vector2(136, 0)
	prawa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(prawa)
	btn_ok = Gk.przycisk("OK", func(): _klik(_ok), true, 120.0, 54.0)
	btn_ok.name = "samouczek_ok"
	btn_ok.add_theme_font_size_override("font_size", 24)
	btn_ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	prawa.add_child(btn_ok)
	if mozna_pominac:
		btn_pomin = Button.new()
		btn_pomin.name = "samouczek_pomin"
		btn_pomin.text = "Pomiń samouczek"
		btn_pomin.flat = true
		btn_pomin.focus_mode = Control.FOCUS_NONE
		btn_pomin.add_theme_font_size_override("font_size", 13)
		btn_pomin.add_theme_color_override("font_color", Gk.PRZYG)
		btn_pomin.add_theme_color_override("font_hover_color", Gk.ZLOTO_J)
		btn_pomin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn_pomin.pressed.connect(func(): _klik(_pomin))
		prawa.add_child(btn_pomin)
	# herb Szkarłatnej Gwardii wpięty w górną krawędź ramki
	herb = Gk.herb(44.0)
	herb.name = "herb"
	herb.size = Vector2(44, 44)
	root.add_child(herb)
	_ustaw_polozenie()
	var tw := create_tween()
	tw.tween_property(self, "_wjazd", 1.0, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	Audio.play("ui_samouczek")

func _klik(cb: Callable) -> void:
	if _schodzi:
		return
	cb.call()

## Zamknięcie: panel zjeżdża i blednie, strzałka znika od razu.
func schowaj() -> void:
	_schodzi = true
	strzalka.visible = false
	if btn_ok != null:
		btn_ok.disabled = true
	var tw := create_tween()
	tw.tween_property(self, "_wjazd", 0.0, 0.18).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)

func _process(d: float) -> void:
	_wiek += d
	_ustaw_polozenie()
	if not _schodzi:
		strzalka.cel = TutorialManager.rect_celu()

## Dół ekranu; jeśli tam zasłaniałby wskazywany element albo postacie - góra (wybiera mniej zasłaniające miejsce).
func _ustaw_polozenie() -> void:
	if ramka == null:
		return
	var rozm := Vector2(szer, maxf(128.0, ramka.get_combined_minimum_size().y))
	var x := 20.0 if lewy else (1280.0 - szer) * 0.5
	var dol := Rect2(Vector2(x, 720.0 - rozm.y - MARGINES), rozm)
	var gora := Rect2(Vector2(x, 150.0), rozm)
	if not _schodzi and (_wjazd < 0.05 or _wiek < 0.2):      # świeży ekran układa się przez 1-2 klatki, dopiero wtedy znamy miejsce celu
		var chronione := TutorialManager.obszary_chronione()
		var cel := TutorialManager.rect_celu()
		var kara_dol := _zakrycie(dol, chronione) + (100000.0 if cel.has_area() and dol.grow(30).intersects(cel) else 0.0)
		var kara_gora := _zakrycie(gora, chronione) + (100000.0 if cel.has_area() and gora.grow(30).intersects(cel) else 0.0)
		_gora = kara_gora + 1.0 < kara_dol * 0.6
	var r := gora if _gora else dol
	ramka.size = r.size
	ramka.position = r.position + Vector2(0, (1.0 - _wjazd) * (-30.0 if _gora else 30.0))
	ramka.modulate.a = _wjazd
	if herb != null:
		herb.position = ramka.position + Vector2(ramka.size.x * 0.5 - 22.0, -26.0)
		herb.modulate.a = _wjazd

func _zakrycie(r: Rect2, lista: Array) -> float:
	var s := 0.0
	for o in lista:
		if o is Rect2 and r.intersects(o):
			s += r.intersection(o).get_area()
	return s

func _rysuj_ramke() -> void:
	var r := Rect2(Vector2.ZERO, ramka.size)
	# cień i ciemna skóra z delikatnym gradientem i słojami
	ramka.draw_rect(Rect2(r.position + Vector2(0, 6), r.size), Color(0, 0, 0, 0.45))
	var gor := Color(0.17, 0.09, 0.07, 0.97)
	var dol := Color(0.08, 0.04, 0.035, 0.97)
	ramka.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([gor, gor, dol, dol]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 26:
		var y := rng.randf_range(10, r.size.y - 10)
		var x0 := rng.randf_range(10, r.size.x - 200)
		ramka.draw_line(Vector2(x0, y), Vector2(x0 + rng.randf_range(60, 200), y + rng.randf_range(-3, 3)), Color(0, 0, 0, 0.12), 1.0)
	# szkarłatne pasy wzdłuż krawędzi
	ramka.draw_rect(Rect2(6, 6, r.size.x - 12, 4), Gk.SZKARLAT)
	ramka.draw_rect(Rect2(6, r.size.y - 10, r.size.x - 12, 4), Gk.SZKARLAT)
	# złote okucie: gruba obręcz, cienka wewnętrzna linia
	ramka.draw_rect(r, Color(0.02, 0.01, 0.01), false, 5.0)
	ramka.draw_rect(r.grow(-1.5), Gk.ZLOTO, false, 3.0)
	ramka.draw_rect(r.grow(-11), Color(Gk.ZLOTO_C, 0.85), false, 1.0)
	# narożniki: złote romby z ciemnym środkiem
	for c in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var p := PackedVector2Array([c + Vector2(0, -9), c + Vector2(9, 0), c + Vector2(0, 9), c + Vector2(-9, 0)])
		ramka.draw_colored_polygon(p, Gk.ZLOTO)
		ramka.draw_polyline(PackedVector2Array([p[0], p[1], p[2], p[3], p[0]]), Color(0.02, 0.01, 0.01), 1.5)
		ramka.draw_circle(c, 2.5, Gk.SZKARLAT)
	# ornamenty po bokach herbu
	var sx := r.size.x * 0.5
	for k in [-1.0, 1.0]:
		ramka.draw_line(Vector2(sx + k * 30, 2), Vector2(sx + k * 110, 2), Gk.ZLOTO_J, 2.0)
		ramka.draw_colored_polygon(PackedVector2Array([Vector2(sx + k * 112, -3), Vector2(sx + k * 120, 2), Vector2(sx + k * 112, 7)]), Gk.ZLOTO_J)


## Złota strzałka: unosi się nad wskazywanym elementem (albo pod nim, gdy element jest u góry ekranu),
## pulsuje i „dźga” w jego stronę. Element obwodzi migocząca złota ramka.
class ZlotaStrzalka extends Control:
	var cel: Rect2 = Rect2()
	var _t: float = 0.0
	var _dojazd: float = 1.0       # 1 -> 0: strzałka nadlatuje z oddali do celu

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		create_tween().tween_property(self, "_dojazd", 0.0, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	## Gdzie wbija się grot i w którą stronę patrzy (w dół / w górę).
	func punkt() -> Array:
		var w_dol := cel.position.y > 140.0
		var p := Vector2(cel.get_center().x, cel.position.y - 4.0) if w_dol else Vector2(cel.get_center().x, cel.end.y + 4.0)
		return [p, Vector2(0, 1) if w_dol else Vector2(0, -1)]

	func _draw() -> void:
		if not cel.has_area():
			return
		var puls := 0.5 + 0.5 * sin(_t * 6.0)
		# obwódka wskazywanego elementu
		var o := cel.grow(4.0 + puls * 2.0)
		draw_rect(o, Color(0.02, 0.01, 0.01, 0.55), false, 4.0)
		draw_rect(o, Color(Gk.ZLOTO_J, 0.55 + 0.45 * puls), false, 2.0)
		var pk: Array = punkt()
		var kier: Vector2 = pk[1]
		var odstep := 6.0 + 9.0 * puls + _dojazd * 120.0
		var grot: Vector2 = pk[0] - kier * odstep
		var sk := 1.0 + 0.1 * puls
		draw_set_transform(grot, 0.0 if kier.y > 0.0 else PI, Vector2(sk, sk))
		var poza := PackedVector2Array([Vector2(0, 0), Vector2(-25, -30), Vector2(-9, -30), Vector2(-9, -66), Vector2(9, -66), Vector2(9, -30), Vector2(25, -30)])
		var obrys := PackedVector2Array([Vector2(0, 5), Vector2(-31, -33), Vector2(-12, -33), Vector2(-12, -70), Vector2(12, -70), Vector2(12, -33), Vector2(31, -33)])
		draw_colored_polygon(obrys, Color(0.03, 0.015, 0.01, 0.95))
		draw_colored_polygon(poza, Gk.ZLOTO)
		# jasna lewa połowa (połysk) i ciemniejsza prawa krawędź
		draw_colored_polygon(PackedVector2Array([Vector2(0, -4), Vector2(-19, -27), Vector2(-5, -27), Vector2(-5, -62), Vector2(0, -62)]), Gk.ZLOTO_J)
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(25, -30), Vector2(18, -30), Vector2(0, -8)]), Gk.ZLOTO_C)
		draw_circle(Vector2(0, -50), 3.0, Gk.SZKARLAT_J)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
