class_name VfxBaner
extends Control
## Wejście Ultimate: pas z pędzącymi smugami, wjeżdżająca postać i nazwa umiejętności. Nie zatrzymuje walki i nie łapie dotyku.

const CZAS := 1.15
var t := 0.0
var kol := Color.WHITE
var postac: TextureRect
var napisy: VBoxContainer
var smugi: Array = []

static func pokaz(rodzic: Node, hero_id: String, imie: String, nazwa: String, kolor: Color) -> VfxBaner:
	for n in rodzic.get_children():          # jeden baner naraz - nowe Ultimate zastępuje poprzednie
		if n is VfxBaner:
			n.queue_free()
	var b := VfxBaner.new()
	b.kol = kolor
	b._zbuduj(hero_id, imie, nazwa)
	rodzic.add_child(b)
	return b

func _zbuduj(hero_id: String, imie: String, nazwa: String) -> void:
	name = "baner_ultimate"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 26:
		smugi.append([randf() * 1400.0, randf(), randf_range(900.0, 2200.0), randi_range(60, 260), randi() % 3])
	var pas := Control.new()
	pas.clip_contents = true
	pas.position = Vector2(0, 78)
	pas.size = Vector2(1280, 168)
	pas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pas)
	postac = TextureRect.new()
	postac.mouse_filter = Control.MOUSE_FILTER_IGNORE
	postac.texture = _obraz(hero_id)
	postac.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	postac.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	postac.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if postac.texture != null and postac.texture.get_width() > 300 else CanvasItem.TEXTURE_FILTER_NEAREST
	pas.add_child(postac)
	if postac.texture != null:
		# szeroki kadr na głowę i tors, żeby twarz wypełniała pas
		var ts := postac.texture.get_size()
		var kadr: Array = Data.hero(hero_id).get("portret_kadr", [0.0, 0.0, 1.0])
		var sz := maxf(168.0 / (float(kadr[2]) * ts.x) * 1.15, 176.0 / (ts.y * (1.0 - float(kadr[1]))))
		postac.size = ts * sz
		postac.position = Vector2(0, -float(kadr[1]) * ts.y * sz - 4.0)
		postac.set_meta("x", 250.0 - (float(kadr[0]) + float(kadr[2]) * 0.5) * ts.x * sz)
	napisy = VBoxContainer.new()
	napisy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	napisy.add_theme_constant_override("separation", -6)
	pas.add_child(napisy)
	var l1 := Gk.gruby(imie.to_upper(), 24, kol.lerp(Color.WHITE, 0.45))
	var l2 := Gk.tytul(nazwa, 50, Color(1.0, 0.95, 0.85))
	for l in [l1, l2]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.add_theme_color_override("font_outline_color", Color(0.03, 0.01, 0.01))
		l.add_theme_constant_override("outline_size", 10)
		napisy.add_child(l)
	_ustaw()

static func _obraz(hero_id: String) -> Texture2D:
	return Art.tex(str(Data.hero(hero_id).get("portret", "")))

func _process(delta: float) -> void:
	t += delta
	if t >= CZAS:
		queue_free()
		return
	for s in smugi:
		s[0] -= s[2] * delta
		if s[0] < -300.0:
			s[0] += 1700.0
	_ustaw()
	queue_redraw()

func _ustaw() -> void:
	var wj := ease(clampf(t / 0.18, 0.0, 1.0), 0.25)
	var wy := ease(clampf((t - CZAS + 0.2) / 0.2, 0.0, 1.0), 3.0)
	if postac.texture != null:
		postac.position.x = float(postac.get_meta("x", 0.0)) + lerpf(-520.0, 0.0, wj) + t * 26.0 + wy * 900.0
	napisy.position = Vector2(lerpf(1300.0, 520.0, wj) - t * 34.0 - wy * 1500.0, 42)

func _draw() -> void:
	var otw := ease(clampf(t / 0.12, 0.0, 1.0), 0.3) * (1.0 - ease(clampf((t - CZAS + 0.16) / 0.16, 0.0, 1.0), 2.0))
	var h := roundf(168.0 * otw)
	var y := roundf(162.0 - h * 0.5)
	if h < 2.0:
		return
	draw_rect(Rect2(0, y, 1280, h), Color(0.04, 0.015, 0.02, 0.86))
	for s in smugi:
		var sy := y + roundf(float(s[1]) * (h - 6.0) / 3.0) * 3.0
		var k := kol.darkened(0.55) if s[4] == 0 else (kol if s[4] == 1 else kol.lerp(Color.WHITE, 0.55))
		k.a = 0.55
		draw_rect(Rect2(roundf(s[0]), sy, s[3], 3.0), k)
	for i in 2:          # krawędzie pasa: jasna linia i migocząca barwa
		var yy := y - 6.0 if i == 0 else y + h
		draw_rect(Rect2(0, yy, 1280, 6), kol if int(t * 24.0) % 2 == 0 else kol.lerp(Color.WHITE, 0.6))
		draw_rect(Rect2(0, yy + (0.0 if i == 1 else 4.0), 1280, 2), Color(1, 1, 1, 0.9))
