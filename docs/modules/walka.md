# Moduł: walka

**Odpowiedzialność:** rozstrzyga planszę. Pliki: `core/combat.gd`, `unit.gd`, `wfrp.gd`, `formation.gd`, `rozkaz.gd`, `progression.gd`.

## Wnętrze (`Combat._tick`)
spawn → statusy → ruch i ataki (`arena` ? `_ruch_areny` + `_rozsun` : `_ruch_bohatera`/`_ruch_wroga`) → furia bossa → aury wrogów → auto-ultimate → usunięcie martwych → `_sprawdz_koniec`.

## Interfejs
`setup(heroes, adventure, board_idx, difficulty, seed, favor, wsparcie_id)`, `step(delta)`, `events` (czyści odbiorca),
`uzyj_ult`, `uzyj_wsparcia`, `odpoczynek`, `result`/`powod`, `opis_celu`, `postep_celu`, `statystyki`.

**Zdarzenia:** spawn, atak, obrazenia, leczenie, status, smierc, zloto, odrzut, pchniecie, skok, furia, wsparcie, ultimate, rozkaz_koniec, koniec.

## Reguły i ograniczenia
Wzory i zachowania: MECHANIKA §2–4, „Wsparcie Taktyczne”, „Oddziały…”, §14.
- `uid`: bohaterowie 100+slot (nadaje `BattleScene`), wrogowie od 1001 — widok rozróżnia strony po progu 1000.
- Bohaterowie (`CUnit`) żyją przez całą przygodę; `Combat` powstaje na nowo dla każdej planszy.
- Aury bohaterów przelicza się od zera; wrogów — co krok w `_aury_wrogow`.

## Rozbudowa
DEVELOPMENT_GUIDE → „Rozbudowa kodu”. Nowa liczba → `balance.json`.

## Problemy
CR-10, CR-12, CR-14.

## Testy
`test_combat`, `test_core`, `test_wsparcie`, `test_dowodca`, `test_arena`. Zawsze: determinizm przy tym samym ziarnie.
Balans: `tools/balans/`.
