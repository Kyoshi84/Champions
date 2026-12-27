# Zasoby do dostarczenia – pakiet 0.5

## 1. Pełne sylwetki bohaterów (Karta Postaci)

Na Karcie Postaci gra pokazuje pole `sylwetka` z `data/heroes.json`. Postać jest wpasowana w ramkę w całości:
bez przycinania, bez rozciągania i w proporcjach oryginału. Puste marginesy płótna są pomijane, więc liczy się sama postać.
Borubar, Odetta von Lagershoff, Ignacy, Thomas i Slavko mają jako sylwetkę klatkę z gry (`idle/east/0.png`), skalowaną o pełne wielokrotności, żeby pixel art pozostał ostry. To cała postać, bez przycinania. Rysowaną sylwetkę w stylu portretów Ivo czy Zygfryda można dodać później, podmieniając ścieżkę w polu `sylwetka`.

Trzy rodzaje grafik są rozdzielone:

| Pole w heroes.json | Do czego | Gdzie widać |
|---|---|---|
| `portret` + `portret_kadr` | mały portret | listy, Formacja, Zbrojownia, nagłówki |
| `sylwetka` | pełna postać od stóp do głów | Karta Postaci (Wyposażenie) |
| `grafika` (folder z `sprite.json`) | klatki animacji | walka, stół taktyczny |

### Audyt

| Bohater | Portret | Pełna sylwetka | Sprite bojowy | Brakujące zasoby |
|---|---|---|---|---|
| Ivo Eggert | jest (700×1035, pełna postać z herbem Carroburga) | jest (ten sam plik) | komplet: idle, walk, attack, attack_2, attack_heavy, ultimate, order, hurt, death | – |
| Borubar | kadr poziomy głowy (254×144) | klatka z gry (94×128, skalowana ×2) | idle, walk, attack | rysowana sylwetka (opcjonalnie); animacje hurt, death |
| Modraszka | jest (199×300, pełna postać) | jest (ten sam plik, mała rozdzielczość) | idle, walk, attack, hurt, death | sylwetka w większej rozdzielczości (zalecane) |
| Gerda von Zola (id `ursa`) | jest (168×304, pełna postać) | jest (ten sam plik, mała rozdzielczość) | tylko idle | sylwetka w większej rozdzielczości (zalecane); walk, attack, hurt, death |
| Odetta von Lagershoff (id `pia`) | popiersie (216×288) | klatka z gry (ok. 50×157, skalowana ×2) | idle, walk, attack, death | rysowana sylwetka (opcjonalnie); hurt |
| Ignacy | popiersie (216×288) | klatka z gry (ok. 50×157, skalowana ×2) | idle, walk, attack, death | rysowana sylwetka (opcjonalnie); hurt |
| Thomas | popiersie (216×288) | klatka z gry (ok. 50×157, skalowana ×2) | idle, walk, attack, death | rysowana sylwetka (opcjonalnie); hurt |
| Slavko | popiersie (216×288) | klatka z gry (ok. 50×157, skalowana ×2) | idle, walk, attack, death | rysowana sylwetka (opcjonalnie); hurt |
| Cierń | jest (358×600, pełna postać) | jest (ten sam plik) | tylko idle | walk, attack, hurt, death |
| Zygfryd | jest (353×600, pełna postać) | jest (ten sam plik) | tylko idle | walk, attack, hurt, death |
| Strata | jest (393×600, pełna postać) | jest (ten sam plik) | idle, walk, attack, hurt, death | – |
| Kapłanka Shaily | jest (372×600, pełna postać) | jest (ten sam plik) | idle, walk, attack, hurt, death | – |

Bohaterowie bez animacji walk, attack, hurt lub death walczą na klatce idle z doskokiem, odrzutem i obrotem przy śmierci.

### Specyfikacja pliku sylwetki

- Ścieżka: `assets/characters/<id>/sylwetka.png`, np. `assets/characters/pia/sylwetka.png`.
- Format: PNG RGBA z przezroczystym tłem, bez cienia i bez podłoża.
- Kadr: cała postać od stóp do czubka głowy (z bronią i nakryciem głowy), stopy przy dolnej krawędzi.
- Rozmiar: około **360×600 px (3:5)**, minimum 240×400. Wysokość postaci to 90–95% płótna.
- Styl: jak obecne pełne portrety Ivo, Ciernia i Zygfryda, z tym samym kierunkiem światła.

Po dodaniu pliku wystarczy jedna linia w `data/heroes.json` przy bohaterze:
`"sylwetka": "res://assets/characters/pia/sylwetka.png",`

## 2. Dźwięki

