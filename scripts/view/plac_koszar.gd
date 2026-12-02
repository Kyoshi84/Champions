class_name PlacKoszar
extends Control
## Główny ekran Koszar: nocny plac Szkarłatnej Gwardii (assets/ui/koszary/plac.jpg) z klikalnymi miejscami.
## Obraz wypełnia ekran (przy proporcjach bliskich kwadratu zmniejsza się, żeby nie uciąć budynków), a miejsca są zapisane w pikselach
## oryginalnego obrazka i przeliczane razem z nim - dlatego zawsze leżą na właściwych budynkach.
## Pod każdym miejscem wisi mała tabliczka: dokąd prowadzi i co tam czeka.

const OBRAZ := "res://assets/ui/koszary/plac.jpg"
const ROZMIAR := Vector2(1672, 941)        # rozmiar obrazka, do którego odnoszą się prostokąty miejsc

var tex: Texture2D = null
var miejsca: Array = []        # [{"id", "obszar": Rect2 w pikselach obrazka, "tabliczka": Vector2, "przycisk", "plakietka"}]

static func nowy() -> PlacKoszar:
	var p := PlacKoszar.new()
	p.name = "plac"
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if ResourceLoader.exists(OBRAZ):
		p.tex = load(OBRAZ)
	return p

## Dodaje klikalne miejsce. obszar i punkt tabliczki (środek jej górnej krawędzi) w pikselach obrazka.
func dodaj(id: String, obszar: Rect2, tabliczka: Vector2, tytul: String, opis: String, cb: Callable,
		kolor_opisu: Color = Gk.TEKST, zamkniete: bool = false) -> Button:
	var b := Button.new()
	b.name = "miejsce_" + id
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tytul
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", Gk.sb(Color(1.0, 0.85, 0.45, 0.10), Gk.ZLOTO_J, 2, 0.0, 10))
	b.add_theme_stylebox_override("pressed", Gk.sb(Color(0.9, 0.15, 0.08, 0.22), Gk.ZLOTO_J, 3, 0.0, 10))
	b.pressed.connect(func():
		Audio.play("ui_click")
		cb.call())
	add_child(b)
	# tabliczka: nazwa celu i jedna linijka stanu; nie łapie dotknięć, ale podświetla się razem z miejscem
	var pl := PanelContainer.new()
	pl.name = "tabliczka_" + id
	pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := Gk.sb(Color(0.06, 0.03, 0.03, 0.86), Gk.ZLOTO_C if zamkniete else Gk.ZLOTO, 2, 6.0, 6)
	st.content_margin_left = 12
	st.content_margin_right = 12
	pl.add_theme_stylebox_override("panel", st)
	var v := Gk.vb(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gk.hb(6)
	g.alignment = BoxContainer.ALIGNMENT_CENTER
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := Gk.tytul(tytul, 20, Gk.PRZYG if zamkniete else Gk.ZLOTO_J)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.add_child(t)
	if zamkniete:
		g.add_child(Ikona.nowa("klodka", 18.0, Gk.PRZYG))
	v.add_child(g)
	if opis != "":
		var o := Gk.tekst(opis, 14, kolor_opisu, false)
		o.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(o)
	pl.add_child(v)
	Gk._bierny(pl)
	add_child(pl)
	b.mouse_entered.connect(func(): pl.modulate = Color(1.25, 1.18, 1.0))
	b.mouse_exited.connect(func(): pl.modulate = Color.WHITE)
	miejsca.append({"id": id, "obszar": obszar, "tabliczka": tabliczka, "przycisk": b, "plakietka": pl})
	_ulozenie.call_deferred()
	queue_redraw()
	return b

## Skala i przesunięcie obrazka na ekranie. Obraz wypełnia ekran, ale nigdy nie ucina klikalnych miejsc:
## na ekranach bliskich kwadratu (tablety 4:3) zmniejsza się, a puste pasy wypełnia ciemne tło.
func _przeliczenie() -> Array:
	var sk := maxf(size.x / ROZMIAR.x, size.y / ROZMIAR.y)
	if miejsca.is_empty():
		return [sk, (size - ROZMIAR * sk) * 0.5]
	var bb: Rect2 = miejsca[0]["obszar"]
	for m in miejsca:
		bb = bb.merge(m["obszar"])
	sk = minf(sk, minf(size.x / bb.size.x, size.y / bb.size.y))
	var off := (size - ROZMIAR * sk) * 0.5
	# lewa/górna krawędź miejsc nie wyjdzie poza ekran (off ≥ -pos·sk), prawa/dolna też (off ≤ ekran - koniec·sk)
	off.x = clampf(off.x, -bb.position.x * sk, size.x - bb.end.x * sk)
	off.y = clampf(off.y, -bb.position.y * sk, size.y - bb.end.y * sk)
	return [sk, off]

func na_ekran(r: Rect2) -> Rect2:
	var p := _przeliczenie()
	return Rect2(r.position * float(p[0]) + p[1], r.size * float(p[0]))

func _ulozenie() -> void:
	var p := _przeliczenie()
	var sk: float = p[0]
	var off: Vector2 = p[1]
	for m in miejsca:
		var r := na_ekran(m["obszar"])
		var b: Button = m["przycisk"]
		b.position = r.position
		b.size = r.size
		var pl: PanelContainer = m["plakietka"]
		pl.reset_size()
		var w := pl.get_combined_minimum_size()
		var punkt: Vector2 = m["tabliczka"] * sk + off
		# tabliczka zawsze cała na ekranie
		pl.position = Vector2(clampf(punkt.x - w.x * 0.5, 6.0, size.x - w.x - 6.0), clampf(punkt.y, 6.0, size.y - w.y - 6.0))
		pl.size = w

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_ulozenie()
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.02, 0.025))
	if tex != null:
		var p := _przeliczenie()
		draw_texture_rect(tex, Rect2(p[1], ROZMIAR * float(p[0])), false)
	# cień pod nagłówkiem i pod dolnym paskiem, żeby napisy były czytelne na jasnym obrazie
	var n := 12
	for i in n:
		var f := float(i) / float(n)
		draw_rect(Rect2(0, 110.0 * f, size.x, 110.0 / n + 1.0), Color(0, 0, 0, 0.72 * (1.0 - f)))
		draw_rect(Rect2(0, size.y - 90.0 * (f + 1.0 / n), size.x, 90.0 / n + 1.0), Color(0, 0, 0, 0.55 * (1.0 - f)))
