class_name KOpisUm
extends RefCounted
## Opis umiejętności, talentu i gałęzi specjalizacji na Karcie Postaci (strona II).
## Każda liczba pochodzi z danych umiejętności po zastosowaniu modyfikacji i specjalizacji (Progression.zbuduj)
## oraz z tych samych wzorów, których używa walka (Wfrp, Formation, Combat) - nie ma tu osobnych opisów z wartościami.
## Zwracane wiersze: [etykieta, wartość]; pokazuje się tylko to, co dotyczy danej umiejętności.

## Podział na listę: umiejętności działają w walce, talenty to stałe premie bohatera.
const UMIEJETNOSCI := ["ultimate", "co_n_atak", "status_przy_trafieniu", "prowokacja", "leczenie", "aura"]
const TALENTY := ["atak_mnoznik", "modyfikacja", "stat"]

const IKONY := {"ultimate": "gwiazda", "co_n_atak": "miecze", "status_przy_trafieniu": "czaszka", "prowokacja": "tarcza",
	"leczenie": "eliksir", "aura": "formacja", "atak_mnoznik": "bron", "modyfikacja": "awans", "stat": "ksiega", "specjalizacja": "zwoj"}

const POLA := {"mnoznik": "mnożnik obrażeń", "n": "co ile cykli", "promien": "promień obszaru", "odrzut": "odrzut",
	"ogluszenie": "ogłuszenie", "czas": "czas", "bron": "broń", "moc": "moc", "wartosc": "siła efektu", "szansa": "szansa"}

static func talent(s: Dictionary) -> bool:
	return str(s.get("typ", "")) in TALENTY

static func ikona(s: Dictionary) -> String:
	if str(s.get("typ", "")) == "rozkaz":
		return str(s.get("ikona", "sztandar"))
	if str(s.get("typ", "")) == "aura" and s.get("efekty", {}).has("zloto"):
		return "korona"
	return str(IKONY.get(str(s.get("typ", "")), "ksiega"))

## Krótki rodzaj na listę i dłuższy typ do panelu szczegółów.
static func rodzaj(s: Dictionary) -> String:
	match str(s.get("typ", "")):
		"ultimate": return "Ultimate"
		"co_n_atak", "status_przy_trafieniu", "prowokacja": return "Aktywna"
		"leczenie", "aura": return "Wsparcie"
		"rozkaz": return "Aura dowódcza"
	return "Talent"

static func typ(s: Dictionary) -> String:
	match str(s.get("typ", "")):
		"ultimate": return "Ultimate - umiejętność specjalna używana w walce"
		"co_n_atak": return "Aktywna - specjalny atak co kilka cykli"
		"status_przy_trafieniu": return "Aktywna - efekt przy trafieniu"
		"prowokacja": return "Aktywna - prowokacja"
		"leczenie": return "Wsparcie - leczenie"
		"aura":
			return {"ja": "Wsparcie - premia własna", "druzyna": "Wsparcie - aura całej drużyny"}.get(str(s.get("zasieg", "")), "Wsparcie - aura pozycyjna")
		"atak_mnoznik": return "Talent pasywny - ulepszenie ataku"
		"modyfikacja": return "Talent pasywny - ulepszenie umiejętności"
		"stat": return "Talent pasywny - cechy"
	return "Talent pasywny"

static func _l(w: float, miejsca: int = 1) -> String:
	if is_equal_approx(w, roundf(w)):
		return str(roundi(w))
	return (("%." + str(miejsca) + "f") % w).replace(".", ",")

static func _proc(w: float) -> String:
	return "%s%%" % _l(w * 100.0)

static func nazwa_statusu(st: String, wartosc: float) -> String:
	match st:
		"ogluszenie": return "Ogłuszenie"
		"spowolnienie": return "Spowolnienie (−%s tempa)" % _proc(wartosc)
		"oslabienie": return "Osłabienie (−%s obrażeń)" % _proc(wartosc)
		"wzmocnienie": return "Wzmocnienie (+%s obrażeń)" % _proc(wartosc)
		"tarcza": return "Tarcza (−%s otrzymywanych obrażeń)" % _proc(wartosc)
		"podpalenie": return "Podpalenie (%s obr./s, omija pancerz)" % _l(wartosc)
		"trucizna": return "Trucizna (%s obr./s, omija pancerz)" % _l(wartosc)
	return st

