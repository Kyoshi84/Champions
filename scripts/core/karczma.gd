class_name Karczma
extends RefCounted
## Kto i gdzie jest dziś w karczmie „Tłusty Prosiak” (data/karczma.json) oraz co mówi (data/heroes.json -> wypowiedzi).
## Najemnicy = KTawerna.do_wynajecia() - to samo źródło co lista. Goście = losowi bohaterowie Gwardii, bez poległych i ciężko rannych.

static func dane() -> Dictionary:
	return Data.karczma

static func moze_byc_gosciem(id: String) -> bool:
	if dane().get("zawsze", []).has(id):
		return Game.ma(id)
	return Game.ma(id) and not Game.polegly(id) and Game.hp_proc(id) >= float(dane().get("gosc_min_hp", 0.5))

## Rozstawienie na jedną wizytę: id -> {"x", "y", "lewo", "gosc"}. Stali bywalcy mają swoje miejsca, reszta losowe wolne.
static func rozstaw(rng: RandomNumberGenerator) -> Dictionary:
	var out := {}
	var stale: Dictionary = dane().get("miejsca", {})
	var wolne: Array = dane().get("wolne", []).duplicate()
	_tasuj(wolne, rng)
	var kto: Array = []
	for id in KTawerna.do_wynajecia():
		kto.append([str(id), false])
	var goscie: Array = []
	for id in Game.state["bohaterowie"]:
		if moze_byc_gosciem(str(id)):
			if dane().get("bywalcy", []).has(id) or dane().get("zawsze", []).has(id):
				kto.append([str(id), true])
			else:
				goscie.append(str(id))
	_tasuj(goscie, rng)
	for i in mini(goscie.size(), int(dane().get("gosci_naraz", 3))):
		kto.append([goscie[i], true])
	for k in kto:
		var m = stale.get(k[0])
		if m == null:
			if wolne.is_empty():
				continue               # brak miejsca w sali - najemnik i tak jest na liście
			m = wolne.pop_back()
		out[k[0]] = {"x": float(m[0]), "y": float(m[1]), "lewo": bool(m[2]), "gosc": k[1]}
	return out

## Losowa kwestia bohatera: rodzaj = "najemnik" | "zwerbowany" | "gosc" | "ranny".
static func kwestia(id: String, rodzaj: String, rng: RandomNumberGenerator = null) -> String:
	var w = Data.hero(id).get("wypowiedzi", {}).get(rodzaj, [])
	if w is Array and w.is_empty():
		w = dane().get("wypowiedzi_domyslne", {}).get(rodzaj, [])
	if w is String:
		return w
	if w.is_empty():
		return ""
	return str(w[(rng.randi() if rng != null else randi()) % w.size()])

static func _tasuj(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
