class_name Actor
extends Node2D
## Widok postaci: animowany sprite z folderu (anim/kierunek/N.png + sprite.json) albo placeholder (kolorowa sylwetka).
## Pasek życia i znaczniki statusów rysuje sam. Punkt (0,0) = stopy postaci.

var folder: String = ""
var dir: String = "east"
var ph: Dictionary = {}
var etykieta: String = ""
var wrog: bool = false
var boss: bool = false
var anims: Dictionary = {}
var fps: Dictionary = {}
var czasy: Dictionary = {}           # anim -> czasy klatek w ms (sprite.json "czasy"); ma pierwszeństwo przed fps
var trafienie: Dictionary = {}       # sprite.json "trafienie": anim -> indeks klatki trafienia; dalsze klatki to wyhamowanie
var cialo_x: float = 0.0             # sprite.json "cialo_x": środek leżącego ciała względem stóp (bez pola: upadek na plecy, w tył)
var _nr_ciosu: int = 0               # zwykłe ciosy na przemian: attack, attack_2
var _piv: Vector2 = Vector2.ZERO
var w_lewo: bool = false
var patrzy_zachod: bool = false      # sprite.json "patrzy": "west" - rysunek zwrócony w lewo, odbicie odwrotne
var spr: Sprite2D
var anim: String = ""
var _t: float = 0.0
var _petla: bool = true
var _czas_jednorazowy: float = 0.4
var hp: float = 1.0
var pokaz_hp: bool = true:
	set(v):
		pokaz_hp = v
		_odswiez()
var statusy: Array = []
var wys: float = 100.0
var _blysk: float = 0.0
var martwy: bool = false
var hp_akt: float = 0.0
var hp_max: float = 0.0
var pokaz_etykiete: bool = false     # wrogowie: nazwa i liczby HP pod stopami
var w_doskoku: bool = false
var w_skoku: bool = false            # wróg przeskakuje pierwszą linię - pozycję prowadzi skocz(), nie symulacja
var strzela: bool = false            # atak z dystansu albo czar - ruch zastępczy bez doskoku
## Tempo walki (×1/×2/×3): ciosy, upadki i chód przyspieszają razem z symulacją; oddech zostaje w czasie rzeczywistym.
var tempo: float = 1.0
var tempo_chodu: float = 1.0         # tempo × spowolnienie - żeby nogi nie ślizgały się po ziemi
var dryf: Vector2 = Vector2.ZERO     # prędkość na ekranie (px/s) z ostatniego kroku symulacji
var skazany: bool = false            # zabity w symulacji, pocisk jeszcze leci - do trafienia idzie dalej, zamiast stanąć w miejscu
var _czas: float = 0.0               # zegar ruchu zastępczego (oddech, kołysanie)
var _faza: float = 0.0               # przesunięcie cyklu: grupa szczurów nie idzie w nogę
var _wstrzas: float = 0.0            # 1 -> 0 po trafieniu: odrzut tułowia
var _wznios: float = 0.0             # wysokość nad ziemią podczas doskoku
var _poza_zerowa: bool = false
var _progi: Dictionary = {}          # anim -> narastające czasy klatek [ms]
var _hurt_cd: float = 0.0
var _tw: Tween = null                # jedyny tween ruchu/śmierci - nowy zawsze zastępuje stary
var _mat: ShaderMaterial = null
var nakladka: Node2D = null          # pasek życia, ikony statusów, nazwa
var vfx: VfxPostac = null            # magia na postaci - tworzona przez VfxManager przy pierwszym efekcie
var zrodlo_vfx: VfxManager = null    # efekty sceny; null (np. karczma) = statusy tylko jako ikony
var _blysk_kol: Color = Color.WHITE  # druga barwa migania po trafieniu (żywioł ciosu)

## Shader sylwetki: błysk trafienia, „tonięcie” poległego i magia nałożona na postać (assets/vfx/postac.gdshader).
const SHADER := "res://assets/vfx/postac.gdshader"
static var _shader: Shader = null

