# Mechanika — jak to jest zbudowane

Krótki opis szkieletu. Wszystkie liczby są w `data/*.json`; kod ich nie zawiera.

## 1. Pętla gry

Menu → prolog **„Upadek Hufduhofu”** (5 plansz: karczma, trzy plansze drogi z Hufduhofu, przegrana z Championem Chaosu) → **Koszary** ⇄ przygoda (5 plansz, boss na piątej).
Karczma to plansza 1 tej samej przygody (`prolog_wies`, plansza `"typ": "karczma"`, osobny ekran z minigrą); po niej gra od razu przechodzi na drogę (plansza 2), bez menu i Koszar.

Przygoda **nie resetuje** bohaterów: poziomy, specjalizacje i ekwipunek zostają. Między planszami żywi odzyskują
30% życia; polegli nie wstają do końca przygody.

## 2. Cechy WFRP w walce — „Carroburg WFRP-lite” (`scripts/core/wfrp.gd`)

Zasada: **atakujący rzuca tylko na własne cechy, cel broni się pancerzem (przed czarami Siłą Woli). Ataki zawsze trafiają.**
Nie ma uniku ani parowania. Inicjatywy nie ma — o tempie decyduje licznik z Sz i A.

| Cecha | Działanie |
|---|---|
| WW | szansa krytyka wręcz: WW/3 % (najwyżej 50%) |
| US | szansa krytyka z dystansu: US/3 % |
| K | Siła S = K/5 (balance.json: sila_dzielnik); obrażenia wręcz i z dystansu = broń + S |
| Odp | Wytrzymałość Wt = Odp/10; razem ze zbroją tworzy pancerz |
| Zr | siła krytyka: ×(1,5 + Zr/100) |
| Int | moc czarów (jak S dla czarów) i siła leczenia |
| SW | odporność na czary; skraca też ogłuszenie |
| Op | szansa krytyka czarem: Op/3 % |
| CP | zasięg aur „sąsiednie”: CP 35+ także po skosie, CP 50+ dwa pola; promień umiejętności obszarowych × (0,6 + CP/100) |
| Ogd | mnożnik pasywek złota i klejnotów: × Ogd/30 |
| Żyw | punkty życia = Żyw × 10 |
| Sz | długość cyklu ataku = czas broni × 3 / Sz (Sz 3 = tempo broni, każdy punkt wyżej skraca cykl) |
| A | liczba ciosów w jednym cyklu (każdy z osobnym rzutem na krytyk) |

- **Obrażenia fizyczne** = (broń + S) × mnożniki × krytyk × (1 − P/(P+10)), gdzie P = Wt + zbroja.
  Pancerz 10 zatrzymuje połowę ciosu; nigdy nie zatrzymuje wszystkiego.
- **Czar** = moc × mnożniki × krytyk × (1 + (Int − SW celu)/50), w granicach ×0,3..×2,5. Czar omija pancerz.
  Champion Chaosu (SW 60) jest odporny na magię — pokonuje się go całą drużyną, nie samą Gerdą von Zola.
- Pasywki złota (efekt „zloto” w aurze) i klejnotów (efekt „klejnoty”) rosną z Ogładą właściciela.
- Wszystkie współczynniki: `data/balance.json` → `walka` (pancerz_stala, krytyk_dzielnik, krytyk_max, krytyk_baza,
  magia_dzielnik, magia_min, magia_max, sz_bazowa, cp_progi, cp_promien_baza, ogd_dzielnik).

## 3. Walka (`scripts/core/combat.gd`)

- Jeden zegar: stały krok 0,1 s. Symulacja nie zna grafiki; ekran bitwy tylko ją pokazuje. To samo ziarno losowości = ten sam przebieg.
- Pole: 5 torów. Bohaterowie stoją na polach formacji, wrogowie wchodzą z prawej.
- Zachowania wrogów: `wrecz` (idzie na pierwszą linię), `dystans` (strzela w losowego bohatera — omija pierwszą linię),
  `magia` (celuje w tylny rząd, nakłada klątwę), `skok` (Pies Chaosu przeskakuje pierwszą linię).
- Bohater walczący wręcz dosięga wroga tylko z pierwszej linii.
- **Wsparcie Taktyczne** (dotknięcia gracza): Piorun, Podmuch wiatru albo Uleczenie, wybrane przed misją — osobny rozdział niżej.
  W prologu zawsze Piorun po staremu: 3× silniejszy, ogłusza na 0,5 s, odnowienie 0,6 s.
- **Boss**: co 10 s rośnie furia (+10% obrażeń, +6% szybkości na stopień) — warto trzymać Ultimate na właściwy moment.
- Cele plansz: pokonaj wszystkich, zabij bossa, przetrwaj czas, zbierz łup.
- **Trucizna** (status `trucizna`, np. Szczur Truciciel przez `status_przy_trafieniu`): `wartosc` obrażeń na sekundę przez `czas` s,
  omija pancerz, kolejne trafienia przedłużają czas (nie sumują się). Liczona jak podpalenie, osobnym licznikiem.
  Znak: zielona kropla nad paskiem życia. Wariant wroga na istniejącej grafice: pole `odcien` w `data/enemies.json`.

## 4. Formacja (`scripts/core/formation.gd`)

10 pól: przedni rząd (pola 0–4) i tylny rząd (5–9); pola 2 i 7 leżą w tym samym torze.
Zasięgi aur: sąsiednie pola, zasięg 2, ten sam tor, pole przed / za bohaterem, cały przedni / tylny rząd, cała drużyna.
Efekty aur: obrażenia, szybkość ataku, redukcja obrażeń, złoto, regeneracja.
Osobny rodzaj to aura dowódcza (Rozkaz): odbiorców wybiera oddział, nie pole — patrz „Oddziały, dowódca i Rozkazy”.
W Koszarach widać, które pola obejmuje aura wybranego bohatera i od kogo dostaje on buffy.

