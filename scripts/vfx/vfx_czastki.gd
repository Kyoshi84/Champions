class_name VfxCzastki
extends Node2D
## Wszystkie drobiny walki (iskry, żar, bąble, odłamki) w jednym węźle i jednym rysowaniu. Każda to kilka pikseli
## na siatce ekranu: rdzeń prawie biały, potem barwa, na końcu ciemny brzeg - trzy progi zamiast płynnego zanikania.

const RODZAJE := {
	# czas życia, grawitacja, opór, rozmiar, świeci, ślad
	"iskry":     {"zycie": 0.45, "g": 520.0, "opor": 1.6, "r": 3.0, "swieci": true, "slad": 0.035},
	"zar":       {"zycie": 1.00, "g": -70.0, "opor": 1.8, "r": 3.0, "swieci": true, "slad": 0.0},
	"wznoszace": {"zycie": 0.85, "g": -60.0, "opor": 0.8, "r": 3.0, "swieci": true, "slad": 0.05},
	"bable":     {"zycie": 0.90, "g": -50.0, "opor": 1.5, "r": 4.0, "swieci": false, "slad": 0.0},
	"odlamki":   {"zycie": 0.60, "g": 900.0, "opor": 0.6, "r": 4.0, "swieci": false, "slad": 0.0},
	"wciagane":  {"zycie": 0.55, "g": 0.0, "opor": 0.0, "r": 3.0, "swieci": true, "slad": 0.05},
	"dym":       {"zycie": 0.50, "g": -40.0, "opor": 2.0, "r": 5.0, "swieci": false, "slad": 0.0},
	"slad":      {"zycie": 0.26, "g": 0.0, "opor": 3.0, "r": 4.0, "swieci": true, "slad": 0.0},
	"platki":    {"zycie": 0.90, "g": 60.0, "opor": 1.2, "r": 3.0, "swieci": true, "slad": 0.0},
	"kurz":      {"zycie": 0.75, "g": -30.0, "opor": 3.2, "r": 5.0, "swieci": false, "slad": 0.0},
	"lza":       {"zycie": 0.55, "g": 420.0, "opor": 0.2, "r": 3.0, "swieci": false, "slad": 0.02},
}

class Cz:
	var p: Vector2
	var v: Vector2
	var t: float
	var zycie: float
	var kol: Color
	var r: float
	var g: float
	var opor: float
	var slad: float
	var swieci: bool
	var babel: bool
	var mig: int

var lista: Array = []
var limit: int = 320

func _ready() -> void:
	material = VfxLib.material()
	z_index = 110
	set_process(false)

func dodaj(rodzaj: String, p: Vector2, v: Vector2, kol: Color, mnoz_zycia: float = 1.0) -> void:
	if lista.size() >= limit:
		return
	var d: Dictionary = RODZAJE[rodzaj]
	var c := Cz.new()
	c.p = p
	c.v = v
	c.zycie = float(d["zycie"]) * mnoz_zycia * randf_range(0.7, 1.2)
	c.kol = kol
	c.r = float(d["r"])
	c.g = float(d["g"])
	c.opor = float(d["opor"])
	c.slad = float(d["slad"])
	c.swieci = bool(d["swieci"])
	c.babel = rodzaj == "bable"
	c.mig = randi() % 4
	lista.append(c)
	set_process(true)

## Wybuch drobin z punktu. 'rozrzut' = z jakiego obszaru startują (szerokość i wysokość postaci).
func rozsyp(rodzaj: String, p: Vector2, ile: int, sila: float, kol: Color, rozrzut: Vector2 = Vector2.ZERO) -> void:
	for i in ile:
		var start := p + Vector2(randf_range(-0.5, 0.5) * rozrzut.x, -randf() * rozrzut.y)
		var v: Vector2
		var zycie := 1.0
		match rodzaj:
			"wznoszace", "zar", "bable":
				v = Vector2(randf_range(-0.3, 0.3), -randf_range(0.5, 1.2)) * sila
			"wciagane":
				var k := randf() * TAU
				var d := Vector2(cos(k), sin(k)) * randf_range(50.0, 90.0)
				start = p - Vector2(0, rozrzut.y * 0.5) + d
				v = -d / 0.5
			"kurz":              # podmuch: pył leci w prawo, nisko nad drogą
				v = Vector2(randf_range(0.35, 1.0), randf_range(-0.28, 0.10)) * sila
			"odlamki":
				v = Vector2(randf_range(-0.8, 0.8), -randf_range(0.6, 1.4)) * sila
			_:
				var k := randf() * TAU
				v = Vector2(cos(k), sin(k) - 0.35) * sila * randf_range(0.35, 1.0)
		dodaj(rodzaj, start, v, kol, zycie)

func przesun(dx: float) -> void:
	for c: Cz in lista:
		c.p.x -= dx

func wyczysc() -> void:
	lista.clear()
	set_process(false)
	queue_redraw()

func _process(delta: float) -> void:
	var zywe: Array = []
	for c: Cz in lista:
		c.t += delta
		if c.t >= c.zycie:
			continue
		c.v.y += c.g * delta
		c.v *= maxf(0.0, 1.0 - c.opor * delta)
		c.p += c.v * delta
		zywe.append(c)
	lista = zywe
	if lista.is_empty():
		set_process(false)
	queue_redraw()

func _draw() -> void:
	for c: Cz in lista:
		var u := c.t / c.zycie
		var r := c.r if u < 0.55 else (c.r - 1.0 if u < 0.8 else maxf(1.0, c.r - 2.0))
		var k := c.kol
		var a := 1.0
		if u < 0.22:
			k = k.lerp(Color.WHITE, 0.8)
		elif u > 0.7:
			k = k.darkened(0.45)
			a = 0.8
		if c.swieci and u > 0.4 and (int(c.t * 24.0) + c.mig) % 4 == 0:          # migotanie dogasającej iskry
			continue
		var p := c.p.round()
		if c.babel:
			var kk := VfxLib.kod(k, 0.85)
			draw_rect(Rect2(p + Vector2(-1, -r), Vector2(3, 1)), kk)
			draw_rect(Rect2(p + Vector2(-1, r - 1), Vector2(3, 1)), kk)
			draw_rect(Rect2(p + Vector2(-r + 1, -1), Vector2(1, 3)), kk)
			draw_rect(Rect2(p + Vector2(r - 1, -1), Vector2(1, 3)), kk)
			draw_rect(Rect2(p + Vector2(-1, -1), Vector2(1, 1)), VfxLib.kod(Color.WHITE, 0.9))
			continue
		var kod := VfxLib.kod(k, a, c.swieci)
		draw_rect(Rect2(p - Vector2(r, r) * 0.5, Vector2(r, r)).abs(), kod)
		if c.slad > 0.0:
			var ogon := VfxLib.kod(c.kol, a * 0.6, c.swieci)
			for i in 2:
				var q := (c.p - c.v * c.slad * (i + 1) * 0.6).round()
				var s := maxf(1.0, r - 1.0 - i)
				draw_rect(Rect2(q - Vector2(s, s) * 0.5, Vector2(s, s)), ogon)