Wszystkie pliki w `assets/audio/sfx/` powstały proceduralnie w `tools/dzwieki.py` (numpy/scipy, kodowanie ffmpeg).
Są to syntezy, a nie nagrania ani dźwięki z generatora AI. Nie użyto żadnych kluczy API ani płatnych usług.
Generator odtwarza całą bibliotekę jednym poleceniem: `python3 tools/dzwieki.py` (około 35 s).

Wymiana dźwięku nie wymaga zmian w kodzie. Wystarczy podmienić plik o tej samej nazwie:

- format: **OGG Vorbis, 44,1 kHz, mono**, szczyt około −1 dBFS, cisza na początku krótsza niż 5 ms;
- nazwa: `assets/audio/sfx/<nazwa>_<n>.ogg`, gdzie n = 1…warianty;
- liczbę wariantów, głośność, limit i priorytet ustawia się w `data/audio.json`.

### Najlepiej zastąpić nagraniem lub generatorem

Synteza najsłabiej oddaje głosy i złożone tła. Poniżej są gotowe opisy (prompty) do generatora efektów albo do biblioteki nagrań.

| Plik | Warianty | Długość | Prompt (EN) |
|---|---|---|---|
| `bol` | 3 | 0,3–0,4 s | short male pain grunt, medieval soldier hit, dry, no reverb |
| `smierc_szczur` | 3 | 0,5 s | giant rat-man death squeal, short shriek fading, gritty |
| `smierc_bestia` | 2 | 0,8 s | beast death growl and collapse, wolf-like, low |
| `smierc_ciezka` | 1 | 1,5 s | heavy armored brute death roar, falls to stone floor with metal clatter |
| `smierc_bohater` | 1 | 2,3 s | dying warrior final breath, sword drops on stone, sombre |
| `ultimate` | 2 | 2,5 s | epic dark fantasy power surge, rising choir hit and impact, short |
| `awans` | 1 | 2,2 s | short triumphant medieval brass fanfare, level up, grim tone |
| `otoczenie_karczma` | 1 (pętla) | 10 s | medieval tavern ambience loop, murmuring crowd, fireplace crackle, mugs, seamless loop |
| `otoczenie_wies` | 1 (pętla) | 10 s | burnt village ambience loop, distant fire, wind, crows, seamless loop |
| `otoczenie_las` | 1 (pętla) | 10 s | dark forest road ambience loop, wind in trees, distant birds, seamless loop |
| `otoczenie_piwnice` | 1 (pętla) | 10 s | damp stone cellar ambience loop, water drips, low rumble, rats in distance, seamless loop |

### Pozostałe dźwięki (synteza wystarcza, wymiana opcjonalna)

| Plik | Warianty | Długość | Do czego |
|---|---|---|---|
| `miecz_swist` | 3 | 0,3 s | świst miecza przy zamachu |
| `miecz_ciezki_swist` | 3 | 0,4 s | świst broni dwuręcznej |
| `zamach_krotki` | 2 | 0,2 s | szybki zamach sztyletem |
| `trafienie_cialo` | 3 | 0,3 s | trafienie w ciało |
| `trafienie_pancerz` | 3 | 0,7 s | trafienie w zbroję metalową |
| `trafienie_ciezkie` | 2 | 0,7 s | krytyk, cios bossa |
| `blok_tarcza` | 2 | 0,8 s | blok tarczą |
| `cios_tepy` | 3 | 0,25 s | pałka, beczka |
| `luk_strzal` | 3 | 0,5 s | cięciwa w chwili wypuszczenia |
| `strzala_trafienie` | 3 | 0,35 s | grot wbija się w cel |
| `rzut` | 2 | 0,2 s | rzut kamieniem lub kuflem |
| `wybuch_maly` | 2 | 0,9 s | mały wybuch |
| `granat_trujacy` | 2 | 1,1 s | trujący granat Szczura Truciciela |
| `magia_pocisk` | 2 | 0,8 s | wypuszczenie magicznego pocisku |
| `magia_trafienie` | 2 | 0,6 s | trafienie magią |
| `kula_ognia` | 2 | 0,7 s | wypuszczenie kuli ognia |
| `ogien_wybuch` | 2 | 1,0 s | trafienie ogniem |
| `piorun` | 3 | 1,3 s | piorun (strzał gracza) |
| `leczenie` | 2 | 1,8 s | leczenie |
| `blogoslawienstwo` | 1 | 2,3 s | wzmocnienie, tarcza |
| `klatwa` | 1 | 1,8 s | osłabienie |
| `ogluszenie` | 2 | 0,7 s | ogłuszenie |
| `monety` | 3 | 0,6 s | korony |
| `ui_klik` | 4 | 0,1 s | przycisk |
| `ui_najechanie` | 2 | 0,06 s | najechanie na przycisk |
| `ui_wybor` | 2 | 0,25 s | wybór bohatera lub przedmiotu |
| `ui_tab` | 3 | 0,2 s | zmiana zakładki |
| `ui_pergamin` | 1 | 0,75 s | misje, mapa |
| `ui_samouczek` | 1 | 0,2 s | wypowiedź Odetty |
| `ui_drzwi` | 1 | 1,4 s | wejście do Koszar |
| `ui_zbrojownia` | 1 | 0,8 s | wejście do Zbrojowni |
| `zaloz_metal` / `zaloz_skora` / `zaloz_tkanina` / `zaloz_szklo` | 2/2/2/1 | 0,3–0,7 s | zakładanie przedmiotu wg materiału |
| `ui_odmowa` | 1 | 0,2 s | niedostępna akcja |
| `kufel_lap`, `kufel_rozbity`, `drzwi` | 2/2/1 | 0,35–1,1 s | prolog w karczmie |

