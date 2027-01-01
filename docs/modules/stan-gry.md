# Moduł: stan gry i ekonomia

**Odpowiedzialność:** postęp gracza, waluty, bohaterowie, ekwipunek, sklep, lazaret, nagrody, zapis.
Pliki: `autoload/game.gd`, `autoload/save.gd`, `core/sklep.gd`, `core/generator_przedmiotow.gd`, `core/zbrojownia.gd`.

## Wnętrze `game.gd` (sekcje oznaczone `# ----`)
bohaterowie · ekwipunek · sklep · formacja · arena · zdrowie i lazaret · osiągnięcia · przygody · wsparcie · dowódca.

## Interfejs
Operacje zwracają `bool`/wynik i same zapisują (`save()` → sygnał `changed`). Wyjątki bez zapisu: `dodaj_korony`, `zakoncz_misje`, `zuzyj_eliksiry`.
Uwaga: odczyty `sklep_oferta` (pierwsza dostawa) i `hp_proc`/`polegly` (regeneracja) zmieniają stan.

## Reguły
Ekonomia i lazaret: MECHANIKA §6, §10; liczby w `balance.json`, `items.json`. Przedmiot jest w dokładnie jednym miejscu.

## Rozbudowa
Nowe pole: `new_game` → `load_game`/`_napraw_zapis` → DATA_MODEL → test starego zapisu.

## Problemy
CR-02, CR-03, CR-08, CR-09, CR-10.

## Testy
`test_rewizja`, `test_generator`, `test_core`, `test_koszary`, `test_pakiet_aktualizacji`.
