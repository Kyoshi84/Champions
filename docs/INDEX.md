# Indeks wiedzy

| Zadanie | Przeczytaj | Kod | Po zmianie zaktualizuj |
|---|---|---|---|
| Walka, obrażenia, AI, aury, Rozkazy, wsparcie | modules/walka.md; MECHANIKA §2–4, „Wsparcie”, „Oddziały” | `scripts/core/{combat,unit,wfrp,formation,rozkaz,progression}.gd` | modules/walka.md, MECHANIKA |
| Ekran bitwy, animacje, efekty, HUD | modules/widok-bitwy.md | `scripts/scenes/battle.gd`, `scripts/view/`, `scripts/vfx/` | modules/widok-bitwy.md |
| Zapis, ekonomia, lazaret, przedmioty, sklep | modules/stan-gry.md, DATA_MODEL | `scripts/autoload/{game,save}.gd`, `scripts/core/{sklep,generator_przedmiotow,zbrojownia}.gd` | modules/stan-gry.md, DATA_MODEL |
| Ekrany Koszar, misje, arena, karta postaci | modules/koszary.md; MECHANIKA §9, §13, §14 | `scripts/scenes/barracks.gd`, `scripts/scenes/koszary/` | modules/koszary.md |
| Karczma, kości, prolog | MECHANIKA „Karczma…”, §1 | `core/{karczma,kosci_*,tavern_sim}.gd`, `scenes/tavern.gd`, `view/{sala_karczmy,stol_kosci}.gd` | MECHANIKA |
| Samouczek i dźwięk | MECHANIKA §15, „Dźwięk” | `autoload/{tutorial_manager,audio}.gd`, `data/{tutorial,audio}.json` | MECHANIKA |
| Nowy bohater / wróg / misja / przedmiot | DEVELOPMENT_GUIDE, DATA_MODEL | `data/`, `assets/` | FUNCTIONAL_SPEC |
| Grafika poziomów i postaci | SPECYFIKACJA_GRAFIKI_POZIOMOW, ZASOBY_DO_DOSTARCZENIA, ANALIZA_IVO | `assets/`, `tools/*.py` | dany plik |
| Testy | TESTING | `tests/` | TESTING |
| Budowanie, CI, wersje | DEVELOPMENT_GUIDE | `.github/workflows/`, `export_presets.cfg`, `tools/wersja.sh` | DEVELOPMENT_GUIDE, DECISIONS |
| Planowanie, dług | CODE_REVIEW, TECHNICAL_DEBT, BACKLOG | — | te pliki, PROJECT_STATE |

Inne: PROJECT_OVERVIEW (czym jest gra), ARCHITECTURE (warstwy i przepływy), CHANGELOG, DECISIONS.
`VFX_SYSTEM_PLAN.md` to **historyczny plan** sprzed wdrożenia VFX — stan bieżący opisują MECHANIKA i modules/widok-bitwy.md.
