class_name VfxEfekt
extends Node2D
## Jeden działający efekt jednorazowy: kilka części (klatki, pierścień, poświata, gwiazda, słup światła) rysowanych razem.
## Węzły są używane ponownie (pula w VfxManager). Stoi w świecie gry, więc postacie z przodu go zasłaniają.

var czesci: Array = []       # [{rodzaj, t, koniec, p, kol, ...}]; t < 0 = jeszcze czeka
var tempo: float = 1.0
var wolny: Callable          # co zrobić po zakończeniu (powrót do puli)

func _init() -> void:
	set_process(false)

func start(gdzie: Vector2, lista: Array, tempo_: float, po: Callable) -> void:
	position = gdzie.round()
	czesci = lista
	tempo = tempo_
	wolny = po
	visible = true
	set_process(true)
	queue_redraw()

func stop() -> void:
	czesci = []
	visible = false
	set_process(false)

func _process(delta: float) -> void:
	var zyje := false
	for c in czesci:
		c["t"] += delta * tempo
		if c["t"] < c["koniec"]:
			zyje = true
	if zyje:
		queue_redraw()
	else:
		stop()
		wolny.call(self)

func _draw() -> void:
	for c in czesci:
		var t: float = c["t"]
		var koniec: float = c["koniec"]
		if t < 0.0 or t >= koniec:
			continue
		var u := t / koniec
		var p: Vector2 = c["p"]
		var kol: Color = c["kol"]
		var kr: float = c["krycie"]
		match c["rodzaj"]:
			"ark":
				var n: String = c["ark"]
				var zanik := 1.0
				if c["petla"]:          # pętla skrócona do czasu efektu: zanika skokami w ostatniej ćwiartce
					zanik = 1.0 if u < 0.7 else (0.66 if u < 0.85 else 0.33)
				var gora := 1.0
				if c["rosnie"] > 0.0:
					gora = minf(1.0, t / c["rosnie"]) * (1.0 if u < 0.75 else maxf(0.15, 1.0 - (u - 0.75) * 3.4))
				VfxLib.rysuj(self, n, VfxLib.klatka(n, t + c["faza"], c["petla"]), p, VfxLib.kod(kol, kr * zanik, c["swieci"], c["barwi"]), c["odbij"], c["skala"], gora)
			"swiatlo":
				var moc := kr * (1.0 - u) * (1.0 if int(t * 30.0) % 2 == 0 else 0.8)
				VfxLib.swiatlo(self, p, float(c["skala"]) * (0.75 + 0.25 * u), kol, moc, c["plasko"])
			"fala":
				VfxLib.pierscien(self, p, c["promien"], u, kol, c["plasko"])
			"slup":
				var sz: float = c["skala"] * (1.0 - u * 0.6)
				VfxLib.swiatlo(self, p, sz, kol, kr * (1.0 - u), 3.4 / maxf(1.0 - u * 0.6, 0.2))
				VfxLib.swiatlo(self, p, sz * 0.5, kol.lerp(Color.WHITE, 0.7), kr * (1.0 - u), 5.0 / maxf(1.0 - u * 0.6, 0.2))
			"gwiazda":
				_gwiazda(p, c["skala"], u, kol)

## Krótki, ostry rozbłysk krytyka: osiem promieni z pikseli, na przemian białe i barwne (miganie co 1/30 s).
func _gwiazda(p: Vector2, skala: float, u: float, kol: Color) -> void:
	var bialy := int(u * 7.0) % 2 == 0
	var k := VfxLib.kod(Color.WHITE if bialy else kol, 1.0 - u * 0.5, true)
	for i in 8:
		var kat := TAU * i / 8.0 + 0.2
		var dl := (92.0 if i % 2 == 0 else 54.0) * skala
		var od := dl * u * 0.9
		var d := Vector2(cos(kat), sin(kat) * 0.8)
		var s := od
		while s < dl:
			var gr := maxf(1.0, roundf(5.0 * (1.0 - s / dl) * (1.0 - u * 0.5)))
			draw_rect(Rect2((p + d * s - Vector2(gr, gr) * 0.5).round(), Vector2(gr, gr)), k)
			s += maxf(2.0, gr)
