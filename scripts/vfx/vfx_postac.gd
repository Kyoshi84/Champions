class_name VfxPostac
extends Node2D
## Magia trzymająca się postaci: nakładka na sylwetce (shader), płomienie i opary za nią i przed nią, krąg pod stopami,
## gwiazdki nad głową, bańka. Pokazuje dokładnie te statusy, które ma postać - sam niczego nie odlicza.
## Ten węzeł rysuje część z przodu, dziecko 'tylna' część za postacią.

const KOLEJNOSC := ["podpalenie", "trucizna", "ogluszenie", "porazenie", "spowolnienie", "oslabienie", "wzmocnienie", "tarcza"]
const MARGINES := 22.0

var a: Actor
var m: VfxManager
var tylna: Node2D
var statusy: Dictionary = {}       # nazwa -> ile sekund już widać
var gasnace: Dictionary = {}       # nazwa -> ile sekund do końca zanikania
var _t: float = 0.0
var _emisja: float = 0.0
var _puls: float = 0.0
var _puls_czas: float = 0.3
var _puls_kol := Color.WHITE
var _fala: float = -1.0
var _fala_czas: float = 0.6
var _fala_kol := Color.WHITE
var _banka_p: ColorRect = null
var _banka_t: ColorRect = null
var _banka_stan: float = 0.0       # 0..1 narastanie, potem pękanie w gasnace
var _traf: float = 0.0
var _krok: float = 0.0
var _ostatnie: Dictionary = {}
var _w_uzyciu: bool = false        # shader postaci ma włączone nakładki

func _init(aktor: Actor, manager: VfxManager) -> void:
	a = aktor
	m = manager
	material = VfxLib.material()
	tylna = Node2D.new()
	tylna.material = VfxLib.material()
	tylna.show_behind_parent = true
	tylna.draw.connect(_rysuj_tyl)
	a.add_child(tylna)
	a.add_child(self)
	_t = randf() * 10.0
	set_process(false)

func aktywny() -> bool:
	return not statusy.is_empty() or not gasnace.is_empty() or _puls > 0.0 or _fala >= 0.0

func ustaw_statusy(nowe: Array) -> void:
	for s in nowe:
		var n := str(s)
		if statusy.has(n):
			continue
		statusy[n] = 0.0
		gasnace.erase(n)
		if n == "tarcza":
			_banka_stan = 0.0
			_zrob_banke()
		var w := str(VfxLib.status(n).get("wejscie", ""))
		if w != "":
			m.odtworz(w, a, {"kolor": VfxLib.status(n).get("kolor", "#ffffff")})
		migaj(VfxLib.kolor(VfxLib.status(n).get("kolor", "#ffffff")), 0.3)
	for n in statusy.keys():
		if not nowe.has(n):
			statusy.erase(n)
			gasnace[n] = 0.35
			if n == "tarcza":
				m.czastki.rozsyp("iskry", a.position + Vector2(0, -a.wys * 0.5), m.ile(18), 260.0, VfxLib.kolor("odpornosc"), Vector2(a.wys * 0.6, a.wys * 0.6))
	_rusz()

## Sylwetka miga barwą i bielą (trafienie czarem, nałożenie statusu).
func migaj(kol: Color, czas: float) -> void:
	if Save.efekty == "minimalne":
		return
	_puls = czas
	_puls_czas = czas
	_puls_kol = kol
	_rusz()

## Fala światła idzie od stóp do głowy (leczenie, wzmocnienie, błogosławieństwo).
func fala_swiatla(kol: Color, czas: float) -> void:
	_fala = 0.0
	_fala_czas = czas
	_fala_kol = kol
	_rusz()

func traf_tarcze(od_prawej: bool) -> void:
	_traf = 1.0
	if _banka_p != null:
		(_banka_p.material as ShaderMaterial).set_shader_parameter("skad", Vector2(1.0 if od_prawej else -1.0, 0.0))

func wyczysc() -> void:
	statusy.clear()
	gasnace.clear()
	_puls = 0.0
	_fala = -1.0
	_usun_banke()
	_shader()
	set_process(false)
	queue_redraw()
	tylna.queue_redraw()

