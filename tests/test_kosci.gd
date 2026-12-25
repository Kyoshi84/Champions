extends GutTest
## Kościany poker: ocena układów, strategia przeciwnika, przebieg partii i rozliczenie.

var _stara_sciezka: String

func before_each():
	_stara_sciezka = Save.save_path
	Save.save_path = "user://test_zapis_kosci.json"
	Save.delete_save()
	Game.new_game(false)
	Game.state["korony"] = 100

func after_each():
	Save.delete_save()
	Save.save_path = _stara_sciezka

func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r

func test_dziewiec_kombinacji():
	var t := [[[1, 2, 3, 5, 6], 1], [[2, 2, 3, 4, 6], 2], [[2, 2, 5, 5, 6], 3], [[4, 4, 4, 2, 6], 4], [[1, 2, 3, 4, 5], 5],
		[[2, 3, 4, 5, 6], 6], [[3, 3, 3, 5, 5], 7], [[6, 6, 6, 6, 2], 8], [[5, 5, 5, 5, 5], 9]]
	for i in t.size():
		assert_eq(int(KosciUklad.ocena(t[i][0])[0]), t[i][1], KosciUklad.nazwa(t[i][0]))
		var odwr: Array = t[i][0].duplicate()
		odwr.reverse()
		assert_eq(KosciUklad.porownaj(odwr, t[i][0]), 0, "kolejność kości bez znaczenia")
		if i > 0:
			assert_eq(KosciUklad.porownaj(t[i][0], t[i - 1][0]), 1, "wyższa kategoria wygrywa")

func test_rozstrzyganie_w_tej_samej_kategorii():
	for w in [
		[[6, 6, 1, 2, 3], [5, 5, 6, 4, 3], "para szóstek > para piątek"],
		[[4, 4, 4, 1, 2], [3, 3, 3, 6, 5], "trójka czwórek > trójka trójek"],
		[[6, 6, 2, 2, 1], [5, 5, 4, 4, 6], "wyższa para najpierw"],
		[[6, 6, 3, 3, 1], [6, 6, 2, 2, 5], "potem niższa para"],
		[[6, 6, 3, 3, 5], [6, 6, 3, 3, 4], "potem ostatnia kość"],
		[[4, 4, 4, 1, 1], [3, 3, 3, 6, 6], "full: najpierw trójka"],
		[[4, 4, 4, 5, 5], [4, 4, 4, 2, 2], "full: potem para"],
		[[2, 2, 2, 2, 6], [2, 2, 2, 2, 5], "kareta: piąta kość"],
		[[2, 2, 6, 4, 3], [2, 2, 6, 4, 1], "para: pozostałe malejąco"],
		[[1, 3, 4, 5, 6], [1, 2, 4, 5, 6], "wysoka kość: kolejne wartości"]]:
		assert_eq(KosciUklad.porownaj(w[0], w[1]), 1, w[2])
		assert_eq(KosciUklad.porownaj(w[1], w[0]), -1, w[2] + " (odwrotnie)")
	assert_eq(KosciUklad.porownaj([1, 2, 3, 4, 5], [5, 4, 3, 2, 1]), 0, "dwa małe strity: remis")

func test_liczebnosc_kategorii_dla_wszystkich_7776_rzutow():
	var ile := {}
	for n in 7776:
		var k: Array = []
		var x := n
		for i in 5:
			k.append(1 + x % 6)
			x /= 6
		var kat := int(KosciUklad.ocena(k)[0])
		ile[kat] = int(ile.get(kat, 0)) + 1
	assert_eq(ile, {1: 480, 2: 3600, 3: 1800, 4: 1200, 5: 120, 6: 120, 7: 300, 8: 150, 9: 6}, "zgodnie z rachunkiem prawdopodobieństwa")

func test_ai_rozsadne_decyzje():
	assert_eq(KosciAI.wybierz([5, 5, 5, 5, 5]).size(), 5, "pokera nie rusza")
	assert_eq(KosciAI.wybierz([2, 3, 4, 5, 6]).size(), 5, "stritu nie rusza")
	assert_eq(KosciAI.wybierz([3, 3, 3, 5, 5]).size(), 5, "fulla nie rusza")
	assert_eq(KosciAI.wybierz([6, 6, 1, 3, 2]), [0, 1], "przy parze szóstek przerzuca resztę")
	assert_eq(KosciAI.wybierz([4, 1, 4, 4, 2]), [0, 2, 3], "przy trójce przerzuca dwie")
	assert_eq(KosciAI.wybierz([6, 6, 6, 6, 1]), [0, 1, 2, 3], "przy karecie poprawia piątą")
	for s in 60:
		var r := _rng(s)
		var k: Array = []
		for i in 5:
			k.append(r.randi_range(1, 6))
		var z := KosciAI.wybierz(k)
		assert_gte(KosciAI.oczekiwana(k, z), KosciAI.sila(k) - 0.0001, "wybór nigdy nie jest gorszy od pasowania")

