# Moduł: Koszary (ekrany między misjami)

**Odpowiedzialność:** miasto i wszystkie ekrany zarządzania. Pliki: `scenes/barracks.gd`, `scenes/koszary/`, `view/gk.gd`, `view/ikona.gd`.

## Wnętrze
`BarracksScene` trzyma `stos`; `_buduj` usuwa dzieci i woła `K….buduj(k, kontener, parametry)`. Ekrany są statyczne;
stan chwilowy trzymają w słowniku parametrów `p`.

## Interfejs
`idz(ekran, p)`, `wroc()`, `hub()`, `odswiez(komunikat)`, `wyrusz(adv, trudnosc)`, `znajdz(nazwa)` (testy),
`zywe` — funkcje odświeżane co 1 s. Start z parametrami: `{"ekran"}`, `{"stos"}`, `{"powrot": "menu"}`.

## Reguły i ograniczenia
MECHANIKA §9, §13, §14. Testy szukają przycisków po `name` (`btn_*`, `misja_*`) — nie zmieniaj nazw bez testów.
`tawerna` i `kosci` nie są przebudowywane co sekundę (animacje).

## Rozbudowa
Klasa `K…` + wpis w `EKRANY` i `match` w `_buduj`.

## Problemy
CR-10 (`bohater.gd`, `formacja.gd`), CR-12 (dwa zestawy stylu), CR-13, CR-15.

## Testy
`test_koszary`, `test_karta_postaci`, `test_karczma`, `test_arena`, `test_dowodca`.
