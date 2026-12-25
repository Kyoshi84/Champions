class_name VfxPocisk
extends Node2D
## Pocisk ze śladem. Lot trwa dokładnie tyle, ile podała walka, więc trafienie zgadza się z liczbą obrażeń.

var kol := Color.WHITE
var slad := "smuga"
var gestosc := 1.0
var czastki: VfxCzastki
var tex: Texture2D
var od := Vector2.ZERO
var do_ := Vector2.ZERO
var czas := 0.2
var luk := 0.0
var t := 0.0
var _em := 0.0
var _hist: Array = []

func leci(rodzic: Node, od_: Vector2, cel: Vector2, tex_: Texture2D, czas_: float, luk_: float, kol_zast: Color) -> void:
	od = od_
	do_ = cel
	tex = tex_
	czas = maxf(czas_, 0.02)
	luk = luk_
	if tex == null:
		kol = kol_zast
	material = VfxLib.material()
	z_index = 130
	position = od
	rodzic.add_child(self)

func _gdzie(u: float) -> Vector2:
	var p := od.lerp(do_, u)
	p.y -= sin(u * PI) * luk
	if slad == "magia":          # magiczny pocisk wije się w locie
		p += (do_ - od).orthogonal().normalized() * sin(u * TAU * 1.5) * 9.0 * sin(u * PI)
	return p

func _process(delta: float) -> void:
	t += delta
	if t >= czas:
		queue_free()
		return
	_hist.push_front(position)
	if _hist.size() > 7:
		_hist.pop_back()
	position = _gdzie(t / czas)
	_em += delta * gestosc
	while _em > 0.012:
		_em -= 0.012
		var p := position + Vector2(randf_range(-5, 5), randf_range(-5, 5))
		var cofa := (od - do_).normalized()
		match slad:
			"ogien":
				czastki.dodaj("zar" if randf() < 0.4 else "slad", p, cofa * randf_range(20, 110) + Vector2(0, -20), kol)
			"magia":
				czastki.dodaj("slad", p, cofa * randf_range(10, 60) + Vector2(randf_range(-40, 40), randf_range(-40, 40)), kol)
			"dym":
				if randf() < 0.4:
					czastki.dodaj("dym", p, Vector2(0, -15), Color(0.45, 0.42, 0.40))
	queue_redraw()

func _draw() -> void:
	var kier := (_gdzie(minf(1.0, t / czas + 0.05)) - position)
	var kat := kier.angle() if kier.length() > 0.1 else (do_ - od).angle()
	if slad == "smuga":          # strzała: jasna, stopniowo cieńsza kreska
		var dl := minf(110.0, position.distance_to(od))
		var d := -kier.normalized()
		for i in 3:
			var l := dl * (1.0 - i * 0.3)
			draw_line(Vector2.ZERO, d * l, VfxLib.kod(kol, 0.22 + 0.16 * i, true), 5.0 - i * 2.0)
	else:
		var sw := 1.5 if slad == "ogien" else (1.2 if slad == "magia" else 0.5)
		VfxLib.swiatlo(self, Vector2.ZERO, sw, kol, 0.85 if int(t * 40.0) % 2 == 0 else 0.6)
		for i in _hist.size():          # powidoki pocisku
			if slad == "dym":
				break
			var u := 1.0 - float(i + 1) / 8.0
			var r := (16.0 if slad == "ogien" else 12.0) * u
			var p: Vector2 = (_hist[i] as Vector2) - position
			draw_rect(Rect2((p - Vector2(r, r) * 0.5).round(), Vector2(r, r).round()), VfxLib.kod(kol, 0.5 * u, true))
	if tex != null:
		var obr := kat
		if slad == "dym":
			obr = kat - t / czas * TAU
		draw_set_transform(Vector2.ZERO, obr)
		var mag := slad == "magia"
		draw_texture_rect(tex, Rect2(-tex.get_size() * (0.75 if slad != "smuga" else 0.5), tex.get_size() * (1.5 if slad in ["ogien", "magia"] else 1.0)), false, VfxLib.kod(kol if mag else Color.WHITE, 1.0, false, mag))
		draw_set_transform(Vector2.ZERO)
	else:
		draw_rect(Rect2(-5, -2, 10, 4), VfxLib.kod(kol, 1.0))