func setup(folder_: String, dir_: String, placeholder: Dictionary, nazwa: String, wrog_: bool, boss_: bool = false) -> void:
	folder = folder_
	dir = dir_
	ph = placeholder
	etykieta = nazwa
	wrog = wrog_
	boss = boss_
	wys = float(ph.get("h", 100))
	var meta := Art.sprite_meta(folder)
	fps = meta.get("fps", {})
	czasy = meta.get("czasy", {})
	trafienie = meta.get("trafienie", {})
	cialo_x = float(meta.get("cialo_x", -wys * 0.42))
	patrzy_zachod = str(meta.get("patrzy", "east")) == "west"
	anims = Art.animacje(folder, dir)
	for a in czasy:
		var suma := 0.0
		var progi := PackedFloat32Array()
		for m in czasy[a]:
			suma += float(m)
			progi.append(suma)
		if suma > 0.0:
			_progi[a] = progi
	_faza = randf()
	if anims.has("idle"):
		spr = Sprite2D.new()
		spr.centered = false
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var piv: Array = meta.get("pivot", [0, 0])
		var t: Texture2D = anims["idle"][0]
		if meta.has("pivot"):
			_piv = Vector2(float(piv[0]), float(piv[1]))
		else:
			_piv = Vector2(t.get_width() * 0.5, t.get_height())
		spr.offset = -_piv
		_ustaw_odbicie()
		if _shader == null:
			_shader = load(SHADER)
		_mat = ShaderMaterial.new()
		_mat.shader = _shader
		_mat.set_shader_parameter("szum", VfxLib.tex("szum"))
		# trafiony wróg błyska na biało, trafiony bohater na czerwono
		_mat.set_shader_parameter("barwa", Vector3(1, 1, 1) if wrog else Vector3(1.0, 0.25, 0.2))
		spr.material = _mat
		add_child(spr)
	nakladka = Node2D.new()          # pasek życia nad efektami: płomienie nie mogą go zasłonić
	nakladka.name = "nakladka"
	nakladka.draw.connect(_rysuj_nakladke)
	add_child(nakladka)
	pokaz_etykiete = wrog
	play("idle")

## Animacje, które bez własnych klatek zastępuje ruch całej sylwetki (_poza): nikt nie stoi jak wycięty z kartonu.
const ZASTEPCZE := ["walk", "attack", "hurt"]

func ma_klatki(a: String) -> bool:
	return anims.has(a) and (anims[a] as Array).size() > 1

func _dlugosc_petli(a: String) -> float:
	if _progi.has(a):
		return _progi[a][-1] / 1000.0
	return float((anims.get(a, []) as Array).size()) / maxf(float(fps.get(a, 6)), 1.0)

## Ile trwa cios (s, przy tempie ×1). klip = "attack" albo własna animacja umiejętności (pole "animacja" w heroes.json).
func czas_ciosu(klip: String = "attack") -> float:
	var t := czas_animacji(klip)
	if t > 0.0 and trafienie.has(klip):      # klip z wyhamowaniem: dłuższy, ale do trafienia tak samo szybko
		return clampf(t, 0.36, 1.0)
	return clampf(t, 0.36, 0.55 if klip == "attack" else 0.8) if t > 0.0 else 0.42

const CIOSY := ["attack", "attack_2", "attack_heavy", "ultimate", "order"]

## Trwa zwykły cios, cios specjalny, Ultimate albo gest Rozkazu - chód i spoczynek ich nie przerywają.
func w_ciosie() -> bool:
	return anim in CIOSY

## Klip następnego zwykłego ciosu. Bohater z drugim ciosem uderza na przemian; cios specjalny zaczyna serię od nowa.
func nastepny_cios() -> String:
	var klip := "attack_2" if _nr_ciosu % 2 == 1 and ma_klatki("attack_2") else "attack"
	_nr_ciosu += 1
	return klip

func nowa_seria() -> void:
	_nr_ciosu = 0

## Klatka, w której cios trafia: pole "trafienie" w sprite.json, a bez niego ostatnia (docs: „ostatnia = trafienie”).
func klatka_trafienia(klip: String = "attack") -> int:
	var n := (anims.get(klip, []) as Array).size()
	return clampi(int(trafienie.get(klip, n - 1)), 1, maxi(n - 1, 1))