func _rusz() -> void:
	set_process(true)
	_shader()
	queue_redraw()
	tylna.queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	for n in statusy:
		statusy[n] += delta
	for n in gasnace.keys():
		gasnace[n] -= delta
		if gasnace[n] <= 0.0:
			gasnace.erase(n)
			if n == "tarcza":
				_usun_banke()
	_puls = maxf(0.0, _puls - delta)
	if _fala >= 0.0:
		_fala += delta / _fala_czas * 1.35
		if _fala > 1.3:
			_fala = -1.0
	_banka(delta)
	_emituj(delta)
	# magia odświeża się 30 razy na sekundę (klatki rysunku i tak zmieniają się rzadziej); w doskoku co klatkę
	_krok -= delta
	if _krok <= 0.0 or a._wznios != 0.0 or not aktywny():
		_krok = 1.0 / 30.0
		_shader()
		queue_redraw()
		tylna.queue_redraw()
	if not aktywny():
		set_process(false)

func _lista() -> Array:
	return KOLEJNOSC.filter(func(n): return statusy.has(n) or gasnace.has(n))

## Parametr shadera ustawiany tylko po zmianie wartości.
func _par(mat: ShaderMaterial, n: StringName, w: Variant) -> void:
	if _ostatnie.get(n) != w:
		_ostatnie[n] = w
		mat.set_shader_parameter(n, w)

func _moc(n: String) -> float:
	if gasnace.has(n):
		return clampf(gasnace[n] / 0.35, 0.0, 1.0)
	return clampf(float(statusy.get(n, 0.0)) / 0.2, 0.0, 1.0)

func _shader() -> void:
	var mat := a._mat
	if mat == null:
		return
	var akt := aktywny()
	if not akt and not _w_uzyciu:
		return
	_w_uzyciu = akt
	_par(mat, "margines", MARGINES if akt else 0.0)
	if not akt:
		return
	_par(mat, "odbicie", -1.0 if a.spr.flip_h else 1.0)
	var piv := a._piv
	if a.spr.flip_h and a.spr.texture != null:
		piv.x = a.spr.texture.get_width() - piv.x
	_par(mat, "stopy", piv)
	_par(mat, "wys", a.wys)
	_par(mat, "faza", a._faza)
	var l := _lista()
	if l.size() > 2:                 # trzy magie naraz: pokazujemy po dwie, zmieniając parę co 0,7 s
		var od := int(_t / 0.7) % l.size()
		l = [l[od], l[(od + 1) % l.size()]]
	for i in 2:
		var pre := "a" if i == 0 else "b"
		if i >= l.size():
			_par(mat, pre + "_typ", 0)
			continue
		var s := VfxLib.status(l[i])
		var k := VfxLib.kolor(s.get("kolor", "#ffffff"))
		k.a = _moc(l[i]) * (0.92 if i == 0 else 0.7)
		_par(mat, pre + "_typ", int(s.get("typ", 0)))
		_par(mat, pre + "_kol", k)
	# kontur: pulsuje i przeskakuje między barwami wszystkich statusów
	var wsz := _lista()
	var ob := Color(0, 0, 0, 0)
	if not wsz.is_empty():
		var n: String = wsz[int(_t * 3.0) % wsz.size()]
		ob = VfxLib.kolor(VfxLib.status(n).get("kolor", "#ffffff"))
		ob.a = _moc(n) * (0.95 if int(_t * 9.0) % 3 != 0 else 0.55)
	_par(mat, "obrys", ob)
	var p := Color(0, 0, 0, 0)
	if _puls > 0.0:
		var faza_p := int((_puls_czas - _puls) * 22.0)
		p = Color.WHITE if faza_p % 3 == 0 else _puls_kol
		p.a = (0.75 if Save.blyski else 0.35) * clampf(_puls / _puls_czas + 0.2, 0.0, 1.0)
	_par(mat, "puls", p)
	_par(mat, "fala", _fala)
	_par(mat, "fala_kol", Color(_fala_kol.r, _fala_kol.g, _fala_kol.b, 0.9))