Pola szyku: na start otwarte trzy środkowe pola przedniego rzędu (1, 2, 3) i środkowe pole drugiej linii (7). Pozostałe sześć gracz wykupuje za korony na ekranie Formacji, w dowolnej kolejności; cena = 100 × 1,7^(liczba już kupionych), zaokrąglona do 10 (100, 170, 290, 490, 840, 1420). Liczby w `data/balance.json` → `progresja`.

## 5. Rozwój (`scripts/core/progression.gd`)

- Poziomy za korony (koszt rośnie o 30% na poziom), cechy rosną według pola `wzrost` bohatera.
- Umiejętności odblokowują się na progach (`prog`). Typy: `atak_mnoznik`, `co_n_atak`, `stat`, `aura`, `leczenie`,
  `status_przy_trafieniu`, `prowokacja`, `modyfikacja`, `ultimate`.
- Specjalizacja (poziom 10): jedna z dwóch gałęzi; każda to lista modyfikacji umiejętności, ataku lub cech.
- Ekwipunek: 8 slotów (broń, tarcza/dodatek, hełm, zbroja, rękawice, amulet, wstęga, eliksir), przedmioty dodają cechy, obrażenia broni, pancerz, odporność na ogłuszenie. Eliksir działa przez jedną misję kampanii.

## 6. Ekonomia

- **Korony**: z wrogów (mnożnik: Favor + pasywki złota × Ogd/30 + Rozkaz Porucznika, raz na drużynę), za ukończenie przygody (też z Rozkazem). Wydawane na poziomy i bohaterów.
- **Favor**: +5% do wszystkich koron za pierwsze ukończenie każdej przygody na każdej trudności.
- **Klejnoty**: za bossów na Hard i Hardcore. Na razie tylko się zbierają (sklep — do zrobienia).
- **Łup z bossa**: losowy przedmiot do magazynu.
- **Kram (Sklep)**: nowa dostawa po każdej misji kampanii — broń, zbroja i wstęga zawsze, plus 2 okazje z innych slotów niż poprzednio. Towar tworzy generator (`scripts/core/generator_przedmiotow.gd`, dane `data/items.json` → `generator`): typ (miecz, topór, kusza, tarcza, napierśnik, hełm, pieczęć, eliksir…) + ikona z `assets/items/gen/` + jakość (zwykła 70% / solidna 24% / przednia 6%). Zwykły przedmiot: 2 cechy +1 i stałe dodatki typu (obrażenia +1, pancerz +0,5/+1), cena 25–55 koron; solidny i przedni mają +1/+2 więcej i kosztują ×1,6/×2,4. Ikona z motywem wilka/kruka/jelenia/gołębicy dodaje patrona (Ulryk/Morr/Taal/Shallya) do nazwy i jego cechy. Ikony z 3 ostatnich dostaw nie wracają. Wygenerowane przedmioty żyją w zapisie (`state.generowane`); niekupione są sprzątane przy następnej dostawie.
- **Przedmioty legendarne**: osobna sekcja `data/items.json` → `legendarne` (własne ikony w `assets/items/legendarne/`, nazwy, cechy, pole `zadanie`). Nie ma ich w kramie ani w generatorze; nagrodę wydaje `Game.daj_legendarny(id)`.
- **Hardcore**: limit czasu na planszę i zapis najlepszych czasów (przygoda, plansza, czas, skład).

## 7. Jak dodać zawartość bez programowania

| Co | Gdzie |
|---|---|
| nowy bohater | wpis w `data/heroes.json` + folder z grafiką |
| nowy wróg | wpis w `data/enemies.json` |
| nowa przygoda / plansza | `data/adventures.json` (liczba plansz = wielokrotność 5, boss na co piątej) |
| nowa trudność | wpis w `trudnosci` i `kolejnosc_trudnosci` |
| nowy poziom graficzny | wpis w `data/levels_art.json` + pliki według `SPECYFIKACJA_GRAFIKI_POZIOMOW.md` |
| nowy typ przedmiotu w kramie | wpis w `data/items.json` → `generator.typy` + ikony w `assets/items/gen/` |
| przedmiot legendarny | wpis w `data/items.json` → `legendarne.przedmioty` + ikona w `assets/items/legendarne/` |
| inna muzyka | podmiana pliku w `assets/audio/music/` albo ścieżki w `data/music.json` |
| efekt wizualny umiejętności | pole `"fx": {"efekt": "wybuch", "kolor": "klatwa", "skala": 1.2}` przy umiejętności w `heroes.json` / `enemies.json`; gotowy wpis kopiuje „Podgląd efektów” z menu |
| inny efekt dźwiękowy | podmiana pliku `assets/audio/sfx/<nazwa>_<n>.ogg` (OGG, 44,1 kHz, mono); głośność, warianty, limit i priorytet w `data/audio.json`; spis w `docs/ZASOBY_DO_DOSTARCZENIA.md` |
| pełna sylwetka bohatera | `assets/characters/<id>/sylwetka.png` + pole `sylwetka` w `data/heroes.json` (specyfikacja w `docs/ZASOBY_DO_DOSTARCZENIA.md`) |
| nowa wersja gry | numer w pliku `VERSION` (semver) albo tag `vX.Y.Z`; hash buildu i data wpisują się same w CI (`tools/wersja.sh`) |
| podpowiedź samouczka / nowy narrator | `data/tutorial.json` (`wpisy`, `narratorzy`) + w kodzie sceny jedno `TutorialManager.zdarzenie(...)`, jeśli zdarzenie jest nowe |