## W którym momencie ciosu (0..1) pada trafienie albo wylatuje pocisk: początek klatki trafienia.
func moment_trafienia(klip: String = "attack") -> float:
	if not ma_klatki(klip):
		return 0.5
	if _progi.has(klip) and _progi[klip].size() > 1:
		return _progi[klip][klatka_trafienia(klip) - 1] / _progi[klip][-1]
	var n := (anims[klip] as Array).size()
	return float(n - 1) / n

func ma_sprite() -> bool:
	return spr != null

func play(a: String, petla: bool = true, czas: float = 0.4) -> void:
	if a == anim and petla:
		return
	if not anims.has(a) and spr != null and not a in ZASTEPCZE:
		return
	anim = a
	# chód i spoczynek zaczynają się w losowym miejscu cyklu, ciosy zawsze od początku
	_t = _faza * _dlugosc_petli(a) if petla else 0.0
	_petla = petla
	_czas_jednorazowy = czas
	_klatka()

## Odbicie w poziomie (postać idzie w lewo). Sprite'y są rysowane w kierunku east (albo west, gdy sprite.json ma "patrzy": "west").
func zwrot(lewo: bool) -> void:
	if spr == null or lewo == w_lewo:
		return
	w_lewo = lewo
	_ustaw_odbicie()

func _ustaw_odbicie() -> void:
	var odbij := w_lewo != patrzy_zachod
	spr.flip_h = odbij
	var w := float(spr.texture.get_width()) if spr.texture != null else _piv.x * 2.0
	spr.offset = Vector2(-(w - _piv.x) if odbij else -_piv.x, -_piv.y)

## Trwa animacja jednorazowa (np. łapanie kufla) - nie przerywać jej chodem ani spoczynkiem.
func zajety() -> bool:
	return not _petla and _t < _czas_jednorazowy and anim != "death"

## Czas trwania animacji wg sprite.json (sekundy); 0, gdy brak czasów.
func czas_animacji(a: String) -> float:
	var suma := 0.0
	for m in czasy.get(a, []):
		suma += float(m)
	return suma / 1000.0

## Indeks klatki wg czasów z sprite.json (ms na klatkę). Pętla: czas rzeczywisty; jednorazowa: rozłożona na czas_jednorazowy proporcjonalnie.
func _klatka_wg_czasow(progi: PackedFloat32Array, n: int) -> int:
	var suma := progi[-1]
	var t := fmod(_t * 1000.0, suma) if _petla else clampf(_t / maxf(_czas_jednorazowy, 0.05), 0.0, 0.999) * suma
	return mini(progi.bsearch(t, false), n - 1)

func _klatka() -> void:
	if spr == null:
		return
	var fr: Array = anims.get(anim, anims["idle"])
	var i := 0
	if fr.size() > 1:
		if _progi.has(anim):
			i = _klatka_wg_czasow(_progi[anim], fr.size())
		elif _petla or not anims.has(anim):
			i = int(_t * maxf(float(fps.get(anim, 6)), 1.0)) % fr.size()
		else:
			i = mini(fr.size() - 1, int(_t / maxf(_czas_jednorazowy, 0.05) * fr.size()))
	if spr.texture != fr[i]:
		spr.texture = fr[i]

