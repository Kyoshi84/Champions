class_name Wersja
extends RefCounted
## Numer uruchomionego buildu. Plik wersja.json zapisuje tools/wersja.sh w CI tuż przed eksportem
## (tag vX.Y.Z albo plik VERSION, skrócony hash commita, data budowy), więc tekst zawsze opisuje ten build,
## a nie najnowszy commit w repozytorium. Bez pliku (uruchomienie z edytora): numer z VERSION i dopisek „dev”.

static var _dane: Dictionary = {}

static func dane() -> Dictionary:
	if not _dane.is_empty():
		return _dane
	if FileAccess.file_exists("res://wersja.json"):
		var j = JSON.parse_string(FileAccess.get_file_as_string("res://wersja.json"))
		if j is Dictionary:
			_dane = j
	if _dane.is_empty():
		var nr := "0.0.0"
		if FileAccess.file_exists("res://VERSION"):
			nr = FileAccess.get_file_as_string("res://VERSION").strip_edges()
		_dane = {"wersja": "v" + nr, "build": "dev", "data": ""}
	return _dane

## Np. „v0.5.0 | build a7f3c21 | 2026-12-22”.
static func tekst() -> String:
	var d := dane()
	var t := "%s | build %s" % [str(d.get("wersja", "?")), str(d.get("build", "?"))]
	if str(d.get("data", "")) != "":
		t += " | " + str(d["data"])
	return t