## 8. Czego jeszcze nie ma

Sklep za klejnoty i skrzynie, przedmioty legendarne (mechanizm jest, lista pusta), osobny ekran rankingu, role „Healer" jako osobny bohater,
sprite'y Zwierzoczłeka i Wodza Zwierzoludzi (rysowane jako szara sylwetka), animacje Gerdy von Zola (id `ursa`), Ciernia i Zygfryda,
pełne sylwetki Borubara, Odetty von Lagershoff (id `pia`), Ignacego, Thomasa i Slavka.


## 9. Koszary — struktura ekranów (`scripts/scenes/barracks.gd`, `scripts/scenes/koszary/`)

Koszary to stos ekranów. Każdy ekran ma jedną funkcję; „Wróć” cofa o krok, herb w nagłówku wraca do Hubu,
przycisk „wstecz” w Androidzie działa jak „Wróć”. Układ rozciąga się na szersze i węższe proporcje ekranu.

```
Hub „Carroburg” ─┬─ Koszary: zakładki Drużyna (lista + stół taktyczny 2×5) i Zbrojownia ── Bohater ─┬─ Rozwój i drzewko umiejętności
     │                                                               └─ Ekwipunek
     ├─ Misje ── Szczegóły misji (trudność, nagrody, rekord Hardcore) ── start
     ├─ Karczma „Tłusty Prosiak” (żywa sala / lista) ─┬─ Najemnik (pełna karta postaci) ── werbunek
     │                                                └─ Kościany poker (stół hazardzisty)
     ├─ Sklep (kram Avera Soda)
     └─ Osiągnięcia
```

Miasto (Hub) jest głównym ekranem całej gry - w nagłówku ma logo gry, a Koszary są jedną z jego lokacji.
Koszary: **Drużyna** - duże karty bohaterów (portret, poziom, rola, HP, stan, miejsce w szyku, gotowy trening; klik = Karta Postaci)
i stół taktyczny (2 kolumny × 5 torów, wrogowie z prawej, przeciąganie i zamiana, kłódki na zamkniętych polach; najechanie
na bohatera pokazuje pola i kierunek jego aury). **Zbrojownia** (`zbrojownia.gd`, dane w `scripts/core/zbrojownia.gd`) -
kategorie, siatka przedmiotów z ramką rzadkości, licznikiem i znakiem założenia, panel szczegółów, wybór bohatera,
porównanie (zielone = więcej, czerwone = mniej), załóż / zdejmij / przenieś. Jedno źródło prawdy: `Game.state["magazyn"]`
i `ekwipunek` bohaterów - egzemplarz jest albo w magazynie, albo u jednego bohatera (`Game.przenies`).
Instrukcja: Odetta przy pierwszej wizycie (`KOSZARY_OPENED`, `ZBROJOWNIA_OPENED`) i ikona „?” (`KOSZARY_HELP`, rodzaj `pomoc`, bez limitu).

Hub to obraz nocnego placu (`assets/ui/koszary/plac.jpg`) z klikalnymi budynkami: Koszary → Formacja, tablica Misji,
brama Areny, kram Sklepu, szyld Tawerny, beczka → Osiągnięcia (też z menu głównego). Prostokąty miejsc: `KHub.MIEJSCA`.
Na ekranach bliskich kwadratu obraz się zmniejsza, żeby żaden budynek nie wypadł poza ekran.

Wygląd w jednym miejscu: `scripts/view/gk.gd` (kolory, ramy, czcionki, portret, pasek HP), ikony w `scripts/view/ikona.gd`,
tło w `scripts/view/tlo_koszar.gd`. Własne tła: `assets/ui/koszary/` (patrz CZYTAJ.txt). Herb: `assets/ui/crest/crest_menu.png`.
Kadr twarzy na portrecie: `portret_kadr` [x, y, szerokość] w `data/heroes.json` (ułamki obrazka).

## 10. Zdrowie między misjami i lazaret (`data/balance.json` → `lazaret`)

- Po wyjściu z misji (wygrana, powrót po porażce, przerwanie) HP bohaterów zostaje takie, jakie było.
- **Ranny** (czerwony krzyżyk) odzyskuje 10% maks. HP na minutę, także gdy gra jest wyłączona. Wyrusza z aktualnym HP.
- **Poległy** (wyszarzony portret) leży w lazarecie 3 minuty, wraca z 30% HP. Do tego czasu nie wyrusza na misję.
- Natychmiast za korony: opatrzenie ran (do 4 × poziom) albo postawienie na nogi (10 × poziom).
- „Spróbuj ponownie” po porażce nadal zaczyna planszę z pełnym HP — do lazaretu trafia się dopiero po powrocie do Koszar.

## 11. Osiągnięcia (`data/achievements.json`) i kampanie (`data/adventures.json` → `kampanie`)

Osiągnięcia liczą się ze stanu gry; nagrodę w klejnotach odbiera się ręcznie. Nowe osiągnięcie albo kampania to jeden wpis w danych.

## 12. Przebieg planszy (wzorowany na Idle Champions)

- **Ciągły napływ:** wrogowie wchodzą pojedynczo co `naplyw_odstep` s (`data/balance.json`), bez przerw między grupami.
  "fale" w danych planszy podają kolejność i skład; na planszy z bossem posiłki czekają na swoje "t". Plansza może mieć własny "odstep".
- **Plansza ukończona** nie zatrzymuje walki: przez ekran przejeżdża napis, drużyna rusza dalej, a wrogowie kolejnej planszy już idą.
  Każda przygoda to tor plansz zakończony bossem; tor widać w rogu ekranu (ukończone, bieżąca, kłódki, czaszka bossa).
