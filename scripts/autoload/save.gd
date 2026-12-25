extends Node
## Zapis gry (jeden slot) i ustawień w katalogu użytkownika (user://).

const SETTINGS_PATH := "user://champions_ustawienia.json"

var music_volume: float = 0.8
var liczby: String = "wszystkie"     # liczby obrażeń: wszystkie | krytyki (krytyki i leczenie) | brak
var efekty: String = "pelne"         # efekty walki: pelne | ograniczone (mniej drobin) | minimalne (same statusy i trafienia)
var drgania: bool = true             # drgnięcie ekranu przy mocnych ciosach
var blyski: bool = true              # pełne rozbłyski; wyłączone = łagodne
var sfx_volume: float = 0.9          # starszy zbiorczy suwak efektów - przy odczycie przenoszony na walkę i interfejs
var master_volume: float = 1.0
var ambient_volume: float = 0.7
var combat_volume: float = 0.9
var ui_volume: float = 0.8
var voice_volume: float = 1.0        # głos narratora (Odetta)
var save_path: String = "user://champions_zapis.json"   # testy podmieniają ścieżkę

func _ready() -> void:
	load_settings()

## Poprzedni zapis - używany, gdy główny plik jest uszkodzony albo go brakuje.
func sciezka_kopii() -> String:
	return save_path + ".bak"

func has_save() -> bool:
	return FileAccess.file_exists(save_path) or FileAccess.file_exists(sciezka_kopii())

## Zapis przez plik tymczasowy: dopóki nowy plik nie jest cały na dysku, stary zostaje nietknięty.
## Przerwanie w dowolnym momencie (zamknięta gra, brak miejsca) zostawia działający zapis albo jego kopię.
func write(state: Dictionary) -> bool:
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Nie można zapisać gry: " + save_path)
		return false
	f.store_string(JSON.stringify(state, " "))
	f.flush()
	var blad := f.get_error()
	f.close()
	if blad != OK:
		push_error("Zapis gry przerwany (błąd %d) - zostaje poprzedni." % blad)
		return false
	if FileAccess.file_exists(save_path):
		# uszkodzony plik główny nie może nadpisać dobrej kopii - odkładamy go na bok
		_przenies(save_path, sciezka_kopii() if _glowny_dobry else save_path + ".uszkodzony")
	if _przenies(tmp, save_path) != OK:
		push_error("Nie można podmienić zapisu gry: " + save_path)
		return false
	_glowny_dobry = true
	return true

func read() -> Dictionary:
	var d := _czytaj(save_path)
	_glowny_dobry = not d.is_empty() or not FileAccess.file_exists(save_path)
	if d.is_empty():
		d = _czytaj(sciezka_kopii())
		if not d.is_empty():
			push_warning("Główny zapis nieczytelny - wczytano kopię.")
	return d

func delete_save() -> void:
	for p in [save_path, sciezka_kopii(), save_path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_glowny_dobry = true

var _glowny_dobry: bool = true       # czy plik główny dał się ostatnio odczytać

func _czytaj(p: String) -> Dictionary:
	if not FileAccess.file_exists(p):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(p)) != OK or not json.data is Dictionary:
		return {}
	return json.data

func _przenies(z: String, na: String) -> Error:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(z), ProjectSettings.globalize_path(na))

func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if d is Dictionary:
		music_volume = float(d.get("music", music_volume))
		liczby = str(d.get("liczby", liczby))
		efekty = str(d.get("efekty", efekty))
		if not efekty in ["pelne", "ograniczone", "minimalne"]:
			efekty = "pelne"
		drgania = bool(d.get("drgania", drgania))
		blyski = bool(d.get("blyski", blyski))
		sfx_volume = float(d.get("sfx", sfx_volume))
		master_volume = float(d.get("glowna", master_volume))
		ambient_volume = float(d.get("otoczenie", ambient_volume))
		combat_volume = float(d.get("walka", sfx_volume))
		ui_volume = float(d.get("interfejs", minf(ui_volume, sfx_volume)))
		voice_volume = float(d.get("glos", voice_volume))

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"music": music_volume, "sfx": sfx_volume, "liczby": liczby, "efekty": efekty,
			"drgania": drgania, "blyski": blyski, "glowna": master_volume,
			"otoczenie": ambient_volume, "walka": combat_volume, "interfejs": ui_volume, "glos": voice_volume}))
		f.close()