## Obrażenia zwykłego ataku bohatera z mnożnikiem - przed pancerzem i odpornością celu, jak na karcie w sekcji Walka.
static func _obrazenia(z: Dictionary, mnoznik: float) -> float:
	var atak: Dictionary = z["atak"]
	var mn := mnoznik
	for s in z["wszystkie"]:
		if s["odblokowana"] and str(s.get("typ", "")) == "atak_mnoznik":
			mn *= float(s.get("mnoznik", 1.0))
	return Wfrp.obrazenia(str(atak.get("typ", "wrecz")), float(atak.get("bron", 1.0)), z["cechy"], {}, 0.0, mn)

static func _cykl(z: Dictionary) -> float:
	return Wfrp.czas_ataku(float(z["atak"].get("czas", 5.0)), z["cechy"])

## Wiersze szczegółów umiejętności (bez nazwy, opisu i statusu - te rysuje panel).
static func wiersze(s: Dictionary, z: Dictionary, def: Dictionary) -> Array:
	var c: Dictionary = z["cechy"]
	var w: Array = []
	match str(s.get("typ", "")):
		"atak_mnoznik":
			var m := float(s.get("mnoznik", 1.0))
			w.append(["Działanie", "Każdy zwykły atak zadaje ×%s obrażeń (%s%s)." % [_l(m, 2), "+" if m >= 1.0 else "", _proc(m - 1.0)]])
			w.append(["Warunek", "Działa stale."])
			w.append(["Cel", "Cel ataku bohatera."])
		"co_n_atak":
			var n := maxi(1, int(s.get("n", 3)))
			var m := float(s.get("mnoznik", 1.0))
			w.append(["Warunek aktywacji", "Co %d. cykl ataku (przy obecnym tempie ok. co %s s)." % [n, _l(_cykl(z) * n)]])
			w.append(["Obrażenia", "×%s obrażeń ataku - ok. %d na cel przed pancerzem." % [_l(m, 2), roundi(_obrazenia(z, m))]])
			var pr := float(s.get("promien", 0.0))
			if pr > 0.0:
				w.append(["Zasięg", "Cel i wrogowie w promieniu %d px wokół niego (bazowo %d px, CP ×%s)." % [roundi(Wfrp.promien_cp(pr, c)), roundi(pr), _l(Wfrp.promien_cp(1.0, c), 2)]])
				w.append(["Cel", "Obszar wokół celu ataku."])
			else:
				w.append(["Cel", "Cel ataku bohatera."])
			var efekty: Array = []
			if float(s.get("ogluszenie", 0.0)) > 0.0:
				efekty.append("Ogłuszenie na %s s (skraca SW celu)" % _l(float(s["ogluszenie"])))
			if float(s.get("odrzut", 0.0)) > 0.0:
				efekty.append("odrzut o %d px (nie działa na bossów)" % roundi(float(s["odrzut"])))
			if not efekty.is_empty():
				var t := "; ".join(efekty)
				w.append(["Efekty", t.left(1).to_upper() + t.substr(1) + "."])
		"status_przy_trafieniu":
			var sz := float(s.get("szansa", 1.0))
			w.append(["Warunek aktywacji", "Każde trafienie" if sz >= 1.0 else "%s szansy przy każdym trafieniu" % _proc(sz)])
			w.append(["Efekt statusowy", nazwa_statusu(str(s.get("status", "")), float(s.get("wartosc", 0.0)))])
			w.append(["Czas trwania", "%s s" % _l(float(s.get("czas", 0.0)))])
			w.append(["Cel", "Trafiony wróg."])
		"prowokacja":
			var t := int(s.get("zasieg_torow", 1))
			w.append(["Działanie", "Wrogowie walczący wręcz wybierają tego bohatera na cel."])
			w.append(["Zasięg", "Wrogowie w jego torze i %d %s obok." % [t, "torze" if t == 1 else "torach"]])
			w.append(["Warunek", "Bohater stoi w przednim rzędzie."])
			w.append(["Cel", "Wrogowie wręcz."])
		"leczenie":
			w.append(["Warunek aktywacji", "Co %s s, gdy ktoś w drużynie jest ranny." % _l(float(s.get("co_s", 8.0)))])
			w.append(["Leczenie", "%s HP (moc %s + Int/10)." % [_l(Wfrp.leczenie(float(s.get("moc", 5.0)), c)), _l(float(s.get("moc", 5.0)))]])
			w.append(["Cel", "Najbardziej ranny sojusznik."])
		"aura":
			var baza := str(s.get("zasieg", "sasiednie"))
			var zas := Wfrp.zasieg_cp(baza, c)
			w.append(["Zasięg", Formation.nazwa_zasiegu(zas) + ("" if zas == baza else " (CP %d poszerza „%s”)" % [roundi(float(c.get("CP", 0))), Formation.nazwa_zasiegu(baza)])])
			w.append(["Cel", "Cała drużyna." if zas == "druzyna" else "Sojusznicy na polach w zasięgu."])
			var ef: Dictionary = s.get("efekty", {})
			var opisy: Array = []
			for k in ef:
				var t := Formation.nazwa_efektu(str(k), float(ef[k]))
				if str(k) == "zloto":
					t += " z wrogów (× Ogd/30 = ×%s, razem +%s)" % [_l(Wfrp.mnoznik_ogd(c), 2), _proc(float(ef[k]) * Wfrp.mnoznik_ogd(c))]
				opisy.append(t)
			w.append(["Wpływ na statystyki", ", ".join(opisy)])
			w.append(["Warunek", "Działa stale, gdy bohater żyje i stoi w szyku. Ta sama aura od kilku bohaterów sumuje się."])
		"modyfikacja":
			for m in s.get("modyfikacje", []):
				w.append(["Zmienia", _opis_modyfikacji(m, def)])
			w.append(["Warunek", "Działa stale od odblokowania."])
		"stat":
			var d: Dictionary = s.get("cechy", {})
			var t: Array = []
			for k in d:
				t.append("%s %s%s" % [KW.cecha(str(k)) if KW.CECHY.has(str(k)) else str(k), "+" if float(d[k]) >= 0.0 else "", _l(float(d[k]))])
			w.append(["Wpływ na statystyki", ", ".join(t)])
			w.append(["Warunek", "Działa stale."])
		"ultimate":
			w.append_array(_ultimate(s, z))
	return w