- **Doskok:** atak wręcz bohatera jest pokazany jako doskok do celu i powrót na pole. To tylko obraz ciosu - cel, zasięg i obrażenia liczy Combat po staremu.
- **Chwila trafienia:** symulacja liczy cios od razu, a ekran pokazuje skutek (liczba, błysk, krew, śmierć, monety) dopiero wtedy, gdy broń albo pocisk
  dosięga celu: początek ostatniej klatki animacji `attack` (`Actor.moment_trafienia`), a przy pociskach dodatkowo czas lotu. Kolejka: `BattleScene._za()`.
- **Ruch:** wróg jest rysowany między dwoma ostatnimi krokami symulacji (`CUnit.px/py`, `Combat.ulamek_kroku()`), więc idzie równo przy każdej liczbie klatek.
- **Brakujące animacje:** bohater albo wróg bez klatek `idle` / `walk` / `attack` dostaje ruch zastępczy całej sylwetki (`Actor._poza`): oddech, kołysanie, zamach.
  Wrzucenie klatek do folderu postaci wyłącza zastępstwo bez zmian w kodzie.
- **Monety** wypadają z pokonanych wrogów i po chwili same lecą do licznika; licznik rośnie, gdy dolecą.
- **Krąg pod bohaterem:** obrażenia jednego ciosu (przed pancerzem celu) i wskaźnik odnowienia ataku. **Wrogowie** mają pod stopami nazwę i HP.
- Trafiony wróg błyska na biało; krew zostaje na ziemi do końca planszy.
- **Trening:** poziom bohatera podnosi się wyłącznie w Koszarach, za korony.

## 13. Karta postaci (ekran bohatera)

Dwustronicowa księga wzorowana na papierowej karcie WFRP (`scripts/scenes/koszary/bohater.gd`, klocki w `karta.gd`,
opisy umiejętności w `opis_umiejetnosci.gd`). Pod stronami: poprzedni / Ekwipunek / następny bohater i przełącznik stron.
- **Strona I** - lewa: Postać (pasek HP z aktualnym i maksymalnym HP nad pełną sylwetką, stan ranny / poległy,
  pod sylwetką dwa rzędy slotów wyposażenia prowadzących do ekwipunku), Szczegóły osobiste (z imieniem, rasą i profesjami),
  Służba (oddział ze znakiem, stopień lub funkcja, prawo do dowodzenia); prawa: Profil postaci (Początkowa / Rozwinięcie / Obecna), Doświadczenie (poziom, pasek postępu, wydane korony,
  koszt kolejnego poziomu, specjalizacja, przycisk „Awans i trening”), Walka (atak, obrażenia, czas między atakami, pancerz, krytyk, zasięg).
- **Strona II** - u Ivo, Mortimera i Ciernia na górze listy osobna kategoria „Rozkaz dowódczy” (trzy stopnie, obecny w złotej ramce);
  lewa: lista Umiejętności (Aktywne, Wsparcie, Ultimate), Talentów pasywnych i gałęzi Specjalizacji z ikoną,
  rodzajem, wymaganym poziomem i statusem; zablokowane przyciemnione z kłódką, ale klikalne; własne przewijanie.
  Prawa: panel szczegółów zaznaczonego elementu (zmiana bez przebudowy strony; po wejściu zaznaczona pierwsza odblokowana).
  Pokazuje tylko pola danej umiejętności: warunek aktywacji, obrażenia, odnowienie, czas trwania, zasięg, cel, statusy,
  wpływ na statystyki, powiązanie ze specjalizacją; aura ma schemat formacji 2×5. Wszystkie liczby liczy `KOpisUm`
  z danych po modyfikacjach i specjalizacji oraz z tych samych wzorów co walka (`Wfrp`, `Formation`). Gdy talent albo
  specjalizacja zmienia umiejętność, pod opisem z danych jest dopisek, że opis dotyczy wersji podstawowej.
- Historia, rola i pochodzenie zostają w `data/heroes.json` (`fabula`, `opis`, `role`, `karta`), choć karta ich nie pokazuje.
- Szczegóły osobiste (rasa, wiek, oczy, znak gwiezdny…) są w `data/heroes.json` → `karta` i można je dowolnie zmieniać.
- Logo „Carroburg Champions” (główne logo gry: menu, miasto, ekran startowy): `scripts/view/logo.gd` (Cinzel Black + ozdobne skrajne litery Cinzel Decorative, złoty gradient z shadera).

Gotowe logo jako obraz (ekran startowy, materiały poza grą): `assets/ui/logo/logo.png` (przezroczyste tło, 1157×256).

## 14. Arena (`data/arena.json`, `scripts/scenes/koszary/arena.gd`)

- Otwiera się, gdy gracz ma co najmniej `wymagani_bohaterowie` (10) bohaterów. Wszystkie drużyny przeciwników są dostępne od razu, bez kolejności i progów poziomu.
- Droga: miasto → Arena (karty drużyn) → Przygotowanie pojedynku (obie formacje, dowódca, szyk, wsparcie) → walka → podsumowanie (`PodsumowanieAreny`).
- Drużyna areny ma osobny szyk 10 pól i osobnego dowódcę (`state.arena.formacja`, `state.arena.dowodca`). Wsparcie Taktyczne jest wspólne z misjami. Ultimate odpalają się same
  (na starcie naładowane w `ult_ladowanie_start`). Arena nie rani na stałe i nie daje monet.