# ---------------------------------------------------------------- drobiny
func _emituj(delta: float) -> void:
	if statusy.is_empty() or a.martwy:
		return
	_emisja += delta
	if _emisja < 0.07:
		return
	_emisja = 0.0
	if randf() > m.intensywnosc():
		return
	var w := float(a.ph.get("w", 40))
	var p := a.position + Vector2(randf_range(-0.5, 0.5) * w, -a._wznios)
	var h := a.wys
	for n in statusy:
		var k := VfxLib.kolor(VfxLib.status(n).get("kolor", "#ffffff"))
		match n:
			"podpalenie":
				m.czastki.dodaj("zar", p + Vector2(0, -randf_range(0.2, 0.9) * h), Vector2(randf_range(-25, 25), -randf_range(50, 130)), k, 0.8)
			"trucizna":
				if randf() < 0.55:
					m.czastki.dodaj("bable", p + Vector2(0, -randf_range(0.3, 1.0) * h), Vector2(randf_range(-10, 10), -randf_range(15, 45)), k)
				if randf() < 0.35:
					m.czastki.dodaj("lza", p + Vector2(0, -randf_range(0.3, 0.7) * h), Vector2.ZERO, k)
			"spowolnienie":
				if randf() < 0.6:
					m.czastki.dodaj("platki", p + Vector2(randf_range(-12, 12), -randf_range(0.4, 1.15) * h), Vector2(randf_range(-20, 20), 10), k)
			"wzmocnienie":
				m.czastki.dodaj("wznoszace", p + Vector2(randf_range(-0.4, 0.4) * w, 0), Vector2(0, -randf_range(90, 190)), k, 0.8)
			"oslabienie":
				if randf() < 0.6:
					m.czastki.dodaj("lza", p + Vector2(0, -randf_range(0.5, 1.0) * h), Vector2(randf_range(-15, 15), 0), k)

# ---------------------------------------------------------------- bańka
func _zrob_banke() -> void:
	_usun_banke()
	var roz := Vector2(maxf(float(a.ph.get("w", 40)) * 1.7 + 34.0, a.wys * 0.92), a.wys * 1.24).snappedf(2.0)
	for i in 2:
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.size = roz
		r.position = Vector2(-roz.x * 0.5, -a.wys * 0.5 - roz.y * 0.5).round()
		var mt := ShaderMaterial.new()
		mt.shader = VfxLib.shader_banki()
		var k := VfxLib.kolor(VfxLib.status("tarcza").get("kolor", "#ffffff"))
		mt.set_shader_parameter("rozmiar", roz)
		mt.set_shader_parameter("kolor", Vector3(k.r, k.g, k.b).lerp(Vector3(0.30, 0.60, 1.0), 0.65))
		mt.set_shader_parameter("tyl", 1.0 if i == 0 else 0.0)
		mt.set_shader_parameter("faza", a._faza)
		mt.set_shader_parameter("narasta", 0.0)
		r.material = mt
		if i == 0:
			_banka_t = r
			tylna.add_child(r)
		else:
			_banka_p = r
			add_child(r)

func _usun_banke() -> void:
	for r in [_banka_p, _banka_t]:
		if r != null and is_instance_valid(r):
			r.queue_free()
	_banka_p = null
	_banka_t = null

func _banka(delta: float) -> void:
	if _banka_p == null:
		return
	_banka_stan = minf(1.0, _banka_stan + delta / 0.35)
	_traf = maxf(0.0, _traf - delta * 3.0)
	var pek := 1.0 - _moc("tarcza") if gasnace.has("tarcza") else 0.0
	for r in [_banka_p, _banka_t]:
		var mt := r.material as ShaderMaterial
		mt.set_shader_parameter("narasta", _banka_stan if _banka_stan < 1.0 else 2.0)
		mt.set_shader_parameter("pekanie", pek)
		mt.set_shader_parameter("trafienie", _traf)
		# po rozbłysku na starcie osłona przygasa, żeby drużyna w środku była widoczna; cios znów ją rozjaśnia
		r.modulate.a = lerpf(1.0, 0.62, clampf((float(statusy.get("tarcza", 0.0)) - 0.6) / 0.5, 0.0, 1.0)) + _traf * 0.35
		r.position.y = roundf(-a.wys * 0.5 - r.size.y * 0.5 - a._wznios)

