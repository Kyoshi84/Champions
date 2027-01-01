# Przewodnik rozwoju

## Środowisko
- Godot **4.3** standard (ten sam co w CI: obraz `barichello/godot-ci:4.3`). GUT 9.3.0 jest w repozytorium.
- Narzędzia w `tools/*.py` (tylko do przygotowania zasobów): Python 3 z Pillow, numpy, scipy, OpenCV; `stol_z_gory_3d.py` wymaga `bpy`.

Polecenia uruchamiania i budowania: [CLAUDE.md](../CLAUDE.md).

## Build i wersje
- Push na `main` buduje APK debug (artefakt `champions-apk`) i publikuje Web na Pages — oba dopiero po zielonych testach (`testy.yml`, uruchamiany też na PR).
- `tools/wersja.sh` zapisuje `wersja.json` i `version/name` w `export_presets.cfg` (lokalnie nie commituj tej zmiany).
- Nowy plik danych spoza `data/*.json` i `sprite.json` trzeba dodać do `include_filter` w obu presetach.

## Dodawanie treści bez kodu
Tabela w [MECHANIKA §7](MECHANIKA.md). Po zmianie danych uruchom testy — literówka w JSON ujawnia się dopiero w trakcie gry.

## Rozbudowa kodu
| Chcesz dodać | Jak |
|---|---|
| typ umiejętności | `Combat` (`skills_of`), `KOpisUm` (opis na karcie), test |
| efekt aury | `Formation.nazwa_efektu`, użycie w `Combat`, kolor w `KFormacja.KOLOR_AURY` |
| status | `Combat._tick_statusy`/`_status`, `data/vfx.json` → `statusy`, kolor w `Actor._rysuj_nakladke` |
| zdarzenie walki | `events.append` w `Combat` → gałąź w `BattleScene._zdarzenia` |
| ekran Koszar | klasa `K…` ze `static func buduj(k, c, p)`, wpis w `BarracksScene.EKRANY` i `match` |
| pole zapisu | `new_game` (domyślna), `load_game`/`_napraw_zapis` (stare zapisy), DATA_MODEL, test |

## Wzorce
Dane w JSON · symulacja emituje zdarzenia, widok je odtwarza · ekrany bezstanowe przebudowywane z `Game.state` ·
operacje na stanie jako metody `Game` zwracające `bool` i zapisujące grę.

## Typowe błędy
- Szukanie martwej jednostki w `sim.enemies` po zdarzeniu `smierc` — w widoku użyj `_jednostka(uid)`.
- Brak `is_instance_valid` w callbackach `_za()` i tweenach.
- Nowa magistrala audio tylko w kodzie (cisza w Web).
- `int` z JSON wraca jako `float`.
- Nowa ścieżka wyjścia z misji bez rozliczenia (HP, eliksiry, kram) — użyj `Game.opusc_misje`.

## Debugowanie
`Game.czas_testowy` podmienia zegar (lazaret); `Combat` z tym samym ziarnem daje ten sam przebieg;
`tools/balans/*.gd` do serii symulacji; menu → Dźwięk i efekty → Podgląd efektów.