- Historia: `state.arena.walki`, `wygrane`, `pokonani`, `rekordy`. Starsze zapisy dostają brakujące pola przy wczytaniu.
- Nagroda za pierwsze zwycięstwo: Chorągiew 150 koron i 5 klejnotów, Furia 400 i 15. Powtórka: `powtorka_mnoznik` (25%) koron, bez klejnotów (`Game.arena_nagroda`).

**Ruch** (`Combat._ruch_areny`, tylko gdy przygoda ma `arena: true`). Jedna zasada dla obu stron: walczący wręcz idą do najbliższego przeciwnika
(własny tor ma pierwszeństwo, prowokacja przyciąga), strzelcy i magowie podchodzą na `zasieg` i dopiero wtedy strzelają, wybierając cel jak w misjach.
Zachowanie `wsparcie` (Sztandarowy) trzyma się `odstep_wsparcia` px za własnymi wojownikami i bije tylko tych, którzy do niego dotrą. Start: `Formation.pozycja_areny`, lustrzany.
Aury pozycyjne liczą się po polach szyku, jak w misjach. W misjach nic się nie zmienia: tam działają `_ruch_bohatera` i `_ruch_wroga`.

**Dowódcy przeciwników.** Drużyna wskazuje `dowodca` (id jednostki ze składu) i `rozkaz` (`data/rozkazy.json` → `rozkazy_przeciwnikow`).
Odbiorców wybiera `oddzial` z `data/enemies.json`; grupa `oddzial` to cały oddział, `podwladni` to oddział bez dowódcy. Liczy to ta sama funkcja co u bohaterów
(`Formation.dolicz_rozkaz`), osobno dla każdej strony. Śmierć dowódcy zdejmuje premie w tej samej chwili i zgłasza `rozkaz_koniec` z tekstem `komunikat_smierci`.

| Drużyna | Skala HP / obrażeń | Dowódca | Rozkaz |
|---|---|---|---|
| Chorągiew Skavenów | ×8 / ×1,9 | Szczur Sztandarowy | wszyscy: obrażenia +25%, tempo +15%, redukcja 10%, ruch +10% |
| Furia Szczuro-Ogra | ×8 / ×1,9, Ogr dodatkowo ×0,5 / ×0,8 | Szczuro-Ogr (`szczurzy_herszt`) | bez Ogra: obrażenia +45%, tempo +25%, redukcja 20%, ruch +15% |

**Nowa drużyna** to wpis w `przeciwnicy` (opis pól w `_opis`) i ewentualnie nowy Rozkaz. `jednostki` nadpisuje pola wroga tylko w tej drużynie, `poziomy` podnosi wybrane jednostki.

**Balans:** `godot --headless -s tools/balans/arena.gd -- macierz|wsparcia|szyk|progi|kapitan|siatka|proba [ile_ziaren] [id drużyny]`.
**Plansza:** `assets/levels/arena/`, warstwy składa `tools/arena_tlo.py` z dwóch grafik autora.

## 15. Samouczek (`scripts/autoload/tutorial_manager.gd`, `scripts/view/tutorial_panel.gd`, `data/tutorial.json`)

- Narratorka: **Odetta von Legershof**, Gwardzistka Szkarłatnej Gwardii (portret `assets/characters/odetta/portret.png`).
- Sceny zgłaszają tylko zdarzenia: `STAGE_STARTED`, `TAVERN_STAGE`, `ENEMY_SPAWNED`, `HERO_DAMAGED`, `POISON_ENEMY_SPAWNED`,
  `HERO_POISONED`, `STAGE_COMPLETED`, `BOSS_SPAWNED`, `HERO_DIED`, `PROLOGUE_COMPLETED`, `MISJA_OPENED`, `WSPARCIE_WYBRANE`,
  `BEZ_DOWODCY` (z kontekstem: przygoda, plansza, uid, wróg…).
  Co i kiedy powiedzieć, decyduje `TutorialManager` na podstawie `data/tutorial.json`.
- Podpowiedź: `id`, `narrator`, `zdarzenie`, `tekst`, `cel` strzałki, `priorytet`, `warunek` (pola kontekstu), `pauza`,
  `jednorazowa`, `rodzaj` (`mechanika` / `fabula` / `pomoc` - fabuła i pomoc pokazują się także po pominięciu samouczka), opcjonalnie `portret`.
- Jedna podpowiedź naraz, reszta w kolejce według priorytetu. Na czas podpowiedzi scena stoi (`process_mode = DISABLED`):
  symulacja, czas walki, ruch wrogów, statusy - rekordy i balans się nie zmieniają. Klik w „OK” nie jest strzałem.
- Panel na dole ekranu; jeśli zasłaniałby wskazywany element albo postacie, przenosi się w górę.
  Złota strzałka szuka celu na żywo przez dostawcę celów sceny (`_cel_samouczka`), nie ze sztywnych współrzędnych.
- Postęp (`pokazane`, `pominiety`) zapisuje się w zapisie gry (`Game.state["samouczek"]`). „Pomiń samouczek” wyłącza
  podpowiedzi mechaniczne, fabularne zostają. W menu: „Samouczek: włączony / pominięty” i „Samouczek od nowa”.
- Nowe miejsce samouczka (np. pierwsza wizyta w Koszarach, Tawernie, Kramie): scena wywołuje `TutorialManager.podlacz(self, dostawca)`
  i `TutorialManager.zdarzenie("NAZWA", {...})`, a teksty dopisuje się w `data/tutorial.json`.


## Dźwięk (`scripts/autoload/audio.gd`, `data/audio.json`)

