class_name KosciUklad
extends RefCounted
## Kościany poker - ocena układu pięciu kości. Czysta logika, bez stanu gry i bez losowania.
## Ocena to tablica [kategoria 1-9, wartości rozstrzygające malejąco...]; dwie oceny porównuje się po kolei.

enum {WYSOKA = 1, PARA, DWIE_PARY, TROJKA, MALY_STRIT, DUZY_STRIT, FULL, KARETA, POKER}

const NAZWY := {WYSOKA: "Wysoka kość", PARA: "Para", DWIE_PARY: "Dwie pary", TROJKA: "Trójka", MALY_STRIT: "Mały strit",
	DUZY_STRIT: "Duży strit", FULL: "Full", KARETA: "Kareta", POKER: "Poker"}
const CO := ["", "jedynki", "dwójki", "trójki", "czwórki", "piątki", "szóstki"]
const CZEGO := ["", "jedynek", "dwójek", "trójek", "czwórek", "piątek", "szóstek"]

static func ocena(kosci: Array) -> Array:
	var ile := [0, 0, 0, 0, 0, 0, 0]
	for k in kosci:
		ile[int(k)] += 1
	# grupy: najpierw najliczniejsze, w tej samej liczności wyższe oczka
	var wart: Array = []
	var licz: Array = []
	for n in [5, 4, 3, 2, 1]:
		for o in [6, 5, 4, 3, 2, 1]:
			if ile[o] == n:
				wart.append(o)
				licz.append(n)
	var kat := WYSOKA
	match int(licz[0]):
		5: kat = POKER
		4: kat = KARETA
		3: kat = FULL if licz[1] == 2 else TROJKA
		2: kat = DWIE_PARY if licz[1] == 2 else PARA
		_:
			if ile[6] == 0:
				kat = MALY_STRIT
			elif ile[1] == 0:
				kat = DUZY_STRIT
	return [kat] + wart

## 1 - pierwszy układ lepszy, -1 - drugi, 0 - remis.
static func porownaj_oceny(a: Array, b: Array) -> int:
	for i in mini(a.size(), b.size()):
		if int(a[i]) != int(b[i]):
			return 1 if int(a[i]) > int(b[i]) else -1
	return 0

static func porownaj(a: Array, b: Array) -> int:
	return porownaj_oceny(ocena(a), ocena(b))

## Nazwa do pokazania: „Para szóstek”, „Full: trójki i piątki” (najpierw trójka, potem para)...
static func nazwa(kosci: Array) -> String:
	if kosci.size() != 5:
		return ""
	var o := ocena(kosci)
	match int(o[0]):
		WYSOKA: return "Wysoka kość: %d" % int(o[1])
		PARA: return "Para %s" % CZEGO[o[1]]
		DWIE_PARY: return "Dwie pary: %s i %s" % [CO[o[1]], CO[o[2]]]
		TROJKA: return "Trójka %s" % CZEGO[o[1]]
		FULL: return "Full: %s i %s" % [CO[o[1]], CO[o[2]]]
		KARETA: return "Kareta %s" % CZEGO[o[1]]
		POKER: return "Poker %s" % CZEGO[o[1]]
	return str(NAZWY[o[0]])

## Indeksy kości, które tworzą układ (do podświetlenia); przy wysokiej kości tylko najwyższa.
static func w_ukladzie(kosci: Array) -> Array:
	var o := ocena(kosci)
	var out: Array = []
	for i in kosci.size():
		var n := kosci.count(kosci[i])
		var tak := n >= 2
		if int(o[0]) in [MALY_STRIT, DUZY_STRIT]:
			tak = true
		elif int(o[0]) == WYSOKA:
			tak = int(kosci[i]) == int(o[1])
		if tak:
			out.append(i)
	return out