func _process(delta: float) -> void:
	var szybciej := tempo
	if _petla:
		szybciej = tempo_chodu if anim == "walk" else 1.0
	_t += delta * szybciej
	_czas += delta * (tempo_chodu if anim == "walk" else 1.0)
	_hurt_cd = maxf(0.0, _hurt_cd - delta)
	if skazany and not martwy and not w_skoku:
		position += dryf * delta
	if not _petla and _t >= _czas_jednorazowy and anim != "death":
		play("idle")
	_klatka()
	if _blysk > 0.0:
		_blysk = maxf(0.0, _blysk - delta * 7.0)
		if _mat != null:
			_mat.set_shader_parameter("sila", minf(1.0, _blysk * 1.6))
			# miganie: biel, barwa ciosu, biel, barwa
			var k := Color.WHITE if int(_blysk * 6.0) % 2 == 1 else _blysk_kol
			_mat.set_shader_parameter("barwa", Vector3(k.r, k.g, k.b))
	if _wstrzas > 0.0:
		_wstrzas = maxf(0.0, _wstrzas - delta * 6.0 * tempo)
	if spr == null:
		queue_redraw()
	elif _wznios != 0.0 or _wstrzas > 0.0 or not ma_klatki(anim):
		var p := _poza()
		spr.position = p[0]
		spr.rotation = p[1]
		spr.scale = p[2]
		_poza_zerowa = false
	elif not _poza_zerowa:          # pełne klatki i nic się nie dzieje - sylwetka w spoczynku, bez liczenia co klatkę
		_poza_zerowa = true
		spr.position = Vector2.ZERO
		spr.rotation = 0.0
		spr.scale = Vector2.ONE

## Ruch całej sylwetki wokół stóp: [przesunięcie, obrót, skala].
## Postać z klatkami dostaje tylko wznios doskoku i odrzut po trafieniu; brakujące animacje (idle / walk / attack)
## zastępują oddech, kołysanie i zamach. Dorobienie klatek w PixelWright wyłącza zastępstwo samo z siebie.
func _poza() -> Array:
	var poz := Vector2(0, -_wznios)
	var obrot := 0.0
	var skala := Vector2.ONE
	if martwy:
		return [Vector2.ZERO, 0.0, skala]
	var przod := 1.0 if wrog == w_lewo else -1.0          # w którą stronę postać ma przed sobą cel
	if anim == "attack" and not ma_klatki("attack"):
		var u := clampf(_t / maxf(_czas_jednorazowy, 0.05), 0.0, 1.0)
		# zamach w tył do 35%, cios w połowie, powrót
		var w := 0.0
		if u < 0.35:
			w = -sin(u / 0.35 * PI * 0.5)
		elif u < 0.5:
			w = lerpf(-1.0, 1.0, (u - 0.35) / 0.15)
		else:
			w = 1.0 - ease((u - 0.5) / 0.5, 0.6)
		if strzela:          # łucznik i mag: odchylenie, naprężenie i odrzut po wypuszczeniu
			poz.x += przod * (3.0 * w if w < 0.0 else -4.0 * w)
			obrot = przod * (0.05 * w if w < 0.0 else -0.035 * w)
			skala = Vector2(1.0 - 0.02 * w, 1.0 + 0.03 * absf(w))
		else:
			poz.x += przod * (6.0 * w if w < 0.0 else 16.0 * w)
			obrot = przod * (0.10 * w if w < 0.0 else 0.17 * w)
	elif anim == "walk" and not ma_klatki("walk"):
		var k := (_czas + _faza) * 8.0
		poz.y -= absf(sin(k)) * 5.0
		obrot = sin(k) * 0.045
	elif not ma_klatki("idle"):
		var o := sin((_czas + _faza * 2.6) * 2.4)
		skala = Vector2(1.0 - 0.006 * o, 1.0 + 0.012 * o)
	if _wstrzas > 0.0:
		var s := _wstrzas * _wstrzas
		poz.x -= przod * 7.0 * s
		obrot -= przod * 0.07 * s
	return [poz, obrot, skala]

## Bezpośrednie trafienie: błysk, odrzut tułowia i - jeśli postać nie jest w trakcie ciosu - klatki bólu.
## Boss reaguje tylko na mocne ciosy, a między reakcjami jest przerwa, żeby przy ×3 nikt nie drgał bez końca.
func oberwij(mocno: bool = false, kol: Color = Color.TRANSPARENT) -> void:
	blysk(kol)
	if martwy or (boss and not mocno):
		return
	if _hurt_cd > 0.0 and not mocno:
		return
	_hurt_cd = 0.45
	_wstrzas = 1.0 if mocno else 0.7
	if anims.has("hurt") and anim in ["idle", "walk"] and not w_doskoku:
		play("hurt", false, 0.24)

