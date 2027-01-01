# Code review — 2027-01-01

Zakres: rdzeń, autoloady, bitwa, Koszary (częściowo wyrywkowo), widok, CI, eksport. Pominięte: `addons/`, zasoby,
szczegóły `tools/*.py`, większość kodu układu UI. Status: **P** = potwierdzony (próbą lub jednoznacznie w kodzie), **A** = do analizy.
Numery linii z commita `7a50e59`.

| Priorytet | Liczba |
|---|---|
| Critical | 0 |
| High | 1 |
| Medium | 8 |
| Low | 10 |

## High
### CR-02 · Eliksir nie zużywa się po wyjściu z misji · S · ryzyko niskie · P
- **Gdzie:** `scenes/battle.gd:1018` (przycisk „Koszary”), porównaj `:521`, `:544`; `game.gd:537` `arena_druzyna`.
- **Opis:** wyjście w trakcie misji woła tylko `zakoncz_misje` i `zapisz_zdrowie`; brak `zuzyj_eliksiry` i `sklep_nowa_dostawa`. Na arenie eliksir działa bez zużycia.
- **Skutek:** jednorazowy przedmiot staje się stały: wygraj 4 plansze, wyjdź, powtórz.
- **Rozwiązanie:** jedna funkcja rozliczenia opuszczonej misji w `Game`, użyta we wszystkich wyjściach; decyzja, czy arena ma ignorować eliksiry.

## Medium
### CR-01 · Widok nie znajduje zabitego wroga · S · niskie · P (próba)
- **Gdzie:** `battle.gd:632` `_jednostka`, użycia `:713`, `:801`, `:841`; filtr `combat.gd:130`.
- **Opis:** `sim.enemies` jest filtrowane przed odczytem zdarzeń, więc dla martwych `_jednostka` zwraca `null`.
- **Skutek:** dźwięk śmierci zawsze domyślny (pies brzmi jak szczur; mapa `audio.json:smierc` działa tylko dla `_boss`/`_domyslna`), cios zabijający opancerzonego gra jak w ciało; ginący w tym samym kroku napastnik traci własne `dzwieki`/`fx`.
- **Rozwiązanie:** słownik uid → `CUnit` w `BattleScene` (czyszczony z planszą) albo dane jednostki w zdarzeniu.

### CR-03 · Zagnieżdżone pola zapisu bez walidacji · M · średnie · P (próba dla `postep`)
- **Gdzie:** `game.gd:53` `load_game`, `:111` `_napraw_zapis`, `:776` `ukonczona`.
- **Opis:** np. `postep: {"piwnice_carroburga": 5}` przechodzi wczytanie i daje błąd skryptu przy odczycie. Analogicznie podejrzane: `arena.*`, `ranking`, HP. Brak migracji po `state.wersja`.
- **Skutek:** uszkodzony lub stary zapis psuje ekrany.
- **Rozwiązanie:** sanityzacja wnętrz + test; migracje po numerze wersji.

### CR-04 · CI publikuje Web bez testów · S · niskie · P
- **Gdzie:** `.github/workflows/web.yml`, `apk.yml` (`--import || true`, brak wyzwalacza PR).
- **Skutek:** wersja z czerwonymi testami trafia na Pages; regresje widać dopiero na `main`.
- **Rozwiązanie:** job testów jako `needs` publikacji, uruchamiany także dla PR.

### CR-05 · Wersjonowanie Androida · S · niskie · P
- **Gdzie:** `export_presets.cfg:45` `version/code=1`; `project.godot` `config/version="0.1.0"` przy `VERSION` 0.5.0; APK debug.
- **Skutek:** brak rosnącego kodu wersji blokuje aktualizacje w sklepie; mylące numery. Stałość klucza debug między buildami — **A**.
- **Rozwiązanie:** ustawiać `version/code` w `wersja.sh`, ujednolicić wersję, przed wydaniem build release z własnym kluczem (w sekretach CI).

### CR-06 · Test zaliczony mimo błędu skryptu · S · niskie · P
- **Gdzie:** `tests/test_generator.gd:46-55`.
- **Opis:** część ikon pieczęci nie ma patrona (`pieczec_kufel_1` itd.), `patroni[""]` przerywa test przed asercją.
- **Skutek:** test „czterech patronów” nic nie sprawdza.
- **Rozwiązanie:** pominąć puste motywy; w CI traktować `SCRIPT ERROR` jako porażkę.

