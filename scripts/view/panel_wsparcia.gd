class_name PanelWsparcia
extends PanelContainer
## Wsparcie Taktyczne na ekranie walki: ikona z upływem odnowienia (ciemny wycinek znika jak wskazówka zegara), nazwa i stan.
## Najechanie albo dotknięcie pokazuje opis. Panel łapie kliknięcia, więc dotknięcie go nie używa umiejętności.

const IKONA := 48.0
var def: Dictionary = {}
var ikona: Control
var lbl_stan: Label
var opis: PanelContainer
var _zostalo: float = 0.0         # 0..1
var _blysk: float = 0.0           # rozbłysk w chwili odzyskania gotowości
var _opis_t: float = 0.0

static func ikona_tex(id: String, kursor: bool = false) -> Texture2D:
	var d := Data.wsparcie_def(id)
	return Art.tex("res://assets/ui/wsparcie/%s%s.png" % [str(d.get("ikona", id)), "_kursor" if kursor else ""])

static func nowy(def_: Dictionary) -> PanelWsparcia:
	var p := PanelWsparcia.new()
	p.def = def_
	p._buduj()
	return p

func _buduj() -> void:
	name = "panel_wsparcia"
	theme = Gk.theme()
	add_theme_stylebox_override("panel", Gk.styl_panelu(0.86, 6.0))
	custom_minimum_size = Vector2(224, 0)
	position = Vector2(16, 54)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var h := Gk.hb(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(h)
	ikona = Control.new()
	ikona.custom_minimum_size = Vector2(IKONA, IKONA)
	ikona.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ikona.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex := ikona_tex(str(def["id"]))
	ikona.draw.connect(func():
		var r := Rect2(Vector2.ZERO, Vector2(IKONA, IKONA))
		if tex != null:
			ikona.draw_texture_rect(tex, r, false)
		if _zostalo > 0.0:
			var pk := PackedVector2Array([r.get_center()])
			var n := maxi(2, int(40 * _zostalo))
			for i in n + 1:
				var k := -PI * 0.5 - TAU * _zostalo * (1.0 - float(i) / n)
				pk.append(r.get_center() + Vector2(cos(k), sin(k)) * (IKONA * 0.5 - 3.0))
			if _zostalo < 0.995:
				ikona.draw_colored_polygon(pk, Color(0.03, 0.02, 0.03, 0.74))
			else:
				ikona.draw_circle(r.get_center(), IKONA * 0.5 - 3.0, Color(0.03, 0.02, 0.03, 0.74))
		if _blysk > 0.0:
			ikona.draw_arc(r.get_center(), IKONA * 0.5 + 4.0 * (1.0 - _blysk), 0, TAU, 36, Color(1.0, 0.92, 0.6, _blysk), 3.0))
	h.add_child(ikona)
	var v := Gk.vb(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(Gk.gruby(str(def.get("nazwa", "")), 17, Gk.ZLOTO_J))
	lbl_stan = Gk.gruby("Gotowe", 14, Gk.ZIELEN)
	lbl_stan.name = "stan"
	v.add_child(lbl_stan)
	mouse_entered.connect(func(): _pokaz_opis(true))
	mouse_exited.connect(func(): _pokaz_opis(false))
	gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:      # dotyk nie ma najechania: opis na 3 sekundy
			_pokaz_opis(true)
			_opis_t = 3.0)

func _pokaz_opis(tak: bool) -> void:
	_opis_t = 0.0
	if tak and opis == null:
		opis = Gk.rama(12.0, 0.95)
		opis.name = "opis_wsparcia"
		opis.top_level = true
		opis.mouse_filter = Control.MOUSE_FILTER_IGNORE
		opis.custom_minimum_size = Vector2(330, 0)
		opis.theme = Gk.theme()
		var v := Gk.vb(5)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		opis.add_child(v)
		for x in [[str(def.get("opis", "")), Gk.TEKST], [", ".join(parametry(def)), Gk.ZLOTO], [str(def.get("ostrzezenie", "")), Gk.SZKARLAT_J]]:
			if x[0] != "":
				v.add_child(Gk.tekst(x[0], 15, x[1]))
		add_child(opis)
		opis.global_position = global_position + Vector2(0, size.y + 6.0)
	if opis != null:
		opis.visible = tak

## Podstawowe liczby umiejętności, w tej samej postaci na karcie wyboru i w opisie w walce.
static func parametry(d: Dictionary) -> Array:
	var out: Array = []
	if float(d.get("obrazenia", 0)) > 0.0:
		out.append("%s obr." % KW._liczba(float(d["obrazenia"])))
	if float(d.get("leczenie_proc", 0)) > 0.0:
		out.append("+%d%% maks. HP" % roundi(float(d["leczenie_proc"]) * 100.0))
	if float(d.get("odpychanie", 0)) > 0.0:
		out.append("odrzut %d" % int(d["odpychanie"]))
	if float(d.get("spowolnienie", 0)) > 0.0:
		out.append("spowolnienie %d%%, %s s" % [roundi(float(d["spowolnienie"]) * 100.0), KW._liczba(float(d["spowolnienie_czas"]))])
	if float(d.get("ogluszenie", 0)) > 0.0:
		out.append("ogłuszenie %s s" % KW._liczba(float(d["ogluszenie"])))
	out.append("odnowienie %s s" % KW._liczba(float(d.get("odnowienie", 1))))
	return out

## Wywoływane co klatkę: ile sekund walki zostało do gotowości.
func ustaw(cd: float) -> void:
	var u := clampf(cd / maxf(float(def.get("odnowienie", 1.0)), 0.05), 0.0, 1.0)
	if u <= 0.0 and _zostalo > 0.0:
		_blysk = 1.0
	if u != _zostalo:
		_zostalo = u
		ikona.queue_redraw()
	var t := "Gotowe" if cd <= 0.0 else "Odnowienie: %.1f s" % cd
	if lbl_stan.text != t:
		lbl_stan.text = t
		lbl_stan.add_theme_color_override("font_color", Gk.ZIELEN if cd <= 0.0 else Gk.PRZYG)

func _process(delta: float) -> void:
	if _blysk > 0.0:
		_blysk = maxf(0.0, _blysk - delta * 2.5)
		ikona.queue_redraw()
	if _opis_t > 0.0:
		_opis_t -= delta
		if _opis_t <= 0.0:
			_pokaz_opis(false)