## kol = barwa żywiołu; bez niej wróg miga na biało, a bohater na czerwono.
func blysk(kol: Color = Color.TRANSPARENT) -> void:
	_blysk = 1.0
	_blysk_kol = kol if kol.a > 0.0 else (Color.WHITE if wrog else Color(1.0, 0.25, 0.2))

func ustaw(hp_: float, statusy_: Array, akt: float = 0.0, maks: float = 0.0) -> void:
	if absf(hp_ - hp) > 0.001 or statusy_ != statusy or absf(akt - hp_akt) > 0.4:
		hp = hp_
		if statusy_ != statusy and zrodlo_vfx != null and not martwy:
			zrodlo_vfx.postac(self).ustaw_statusy(statusy_)
		statusy = statusy_
		hp_akt = akt
		hp_max = maks
		_odswiez()

func _nowy_tween() -> Tween:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	return _tw

const DOSKOK_S := 0.17
const POWROT_S := 0.15
const PO_TRAFIENIU_S := 0.17         # tyle bohater stoi przy wrogu po trafieniu; reszta wyhamowania gra w odskoku

## Wizualizacja ataku wręcz: susem do celu, cios po wylądowaniu, powrót na pole. Zasad walki nie zmienia.
## Zamach zaczyna się w locie, więc trafienie wypada tuż po wylądowaniu. Zwraca czas do trafienia (s).
func doskok(cel: Vector2, dom: Vector2, klip: String = "attack") -> float:
	var k := 1.0 / maxf(tempo, 0.1)
	var cios := czas_ciosu(klip)
	var do_trafienia := maxf(DOSKOK_S + 0.03, cios * moment_trafienia(klip))
	if martwy:
		return do_trafienia * k
	w_doskoku = true
	z_index = 5
	var tw := _nowy_tween()
	var start := do_trafienia - cios * moment_trafienia(klip)
	tw.tween_property(self, "position", cel, DOSKOK_S * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(_ustaw_wznios.bind(26.0), 0.0, 1.0, DOSKOK_S * k)
	tw.parallel().tween_callback(play.bind(klip, false, cios)).set_delay(start * k)
	var odskok := minf(start + cios, do_trafienia + PO_TRAFIENIU_S) if trafienie.has(klip) else start + cios
	tw.tween_interval(maxf(odskok - DOSKOK_S, 0.05) * k)
	tw.tween_property(self, "position", dom, POWROT_S * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_method(_ustaw_wznios.bind(16.0), 0.0, 1.0, POWROT_S * k)
	tw.tween_callback(func():
		w_doskoku = false
		z_index = 0)
	return do_trafienia * k

func _ustaw_wznios(u: float, wys_skoku: float) -> void:
	_wznios = sin(u * PI) * wys_skoku

## Skok wroga nad pierwszą linią (Pies Chaosu): łukiem do celu zamiast natychmiastowego przeniesienia.
const SKOK_S := 0.32
func skocz(cel: Vector2) -> void:
	if martwy:
		return
	var k := 1.0 / maxf(tempo, 0.1)
	w_skoku = true
	z_index = 5
	var tw := _nowy_tween()
	tw.tween_property(self, "position", cel, SKOK_S * k)
	tw.parallel().tween_method(_ustaw_wznios.bind(80.0), 0.0, 1.0, SKOK_S * k)
	tw.tween_callback(func():
		w_skoku = false
		z_index = 0)

## Śmierć bohatera: przewraca się (animacja śmierci albo obrót na plecy), pod nim rozlewa się kałuża,
## a ciało powoli tonie w niej i znika. ziemia_y = linia ziemi w świecie; po_upadku woła się, gdy ciało leży.
func polegnij(po_upadku: Callable, tonie_s: float = 5.0) -> void:
	martwy = true
	pokaz_hp = false
	_wyzeruj_ruch()
	if vfx != null:
		vfx.wyczysc()
	_odswiez()
	var ma_smierc := anims.has("death")
	var grubosc := float(ph.get("w", 46))
	var tw := _nowy_tween()          # przerywa też trwający doskok - ciało zostaje tam, gdzie padło
	if ma_smierc:
		play("death", false, 0.9)
		tw.tween_interval(0.95 / maxf(tempo, 0.1))
		grubosc = 56.0
	else:
		play("idle")
		tw.tween_property(self, "rotation", -PI * 0.5, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(self, "position:y", position.y - grubosc * 0.45, 0.45)
		tw.tween_property(self, "position:y", position.y - grubosc * 0.38, 0.08)          # lekkie odbicie od ziemi
	tw.tween_callback(func():
		if _mat != null:
			_mat.set_shader_parameter("ziemia", global_position.y + (3.0 if ma_smierc else grubosc * 0.38 + 3.0))
		po_upadku.call())
	tw.tween_interval(0.8)
	if _mat != null:
		tw.tween_property(self, "position:y", position.y + grubosc + 8.0 - (0.0 if ma_smierc else grubosc * 0.38), tonie_s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		tw.tween_property(self, "modulate:a", 0.0, tonie_s)          # placeholder bez obrazka: po prostu zanika
	tw.tween_callback(func(): visible = false)

## Śmierć wroga: cała animacja upadku, chwila leżenia, dopiero potem ciało znika (i węzeł się zwalnia).
func umrzyj() -> void:
	martwy = true
	pokaz_hp = false
	_wyzeruj_ruch()
	if vfx != null:
		vfx.wyczysc()
	_odswiez()
	var k := 1.0 / maxf(tempo, 0.1)
	var tw := _nowy_tween()
	if anims.has("death"):
		var ile := clampf(czas_animacji("death"), 0.6, 1.0)
		play("death", false, ile)
		tw.tween_interval((ile + 0.25) * k)
	else:
		tw.tween_property(self, "rotation", PI * 0.5 if wrog else -PI * 0.5, 0.35 * k).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_interval(0.25 * k)
	tw.tween_property(self, "modulate:a", 0.0, 0.4 * k)
	tw.tween_callback(queue_free)

func _wyzeruj_ruch() -> void:
	w_doskoku = false
	w_skoku = false
	z_index = 0
	_wznios = 0.0
	_wstrzas = 0.0

## „Spróbuj ponownie”: postać wstaje na swoim polu. Przerywa upadek i tonięcie, jeśli jeszcze trwają.
func wstan(pole: Vector2) -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_wyzeruj_ruch()
	martwy = false
	pokaz_hp = true
	visible = true
	rotation = 0.0
	position = pole
	modulate = Color.WHITE
	if _mat != null:
		_mat.set_shader_parameter("ziemia", 100000.0)
	anim = ""
	play("idle")
	_odswiez()

var sztandar: bool = false           # znak dowódcy drużyny przy pasku życia

func ustaw_sztandar(tak: bool) -> void:
	if sztandar != tak:
		sztandar = tak
		_odswiez()

## Mały sztandar po prawej stronie paska życia: złote drzewce, szkarłatny płat z ciemnym obrysem (czytelny na każdym tle).
func _rysuj_sztandar(x: float, y: float) -> void:
	var plat := PackedVector2Array([Vector2(x + 1, y - 27), Vector2(x + 23, y - 27), Vector2(x + 18, y - 20), Vector2(x + 23, y - 13), Vector2(x + 1, y - 13)])
	nakladka.draw_rect(Rect2(x - 3, y - 31, 5, 40), Color(0.03, 0.02, 0.02))
	nakladka.draw_colored_polygon(PackedVector2Array([plat[0] + Vector2(0, -2), plat[1] + Vector2(4, -2), plat[2] + Vector2(3, 0), plat[3] + Vector2(4, 2), plat[4] + Vector2(0, 2)]), Color(0.03, 0.02, 0.02))
	nakladka.draw_colored_polygon(plat, Color(0.34, 0.62, 0.16) if wrog else Color(0.86, 0.13, 0.1))      # przeciwnik: barwa spaczenia
	nakladka.draw_rect(Rect2(x + 5, y - 22, 9, 4), Color(1.0, 0.83, 0.36))
	nakladka.draw_rect(Rect2(x - 2, y - 30, 3, 38), Color(0.98, 0.78, 0.32))

func _odswiez() -> void:
	queue_redraw()
	if nakladka != null:
		nakladka.queue_redraw()

func _draw() -> void:
	var w := float(ph.get("w", 40))
	if wrog and not martwy:          # miękki cień - wróg stoi na ziemi, a nie wisi nad nią (bohater ma krąg)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, w * 0.62, Color(0, 0, 0, 0.22))
		draw_circle(Vector2.ZERO, w * 0.46, Color(0, 0, 0, 0.26))
		draw_set_transform(Vector2.ZERO)
	if spr == null:
		var poza := _poza()
		draw_set_transform(poza[0], poza[1], poza[2])
		# placeholder: sylwetka w kolorze postaci
		var c := Art.col(str(ph.get("kolor", "#777777")))
		var bob := 0.0          # ruch całej sylwetki liczy _poza()
		var body := Rect2(-w * 0.5, -wys + bob + w * 0.45, w, wys - w * 0.45)
		draw_rect(body.grow(2), Color(0.05, 0.03, 0.03))
		draw_rect(body, c)
		draw_circle(Vector2(0, -wys + bob + w * 0.3), w * 0.36 + 2, Color(0.05, 0.03, 0.03))
		draw_circle(Vector2(0, -wys + bob + w * 0.3), w * 0.36, c.lightened(0.25))
		var kier := -1.0 if wrog else 1.0
		draw_rect(Rect2(kier * w * 0.5 - (6 if kier < 0 else 0), -wys * 0.62 + bob, 6, wys * 0.3), c.darkened(0.3))
		if _blysk > 0.0:
			var b := Color(1, 1, 1, minf(1.0, _blysk * 1.6)) if wrog else Color(1.0, 0.25, 0.2, minf(1.0, _blysk))
			draw_rect(body, b)
			draw_circle(Vector2(0, -wys + bob + w * 0.3), w * 0.36, b)
		if anim == "attack":
			draw_line(Vector2(kier * w * 0.5, -wys * 0.6), Vector2(kier * (w * 0.5 + 46), -wys * 0.75), Color(0.9, 0.9, 0.85), 4)
		draw_set_transform(Vector2.ZERO)

func _rysuj_nakladke() -> void:
	if pokaz_hp:
		var bw := 86.0 if boss else 46.0
		var by := -wys - (22.0 if spr == null else 14.0)
		nakladka.draw_rect(Rect2(-bw * 0.5 - 1, by - 1, bw + 2, 8), Color(0.03, 0.02, 0.02))
		nakladka.draw_rect(Rect2(-bw * 0.5, by, bw * clampf(hp, 0.0, 1.0), 6), Color(0.75, 0.16, 0.13) if wrog else Color(0.35, 0.72, 0.28))
		if sztandar:
			_rysuj_sztandar(bw * 0.5 + 6.0, by + 3.0)
		var sx := -bw * 0.5
		for s in statusy:
			var kol := Color(1, 0.9, 0.2)
			match str(s):
				"spowolnienie": kol = Color(0.35, 0.6, 1.0)
				"porazenie": kol = Color(0.62, 0.85, 1.0)
				"podpalenie": kol = Color(1.0, 0.5, 0.1)
				"oslabienie": kol = Color(0.7, 0.3, 0.9)
				"wzmocnienie": kol = Color(1.0, 0.3, 0.3)
				"tarcza": kol = Color(0.8, 0.8, 0.9)
				"trucizna": kol = Color(0.45, 0.95, 0.25)
			if str(s) == "trucizna":          # zielona kropla jadu, większa od zwykłych znaczników
				var c := Vector2(sx + 5, by - 7)
				nakladka.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(4.5, -1), c + Vector2(-4.5, -1)]), Color(0.05, 0.12, 0.03))
				nakladka.draw_circle(c + Vector2(0, 1), 5.5, Color(0.05, 0.12, 0.03))
				nakladka.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -6.5), c + Vector2(3.6, -0.5), c + Vector2(-3.6, -0.5)]), kol)
				nakladka.draw_circle(c + Vector2(0, 1), 4.2, kol)
				nakladka.draw_circle(c + Vector2(-1.4, 0), 1.2, Color(0.85, 1.0, 0.7))
				sx += 12.0
				continue
			nakladka.draw_rect(Rect2(sx, by - 10, 8, 8), kol)
			sx += 10.0
	if pokaz_etykiete and pokaz_hp and hp_max > 0.0:
		var f := Gk.f_gruby()
		var n := etykieta
		var nw := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		nakladka.draw_string_outline(f, Vector2(-nw * 0.5, 15), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0.02, 0.01, 0.01, 0.9))
		nakladka.draw_string(f, Vector2(-nw * 0.5, 15), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.95, 0.88, 0.75))
		var t := "%d / %d" % [ceili(hp_akt), roundi(hp_max)]
		var tw2 := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		nakladka.draw_string_outline(f, Vector2(-tw2 * 0.5, 29), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0.02, 0.01, 0.01, 0.9))
		nakladka.draw_string(f, Vector2(-tw2 * 0.5, 29), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.95, 0.45, 0.4))

