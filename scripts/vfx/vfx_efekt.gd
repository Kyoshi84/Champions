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
			"wiatr":
				_wiatr(p, c["skala"], u, kol, kr, c["kurz"], int(c["ziarno"]))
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

## Podmuch: wygięte czoło powietrza pędzące w prawo, za nim poziome smugi i wir kurzu. Wszystko z pikseli 3 px.
func _wiatr(p: Vector2, skala: float, u: float, kol: Color, kr: float, kurz: Color, ziarno: int) -> void:
	var bieg := 1.0 - pow(1.0 - u, 2.2)
	var x0 := -96.0 * skala + 250.0 * skala * bieg
	var moc := kr * (1.0 if u < 0.45 else 1.0 - (u - 0.45) / 0.55)
	var wys := 62.0 * skala
	for w in 3:                              # trzy łuki, każdy następny bledszy i mniejszy
		var h := wys * (1.0 - 0.2 * w)
		var kod := VfxLib.kod(kol.lerp(Color.WHITE, 0.6 - 0.25 * w), moc * (0.95 - 0.28 * w), w == 0)
		var y := -h
		while y <= h:
			var wyg := 1.0 - (y / h) * (y / h)
			var gr := 3.0 * (1.0 + floorf(wyg * (3.4 - w)))
			var q := p + Vector2(x0 - w * 24.0 * skala + wyg * 34.0 * skala, y)
			draw_rect(Rect2((q / 3.0).round() * 3.0, Vector2(gr, 3)), kod)
			y += 3.0
	for i in 9:                              # smugi
		var los := fposmod(sin(float(ziarno + i * 37)) * 43758.5, 1.0)
		var los2 := fposmod(sin(float(ziarno + i * 91)) * 24634.6, 1.0)
		var y2 := lerpf(-wys, wys, (i + 0.5) / 9.0) + (los - 0.5) * 8.0
		var dl := (36.0 + 70.0 * los2) * skala * (1.0 - u * 0.5)
		var xs := x0 - (30.0 + 60.0 * los) * skala - dl
		var k2 := VfxLib.kod(kol, moc * (0.35 + 0.4 * los2))
		draw_rect(Rect2(((p + Vector2(xs, y2)) / 3.0).round() * 3.0, Vector2(roundf(dl / 3.0) * 3.0, 3)), k2)
	for i in 14:                             # wirujący pył za czołem
		var kat := TAU * i / 14.0 + u * 11.0
		var r := (16.0 + 26.0 * fposmod(i * 0.37, 1.0)) * skala * (0.6 + u * 0.8)
		var q := p + Vector2(x0 - 26.0 * skala + cos(kat) * r, 14.0 * skala + sin(kat) * r * 0.8)
		draw_rect(Rect2((q / 3.0).round() * 3.0, Vector2(6, 3) if i % 3 == 0 else Vector2(3, 3)), VfxLib.kod(kurz.lerp(kol, 0.3), moc * 0.9))
