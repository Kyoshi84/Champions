class_name KosciPartia
extends RefCounted
## Kościany poker - przebieg partii i rozliczenie. Cały stan leży w Game.state["kosci"], więc trafia do zapisu gry
## razem z koronami w JEDNYM zapisie: nie ma chwili, w której korony już się zmieniły, a partia jeszcze nie (ani odwrotnie).
##
## Etapy: ""  ── zacznij(stawka): stawka schodzi z sakiewki ──> "rzut" ── rzuc() ──> "wybor" ── zakoncz(zachowane) ──> "koniec"
## zakoncz() wykonuje przerzut gracza, całą turę przeciwnika i wypłatę naraz. Ekran tylko odtwarza zapisane wyniki, dlatego
## przerwana animacja, drugie kliknięcie ani ponowne wczytanie gry niczego nie zmienia i niczego nie wypłaca drugi raz.
## Każda funkcja sprawdza etap i zwraca false, gdy wywołano ją w złym momencie.

static func pusta() -> Dictionary:
	return {"etap": "", "stawka": 0, "gracz1": [], "gracz": [], "zachowane": [], "rywal1": [], "rywal": [], "rywal_zachowane": [],
		"wynik": 0, "obejrzane": 0, "partie": 0, "wygrane": 0, "przegrane": 0, "remisy": 0}

static func stan() -> Dictionary:
	return Game.state["kosci"]

static func etap() -> String:
	return str(stan()["etap"])

## Czy trwa partia ze stawką na stole (gracz może do niej wrócić).
static func trwa() -> bool:
	return etap() in ["rzut", "wybor"]

static func moze_zaczac(stawka: int) -> bool:
	return not trwa() and stawka >= 1 and stawka <= int(Game.state["korony"])

static func zacznij(stawka: int) -> bool:
	if not moze_zaczac(stawka):
		return false
	var s := stan()
	for k in ["gracz1", "gracz", "zachowane", "rywal1", "rywal", "rywal_zachowane"]:
		s[k] = []
	s["wynik"] = 0
	s["obejrzane"] = 0
	s["stawka"] = stawka
	s["etap"] = "rzut"
	Game.state["korony"] = int(Game.state["korony"]) - stawka
	Game.save()
	return true

static func rzuc(rng: RandomNumberGenerator = null) -> bool:
	if etap() != "rzut":
		return false
	var s := stan()
	s["gracz1"] = _rzut(_rng(rng), [], [])
	s["etap"] = "wybor"
	Game.save()
	return true

## Koniec tury gracza. zachowane = indeksy kości, które zostają; pozostałe idą do jedynego przerzutu.
static func zakoncz(zachowane: Array, rng: RandomNumberGenerator = null) -> bool:
	if etap() != "wybor":
		return false
	var r := _rng(rng)
	var s := stan()
	var z: Array = []
	for i in 5:
		if zachowane.has(i):
			z.append(i)
	s["zachowane"] = z
	s["gracz"] = _rzut(r, s["gracz1"], z)
	# tura przeciwnika: te same zasady i ten sam generator; decyzja zna tylko jego własny rzut
	s["rywal1"] = _rzut(r, [], [])
	s["rywal_zachowane"] = KosciAI.wybierz(s["rywal1"])
	s["rywal"] = _rzut(r, s["rywal1"], s["rywal_zachowane"])
	# rozliczenie - dokładnie raz, razem ze zmianą etapu
	var w := KosciUklad.porownaj(s["gracz"], s["rywal"])
	var stawka := int(s["stawka"])
	s["wynik"] = w
	s["etap"] = "koniec"
	s["partie"] = int(s["partie"]) + 1
	var licznik: String = {1: "wygrane", 0: "remisy", -1: "przegrane"}[w]
	s[licznik] = int(s[licznik]) + 1
	Game.state["korony"] = int(Game.state["korony"]) + (stawka * 2 if w > 0 else (stawka if w == 0 else 0))
	Game.save()
	return true

## Zamyka podsumowanie i wraca do wyboru stawki. Korony rozliczono wcześniej.
static func nowa() -> bool:
	if etap() != "koniec":
		return false
	stan()["etap"] = ""
	Game.save()
	return true

## Po wczytaniu zapisu: JSON zwraca liczby jako float. Zepsuta partia w toku = zwrot stawki.
static func napraw(d) -> Dictionary:
	var s := pusta()
	if not d is Dictionary:
		return s
	for k in s:
		if s[k] is Array:
			if d.get(k) is Array:
				for x in d[k]:
					s[k].append(int(x))
		elif s[k] is int:
			s[k] = maxi(-1 if k == "wynik" else 0, int(d.get(k, 0)))
	s["etap"] = str(d.get("etap", ""))
	var dobra := true
	match s["etap"]:
		"", "rzut": pass
		"wybor": dobra = _kosci_ok(s["gracz1"])
		"koniec": dobra = _kosci_ok(s["gracz1"]) and _kosci_ok(s["gracz"]) and _kosci_ok(s["rywal1"]) and _kosci_ok(s["rywal"])
		_: dobra = false
	if not dobra:
		if s["etap"] == "wybor":
			Game.state["korony"] = int(Game.state["korony"]) + int(s["stawka"])
		s["etap"] = ""
	return s

static func _kosci_ok(k: Array) -> bool:
	return k.size() == 5 and k.all(func(x): return x >= 1 and x <= 6)

static func _rzut(r: RandomNumberGenerator, poprzednie: Array, zachowane: Array) -> Array:
	var out: Array = []
	for i in 5:
		out.append(int(poprzednie[i]) if zachowane.has(i) else r.randi_range(1, 6))
	return out

static func _rng(r: RandomNumberGenerator) -> RandomNumberGenerator:
	if r != null:
		return r
	var n := RandomNumberGenerator.new()
	n.randomize()
	return n