## Prostokąt (w układzie rodzica) paska życia - cel złotej strzałki samouczka.
func rect_paska_hp() -> Rect2:
	var bw := 86.0 if boss else 46.0
	var by := -wys - (22.0 if spr == null else 14.0)
	return Rect2(position + Vector2(-bw * 0.5 - 1, by - 1), Vector2(bw + 2, 8))

## Prostokąt znacznika statusu (np. trucizny) nad paskiem życia; pusty, gdy postać go nie ma.
func rect_statusu(typ: String) -> Rect2:
	var bw := 86.0 if boss else 46.0
	var by := -wys - (22.0 if spr == null else 14.0)
	var sx := -bw * 0.5
	for s in statusy:
		var w := 12.0 if str(s) == "trucizna" else 10.0
		if str(s) == typ:
			return Rect2(position + Vector2(sx - 1, by - 16), Vector2(w, 14))
		sx += w
	return Rect2()

## Prostokąt sylwetki postaci (w układzie rodzica). Poległy leży głową w lewo - wtedy prostokąt ciała na ziemi.
func rect_postaci() -> Rect2:
	var w := float(ph.get("w", 40))
	if martwy and not wrog:
		return Rect2(position + Vector2(-wys * 0.95, -w * 1.1), Vector2(wys * 1.1, w * 1.1 + 12.0))
	return Rect2(position + Vector2(-w * 0.75, -wys), Vector2(w * 1.5, wys))