- Magistrale: Master → Music, Ambient, Combat, UI, Glos; sześć suwaków w menu „Dźwięk i muzyka”, zapis w ustawieniach.
- Każdy efekt ma warianty (bez powtórzenia tego samego z rzędu), losowy rozrzut wysokości i głośności, minimalny odstęp,
  limit jednoczesnych odtworzeń i priorytet. Pula głosów na magistralę: nowy ważniejszy dźwięk wycisza najstarszy mniej ważny.
- Wykonanie ataku i trafienie to dwa dźwięki: świst miecza tuż przed klatką trafienia, uderzenie w chwili trafienia
  (ciało / pancerz metalowy / tarcza), cięciwa w chwili wypuszczenia, grot po doleceniu. Krytyk dokłada cięższe uderzenie.
  Własne dźwięki jednostki: `atak.dzwieki = {"start": …, "trafienie": …}` w danych bohatera lub wroga.
- Otoczenie per poziom graficzny (`otoczenie` w `data/audio.json`), pętla 10 s, wyłączane poza walką i karczmą.
- Głos narratora: `assets/audio/glos/<narrator>/<id podpowiedzi>.ogg` (OGG, 44,1 kHz, mono, ok. −18 LUFS). `TutorialManager`
  gra go razem z panelem (`Audio.mow`), a zamknięcie panelu go wycisza (`Audio.zamilcz`); muzyka i otoczenie na ten czas cichną.
  Brak pliku = sam tekst. Nagrania Odetty pochodzą z ElevenLabs; po zmianie `tekst` w `data/tutorial.json` trzeba nagrać ją ponownie.
- Pliki ładowane w tle po jednym na klatkę. Stare nazwy (`hit`, `swing`, `coin`…) prowadzą przez `aliasy`.
- Biblioteka powstała proceduralnie (`tools/dzwieki.py`); każdy plik można podmienić bez zmian w kodzie.

## Cienie kontaktowe (`Fx.Cienie` w `scripts/view/fx.gd`)

Jeden węzeł między kręgami pod bohaterami a postaciami rysuje spłaszczone elipsy w punkcie stóp każdego aktora
(pivot ze `sprite.json`). Rozmiar zależy od szerokości postaci, krawędź jest twarda jak w pixel arcie. Przy podskoku
unosi się tylko sprite, a cień zostaje na ziemi i maleje. Poległy bohater nie ma cienia.

## Efekty wizualne (`scripts/vfx/`, `data/vfx.json`, `assets/vfx/`)

Animacja należy do rodzaju efektu, nie do postaci. Efekty tylko czytają zdarzenia walki - wynik jest taki sam z nimi i bez nich (test).

- `VfxManager` - warstwy sceny, `odtworz(nazwa, postać albo punkt, fx)`, pociski ze śladem, puls aur, Ultimate, drgania, błysk, przyciemnienie.
- `VfxPostac` - magia trzymająca się postaci. Pokazuje dokładnie te statusy, które ma `Actor.statusy`: nakładka na sylwetce
  (`postac.gdshader`), płomienie i opary za postacią i przed nią, krąg runiczny, gwiazdki, bańka (`banka.gdshader`).
- `VfxEfekt` - efekt jednorazowy z puli; stoi w świecie i sortuje się po Y razem z postaciami.
- `VfxCzastki` - wszystkie drobiny w jednym węźle. `VfxBaner` - wejście Ultimate. `VfxLib` - dane, kolory, rysowanie klatek, walidacja.
- Kolejność nadpisywania: definicja w `efekty` → pole `fx` umiejętności (albo `atak.fx` broni) → parametry z wywołania.
  Podanie `kolor` barwi klatki w shaderze (jasność → rampa barwy), więc nowy kolor nie wymaga nowej grafiki.
- Umiejętność bez `fx` dostaje efekt według rodzaju: wręcz z promieniem = szerokie cięcie, magia = wybuch magii, status = obraz statusu.
- Ultimate: skutek (liczby, pasek HP, statusy) czeka na obraz - fala ognia dochodzi do wroga dokładnie wtedy, gdy spada mu życie.
- Ustawienia gracza: menu -> Dźwięk i efekty (grafika efektów pełna / ograniczona / minimalna, drgania, rozbłyski).
- Grafika: projekt PixelWright „Carroburg – VFX (próba)”; `tools/vfx_import.py` tnie taśmy klatek i liczy kręgi, poświatę i szum.
  Część animacji pochodzi z biblioteki PixelWright (Sprite Fusion i Codixel, licencja MIT).

## Wersja gry

Prawy dolny róg menu: `v0.5.0 | build a7f3c21 | data`. Numer pochodzi z najnowszego tagu `vX.Y.Z` albo z pliku `VERSION`.
Hash commita i datę dopisuje `tools/wersja.sh` w CI tuż przed eksportem (`wersja.json`, poza repozytorium). Lokalnie bez
`wersja.json` widać `build dev`. Ten sam numer trafia do `version/name` w eksporcie APK.


## Strata i Kapłanka Shaily (najemnicy z tawerny)

- **Strata** (w danych id `artur`) - wojownik Smoczego Cechu (oddział Modraszki i Ciernia), miecz i tarcza, 200 koron. Za tarczą (aura „ja”, -15% obrażeń),
  Cios tarczą (co 4. atak: odrzut i ogłuszenie), Mur tarcz (ultimate: tarcza i wzmocnienie drużyny), Barwy Cechu (+8% obrażeń sąsiadów).
- **Kapłanka Shaily** - medyczka, 290 koron, prawie bez obrażeń i bardzo krucha. Dłonie Shaily (leczenie od poziomu 1),
  Kadzidło oczyszczenia (sąsiedzi -50% obrażeń od trucizny), Spokój świątyni (regeneracja sąsiadów), Łaska Shaily (ultimate: leczenie drużyny),
  Biała gołębica (cała drużyna -30% obrażeń od trucizny).