func test_gra_jest_uczciwa():
	# obie strony grają tą samą strategią i tym samym generatorem: wygrane i przegrane muszą się równoważyć
	Game.state["korony"] = 1000000
	var r := _rng(7)
	var w := {1: 0, 0: 0, -1: 0}
	var s := KosciPartia.stan()
	for i in 1500:
		s["etap"] = "wybor"
		s["stawka"] = 1
		s["gracz1"] = KosciPartia._rzut(r, [], [])
		var z := KosciAI.wybierz(s["gracz1"])
		s["gracz"] = KosciPartia._rzut(r, s["gracz1"], z)
		s["rywal1"] = KosciPartia._rzut(r, [], [])
		s["rywal"] = KosciPartia._rzut(r, s["rywal1"], KosciAI.wybierz(s["rywal1"]))
		w[KosciUklad.porownaj(s["gracz"], s["rywal"])] += 1
	assert_almost_eq(float(w[1]) / 1500.0, float(w[-1]) / 1500.0, 0.07, "bez przewagi żadnej strony %s" % w)

func test_stawka_i_kolejnosc_etapow():
	assert_false(KosciPartia.zacznij(0))
	assert_false(KosciPartia.zacznij(-5))
	assert_false(KosciPartia.zacznij(101), "ponad saldo")
	assert_false(KosciPartia.rzuc(), "bez stawki nie ma rzutu")
	assert_true(KosciPartia.zacznij(100), "całe saldo wolno")
	assert_eq(int(Game.state["korony"]), 0)
	assert_false(KosciPartia.zacznij(1), "jedna partia naraz")
	assert_false(KosciPartia.zakoncz([]), "najpierw rzut")
	assert_true(KosciPartia.rzuc(_rng(1)))
	assert_false(KosciPartia.rzuc(_rng(2)), "pierwszy rzut tylko raz")
	assert_true(KosciPartia.zakoncz([0, 1], _rng(3)))
	assert_false(KosciPartia.zakoncz([0, 1], _rng(4)), "trzeciego rzutu nie ma, rozliczenie tylko raz")

func test_rozliczenie_wygranej_przegranej_i_remisu():
	var widziane := {}
	for s in 400:
		Game.state["korony"] = 100
		KosciPartia.nowa()
		KosciPartia.zacznij(30)
		KosciPartia.rzuc(_rng(s))
		var g1: Array = KosciPartia.stan()["gracz1"].duplicate()
		KosciPartia.zakoncz([1, 3], _rng(s + 5000))
		var st := KosciPartia.stan()
		assert_eq([st["gracz"][1], st["gracz"][3]], [g1[1], g1[3]])
		for i in st["rywal_zachowane"]:
			assert_eq(st["rywal"][i], st["rywal1"][i])
		var w := int(st["wynik"])
		assert_eq(w, KosciUklad.porownaj(st["gracz"], st["rywal"]))
		assert_eq(int(Game.state["korony"]), {1: 130, 0: 100, -1: 70}[w])
		widziane[w] = true
		if widziane.size() == 3:
			break
	assert_eq(widziane.size(), 3, "sprawdzono wygraną, przegraną i remis")

func test_zapis_w_trakcie_partii():
	KosciPartia.zacznij(40)
	Game.load_game()
	assert_eq(int(Game.state["korony"]), 60, "wczytanie nie oddaje stawki")
	assert_eq(KosciPartia.etap(), "rzut")
	KosciPartia.rzuc(_rng(5))
	var k: Array = KosciPartia.stan()["gracz1"].duplicate()
	Game.load_game()
	assert_eq(KosciPartia.stan()["gracz1"], k, "te same kości po wczytaniu")
	KosciPartia.zakoncz([0], _rng(6))
	var korony := int(Game.state["korony"])
	for i in 3:
		Game.load_game()
		assert_eq(int(Game.state["korony"]), korony, "wypłata tylko raz")
		assert_eq(KosciPartia.etap(), "koniec")
		assert_false(KosciPartia.zakoncz([0], _rng(7)))

func test_stary_i_zepsuty_zapis():
	Game.save()
	var d := Save.read()
	d.erase("kosci")
	Save.write(d)
	assert_true(Game.load_game())
	assert_eq(KosciPartia.etap(), "", "stary zapis bez kości działa")
	d["kosci"] = {"etap": "wybor", "stawka": 25, "gracz1": [1, 2, 9]}
	Save.write(d)
	Game.load_game()
	assert_eq(KosciPartia.etap(), "")
	assert_eq(int(Game.state["korony"]), 125, "zepsuta partia oddaje stawkę")