## Czy punkt (w układzie rodzica) leży na rysunku postaci - co do piksela, z odbiciem, skokiem i pochyleniem.
func trafiony(p: Vector2) -> bool:
	var l := p - position
	if spr == null:
		return Rect2(-float(ph.get("w", 40)) * 0.5, -wys, float(ph.get("w", 40)), wys).has_point(l)
	return spr.is_pixel_opaque(spr.transform.affine_inverse() * l)

## Kontur sylwetki (postać pod kursorem, wybrana w karczmie). Rysuje tylko piksele tuż poza rysunkiem.
class Obrys extends Sprite2D:
	var za: Sprite2D
	func _process(_d: float) -> void:
		if za == null or not visible:
			return
		texture = za.texture
		flip_h = za.flip_h
		offset = za.offset
		position = za.position
		rotation = za.rotation
		scale = za.scale

func obrys(tak: bool, kol: Color = Color(1.0, 0.82, 0.36)) -> void:
	if spr == null:
		return
	var o: Obrys = get_node_or_null("obwodka")
	if o == null:
		if not tak:
			return
		o = Obrys.new()
		o.name = "obwodka"
		o.za = spr
		o.centered = false
		o.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		o.material = ShaderMaterial.new()
		(o.material as ShaderMaterial).shader = load("res://assets/vfx/poswiata_postaci.gdshader")
		add_child(o)
	(o.material as ShaderMaterial).set_shader_parameter("kolor", kol)
	o.visible = tak
	o._process(0.0)