## Karczma i kościany poker — czego brakuje

Sala działa na obecnych sprite'ach bitewnych. Do pełnego efektu potrzeba (sprite'y w skali postaci z bitwy, przezroczyste PNG):

| Zasób | Klatki | Teraz zamiast tego |
|---|---|---|
| Mortimer Schneider przy stole: potrząsanie kubkiem, rzut, radość, złość | 4-6 każda | stoi w bitewnym idle |
| Siedzące pozy bohaterów (przede wszystkim Strata, Cierń, Modraszka) | 1-4 | postacie stoją za stołem |
| Picie z kufla, rozmowa z gestem, obrót głowy | 4 każda | oddech i dymki z wypowiedziami |
| Shaily opatrująca rannego | 4-6 | stoi obok, nad pacjentem unosi się poświata |
| Siedzący lub leżący ranny | 1-2 | chłop z kijem |
| Toast bohatera z kuflem | 6 | dwa kufle zderzają się nad postacią |
| Meble w stylu tła (lada, stoły) i blat stołu do kości | 1 | grafika proceduralna `tools/karczma_grafika.py` |

Rekwizyty na stole do kości (kufle, kubek, korony, sakiewka, świeca) są gotowe: modele 3D widziane prosto z góry, `tools/stol_z_gory_3d.py`.

Dźwięki `kosci_kubek`, `kosci_rzut`, `kosc_stuk`, `monety_przesun`, `kufel_przesun` i `toast` są syntetyczne (`tools/dzwieki.py`).
Warto je zastąpić nagraniami: kości w drewnianym kubku, kości na drewnie, sakiewka, stuknięcie kufli.

## Wsparcie Taktyczne — czego brakuje

| Zasób | Teraz zamiast tego |
|---|---|
| Nagrania Odetty: `W01_wybor`, `W02_uleczenie`, `W03_podmuch` (OGG do `assets/audio/glos/odetta/`, potem usuń `bez_nagrania` w `data/tutorial.json`) | sam tekst na panelu |
| Ikony trzech umiejętności (48×48) i kursory (32×32), `assets/ui/wsparcie/` | pixel art z kodu `tools/wsparcie_ikony.py` |
| Animacja fali powietrza (arkusz klatek) | fala, smugi i kurz rysowane kodem |
| Dźwięki `podmuch` (3) i `uleczenie` (2) | syntetyczne, `tools/dzwieki.py` |
| Klatki odpychania wrogów | klatka bólu, a bez niej pochylenie sylwetki |
| Sprite'y Zwierzoczłeka i Wodza Zwierzoludzi | kolorowe sylwetki zastępcze (bez zmian) |

## Dowódca i Mortimer — czego brakuje

| Zasób | Teraz zamiast tego |
|---|---|
| Nagrania Odetty: `D01_dowodca`, `D02_bez_dowodcy` (OGG do `assets/audio/glos/odetta/`, potem usuń `bez_nagrania` w `data/tutorial.json`) | sam tekst na panelu |
| Herb Smoczego Cechu jako osobny plik (PNG z przezroczystym tłem, min. 400 px) | tarcza wycięta z portretu Straty, `assets/ui/crest/smoczy_cech.png` |
| Dane osobowe Mortimera: wiek, oczy, włosy, waga, wzrost, znak gwiezdny, rodzeństwo, znaki szczególne | kreski na Karcie Postaci (tak jak u Odetty, Ignacego, Thomasa i Slavko) |
| Okrzyki Ivo, Mortimera i Ciernia przy Rozkazie (3 krótkie nagrania) | dźwięk `blogoslawienstwo` |
| Własny świst i trafienie flambergu | `miecz_ciezki_swist` i `trafienie_pancerz` z biblioteki |
| Ikony trzech Rozkazów (48×48) | proporzec z mieczem, tarczą i strzałą rysowany kodem (`Ikona`) |
| Ikony przedmiotów „Flamberge Porucznika” i „Półpancerz Porucznika” | ikona slotu |