### CR-09 · Cicha utrata postępu przy dwóch uszkodzonych plikach · S · niskie · P (kod)
- **Gdzie:** `menu.gd:302` `_kontynuuj`.
- **Opis:** gdy zapis i `.bak` są nieczytelne, „Kontynuuj” zaczyna nową grę bez komunikatu (stary plik trafia do `.uszkodzony`).
- **Rozwiązanie:** komunikat i potwierdzenie przed `new_game`.

### CR-10 · Zbyt duże klasy i zmieszane role · XL · wysokie · P
- **Gdzie:** `battle.gd` (1211: widok, HUD, samouczek, rozliczenie misji), `combat.gd` (979), `game.gd` (953), `bohater.gd`, `gk.gd`.
- **Skutek:** trudne zmiany, powielane reguły (przyczyna CR-02).
- **Rozwiązanie:** etapami, z testami: rozliczenie misji → `Game`; HUD i odtwarzanie zdarzeń → osobne węzły; ekonomia/lazaret/sklep → klasy pomocnicze.

### CR-11 · Dane i stan jako nietypowane słowniki · L · średnie · P
- **Gdzie:** `data.gd`, `Game.state`, cały projekt.
- **Skutek:** literówka w JSON lub kluczu ujawnia się w grze (`.get` z domyślną ją maskuje).
- **Rozwiązanie:** test spójności referencji i wymaganych pól dla wszystkich `data/*.json`.

## Low
| ID | Problem · gdzie | Skutek → rozwiązanie | Zł. / ryzyko / status |
|---|---|---|---|
| CR-07 | porażka → „Spróbuj ponownie” daje kolejną dostawę kramu, a jednostki zachowują statystyki zużytego eliksiru (`battle.gd:544`) | darmowe przelosowanie → decyzja projektowa | S / niskie / P |
| CR-08 | HP nie jest zapisywane w trakcie misji; `wsparcie.misja` nie służy wznowieniu | zamknięcie gry omija lazaret → zapis HP po planszy | S / niskie / P |
| CR-12 | duplikaty: aury wrogów vs `przelicz_aury`; 3× tasowanie; `UiKit` i `Gk`; kolory statusów w `Actor` i `vfx.json` | rozjazd zachowań → scalać przy okazji | M / średnie / P |
| CR-13 | martwy kod: `menu._muzyka`, `_muzyka_txt`, `Game.przelacz_przedmiot`, `KW.karta_bohatera`, `KW.przycisk_lazaretu`, `Actor.ma_sprite`, `UiKit.icon` (brak odwołań w `.gd`/`.tscn`) | szum → usunąć po zgodzie | S / niskie / P |
| CR-14 | wartości w kodzie: współrzędne 1280/1260/1180/1200, czasy animacji; domyślne różne od danych (`combat.gd:703` 0.15 vs 0.1) | niespójność → stałe / balance.json | M / średnie / P |
| CR-15 | nieaktualne komentarze (`barracks.gd` „Sklep zamknięty”, `ekwipunek.gd` „sześć slotów”, `data.gd` „kod nie zawiera liczb”) | mylą czytelnika → poprawić. README i MECHANIKA poprawione w audycie | S / brak / P |
| CR-16 | testy: osierocone węzły (do 664 w `test_wsparcie`), 11 zasobów przy wyjściu | możliwe wycieki; źródło (testy czy gra) nieustalone | M / niskie / **A** |
| CR-17 | brak listy zależności narzędzi Python | trudne odtworzenie zasobów → `tools/requirements.txt` | S / brak / P |
| CR-18 | kod testera (+5000 koron) jawny w publicznym buildzie (`data/kody.json`) | oszustwo w grze → wyłączyć w release | S / niskie / P |
| CR-19 | `LICENSE` CC0 na całe repo, a są w nim zasoby OFL/MIT i świat Warhammera | możliwe ryzyko prawne → rozdzielić licencje; ocena prawna poza audytem | S / brak / **A** |

## Bezpieczeństwo, wydajność, zasoby
Nie znaleziono sekretów ani komunikacji sieciowej; zapis lokalny jest jawny i edytowalny (akceptowalne w grze offline).
Wydajności nie mierzono; z przeglądu kodu nie wynika problem przy obecnej skali (≤ 20 jednostek).
