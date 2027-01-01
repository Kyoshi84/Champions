# Mapa kodu

Ścieżki od `scripts/`. „Wpływ” = co sprawdzić po zmianie.

## Autoload i rdzeń
| Plik | Odpowiedzialność | Główne funkcje | Zależy od | Wpływ |
|---|---|---|---|---|
| autoload/data.gd | dane JSON | `load_all`, `hero`, `enemy`, `adventure`, `item`, `wsparcie_def` | data/ | wszystko |
| autoload/save.gd | zapis (tmp + .bak), ustawienia | `write`, `read`, `load_settings` | — | zgodność zapisów |
| autoload/game.gd | stan gry | `new_game`, `load_game`, `druzyna`, `arena_*`, `ukoncz_przygode`, `zapisz_zdrowie`, `zaloz`/`przenies`, `sklep_*`, `dowodca_*` | Data, Save, core | ekrany, zapis |
| autoload/audio.gd | SFX, muzyka, głos | `play`, `play_track`, `mow`, `dzwieki_ataku` | data/audio, music | dźwięk |
| autoload/tutorial_manager.gd | podpowiedzi | `podlacz`, `zdarzenie`, `po_kolejce` | data/tutorial, Game, Audio | pauza scen |
| core/combat.gd | symulacja | `setup`, `step`, `_atak`, `_zadaj`, `uzyj_wsparcia`, `uzyj_ult`, `_ruch_areny`, `_spawn` | Wfrp, Formation, Progression, Rozkaz | balans, zdarzenia dla widoku, testy determinizmu |
| core/unit.gd | `CUnit` — dane jednostki | `status`, `dodaj_status`, `skills_of` | — | walka, widok |
| core/wfrp.gd | wzory | `obrazenia`, `czas_ataku`, `szansa_krytyka` | balance.json | balans, Karta Postaci |
| core/formation.gd | szyk i aury | `w_zasiegu`, `przelicz_aury`, `dolicz_rozkaz` | Rozkaz | walka, podgląd aur; osobno aury wrogów w `Combat._aury_wrogow` |
| core/progression.gd | budowanie statystyk | `zbuduj`, `bohater`, `wrog`, `koszt_poziomu` | Data | walka, karta, sklep |
| core/rozkaz.gd | Rozkazy | `aktywny`, `przeciwnika`, `w_grupie` | data/rozkazy, oddzialy | aury, korony |
| core/sklep.gd, generator_przedmiotow.gd | oferta i losowe przedmioty | `losuj_oferte`, `generuj` | data/items | zapis (`generowane`) |
| core/zbrojownia.gd | widok magazynu | `egzemplarze`, `pozycje`, `porownanie`, `wyposaz` | Game | Zbrojownia |
| core/karczma.gd | rozstaw i kwestie | `rozstaw`, `kwestia` | Game, KTawerna | sala |
| core/kosci_{partia,ai,uklad}.gd | kościany poker | `zacznij`, `rzuc`, `zakoncz`, `napraw` | Game | korony |
| core/tavern_sim.gd | minigra prologu | `step`, `strzal` | adventures.prolog_karczma | prolog |
| core/kody.gd, wersja.gd | kody, numer buildu | `uzyj`, `tekst` | Game, wersja.json | menu |

## Ekrany
| Plik | Co | 
|---|---|
| main.gd | `go(ekran, params)`, `opowiesc` (strony fabuły) |
| scenes/menu.gd | menu, ustawienia, kody |
| scenes/tavern.gd | prolog, karczma |
| scenes/battle.gd | bitwa: `_start`, `_process`, `_zdarzenia`, `_pokaz_atak`, `_synchronizuj`, `_koniec_planszy`, `_buduj_hud` |
| scenes/barracks.gd | powłoka Koszar: `idz`, `wroc`, `odswiez`, `_buduj` |
| scenes/vfx_lab.gd | podgląd efektów |

Koszary (`scenes/koszary/`): hub, formacja (+ zakładka zbrojownia), bohater + karta + opis_umiejetnosci (Karta Postaci),
rozwoj, ekwipunek, misje, misja, dowodca, arena, wrog, tawerna, sklep, inne (osiągnięcia), kw (wspólne klocki).

## Widok
| Plik | Co |
|---|---|
| view/actor.gd | sprite, animacje, pasek HP, doskok, śmierć |
| view/fx.gd, art.gd | drobne efekty; wczytywanie grafik z pamięcią podręczną |
| view/gk.gd / ui_kit.gd | dwa zestawy stylu: Koszary i menu / nakładki i HUD |
| view/level_bg.gd, tlo_koszar.gd, plac_koszar.gd, sala_karczmy.gd, stol_kosci.gd | tła i sceny rysowane |
| view/panel_{przygody,rozkazu,wsparcia}.gd, podglad_areny, podsumowanie_areny, tutorial_panel, logo, ikona | panele |
| vfx/vfx_manager.gd (+ lib, efekt, postac, czastki, pocisk, baner) | efekty z `data/vfx.json` |
