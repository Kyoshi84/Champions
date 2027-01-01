# Moduł: widok bitwy

**Odpowiedzialność:** pokazuje `Combat`, przyjmuje dotyk, rozlicza koniec planszy. Pliki: `scenes/battle.gd`, `view/actor.gd`, `view/fx.gd`, `vfx/`.

## Wnętrze
`_process`: kolejka `_plan` → `sim.step` → `_zdarzenia` → `_synchronizuj` → HUD → `_koniec_planszy`.
Skutek ciosu czeka w `_za(czas, f)` do klatki trafienia (`Actor.moment_trafienia`); zabity wróg przechodzi do `_umierajacy`, a jego dane zostają w `_wrogowie` (`_jednostka(uid)`).
`Actor`: klatki wg `sprite.json`; brak animacji zastępuje ruch sylwetki. `VfxManager` czyta tylko zdarzenia.

## Interfejs
Parametry z `main.go("bitwa", …)`: `przygoda`, `trudnosc`, `arena`, `plansza`.
`VfxManager.dodaj(scena, swiat)`, `odtworz(nazwa, cel, fx)`, `pocisk`, `ultimate`.

## Ograniczenia
- Callbacki opóźnione muszą sprawdzać `is_instance_valid`.
- Rozliczenie misji jest tutaj (przycisk „Koszary” → `Game.opusc_misje`, `_koniec_planszy`, `_koniec_areny`, `_koniec_prologu`) — nowe wyjście musi rozliczyć HP, eliksiry i kram.

## Problemy
CR-07, CR-10.

## Testy
`test_scenes`, `test_vfx`, `test_rewizja`, `test_ivo`. Ręcznie: tempo ×3, śmierć wroga i bohatera, „Spróbuj ponownie”.