# ---------------------------------------------------------------- rysunek
func _w() -> float:
	return float(a.ph.get("w", 40))

func _rysuj_tyl() -> void:
	var w := _w()
	var h := a.wys
	var sk := h / 100.0
	var y := -a._wznios
	var pelne := Save.efekty != "minimalne"
	for n in _lista():
		var moc := _moc(n)
		var k := VfxLib.kolor(VfxLib.status(n).get("kolor", "#ffffff"))
		match n:
			"podpalenie":
				var mig := 0.75 + 0.25 * sin(_t * 23.0) * sin(_t * 9.0)
				if pelne:
					VfxLib.swiatlo(tylna, Vector2(0, -h * 0.4 + y), 2.2 * sk, k, 0.50 * moc * mig)
				VfxLib.swiatlo(tylna, Vector2(0, 2), 2.0 * sk, k, 0.45 * moc * mig, 0.35)
				_plomienie(tylna, w, h, y, moc, true)
			"trucizna":
				if pelne:
					VfxLib.swiatlo(tylna, Vector2(0, -h * 0.45 + y), 1.9 * sk, k, 0.28 * moc)
				for i in 3:
					var x := (i - 1) * w * 0.55
					VfxLib.rysuj(tylna, "opary", VfxLib.klatka("opary", _t + i * 0.37, true), Vector2(x, -h * (0.35 + 0.15 * (i % 2)) + y), VfxLib.kod(k, 0.75 * moc, false, true), i == 1)
			"spowolnienie":
				if pelne:
					VfxLib.swiatlo(tylna, Vector2(0, 0), 1.9 * sk, k, 0.5 * moc, 0.4)
			"wzmocnienie", "oslabienie":
				var kr := VfxLib.klatka("krag", _t, true)
				if n == "oslabienie":
					kr = 11 - kr
				VfxLib.swiatlo(tylna, Vector2(0, -h * 0.3 + y), 1.8 * sk, k, (0.20 + 0.07 * sin(_t * 8.0)) * moc)
				VfxLib.rysuj(tylna, "krag", kr, Vector2(0, 3), VfxLib.kod(k, (0.85 if int(_t * 8.0) % 4 != 0 else 0.6) * moc, true, true), false, 1.0 if h < 145.0 else 1.5)
				if n == "oslabienie":
					for i in 2:
						VfxLib.rysuj(tylna, "opary", VfxLib.klatka("opary", _t * 0.8 + i * 0.4, true), Vector2((i * 2 - 1) * w * 0.5, -h * 0.4 + y), VfxLib.kod(k, 0.8 * moc, false, true), i == 1)
			"ogluszenie":
				_gwiazdki(tylna, w, h, y, k, moc, false)

func _draw() -> void:
	var w := _w()
	var h := a.wys
	var y := -a._wznios
	for n in _lista():
		var moc := _moc(n)
		var k := VfxLib.kolor(VfxLib.status(n).get("kolor", "#ffffff"))
		match n:
			"podpalenie":
				_plomienie(self, w, h, y, moc, false)
			"spowolnienie":
				var ile := 1 if w < 50.0 else 2
				for i in ile:
					var x := 0.0 if ile == 1 else (i * 2 - 1) * w * 0.3
					VfxLib.rysuj(self, "lod", 0, Vector2(x, 5), VfxLib.kod(Color.WHITE, 0.95), i == 1, 1.0, moc)
			"ogluszenie":
				_gwiazdki(self, w, h, y, k, moc, true)
			"porazenie":
				_wyladowania(w, h, y, k, moc)

