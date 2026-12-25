class_name Kody
extends RefCounted
## Kody wpisywane w ukrytym oknie menu. Lista i nagrody: data/kody.json. Użyte kody leżą w zapisie gry
## (Game.state["kody"]), więc każdy działa raz na zapis, a po „Nowej grze” można go wpisać ponownie.

## Wielkość liter i spacje (także wstawione przez klawiaturę telefonu) nie mają znaczenia.
static func normalizuj(tekst: String) -> String:
	return tekst.to_upper().replace(" ", "").strip_edges()

## Sprawdza kod i od razu dopisuje nagrodę do zapisu gry. Zwraca {"ok": bool, "tekst": komunikat dla gracza}.
static func uzyj(tekst: String) -> Dictionary:
	var kod := normalizuj(tekst)
	if kod == "":
		return _wynik(false, "Wpisz kod.")
	var def: Dictionary = Data.kody.get("kody", {}).get(kod, {})
	if def.is_empty():
		return _wynik(false, "Nieprawidłowy kod.")
	# w menu w pamięci może być pusty stan startowy - nagroda musi trafić do prawdziwego zapisu
	if not Save.has_save() or not Game.load_game():
		return _wynik(false, "Kod jest prawidłowy, ale nie ma jeszcze zapisu gry. Rozpocznij grę, wróć do menu i wpisz go ponownie.")
	if Game.state["kody"].has(kod):
		return _wynik(false, "Ten kod został już użyty w tej grze.")
	var nagrody: Array = []
	for w in [["korony", "koron"], ["klejnoty", "klejnotów"]]:
		var ile := int(def.get(w[0], 0))
		if ile > 0:
			Game.state[w[0]] = int(Game.state[w[0]]) + ile
			nagrody.append("+%d %s" % [ile, w[1]])
	Game.state["kody"].append(kod)
	Game.save()
	return _wynik(true, "%s przyjęty: %s." % [str(def.get("nazwa", "Kod")), ", ".join(nagrody)])

static func _wynik(ok: bool, tekst: String) -> Dictionary:
	return {"ok": ok, "tekst": tekst}