- Nowy efekt aur `odp_trucizna`: ułamek obrażeń od trucizny, który bohater pomija (sumuje się, maks. 1.0 = jad w ogóle się nie nakłada).
- Grafika: rigi w PixelWright („Smoczy Cech – Artur”, „Kapłanka Shaily”: części root, nogi/buty, tułów, ręka z mieczem/kadzielnicą).
  Klatki w `assets/characters/<id>/<animacja>/east/` renderuje z tych samych póz `tools/rig_bohatera.py` (`tools/rig_bohatera.json`,
  źródło `rig_zrodlo.png`). Pełne ilustracje (`portrait.png`) służą jako portret i sylwetka na Karcie Postaci.

## Kody w menu

Numer wersji w menu jest ukrytym przyciskiem okna „Wpisz kod” (`MenuScene._okno_kodow`). Kody i nagrody: `data/kody.json`,
logika: `scripts/core/kody.gd`. Kod działa raz na zapis gry (`Game.state["kody"]`), po „Nowej grze” znowu jest dostępny;
wielkość liter i spacje nie mają znaczenia. Bez zapisu gry kod nie jest zużywany. Nowy kod z koronami lub klejnotami = sam wpis w JSON.
Pliki danych trafiają do gry otwartym tekstem, więc kod nie jest zabezpieczeniem.

## Karczma „Tłusty Prosiak” i kościany poker

**Sala.** `Karczma` (`scripts/core/karczma.gd`) losuje raz na wizytę, kto gdzie stoi (`rozstaw`), według `data/karczma.json`:
stałe miejsca, wolne miejsca, bywalcy, `zawsze` (Mortimer przy stole do kości: najpierw najemnik, po werbunku gość), liczba gości,
próg zdrowia gościa. Polegli i ciężko ranni nie przychodzą. Warunek werbunku: `odblokowanie.wymaga` w `data/heroes.json` (id przygody).
`SalaKarczmy` to sam widok, `KTawerna` obsługuje panel, werbunek i listę. Sala i lista czytają to samo `KTawerna.do_wynajecia()`,
a werbunek zawsze idzie przez `Game.kup()`. Wypowiedzi: `data/heroes.json` → `wypowiedzi` (`najemnik`, `zwerbowany`, `gosc`, `ranny`).

**Kościany poker.** `KosciUklad` ocenia układy, `KosciAI` wybiera kości przeciwnika, `KosciPartia` prowadzi partię, `StolKosci` ją pokazuje.

- Kolejność: wysoka kość, para, dwie pary, trójka, mały strit (1-5), duży strit (2-6), full, kareta, poker.
- Remis kategorii rozstrzygają wartości układu, potem pozostałe kości malejąco. Pełna równość = zwrot stawek.
- Stawka od 1 do całego salda. Schodzi z konta przy rozpoczęciu; wygrana wypłaca podwójną stawkę, remis zwraca.
- Stan leży w `Game.state["kosci"]` i zapisuje się po każdym kroku (`"" → rzut → wybor → koniec`). Druga część tury gracza,
  cała tura przeciwnika i wypłata to jeden zapis, więc przeładowanie ani podwójne kliknięcie nie zmieni wyniku. Animacje odtwarzają gotowe kości.
- Przeciwnik zna tylko własny rzut, używa tego samego generatora i najwyżej jednego przerzutu. Liczy dokładną wartość oczekiwaną 32 wyborów.
- Zepsuty zapis partii oddaje stawkę (`KosciPartia.napraw`).
- Stół widać pionowo z góry, światło pada z lewej u góry. Wysokość nad blatem pokazują większy rysunek i dalszy cień. Nowy rekwizyt musi
  trzymać ten rzut: dopisz model w `tools/stol_z_gory_3d.py` (Blender jako moduł `bpy`; 1 piksel rysunku = 3 piksele ekranu, jak kości).

## Wsparcie Taktyczne

Gracz wybiera przed misją jedną z trzech umiejętności; obowiązuje do końca misji. Wszystkie liczby są w `data/wsparcie.json`.

| | Piorun | Podmuch wiatru | Uleczenie |
|---|---|---|---|
| Działanie | 1,5 obr. w promieniu 64 px, spowolnienie 35% na 2 s | odrzut 260 px, bez obrażeń | +5% maks. HP |
| Cel | wrogowie wokół punktu | wskazany wróg | wskazana jednostka: bohater **albo wróg** |
| Boss | spowolnienie o połowę słabsze | odrzut 130 px; każdy następny w ciągu 10 s o połowę słabszy, min. 25% | jak każdy |
| Odnowienie | 1 s | 4 s | 2 s |

- **Kod:** `Combat.uzyj_wsparcia()` to jedna funkcja dla wszystkich rodzajów — stosuje każde niezerowe pole konfiguracji. Nowe wsparcie to
  nowy wpis w JSON (i ikona `assets/ui/wsparcie/<ikona>.png` + `_kursor.png`), bez nowego kodu, dopóki korzysta z istniejących skutków.
- **Odrzut:** wspólny z Super Ciosem (`_odepchnij`). Podmuch trwa 0,45 s, w tym czasie wróg nie idzie i nie bije; granica to x = 1200.
- **Wskazywanie:** `BattleScene.jednostka_pod()` sprawdza narysowane piksele, od postaci najbliżej gracza. Dopiero gdy pod palcem nie ma
  nikogo, szuka do 18 px wokół. Bohater nie ma pierwszeństwa przed wrogiem. Chybienie Podmuchu i Uleczenia nie zużywa odnowienia.