## Spowolnienie od Pioruna: drobne wyładowania przeskakują po ciele, nowy układ 12 razy na sekundę.
func _wyladowania(w: float, h: float, y: float, k: Color, moc: float) -> void:
	var takt := int(_t * 12.0)
	for i in 3:
		if (takt + i) % 3 == 0:
			continue
		var los := func(n: int) -> float: return fposmod(sin(float(takt * 13 + i * 71 + n * 37)) * 43758.5, 1.0)
		var q := Vector2((los.call(0) - 0.5) * w * 1.1, -h * (0.15 + 0.7 * los.call(1)) + y)
		for s in 5:
			var r := q + Vector2((los.call(s + 2) - 0.5) * 16.0, 7.0)
			for m in 3:
				var pk := (q.lerp(r, m / 3.0) / 2.0).round() * 2.0
				draw_rect(Rect2(pk - Vector2(1, 1), Vector2(4, 4)), VfxLib.kod(k, 0.5 * moc, true))
				draw_rect(Rect2(pk, Vector2(2, 2)), VfxLib.kod(Color(0.92, 0.97, 1.0), moc))
			q = r

## Płomienie na ciele: duże za postacią, małe przed nią. Każdy ma własną fazę, więc ogień faluje, a nie miga równo.
func _plomienie(ci: CanvasItem, w: float, h: float, y: float, moc: float, z_tylu: bool) -> void:
	var duzy := h > 85.0
	var ile := clampi(int(w / (7.5 if z_tylu else 12.0)), 3, 11)
	for i in ile:
		var u := (float(i) + 0.5) / ile
		var los := fposmod(sin(i * 12.9 + a._faza * 40.0 + (5.0 if z_tylu else 0.0)) * 437.5, 1.0)
		var x := (u - 0.5) * w * (1.35 if z_tylu else 1.0)
		var wys := -h * (0.02 + los * (0.62 if z_tylu else 0.40)) if i % 2 == 1 else 3.0
		var ark := "plomien" if (duzy and (z_tylu or i % 3 == 0)) else "plomien_maly"
		var kl := VfxLib.klatka(ark, _t + los * 3.0, true)
		VfxLib.rysuj(ci, ark, kl, Vector2(x, wys + y), VfxLib.kod(Color.WHITE, 0.92 if z_tylu else 0.80), los > 0.5, 1.0, moc)
		if z_tylu:          # drugi raz, świecąco: ogień rozjaśnia sam siebie, a nie tylko zasłania tło
			VfxLib.rysuj(ci, ark, kl, Vector2(x, wys + y), VfxLib.kod(Color(1.0, 0.7, 0.4), 0.45, true), los > 0.5, 1.0, moc)

## Gwiazdki krążą nad głową: dalsza połowa orbity rysuje się za postacią.
func _gwiazdki(ci: CanvasItem, w: float, h: float, y: float, k: Color, moc: float, przod: bool) -> void:
	var rx := clampf(w * 0.55, 18.0, 46.0)
	for i in 4:
		var kat := _t * 5.0 + TAU * i / 4.0
		if (sin(kat) >= 0.0) != przod:
			continue
		var p := Vector2(cos(kat) * rx, -h - 3.0 + sin(kat) * rx * 0.3 + y).round()
		var zl := Color(1.0, 0.88, 0.35) if (i + int(_t * 10.0)) % 2 == 0 else k.lerp(Color.WHITE, 0.6)
		var kk := VfxLib.kod(zl, moc)
		var c := VfxLib.kod(Color(0.25, 0.12, 0.02), moc)
		var r := 5.0 if przod else 4.0
		ci.draw_rect(Rect2(p - Vector2(r + 1, 2), Vector2(r * 2 + 3, 5)), c)
		ci.draw_rect(Rect2(p - Vector2(2, r + 1), Vector2(5, r * 2 + 3)), c)
		ci.draw_rect(Rect2(p - Vector2(r, 1), Vector2(r * 2 + 1, 3)), kk)
		ci.draw_rect(Rect2(p - Vector2(1, r), Vector2(3, r * 2 + 1)), kk)
		ci.draw_rect(Rect2(p - Vector2(2, 2), Vector2(5, 5)), kk)
		ci.draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), VfxLib.kod(Color.WHITE, moc))
