class_name PanelRozkazu
extends PanelContainer
## Aktywny Rozkaz na ekranie walki, pod Wsparciem Taktycznym: ikona, nazwa ze stopniem i dowódca. Znika, gdy dowódca padnie.
## Najechanie albo dotknięcie pokazuje premie; panel łapie kliknięcia, więc nie używa przy tym wsparcia.

var rozkaz: Dictionary = {}
var opis: PanelContainer
var _opis_t: float = 0.0

## wrog = Rozkaz przeciwników na arenie: prawa strona ekranu, barwa spaczenia.
static func nowy(r: Dictionary, dowodca: String, wrog: bool = false) -> PanelRozkazu:
	var p := PanelRozkazu.new()
	p.rozkaz = r
	p.name = "panel_rozkazu_wroga" if wrog else "panel_rozkazu"
	p.theme = Gk.theme()
	p.add_theme_stylebox_override("panel", Gk.styl_panelu(0.8, 6.0))
	p.custom_minimum_size = Vector2(224, 0)
	p.position = Vector2(920, 104) if wrog else Vector2(16, 124)
	if wrog:
		p.custom_minimum_size.x = 350.0
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var h := Gk.hb(9)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	h.add_child(Ikona.nowa(str(r.get("ikona", "sztandar")), 34.0, Color(0.5, 0.78, 0.28) if wrog else Color(0.93, 0.32, 0.24)))
	var v := Gk.vb(-2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(Gk.gruby(("%s  %s" % [str(r.get("nazwa", "")), Rozkaz.rzymska(int(r.get("stopien", 0)))]).strip_edges(), 14, Gk.ZLOTO_J))
	v.add_child(Gk.tekst(dowodca, 13, Gk.PRZYG, false))
	p.mouse_entered.connect(func(): p._pokaz_opis(true))
	p.mouse_exited.connect(func(): p._pokaz_opis(false))
	p.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			p._pokaz_opis(true)
			p._opis_t = 3.0)
	return p

func _pokaz_opis(tak: bool) -> void:
	_opis_t = 0.0
	if tak and opis == null:
		opis = Gk.rama(12.0, 0.95)
		opis.name = "opis_rozkazu"
		opis.top_level = true
		opis.mouse_filter = Control.MOUSE_FILTER_IGNORE
		opis.custom_minimum_size = Vector2(330, 0)
		opis.theme = Gk.theme()
		var v := Gk.vb(5)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		opis.add_child(v)
		for w in KDowodca.wiersze(rozkaz):
			v.add_child(Gk.tekst("%s: %s" % [w[0], w[1]], 15, w[2]))
		v.add_child(Gk.tekst("Działa, dopóki dowódca żyje.", 14, Gk.PRZYG))
		add_child(opis)
		opis.global_position = global_position + Vector2(0, size.y + 6.0)
	if opis != null:
		opis.visible = tak

func _process(delta: float) -> void:
	if _opis_t > 0.0:
		_opis_t -= delta
		if _opis_t <= 0.0:
			_pokaz_opis(false)