- **Odnowienie** liczy się w czasie walki (przy ×3 płynie 3× szybciej, jak wszystko), przechodzi na kolejne plansze i jest w zapisie jako
  godzina gotowości, więc wczytanie gry go nie zeruje. Rozpoczęta misja nie zapisuje się w połowie: po wczytaniu zaczyna się od początku.
- **Balans:** `godot --headless -s tools/balans/wsparcie.gd` rozgrywa misje różnymi składami z każdym wsparciem i bez niego.

## Oddziały, dowódca i Rozkazy

**Oddziały** (`data/oddzialy.json`). Przynależność to pole `oddzial` bohatera w `data/heroes.json`, a `funkcja` to jego stopień lub funkcja.
Szkarłatna Gwardia: Ivo, Mortimer, Odetta (`pia`), Ignacy, Thomas, Slavko, Borubar. Smoczy Cech: Cierń, Modraszka, Strata (`artur`).
Gerda, Zygfryd i Shaily nie mają oddziału. Zapis gry nie przechowuje przynależności, więc stare zapisy dostają ją same.

**Dowódca.** Lista jest zamknięta: `data/rozkazy.json` → `dowodcy` (Ivo, Mortimer, Cierń); bohater musi mieć też `dowodca: true` i `rozkaz`.
- `Game.wybierz_dowodce(id)` zapamiętuje wybór (`""` = Bez dowódcy). `Game.dowodca_powod(id, adv)` zwraca powód niedostępności:
  niezwerbowany, skład narzucony przez przygodę, poległy, poza szykiem. `Game.sprawdz_dowodce(adv)` na ekranie misji zamienia
  niedostępnego na „Bez dowódcy” i oddaje tekst dla gracza. Nikogo nie wybiera sam.
- W misji Rozkaz niesie jednostka dowódcy (`CUnit.rozkaz`, nakłada `Game.druzyna`). Prolog nie ma dowódcy, a arena ma osobny wybór (funkcje `Game.dowodca*` z kluczem `"arena"`).
- Śmierć: `Combat` od razu przelicza aury i zgłasza `rozkaz_koniec`; następcy nie ma. Zapis: `state.dowodca.misja = {id, polegl}`.
  „Spróbuj ponownie” stawia na nogi całą drużynę, więc i dowódcę z Rozkazem.

**Rozkaz** (`scripts/core/rozkaz.gd`) to aura liczona w `Formation.przelicz_aury` po zwykłych aurach i przed limitem redukcji 75%.
Funkcja liczy wszystko od zera, więc nowa plansza ani wczytanie gry nie dublują premii. Stopnie I / II / III od poziomu 1 / 8 / 15; CP nic nie zmienia.

| Rozkaz | Oddział | Pozostali | Misja |
|---|---|---|---|
| Rozkaz Kapitana (Ivo) | Gwardia: obrażenia +12 / 16 / 20%, redukcja 8 / 11 / 15%, na III tempo +10% | obrażenia +5 / 7 / 10% | — |
| Trzymać szereg! (Mortimer) | Gwardia: redukcja 10 / 14 / 18%, obrażenia +6 / 8 / 10% | — | korony +10 / 15 / 20% |
| Znak Smoczego Cechu (Cierń) | Cech: obrażenia +12 / 15 / 18%, tempo +5 / 8 / 10% | — | — |

Źródła premii w `CUnit.aury_zrodla` mają `rodzaj`: `ja`, `pozycja`, `druzyna`, `rozkaz`. Premie ekonomiczne (`zloto`, `korony`) liczy `Combat`.
Nowy Rozkaz albo inne liczby: tylko `data/rozkazy.json`.

**Balans:** `godot --headless -s tools/balans/dowodca.gd -- macierz|progi|smierc|wsparcia [ile_ziaren]`.

## Mortimer Schneider

Porucznik Gwardii: tarcza przedniej linii. Dane w `data/heroes.json` → `mortimer`. Umiejętności korzystają z istniejących typów.
Ultimate „Wszystko na jedną kartę” to `salwa_wszystkich` z polem `rodzaj: "wrecz"` (cios zamiast strzały) i `wzmocnienie`;
`wyglad: "natarcie"` wybiera efekt z `data/vfx.json` → `ultimate`. Pole `animacja` umiejętności wskazuje własne klatki
(`attack_heavy`, `ultimate`); gdy ich brak, gra używa `attack`.

Animacje: rig w PixelWright (projekt „Porucznik Mortimer”), klatki renderuje `python3 tools/rig_bohatera.py --zapisz mortimer`
z tych samych póz (`tools/rig_bohatera.json`, części `tools/rig/mortimer_czesci.png`). Rysunek bazowy jest odbity w poziomie: bohaterowie patrzą na wroga w prawo.

## Ivo: seria ciosów i klatki

Pełna analiza: `docs/ANALIZA_IVO.md`. Klatki renderuje `python3 tools/rig_ivo.py --zapisz` z rigu `tools/rig/ivo.json` (te same pozy co
w PixelWright, projekt „Kapitan Ivo Eggert”).

Klipy, które rozumie gra (`Art.ANIMACJE`): `idle`, `walk`, `attack`, `attack_2` (drugi zwykły cios, na przemian z `attack`), `attack_heavy`
i `ultimate` (wskazane polem `animacja` umiejętności), `order` (gest dowódcy na początku planszy), `hurt`, `death`, `catch`.
Po ciosie specjalnym seria wraca do `attack`. W `sprite.json` pole `trafienie` podaje indeks klatki trafienia; bez niego trafia ostatnia.
Klatki po trafieniu to wyhamowanie i grają także w odskoku. `cialo_x` przesuwa kałużę krwi pod postać, która pada w przód.
