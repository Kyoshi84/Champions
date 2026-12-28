class_name CUnit
extends RefCounted
## Jednostka w walce (bohater albo wróg). Same dane - logikę prowadzi Combat.

var uid: int = 0
var id: String = ""
var nazwa: String = ""
var team: int = 0              # 0 = bohater, 1 = wróg
var def: Dictionary = {}
var poziom: int = 1
var cechy: Dictionary = {}
var atak: Dictionary = {}
var skills: Array = []:        # odblokowane umiejętności po modyfikacjach (po zmianie przypisz całą tablicę)
	set(v):
		skills = v
		_wg_typu.clear()
var _wg_typu: Dictionary = {}  # typ -> umiejętności; walka pyta o nie w każdym kroku
var max_hp: float = 1.0
var hp: float = 1.0
var pancerz: float = 0.0
var odp_ogluszenie: float = 0.0
var x: float = 0.0
var y: float = 0.0
var px: float = 0.0            # pozycja z poprzedniego kroku - widok rysuje ruch płynnie między krokami
var py: float = 0.0
var slot: int = -1
var tor: int = 0
var alive: bool = true
var boss: bool = false
var niesmiertelny: bool = false
var zachowanie: String = "wrecz"
var predkosc: float = 0.0
var zloto: float = 0.0
var cd: float = 0.0            # czas do następnego ataku
var cd_max: float = 1.0        # pełny czas bieżącego odnowienia (do wskaźnika pod bohaterem)
var licznik_atakow: int = 0
var statusy: Array = []        # [{typ, czas, wartosc}]
var aury: Dictionary = {}
var aury_zrodla: Array = []
var oddzial: String = ""        # id z data/oddzialy.json; pusty = jednostka bez oddziału
var rozkaz: Dictionary = {}     # Rozkaz.aktywny() u dowódcy gracza, Rozkaz.przeciwnika() u dowódcy drużyny z areny
var ult: Dictionary = {}
var ult_cd: float = 0.0
var leczenie_cd: float = 0.0
var furia: int = 0
var skala_obrazen: float = 1.0
var skok_wykonany: bool = false
var cel: CUnit = null
var odporny_t: float = 0.0     # po ogłuszeniu chwilowa odporność (żeby nie dało się ogłuszać bez końca)
var w_kontakcie: bool = false
var kierunek: int = 1           # arena: w którą stronę patrzy (1 = w prawo, -1 = w lewo)
var pchniecie: Dictionary = {}   # trwający odrzut: {dystans, czas, t}; pusty = jednostka porusza się sama
var pchniecia_seria: int = 0     # który z rzędu odrzut bossa (kolejne działają słabiej)
var pchniecie_kiedy: float = -1000.0
var _acc: float = 0.0
var _acc_trucizna: float = 0.0   # trucizna liczy się osobno od ognia (oba omijają pancerz)

func status(typ: String) -> float:
	var w := 0.0
	for s in statusy:
		if s["typ"] == typ:
			w = maxf(w, float(s["wartosc"]))
	return w

func ma_status(typ: String) -> bool:
	for s in statusy:
		if s["typ"] == typ:
			return true
	return false

## wyglad = nazwa z data/vfx.json "statusy", gdy status ma wyglądać inaczej niż zwykle (spowolnienie od pioruna to nie lód).
func dodaj_status(typ: String, wartosc: float, czas: float, wyglad: String = "") -> void:
	for s in statusy:
		if s["typ"] == typ:
			s["wartosc"] = maxf(float(s["wartosc"]), wartosc)
			s["czas"] = maxf(float(s["czas"]), czas)
			return
	statusy.append({"typ": typ, "wartosc": wartosc, "czas": czas, "wyglad": wyglad if wyglad != "" else typ})

func skills_of(typ: String) -> Array:
	if not _wg_typu.has(typ):
		var out: Array = []
		for s in skills:
			if str(s.get("typ", "")) == typ:
				out.append(s)
		_wg_typu[typ] = out
	return _wg_typu[typ]

func hp_ulamek() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)