static func _ultimate(u: Dictionary, z: Dictionary) -> Array:
	var c: Dictionary = z["cechy"]
	var w: Array = [["Warunek aktywacji", "Przycisk umiejętności w walce (na Arenie bohater używa jej sam)."],
		["Czas odnowienia", "%s s" % _l(float(u.get("odnowienie", 60.0)))]]
	match str(u.get("efekt", "")):
		"ogluszenie_wszystkich":
			w.append(["Cel", "Wszyscy wrogowie na polu."])
			w.append(["Efekt statusowy", "Ogłuszenie na %s s (bossowie o połowę krócej; skraca SW celu)." % _l(float(u.get("czas", 3.0)))])
		"leczenie_druzyny":
			w.append(["Cel", "Cała żywa drużyna."])
			w.append(["Leczenie", "%s maksymalnego HP każdego bohatera." % _proc(float(u.get("moc", 0.3)))])
		"status_wszystkich":
			w.append(["Cel", "Wszyscy wrogowie."])
			w.append(["Efekt statusowy", nazwa_statusu(str(u.get("status", "spowolnienie")), float(u.get("wartosc", 0.5)))])
			w.append(["Czas trwania", "%s s" % _l(float(u.get("czas", 5.0)))])
		"obrazenia_wszystkich":
			w.append(["Cel", "Wszyscy wrogowie na polu."])
			var o := Wfrp.obrazenia("magia", float(u.get("moc", 10.0)), c, {}, 0.0, 1.0)
			w.append(["Obrażenia", "Magiczne, ok. %d na wroga (moc %s; omija pancerz, chroni SW celu); może trafić krytycznie (Op)." % [roundi(o), _l(float(u.get("moc", 10.0)))]])
		"tarcza_druzyny":
			w.append(["Cel", "Cała drużyna."])
			w.append(["Efekt statusowy", nazwa_statusu("tarcza", float(u.get("moc", 0.5)))])
			w.append(["Czas trwania", "%s s" % _l(float(u.get("czas", 5.0)))])
		"salwa_wszystkich":
			w.append(["Cel", "Każdy wróg na polu."])
			var m := float(u.get("mnoznik", 1.5))
			var rodz := str(u.get("rodzaj", "dystans"))
			var o := Wfrp.obrazenia(rodz, float(z["atak"].get("bron", 1.0)), c, {}, 0.0, m)
			w.append(["Obrażenia", "%s ×%s - ok. %d na wroga przed pancerzem; może trafić krytycznie (%s)." % ["Cios" if rodz == "wrecz" else "Strzała", _l(m, 2), roundi(o), Wfrp.cecha_krytyka(rodz)]])
	if float(u.get("wzmocnienie", 0.0)) > 0.0:
		w.append(["Wpływ na drużynę", "%s na %s s." % [nazwa_statusu("wzmocnienie", float(u["wzmocnienie"])), _l(float(u.get("wzmocnienie_czas", 6.0)))]])
	return w

