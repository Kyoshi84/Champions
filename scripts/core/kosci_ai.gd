class_name KosciAI
extends RefCounted
## Kościany poker - decyzja przeciwnika: które kości zachować przed jedynym przerzutem.
## Zna wyłącznie WŁASNY rzut (funkcja nie dostaje kości gracza ani generatora losowego). Dla każdego z 32 możliwych
## wyborów liczy dokładną średnią siłę układu po przerzuceniu reszty i bierze najlepszy.
## Siła układu = jaka część wszystkich możliwych rzutów jest od niego słabsza (remis liczy się za pół).

static var _sila: Dictionary = {}      # klucz posortowanych kości -> 0..1

static func _klucz(k: Array) -> int:
	var ile := [0, 0, 0, 0, 0, 0, 0]
	for x in k:
		ile[int(x)] += 1
	var w := 0
	for o in range(1, 7):
		w = w * 6 + ile[o]
	return w

static func _przygotuj() -> void:
	if not _sila.is_empty():
		return
	var uklady: Array = []             # [ocena, liczba permutacji, klucz]
	var silnia := [1, 1, 2, 6, 24, 120]
	for a in range(1, 7):
		for b in range(a, 7):
			for c in range(b, 7):
				for d in range(c, 7):
					for e in range(d, 7):
						var k := [a, b, c, d, e]
						var perm := 120
						for o in range(1, 7):
							perm /= int(silnia[k.count(o)])
						uklady.append([KosciUklad.ocena(k), perm, _klucz(k)])
	uklady.sort_custom(func(x, y): return KosciUklad.porownaj_oceny(x[0], y[0]) < 0)
	var ponizej := 0.0
	for u in uklady:                   # 252 różne układy; każdy ma inną ocenę
		_sila[u[2]] = (ponizej + float(u[1]) * 0.5) / 7776.0
		ponizej += float(u[1])

static func sila(kosci: Array) -> float:
	_przygotuj()
	return float(_sila[_klucz(kosci)])

## Średnia siła po przerzuceniu kości spoza „zachowane” (dokładnie, po wszystkich wynikach).
static func oczekiwana(kosci: Array, zachowane: Array) -> float:
	_przygotuj()
	var stan := {_klucz(zachowane.map(func(i): return kosci[i])): 1.0}
	var wagi := [7776, 1296, 216, 36, 6, 1]      # waga dołożenia jednej kości o danej liczbie oczek w kluczu
	for i in 5 - zachowane.size():
		var nast := {}
		for k in stan:
			for o in 6:
				var nk: int = k + int(wagi[o])
				nast[nk] = float(nast.get(nk, 0.0)) + float(stan[k]) / 6.0
		stan = nast
	var s := 0.0
	for k in stan:
		s += float(stan[k]) * float(_sila[k])
	return s

## Indeksy kości do zachowania.
static func wybierz(kosci: Array) -> Array:
	var najl: Array = [0, 1, 2, 3, 4]
	var najw := sila(kosci)
	for maska in 31:
		var z: Array = []
		for i in 5:
			if maska & (1 << i):
				z.append(i)
		var w := oczekiwana(kosci, z)
		if w > najw + 0.000001:
			najw = w
			najl = z
	return najl
