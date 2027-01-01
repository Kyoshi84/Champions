# Carroburg Champions

Taktyczny auto-battler / idle RPG (Warhammer Fantasy). Godot 4.3, GDScript, 1280×720, renderer `gl_compatibility`.
Cele wydania: Android (APK) i Web (GitHub Pages). Jeden gracz, offline, jeden slot zapisu. Interfejs i kod po polsku.

## Architektura w skrócie
- `data/*.json` — liczby i treści (autoload `Data`).
- `scripts/core/` — mechanika bez grafiki. `Combat` liczy walkę stałym krokiem 0,1 s i wystawia `events`.
- `scripts/autoload/` — `Data`, `Save`, `Audio`, `Game` (stan i ekonomia), `TutorialManager` (kolejność w `project.godot`).
- `scripts/scenes/` — ekrany; `scripts/main.gd` przełącza je przez `go(ekran, params)`. Koszary: `scenes/koszary/` (stos ekranów).
- `scripts/view/`, `scripts/vfx/` — tylko rysowanie.
- UI budowane w kodzie; jedyna scena to `main.tscn`.

## Katalogi
`assets/` grafika i dźwięk · `tests/` GUT · `tools/` generatory grafik/dźwięków i symulatory balansu (`tools/balans/`) ·
`addons/gut/` biblioteka zewnętrzna (nie czytać, nie zmieniać) · `docs/` dokumentacja.

## Polecenia
```bash
godot --headless --path . --import                 # po świeżym klonie, przed testami
sh tools/testy.sh                                  # wszystkie testy, jak w CI (GODOT=… inny silnik)
godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json -gselect=test_combat
godot --headless --path . -s tools/balans/arena.gd -- macierz      # także wsparcie.gd, dowodca.gd
sh tools/wersja.sh                                 # UWAGA: zmienia export_presets.cfg
godot --headless --path . --export-debug "Android" build/champions.apk
godot --headless --path . --export-release "Web" build/web/index.html
```
Uruchomienie gry: otworzyć folder w Godot 4.3, F5. CI: `testy.yml` (każdy PR i jako warunek pozostałych), `apk.yml` i `web.yml` (publikacja) na `main`.

## Krytyczne ograniczenia
- **Zgodność zapisów.** Nie zmieniaj znaczenia ani typu pól `Game.state` bez migracji w `load_game`/`_napraw_zapis`.
- **Id w danych są stałe** (są w zapisach). Wyświetlane imię może się różnić: `pia` = Odetta von Lagershoff (bohaterka),
  `ursa` = Gerda von Zola, `artur` = Strata. Narratorka `odetta` to osobna postać (samouczek).
- **Determinizm walki:** w `scripts/core/` losuj tylko z przekazanego `rng`; nie odwołuj się do węzłów.
- Widok i VFX nie mogą wpływać na wynik walki.
- Magistrale audio muszą być w `default_bus_layout.tres` (inaczej Web milczy).
- Gdy `Combat` zgłosi `smierc`, martwego wroga nie ma już w `sim.enemies`.

## Zasady modyfikowania
- Liczby balansu i teksty treści → `data/*.json`, nie kod.
- Styl: taby, typy statyczne przy zmiennych i sygnaturach, nazwy po polsku `snake_case`, klasy `PascalCase`,
  prefiks `K` = ekran/klocek Koszar, `_` = prywatne, komentarz `##` opisuje „po co”.
- Nie dodawaj bibliotek ani abstrakcji bez potrzeby. Nie przenoś plików bez zgody.
- Testy ustawiają własny `Save.save_path` i przywracają go.
- W logu testów szukaj `SCRIPT ERROR` — GUT potrafi mimo niego zaliczyć test.

## Dokumentacja — czytaj tylko to, czego trzeba
| Plik | Kiedy |
|---|---|
| `docs/PROJECT_STATE.md` | na początku każdej sesji |
| `docs/INDEX.md` | żeby dobrać dokumenty i katalogi do zadania |
| `docs/CODE_MAP.md` | szukasz, gdzie coś jest |
| `docs/modules/*.md` | pracujesz w danym module |
| `docs/MECHANIKA.md` | reguły gry i liczby (czytaj po sekcjach: `grep -n '^##'`) |
| `docs/DATA_MODEL.md` | zmieniasz JSON-y albo zapis |
| `docs/CODE_REVIEW.md`, `docs/BACKLOG.md` | naprawa błędu, wybór zadania |
| pozostałe | według `INDEX.md` |

## Start sesji
1. Ten plik → `docs/PROJECT_STATE.md`.
2. Ustal zakres zadania; w `INDEX.md` / `CODE_MAP.md` znajdź moduły.
3. Przeczytaj tylko potrzebne dokumenty; szukaj funkcji (`grep`), nie czytaj całych dużych plików.
4. Sprawdź informacje w kodzie (kod jest źródłem prawdy). Krótki plan → praca.

## Koniec sesji
1. Sprawdź zmiany i uruchom testy.
2. Zaktualizuj dokument modułu; `CODE_MAP.md`, jeśli zmieniła się struktura.
3. Zaktualizuj `PROJECT_STATE.md`, `BACKLOG.md`, istotne decyzje w `DECISIONS.md`, wpis w `CHANGELOG.md`.
4. Krótkie podsumowanie. Commit i push tylko na polecenie użytkownika.