## Jedna modyfikacja (z talentu albo gałęzi specjalizacji) opisana słowami z jej rzeczywistymi liczbami.
static func _opis_modyfikacji(m: Dictionary, def: Dictionary) -> String:
	var co := ""
	var pole := ""
	if m.has("atak"):
		pole = str(m["atak"])
		co = "Zwykły atak: " + ("czas broni" if pole == "czas" else str(POLA.get(pole, pole)))
	elif m.has("cecha"):
		pole = str(m["cecha"])
		co = "Cecha " + KW.cecha(pole)
	else:
		var nazwa := str(m.get("umiejetnosc", ""))
		for s in def.get("umiejetnosci", []):
			if str(s.get("id", "")) == nazwa:
				nazwa = str(s.get("nazwa", nazwa))
		pole = str(m.get("pole", ""))
		co = "%s: %s" % [nazwa, str(POLA.get(pole.get_slice(".", pole.get_slice_count(".") - 1), pole))]
	if m.has("razy"):
		var r := float(m["razy"])
		return "%s ×%s (%s%s)" % [co, _l(r, 2), "+" if r >= 1.0 else "−", _proc(absf(r - 1.0))]
	if m.has("dodaj"):
		return "%s %s%s" % [co, "+" if float(m["dodaj"]) >= 0.0 else "", _l(float(m["dodaj"]))]
	if m.has("ustaw"):
		var v := float(m["ustaw"])
		if pole == "n":
			return "%s: co %d. cykl" % [co.get_slice(":", 0), roundi(v)]
		return "%s = %s%s" % [co, _l(v), " px" if pole in ["odrzut", "promien"] else ""]
	return co

## Skąd pochodzą zmiany wartości umiejętności (talenty-modyfikacje i wybrana specjalizacja).
static func zrodla_zmian(s: Dictionary, z: Dictionary, def: Dictionary, spec: String, poziom: int) -> Array:
	var out: Array = []
	var sid := str(s.get("id", ""))
	for t in z["wszystkie"]:
		if t["odblokowana"] and str(t.get("typ", "")) == "modyfikacja":
			for m in t.get("modyfikacje", []):
				if str(m.get("umiejetnosc", "")) == sid:
					out.append("talent „%s”" % str(t.get("nazwa", "")))
					break
	var gal := Progression.galaz(def, spec)
	if not gal.is_empty() and poziom >= int(def.get("specjalizacja", {}).get("prog", 999)):
		for m in gal.get("modyfikacje", []):
			if str(m.get("umiejetnosc", "")) == sid:
				out.append("specjalizacja „%s”" % str(gal.get("nazwa", "")))
				break
	return out

## Wiersze gałęzi specjalizacji.
static func wiersze_galezi(g: Dictionary, def: Dictionary) -> Array:
	var w: Array = []
	for m in g.get("modyfikacje", []):
		w.append(["Zmienia", _opis_modyfikacji(m, def)])
	w.append(["Warunek", "Wybór jednej z gałęzi na Treningu, gdy bohater osiągnie wymagany poziom. Wybór jest ostateczny."])
	return w
