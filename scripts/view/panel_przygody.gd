class_name PanelPrzygody
extends PanelContainer
## Panel przygody w rogu ekranu: nazwa, cel z paskiem postępu, tor plansz (ukończone / bieżąca / kłódki / boss).
## Wspólny dla bitwy i karczmy - karczma to pierwsza plansza prologu.

var lbl_nazwa: Label
var lbl_cel: Label
var pasek: Control
var tor: HBoxContainer
var postep: float = 0.0

static func nowy(nazwa: String) -> PanelPrzygody:
	var p := PanelPrzygody.new()
	p._buduj(nazwa)
	return p

func _buduj(nazwa: String) -> void:
	add_theme_stylebox_override("panel", Gk.styl_panelu(0.88, 10.0))
	draw.connect(func(): Gk._ornament(self, Gk.ZLOTO))
	theme = Gk.theme()
	position = Vector2(920, 8)
	custom_minimum_size = Vector2(350, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pv := Gk.vb(4)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pv)
	lbl_nazwa = Gk.tytul(nazwa, 20)
	lbl_nazwa.clip_text = true
	pv.add_child(lbl_nazwa)
	lbl_cel = Gk.tekst("", 15, Gk.TEKST, false)
	lbl_cel.clip_text = true
	pv.add_child(lbl_cel)
	pasek = Control.new()
	pasek.custom_minimum_size = Vector2(0, 12)
	pasek.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pasek.draw.connect(func():
		var r := Rect2(Vector2.ZERO, pasek.size)
		pasek.draw_rect(r, Color(0.03, 0.02, 0.02))
		pasek.draw_rect(Rect2(1, 1, (r.size.x - 2) * clampf(postep, 0.0, 1.0), r.size.y - 2), Color(0.93, 0.6, 0.12))
		pasek.draw_rect(r, Gk.ZLOTO_C, false, 1.0))
	pv.add_child(pasek)
	tor = Gk.hb(5)
	tor.alignment = BoxContainer.ALIGNMENT_CENTER
	tor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(tor)

func ustaw_cel(t: String, p: float) -> void:
	lbl_cel.text = t
	if absf(p - postep) > 0.002:
		postep = p
		pasek.queue_redraw()

## Tor plansz: ukończone na zielono, bieżąca z numerem, kolejne z kłódką, ostatnia to boss.
func ustaw_tor(plansze: Array, biezaca: int) -> void:
	for c in tor.get_children():
		tor.remove_child(c)
		c.queue_free()
	for i in plansze.size():
		var boss := bool(plansze[i].get("boss", false))
		var k := Control.new()
		k.custom_minimum_size = Vector2(34, 34)
		k.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var stan := 0 if i < biezaca else (1 if i == biezaca else 2)
		k.draw.connect(func():
			var r := Rect2(Vector2.ZERO, k.size)
			var tlo := Color(0.16, 0.42, 0.14) if stan == 0 else (Color(0.45, 0.07, 0.06) if stan == 1 else Color(0.08, 0.05, 0.05))
			k.draw_rect(r, tlo)
			k.draw_rect(r, Gk.ZLOTO_J if stan == 1 else Gk.ZLOTO_C, false, 3.0 if stan == 1 else 1.0)
			if stan == 1 and not boss:
				var f := Gk.f_tytul()
				var t := str(i + 1)
				var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
				k.draw_string(f, Vector2((r.size.x - w) * 0.5, 25), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Gk.ZLOTO_J))
		var ikona := ""
		if stan == 0:
			ikona = "ptaszek"
		elif boss:
			ikona = "czaszka"
		elif stan == 2:
			ikona = "klodka"
		if ikona != "":
			var ik := Ikona.nowa(ikona, 20.0, Color(0.75, 1.0, 0.7) if stan == 0 else (Gk.SZKARLAT_J if boss else Gk.PRZYG))
			ik.position = Vector2(7, 7)
			k.add_child(ik)
		tor.add_child(k)

## Prostokąt i-tej planszy na torze (układ ekranu) - cel strzałki samouczka.
func rect_planszy(i: int) -> Rect2:
	if i < 0 or i >= tor.get_child_count():
		return tor.get_global_rect()
	return (tor.get_child(i) as Control).get_global_rect()

func rect_celu() -> Rect2:
	return lbl_cel.get_global_rect().merge(pasek.get_global_rect())
