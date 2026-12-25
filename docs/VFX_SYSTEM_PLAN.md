# Carroburg Champions – plan systemu efektów wizualnych (VFX)

Wersja 1 (21.12.2026). Plan przed implementacją: analiza, architektura, specyfikacja animacji, kolejność prac.
Podstawa: kod z gałęzi `main` repozytorium Kyoshi84/Champions (commit 4365c63), dokument projektu
„Umiejętności bohaterów WFRP-lite” i próba w PixelWright wykonana 21.12.2026.

Zasada nadrzędna: **animacja należy do rodzaju efektu, nie do postaci ani umiejętności.** Nowa umiejętność, która
korzysta z istniejącego rodzaju efektu, to tylko wpis w danych.

---

## 1. Analiza obecnej architektury

### 1.1 Podział symulacja / widok

Gra ma czysty podział, który bardzo ułatwia VFX:

| Warstwa | Pliki | Co robi |
|---|---|---|
| Symulacja | `scripts/core/combat.gd`, `unit.gd`, `formation.gd`, `wfrp.gd` | Liczy walkę krokami, nie zna grafiki. Wynik każdego kroku to lista `sim.events`. |
| Widok walki | `scripts/scenes/battle.gd` | Co klatkę: `sim.step(delta * tempo)` → `_zdarzenia()` → `_synchronizuj()`. Tylko rysuje i gra dźwięki. |
| Postać | `scripts/view/actor.gd` | Sprite z `sprite.json`, punkt (0,0) = stopy, shader błysku i „tonięcia”, pasek HP i znaczniki statusów w `_draw()`. |
| Efekty | `scripts/view/fx.gd` | Klasy `Bolt`, `Ring`, `Ciecie`, `Smuga`, `Moneta`, `Krag`, `Liczby`, `Kaluza`, `Krew` i funkcje `Fx.tekst/bolt/ring/pocisk/ciecie/smuga/monety`. |

System VFX będzie kolejnym **odbiorcą zdarzeń**, jak dzisiejsze liczby obrażeń. Nie musi wchodzić do symulacji.

### 1.2 Zdarzenia, które już istnieją (`combat.gd`)

| Zdarzenie | Pola | Przydatność dla VFX |
|---|---|---|
| `atak` | `od`, `do`, `rodzaj` (wrecz/dystans/magia), `specjalny` (nazwa), `pocisk`, `dzwiek`, `promien` | początek ataku, puls aury właściciela, wybuch obszarowy (`promien > 0`) |
| `obrazenia` | `uid`, `ile`, `rodzaj` (też ogien/trucizna), `krytyk`, `seria` | trafienie, krytyk, trafienie w tarczę |
| `status` | `uid`, `status`, `czas` | nałożenie lub odświeżenie statusu |
| `leczenie` | `uid`, `ile`, `od` | leczenie |
| `ultimate` | `uid`, `nazwa`, `efekt` | baner Ultimate i efekt ogólny |
| `smierc` | `uid`, `team` | czyszczenie efektów postaci |
| `strzal` | `x`, `y`, `trafieni` | strzał gracza z nieba |
| `furia`, `skok`, `odrzut`, `spawn`, `zloto`, `koniec` | — | pomocnicze |

**Luki (wszystkie da się zamknąć bez przebudowy walki):**

1. **Brak zdarzeń „status wygasł” i „status odświeżony”.** `CUnit.dodaj_status()` scala ponowne nałożenie (bierze większą wartość i dłuższy czas), a `_tick_statusy()` po cichu usuwa wygasłe. Rozwiązanie: VFX porównuje co klatkę `CUnit.statusy` z tym, co pokazuje (opis w 7.1). Symulacja się nie zmienia.
2. **Zdarzenie `atak` niesie nazwę umiejętności, nie jej `id`.** Do nadpisań `fx` potrzebne jest id. Jedyna proponowana zmiana w `combat.gd`: dopisać `"umiejetnosc": id` do zdarzeń `atak` i `ultimate` (dwa pola, bez wpływu na wynik walki).
3. **Brak zdarzenia „trafienie w tarczę”.** Wynika z danych: `obrazenia` na celu, który ma status `tarcza`.
4. **Puls aury** nie potrzebuje nowego zdarzenia: `atak.od` + `CUnit.skills_of("aura")` + `Wfrp.zasieg_cp()` + `Formation.w_zasiegu()` dają dokładnie te same pola, które liczy mechanika.

### 1.3 Statusy w mechanice

| Status | W `combat.gd` | Kto nakłada dziś |
|---|---|---|
| `podpalenie` | tak, obrażenia co sekundę (omija pancerz) | Gerda von Zola (Podpalenie) |
| `trucizna` | tak, obrażenia co sekundę | Szczur truciciel |
| `spowolnienie` | tak, tempo ataku i ruchu | Modraszka, Ultimate „status_wszystkich” |
| `ogluszenie` | tak, z odpornością 1,5 s | co_n_atak, Ultimate |
| `oslabienie` | tak, mnożnik obrażeń | Szczur mag, Czempion Chaosu |
| `wzmocnienie` | tak, mnożnik obrażeń | Ultimate |
| `tarcza` | tak, redukcja obrażeń | Ultimate „tarcza_druzyny” |
| `krwawienie` | **nie** — tylko kolor liczby w `battle.gd` | planowane w liście WFRP (Torturowanie) |

Dziś statusy widać wyłącznie jako kwadraciki 8×8 nad paskiem HP (`Actor._draw()`), a truciznę jako kroplę.

### 1.4 Aury

- 14 aur w `data/heroes.json`. Zasięgi: `sasiednie` (9), `druzyna` (2), `przed_mna`, `rzad_tylny`, `kolumna`.
- Klucze efektów: `obrazenia`, `szybkosc`, `redukcja`, `redukcja_magii`, `zloto`, `regeneracja`.
- `Formation.przelicz_aury()` zapisuje każdemu bohaterowi `aury` i `aury_zrodla`; CP poszerza zasięg (`Wfrp.zasieg_cp`).
- Aury nie mają dziś żadnego obrazu.

### 1.5 Scena walki i warstwy rysowania

Kolejność węzłów w `BattleScene` (od spodu): `LevelBg` → `slady` (Fx.Krew) → `podloze` (kręgi pod bohaterami) →
`world` (**y_sort**, wszystkie `Actor`) → `liczby` → HUD (CanvasLayer). Samouczek używa CanvasLayer ≥ 40.
Dzisiejsze efekty dokładane są do sceny z `z_index` 140–150, czyli zawsze przed wszystkimi postaciami.

### 1.6 Skala i wydajność

- Ekran 1280×720, `gl_compatibility` także na Androidzie i w przeglądarce. **1 piksel grafiki = 1 piksel ekranu.**
- Wysokość postaci (`placeholder.h`): szczury 62–66, bohaterowie 104–124, Zwierzoczłek 124, bossowie 150–170. Pies Chaosu jest szeroki (96×59).
- Tempo ×1/×2/×3 mnoży krok symulacji (`tempo` w `battle.gd`).
- Większość klas `Fx` to osobny węzeł z własnym `_process`. `Liczby`, `Krew` i `Kaluza` już stosują wzorzec „jedna warstwa rysuje wiele rzeczy” — VFX go rozszerzy.
- Sprzątanie już istnieje: `_start()` usuwa wrogów poprzedniej planszy, `Actor.polegnij()`, `_wskrzes_widok()`, `main.go()` zwalnia całą scenę.

### 1.7 PixelWright – sprawdzone w praktyce (21.12.2026)

Projekt testowy **„Carroburg – VFX (próba)”**, sprite `fx_plomien` 48×64, 8 klatek:

| Funkcja | Wynik |
|---|---|
| Biblioteka 44 gotowych efektów (`draw_ops` → `effect`) | **działa**: płomień upieczony jednym wywołaniem, pętla bez szwu, 5 kolorów, czysty pixel art |
| Kolory efektów (`"green smoke"`, `"purple explosion"`, `ice`, `poison`, `arcane`…) | dostępne |
| Podział efektu na część za postacią i przed nią (`part: "back"/"front"`) | dostępny |
| Eksport `godot` (arkusz PNG + SpriteFrames `.tres`), `sheet`, `png-frames` | link działa, ale **serwer roboczy Claude nie może pobrać pliku** (host `api.pixelwright.app` zablokowany) |
| `render_preview` z `background: "none"`, `zoom: 1` | **działa**: przezroczysty PNG 1:1, indeksowany, gotowy do gry |
| Plan konta | Pro: wszystkie eksporty bez znaku wodnego |

Wniosek: grafikę robimy w PixelWright, a do repozytorium trafia jedną z dwóch dróg (rozdział 5.4).

---

## 2. Architektura systemu VFX

### 2.1 Składniki

```
data/vfx.json ──► VfxLib (static)  ── definicje 12 efektów, mapy status→efekt, aura→kolor, wstępne ładowanie SpriteFrames
                      │
heroes.json "fx" ─────┤  scalanie: domyślne ⊕ status/aura ⊕ "fx" umiejętności ⊕ parametry z wywołania
                      ▼
Combat.events ──► BattleScene._zdarzenia() ──► VfxManager (Node2D w BattleScene)
CUnit.statusy ──► BattleScene._synchronizuj() ─┘    ├─ VfxStatusy   – jeden wpis na (uid, status); porównanie co klatkę
                                                     ├─ VfxPula      – pule węzłów per rodzaj efektu, limity, priorytety
                                                     ├─ VfxWarstwy   – ziemia / za / przed / nad głową / ekran
                                                     ├─ VfxCzastki   – jeden węzeł rysujący drobiny kodem (na warstwę)
                                                     └─ VfxBaner     – Ultimate (CanvasLayer)
```

| Plik | Klasa | Odpowiedzialność |
|---|---|---|
| `scripts/vfx/vfx_lib.gd` | `VfxLib` | Wczytuje `data/vfx.json`, sprawdza poprawność, scala konfiguracje, trzyma wspólne `SpriteFrames` i shader. |
| `scripts/vfx/vfx_manager.gd` | `VfxManager` | Publiczne API, reakcje na zdarzenia, kotwice, warstwy, czyszczenie. |
| `scripts/vfx/vfx_efekt.gd` | `VfxEfekt` | Jeden działający efekt: `AnimatedSprite2D` z dzielonymi klatkami albo rysunek kodem; cykl start → pętla → koniec. |
| `scripts/vfx/vfx_statusy.gd` | `VfxStatusy` | Porównanie stanu statusów i decyzje: nowy / odśwież / wygaś. |
| `scripts/vfx/vfx_czastki.gd` | `VfxCzastki` | Lekkie drobiny (iskry, gwiazdki, płatki, krzyżyki) w tablicy, rysowane jednym `_draw()`. |
| `scripts/vfx/vfx_baner.gd` | `VfxBaner` | Przyciemnienie ekranu, przesuwany portret, nazwy. |
| `assets/vfx/_wspolne/barwa.gdshader` | — | Barwienie neutralnych (szarych) klatek. |

### 2.2 Publiczne API `VfxManager`

```gdscript
func odtworz(efekt: String, cel: Actor, nadpisz: Dictionary = {}) -> int    # jednorazowy przy postaci
func odtworz_w(efekt: String, pos: Vector2, nadpisz: Dictionary = {}) -> int # jednorazowy w punkcie / na polu
func status_start(uid: int, status: String, czas: float) -> void
func status_odswiez(uid: int, status: String, czas: float) -> void
func status_koniec(uid: int, status: String) -> void
func puls_aury(wlasciciel: CUnit) -> void
func ultimate(h: CUnit, nazwa: String, efekt: String) -> void
func wyczysc(uid: int, zostaw_na_ziemi: bool = false) -> void
func wyczysc_wszystko() -> void
func zdarzenia(lista: Array) -> void          # wywoływane z BattleScene._zdarzenia()
func synchronizuj(jednostki: Array) -> void   # wywoływane z BattleScene._synchronizuj()
var tempo: float = 1.0                         # z BattleScene
```

`VfxManager` **tylko czyta** `CUnit` i zdarzenia. Nie zapisuje niczego w symulacji i nie wpływa na losowanie.

### 2.3 Warstwy renderowania (rozdział 5 w specyfikacji) – odwzorowanie na Godot

| # | Warstwa | Węzeł w Godot | Uwagi |
|---|---|---|---|
| 1 | Plansza i otoczenie | `LevelBg`, `slady` | bez zmian |
| 2 | Kręgi aur, efekty przy ziemi | nowy `vfx_ziemia` (Node2D) między `podloze` a `world` | kręgi aur, poświata wzmocnienia, plamy po wybuchu |
| 3 | Za postacią | węzeł-dziecko `Actor` z `show_behind_parent = true` | rusza się z postacią, **szanuje y_sort** |
| 4 | Sprite postaci | `Actor` | bez zmian |
| 5 | Przed postacią | węzeł-dziecko `Actor` | płomienie przodu, przednia połowa tarczy |
| 6 | Nad głową | węzeł-dziecko `Actor` w punkcie `nad_glowa` | gwiazdki ogłuszenia |
| 7 | Paski życia i ikony statusów | **przeniesione** z `Actor._draw()` do dziecka `NakladkaHp`, dodanego jako ostatnie | inaczej efekty z warstw 5–6 zasłaniałyby pasek |
| 8 | Pełny ekran i baner | `CanvasLayer` 30 (nad HUD = 1, pod samouczkiem ≥ 40) | drgnięcie ekranu przez przesunięcie `BattleScene` (nie HUD) |

Dlaczego efekty postaci są jej dziećmi, a nie osobną warstwą z `z_index`: świat jest sortowany po Y. Płomienie
bohatera z tylnego rzędu muszą chować się za bohaterem z przodu. Dzieci `Actor` sortują się razem z nim, a efekty
z dzisiejszym `z_index 140` rysują się zawsze na wierzchu.

Efekty, które istnieją „w miejscu”, a nie przy postaci (wybuch, deszcz strzał, kręgi na polach), idą do węzła
`vfx_swiat` wewnątrz `world`, z `position.y` ustawionym na ziemię. Wtedy też sortują się poprawnie z postaciami.

### 2.4 Kotwice

Liczone z danych postaci (`placeholder.w`, `placeholder.h`), więc działają dla szczura, krasnoluda i bossa:

| Kotwica | Punkt (względem stóp) |
|---|---|
| `stopy` | (0, 0) |
| `srodek` | (0, −h × 0,5) |
| `piers` | (0, −h × 0,65) |
| `glowa` | (0, −h × 0,9) |
| `nad_glowa` | (0, −h − 26), nad paskiem HP |
| `przod` | (±w × 0,5, −h × 0,5), strona zależna od zwrotu postaci |
| `pole` | środek pola formacji (`Formation.pozycja(slot)`), na ziemi |
| `punkt` | podany w wywołaniu (np. środek wybuchu) |

**Automatyczna skala:** `skala_postaci = clamp(h / 115, 0,55, 1,5)`. Mnoży skalę efektów przypiętych do postaci,
chyba że efekt ma `"skaluj_z_postacia": false` (np. gwiazdki, które mają być zawsze czytelne). Grafika zawsze
skalowana o całe wielokrotności albo z filtrem `NEAREST`; skale ułamkowe są dopuszczalne tylko dla efektów,
które i tak nie mają ostrych krawędzi (dym, poświata).

### 2.5 Barwienie bez nowych arkuszy

- Klatki efektów zapisujemy w **neutralnej szarości** (5 stopni jasności).
- Jeden wspólny `ShaderMaterial` robi mapę gradientu: jasność piksela → trzy punkty koloru wyliczone z barwy bazowej (ciemny = barwa × 0,35, środek = barwa, jasny = barwa → biel 60%).
- Barwa bazowa przychodzi przez `modulate` węzła (w shaderze `COLOR`). **Ważne:** tryb Compatibility nie obsługuje `instance uniform` dla CanvasItem; dzięki `modulate` wszystkie efekty jednego rodzaju dzielą jeden materiał i się batchują.
- `przezroczystosc` = `modulate.a`.
- Wybrane efekty mogą mieć `"naturalny": true` (oryginalne kolory, bez shadera), jeśli neutralna wersja wyglądałaby gorzej.

### 2.6 Pule, limity, priorytety

- Pula węzłów dla każdego rodzaju efektu; po zakończeniu węzeł wraca do puli (`visible = false`, `set_process(false)`).
- `SpriteFrames` i tekstury ładowane raz na starcie walki (`VfxLib.wczytaj()` w `BattleScene._ready()`), dzielone przez wszystkie instancje.
- Limity w `data/vfx.json` → `ustawienia` (opis w 4.1). Po osiągnięciu limitu nowy efekt o niższym priorytecie się nie pojawia, a o wyższym zabiera węzeł najstarszemu z najniższym priorytetem.
- Priorytety: Ultimate 100 > krytyk 80 > wybuch 70 > leczenie 60 > status na bossie 55 > status 50 > deszcz strzał 45 > puls aury 30 > drobiny 10.

---

## 3. Centralna definicja 12 efektów

| ID | Klucz | Rodzaj | Domyślny kolor | Warstwy | Kotwica | Pętla | Czas | Grafika | Uruchamia |
|---|---|---|---|---|---|---|---|---|---|
| 01 | `podpalenie` | trwały | #ff8a2a | za + przed | stopy | tak | do końca statusu | PixelWright (płomienie, iskry) + drobiny kodem | status `podpalenie` |
| 02 | `zatrucie` | trwały | #7ae04a | za + przed | piers | tak | do końca statusu | hybryda: opary (PW) + bąble i krople kodem | status `trucizna` |
| 03 | `spowolnienie` | trwały | #6aa8ff | ziemia + przed | stopy | tak | do końca statusu | hybryda: drobiny lodu (PW) + poświata kodem; animacja postaci ×0,7 | status `spowolnienie` |
| 04 | `ogluszenie` | trwały | #ffe066 | nad głową | nad_glowa | tak | do końca statusu | kod: 3–4 gwiazdki na elipsie | status `ogluszenie` |
| 05 | `tarcza` | trwały | #a8d8ff | za + przed | srodek | tak | do końca statusu | hybryda: bańka z sześciokątami kodem, rozpad PW | status `tarcza` |
| 06 | `krag_statusu` | trwały | zależny od statusu | ziemia | stopy | tak | do końca statusu | kod: pulsujący krąg + wznoszące się drobiny | `wzmocnienie` (czerwony), `oslabienie` (fiolet) |
| 07 | `wybuch` | jednorazowy | #ff8a2a | świat | punkt | nie | 0,8 s | hybryda: eksplozja + odłamki + dym (PW), pierścień kodem | `atak` z `promien > 0`, Ultimate |
| 08 | `leczenie` | jednorazowy | #6cff8a | za + przed | stopy | nie | 0,7 s | hybryda: promień (PW) + krzyżyki kodem | `leczenie` |
| 09 | `deszcz_strzal` | jednorazowy | naturalny | świat | punkt / pole | nie | 0,9 s | hybryda: strzała spada (kod, tekstura `arrow.png`), uderzenie (PW) | Ultimate `salwa_wszystkich` |
| 10 | `krytyk` | jednorazowy | #ffffff | przed + ekran | srodek | nie | 0,25 s | kod: rozbłysk, 6–10 iskier, drgnięcie 2–3 px | `obrazenia` z `krytyk: true` |
| 11 | `ultimate` | jednorazowy | kolor bohatera | ekran (CanvasLayer 30) | — | nie | 1,1 s | kod / UI: przyciemnienie 0,3 s, portret, nazwy | `ultimate` |
| 12 | `puls_aury` | jednorazowy | zależny od aury | ziemia | pole | nie | 0,6 s | kod: impuls pod właścicielem + okręgi na polach | `atak` właściciela aury |

### 3.1 Mapy w danych

**Status → efekt**

| Status | Efekt | Kolor |
|---|---|---|
| `podpalenie` | `podpalenie` | #ff8a2a |
| `trucizna` | `zatrucie` | #7ae04a |
| `krwawienie` (gdy wejdzie do mechaniki) | `zatrucie` z wariantem `krople` | #c0141c |
| `spowolnienie` | `spowolnienie` | #6aa8ff |
| `ogluszenie` | `ogluszenie` | #ffe066 |
| `tarcza` | `tarcza` | #a8d8ff |
| `wzmocnienie` | `krag_statusu` | #ff4a3a |
| `oslabienie` | `krag_statusu` | #9a4ad8 |

**Klucz efektu aury → kolor pulsu**

| Klucz | Znaczenie | Kolor |
|---|---|---|
| `obrazenia` | siła ataku | czerwony #ff4a3a |
| `szybkosc` | tempo | pomarańczowy #ffa030 |
| `redukcja` | ochrona | niebieski #4a90ff |
| `redukcja_magii` | odporność | biały #f0f0ff |
| `regeneracja` | leczenie | zielony #5ae07a |
| błogosławieństwo (np. Zygfryd, gdy aura ma `"fx": {"kolor": "zloty"}`) | — | złoty #ffd34a |
| osłabienie przeciwnika (przyszłe aury na wrogów) | — | fioletowy #9a4ad8 |
| `zloto` | aura Koszar | **brak pulsu w walce** |

Aura z kilkoma kluczami (np. Zew watahy: obrażenia + szybkość) bierze kolor pierwszego klucza albo swoje `fx.kolor`.

### 3.2 Zasady współistnienia statusów

- Jeden efekt na parę (postać, status). Ponowne nałożenie odświeża czas i robi krótki „błysk odświeżenia” (skala 1,15 przez 0,12 s), bez nowej instancji.
- Gniazda: **ziemia** (krąg wzmocnienia/osłabienia, poświata spowolnienia), **ciało** (płomienie, opary, tarcza), **nad głową** (gwiazdki). Na jednym gnieździe naraz najwyżej 2 efekty pętlowe, każdy z `intensywnosc` × 0,7. Trzeci czeka (ikona statusu zostaje).
- Kolejność rysowania w gnieździe ciała: tarcza (za) → opary → płomienie → tarcza (przód).
- Efekty statusów nie mogą zasłaniać sylwetki: przezroczystość domyślna ≤ 0,85, a wysokość płomieni ≤ 60% wysokości postaci.

---

## 4. Schemat konfiguracji JSON

### 4.1 `data/vfx.json` (nowy plik)

```json
{
  "_opis": "Efekty wizualne. Animacja należy do rodzaju efektu. Umiejętność nadpisuje parametry polem \"fx\". Kolory hex albo nazwa z \"palety\".",
  "ustawienia": {
    "limit_efektow": 120,
    "limit_czastek": 300,
    "limit_na_postac": 4,
    "limit_pulsow_na_sekunde": 6,
    "puls_aury_odstep_s": 1.5,
    "drganie_px": 3
  },
  "paleta": {
    "ogien": "#ff8a2a", "trucizna": "#7ae04a", "lod": "#6aa8ff", "klatwa": "#9a4ad8",
    "boski": "#ffd34a", "krew": "#c0141c", "ochrona": "#4a90ff", "odpornosc": "#f0f0ff"
  },
  "efekty": {
    "wybuch": {
      "id": 7, "rodzaj": "jednorazowy", "grafika": "res://assets/vfx/wybuch",
      "warstwy": ["swiat"], "kotwica": "punkt", "przesuniecie": [0, 0],
      "kolor": "ogien", "skala": 1.0, "przezroczystosc": 1.0, "predkosc": 1.0, "intensywnosc": 1.0,
      "czas": 0.8, "petla": false, "priorytet": 70,
      "start": "natychmiast", "koniec": "animacja",
      "skaluj_z_postacia": false, "promien_bazowy": 48,
      "czesci": ["eksplozja", "odlamki", "dym", "pierscien"]
    },
    "podpalenie": {
      "id": 1, "rodzaj": "trwaly", "grafika": "res://assets/vfx/plomienie",
      "warstwy": ["za", "przed"], "kotwica": "stopy", "kolor": "ogien",
      "petla": true, "koniec": "status", "priorytet": 50, "gniazdo": "cialo",
      "czastki": {"rodzaj": "iskry", "na_sekunde": 6}
    }
  },
  "statusy": {
    "podpalenie": {"efekt": "podpalenie"},
    "trucizna": {"efekt": "zatrucie"},
    "wzmocnienie": {"efekt": "krag_statusu", "kolor": "#ff4a3a"},
    "oslabienie": {"efekt": "krag_statusu", "kolor": "klatwa"}
  },
  "aury": {
    "obrazenia": "#ff4a3a", "szybkosc": "#ffa030", "redukcja": "ochrona",
    "redukcja_magii": "odpornosc", "regeneracja": "#5ae07a", "zloto": null
  },
  "ultimate": {
    "obrazenia_wszystkich": {"efekt": "wybuch", "na_kazdym_celu": true},
    "salwa_wszystkich": {"efekt": "deszcz_strzal", "na_kazdym_celu": true},
    "leczenie_druzyny": {"efekt": "leczenie", "na_kazdym_celu": true},
    "ogluszenie_wszystkich": {"efekt": "krytyk", "ekran": true},
    "tarcza_druzyny": {},
    "status_wszystkich": {}
  }
}
```

### 4.2 Parametry efektu (każdy można nadpisać)

| Parametr | Typ | Znaczenie | Domyślnie |
|---|---|---|---|
| `efekt` | tekst | klucz z `efekty` | — (wymagany w `fx`) |
| `kolor` | hex albo nazwa z `paleta` albo `"naturalny"` | barwa bazowa | z definicji |
| `skala` | liczba | mnożnik rozmiaru (dodatkowo skala postaci, promień) | 1,0 |
| `przezroczystosc` | 0–1 | `modulate.a` | 1,0 (statusy 0,85) |
| `predkosc` | liczba | mnożnik szybkości klatek | 1,0 |
| `intensywnosc` | 0–2 | liczba drobin, jasność poświaty, liczba części (np. przy 0,5 wybuch bez odłamków) | 1,0 |
| `czas` | sekundy | czas efektu jednorazowego; dla trwałych ignorowany (decyduje status) | z definicji |
| `petla` | bool | zapętlenie | z definicji |
| `kotwica` | tekst | punkt z tabeli 2.4 | z definicji |
| `przesuniecie` | [x, y] | piksele względem kotwicy (x odwracany, gdy postać patrzy w lewo) | [0, 0] |
| `warstwa` / `warstwy` | tekst / lista | `ziemia`, `za`, `przed`, `nad_glowa`, `swiat`, `ekran` | z definicji |
| `start` | `natychmiast` / `trafienie` / liczba s | kiedy wystartować; `trafienie` = w klatce trafienia animacji ataku (koniec doskoku, dolot pocisku) | `natychmiast` |
| `koniec` | `animacja` / `czas` / `status` | kiedy zakończyć | z definicji |
| `opoznienie` | sekundy | dodatkowe opóźnienie startu | 0 |
| `priorytet` | 0–100 | przy limitach | z definicji |
| `skaluj_z_postacia` | bool | patrz 2.4 | z definicji |

Kolejność scalania: **definicja efektu → wpis statusu/aury/Ultimate → `fx` umiejętności → parametry z wywołania.**

### 4.3 Pole `fx` w umiejętności (`heroes.json`, `enemies.json`)

```json
{ "id": "kula_ognia", "typ": "co_n_atak", "n": 3, "mnoznik": 1.7, "promien": 115,
  "fx": { "efekt": "wybuch", "kolor": "ogien", "skala": 1.1 } }

{ "id": "jad", "typ": "status_przy_trafieniu", "status": "trucizna",
  "fx": { "efekt": "wybuch", "kolor": "trucizna", "skala": 0.6, "intensywnosc": 0.5 } }

{ "id": "plaszcz_ulryka", "typ": "aura", "zasieg": "sasiednie", "efekty": {"redukcja_magii": 0.25},
  "fx": { "kolor": "boski" } }

{ "id": "sciana_ognia", "typ": "ultimate", "efekt": "obrazenia_wszystkich",
  "fx": [ { "efekt": "wybuch", "kolor": "ogien", "skala": 1.4 },
          { "efekt": "krytyk", "warstwa": "ekran", "intensywnosc": 0.6 } ] }
```

- `fx` może być obiektem, listą obiektów (kilka efektów naraz) albo `false` (umiejętność bez efektu).
- Dla `status_przy_trafieniu` pole `fx` dotyczy **momentu trafienia**; efekt trwały statusu zawsze bierze się z mapy `statusy`, żeby podpalenie wyglądało jednakowo, niezależnie od źródła.
- Dla aur pole `fx` zmienia tylko puls (kolor, skalę, wyłączenie).
- Gdy umiejętność nie ma `fx`, efekt dobierany jest automatycznie z jej typu i pól (`promien > 0` → `wybuch`, `status` → efekt statusu, Ultimate → mapa `ultimate`). To ta sama reguła, którą wcześniej dopasowaliśmy do ok. 95% listy 134 umiejętności WFRP.

### 4.4 Walidacja

`VfxLib.sprawdz()` uruchamiane w teście (nie w grze): każdy `efekt` istnieje, kolory się parsują, wartości są w zakresach,
każdy folder `grafika` ma `sprite.json` i klatki, każdy status z mechaniki ma wpis w `statusy`.

---

## 5. Specyfikacja animacji do przygotowania w PixelWright

### 5.1 Lista animacji (dostosowana do skali gry)

Rozmiary podane w pikselach gry przy postaci ~115 px. FPS i liczby klatek skorygowane do tempa walki: cios pada co
2–8 s, więc efekty jednorazowe są krótkie (≤ 0,8 s), żeby nie nakładały się z kolejnym cyklem.

| # | Animacja | Płótno | Klatki | FPS | Pętla | Źródło w PixelWright | Uwagi |
|---|---|---|---|---|---|---|---|
| A1 | Płomienie | 32×48 | 8 | 12 | tak | `effect: "flame"`, `loop: true`, `size` ok. 0,45, `part: back` i `front` na osobnych warstwach | dwie warstwy = dwa pliki (za/przed) |
| A2 | Iskry ognia | 32×48 | 6 | 12 | tak | `effect: "embers"` przycięty do płótna | jako alternatywa dla iskier kodem |
| A3 | Toksyczne opary | 48×40 | 8 | 10 | tak | `effect: "smoke"` (`"toxic smoke"`), `loop: true` | niski, szeroki, wokół tułowia |
| A4 | Bąble i krople | 24×32 | 6 | 10 | tak | ręcznie / `run_script` (biblioteczne „bubbles” wypełnia całe płótno) | 3–4 bąble na różnych fazach |
| A5 | Drobiny lodu | 40×24 | 6 | 8 | tak | `effect: "snow"` albo `"ice crystals"` przycięte do pasa przy ziemi | przy stopach |
| A6 | Rozpad magicznej tarczy | 96×128 | 8 | 16 | nie | `effect: "shield"` od momentu rozpadu (`start`), `part: back/front` | sama bańka w pętli jest rysowana kodem |
| A7 | Eksplozja | 96×96 | 12 | 16 | nie | `effect: "explosion"`, `settings: {"fire": 1, "earth": 0.6, "chunks": 0}` | bez odłamków i dymu – osobno |
| A8 | Odłamki eksplozji | 96×96 | 8 | 16 | nie | `effect: "explosion"`, `settings: {"fire": 0, "earth": 1.6, "chunks": 26}`, tylko warstwa odłamków | przy `intensywnosc < 0,6` pomijane |
| A9 | Dym po eksplozji | 96×96 | 10 | 10 | nie | `effect: "smoke"` albo dym z „explosion” od 0,4 s (`start: 400`) | zanika powoli |
| A10 | Promień leczenia | 48×128 | 8 | 12 | nie | `effect: "heal"` / `"holy light"` przy mniejszej skali | krzyżyki dorysowuje kod |
| A11 | Uderzenie strzały | 32×32 | 6 | 16 | nie | `effect: "hit"` (iskry i pył) | do deszczu strzał i trafień dystansowych |
| A12 | Drobiny magicznej energii | 48×48 | 8 | 12 | tak | `effect: "power up"` / `"sparkle"`, pętla | pod Ultimate, wzmocnienia, aury boskie |

### 5.2 Wymagania graficzne – jak spełnić

| Wymaganie | Sposób |
|---|---|
| 16-bit arcade, mroczny Warhammer | ograniczona paleta, kontrastowy rdzeń, ciemniejsze dymy (nie szare-niebieskie z biblioteki, tylko przemapowane na ciepłą czerń) |
| Ograniczona paleta, brak wygładzania | efekty biblioteczne są już w całych pikselach; w grze `TEXTURE_FILTER_NEAREST` |
| Przezroczyste tło | `render_preview background: "none"` (sprawdzone) |
| Brak elementów postaci | efekty na pustym płótnie, warstwa „FX” |
| Stały punkt zaczepienia | `at` = ten sam punkt we wszystkich klatkach; zapisany w `sprite.json` jako `pivot` |
| Neutralne kolory do barwienia | po upieczeniu `remap` rampy efektu na 5-stopniową rampę `neutral` (szarości), zachowując jasność |
| Eksport zgodny z silnikiem | klatki PNG `00.png…` + `sprite.json` jak u postaci (patrz 6) albo arkusz z eksportu `godot` |

### 5.3 Kolejność rysowania w PixelWright

1. Projekt **„Carroburg – VFX”** (istniejący „Carroburg – VFX (próba)” można usunąć albo przemianować).
2. Rampa `neutral` w palecie: 5 szarości, od prawie czarnej do prawie białej.
3. Każda animacja = osobny sprite (`fx_plomienie`, `fx_eksplozja`…), warstwy `FX_tyl` i `FX_przod`, gdy efekt ma obie części.
4. Upieczenie z biblioteki → przegląd taśmy klatek → `remap` na `neutral` → `project_audit`.
5. Podgląd na tle `#1a1c2c` i w skali gry (`zoom: 1` i `2`).

### 5.4 Przeniesienie do repozytorium

- **Droga A (bez Ciebie):** Claude pobiera każdą klatkę przez `render_preview` (`background: "none"`, `zoom: 1`) i składa folder skryptem `tools/vfx_import.py`. Wolniejsza (jedno wywołanie na klatkę, ok. 100 klatek), ale w pełni automatyczna — tak powstały animacje Championa i Psa Chaosu.
- **Droga B (szybsza):** Claude daje Ci link do eksportu `godot` (ważny 60 min), Ty pobierasz zip i wrzucasz go do rozmowy, a skrypt rozpakowuje go do `assets/vfx/`.
- Alternatywnie: dopisanie `api.pixelwright.app` do dozwolonych domen w ustawieniach Claude (Settings → Capabilities) pozwoli pobierać eksporty bezpośrednio.

---

## 6. Struktura katalogów i nazewnictwo

```
assets/
  fx/                      # bez zmian: pociski (arrow, fireball, magic_bolt, bomb, stone)
  vfx/
    _wspolne/barwa.gdshader
    plomienie/   sprite.json  tyl/00.png…07.png  przod/00.png…07.png
    iskry/       sprite.json  00.png…05.png
    opary/       …
    bable/       …
    lod/         …
    tarcza_rozpad/  sprite.json  tyl/…  przod/…
    eksplozja/   odlamki/   dym/
    promien/     uderzenie/  energia/
data/vfx.json
scripts/vfx/vfx_lib.gd, vfx_manager.gd, vfx_efekt.gd, vfx_statusy.gd, vfx_czastki.gd, vfx_baner.gd
scripts/scenes/vfx_lab.gd
tools/vfx_import.py         # klatki/zip → folder, kontrola szarości, rozmiaru, pivotu; generuje sprite.json
tests/test_vfx.gd
docs/VFX_SYSTEM_PLAN.md     # ten dokument
```

**Nazewnictwo:** foldery i pliki małymi literami, bez polskich znaków (jak w `SPECYFIKACJA_GRAFIKI_POZIOMOW.md`);
klatki `NN.png` od `00`; projekty PixelWright `fx_<nazwa>`; klucze efektów w danych po polsku, bez znaków diakrytycznych.

**`sprite.json` efektu** (ten sam styl co u postaci):

```json
{ "canvas": [96, 96], "pivot": [48, 90], "fps": 16, "petla": false,
  "czesci": ["tyl", "przod"], "neutralny": true,
  "_opis": "Źródło: PixelWright fx_eksplozja, effect explosion fire 1 earth 0.6 chunks 0" }
```

---

## 7. Integracja ze statusami, aurami i umiejętnościami

### 7.1 Statusy – porównanie stanu co klatkę

W `BattleScene._synchronizuj()` (już woła się co klatkę dla każdej jednostki) dochodzi `vfx.synchronizuj(jednostki)`:

```
dla każdej żywej jednostki u:
    teraz = {typ: czas} z u.statusy
    dla typ w teraz:
        brak w pokazanych           → status_start(u.uid, typ, czas)
        czas > pokazany_czas + 0,05 → status_odswiez(...)          # ponowne nałożenie wydłużyło status
    dla typ w pokazanych, którego nie ma w teraz → status_koniec(u.uid, typ)   # np. rozpad tarczy
    zapamiętaj teraz
```

Zdarzenie `status` z symulacji służy tylko do natychmiastowego „błysku nałożenia” (bez czekania na klatkę synchronizacji).
Ikony statusów nad paskiem HP zostają (czytelność), ale przechodzą do `NakladkaHp`.

### 7.2 Aury – puls przy ataku

```
przy zdarzeniu atak, gdy od = bohater z aurami:
    jeśli od ostatniego pulsu tego bohatera minęło < puls_aury_odstep_s → pomiń   # przy tempie ×3 bez migotania
    dla każdej aury s z skills_of("aura"):
        zasieg = Wfrp.zasieg_cp(s.zasieg, cechy)          # dokładnie jak w Formation.przelicz_aury
        pola = [h.slot dla h w żywych bohaterach, jeśli Formation.w_zasiegu(od.slot, h.slot, zasieg)]
        kolor = s.fx.kolor ?? mapa aury[pierwszy klucz s.efekty]
        impuls pod właścicielem + okrąg na każdym polu z listy (+ mały błysk na postaci, jeśli pole zajęte)
```

Zasięg i pola wynikają wyłącznie z mechaniki. Pusta lista pól (np. „przed_mna” bez nikogo z przodu) daje tylko impuls pod właścicielem.

### 7.3 Umiejętności i Ultimate

| Mechanika | Efekt |
|---|---|
| `co_n_atak` z `promien > 0` | `wybuch` w miejscu celu, `skala = promien / promien_bazowy` (promień już uwzględnia CP) |
| `co_n_atak` z ogłuszeniem / odrzutem | statusy same z 7.1 + `krytyk` przy intensywności 0,5 |
| `status_przy_trafieniu` | efekt trwały z mapy statusów; opcjonalnie `fx` w chwili trafienia |
| `leczenie` (zdarzenie) | `leczenie` na celu |
| `ultimate` | `VfxBaner` (zawsze), potem efekt z mapy `ultimate` (na każdym celu, jeśli `na_kazdym_celu`) |
| `strzal` gracza | zostaje `Fx.bolt` + `krytyk` przy `trafieni > 0` |
| Zwykły atak wręcz | zostaje dzisiejszy doskok, `Fx.smuga` i `Fx.ciecie` |
| 134 umiejętności WFRP | wpis `fx` tylko tam, gdzie automatyczny dobór się nie sprawdzi (ok. 6 umiejętności) |

### 7.4 Co zastępujemy, a co zostaje

- Zastępujemy: `Fx.ring` przy umiejętności specjalnej → `wybuch`; napis i pierścień Ultimate → baner; kwadraciki statusów → ikony w `NakladkaHp` + efekty trwałe.
- Zostaje bez zmian: liczby obrażeń, krew, kałuża, cięcie, smuga, monety, krąg pod bohaterem, pociski.

### 7.5 Czyszczenie

| Moment | Działanie |
|---|---|
| `smierc` wroga | `wyczysc(uid)`, efekty pętlowe kończą się krótkim zanikiem 0,2 s |
| `smierc` bohatera | `wyczysc(uid)`; plama krwi i kałuża zostają (to nie VFX) |
| Nowa plansza (`_start`) | `wyczysc()` dla wszystkich wrogów poprzedniej planszy |
| „Spróbuj ponownie” (`_wskrzes_widok`) | `wyczysc_wszystko()` |
| Koniec walki, wyjście (`main.go`) | `VfxManager` jest dzieckiem sceny, więc znika razem z nią; pule i tak zwalniane w `_exit_tree` |

### 7.6 Tempo walki

- Efekty trwałe grają w czasie rzeczywistym (płomień nie może migotać 3× szybciej).
- Efekty jednorazowe przyspieszają z tempem: `predkosc × min(tempo, 2)`.
- Animacje **nigdy nie blokują symulacji**. Jedyny wyjątek do rozważenia: baner Ultimate może wstrzymać krok symulacji na 0,3 s (świadomy efekt prezentacji, opcja w `vfx.json`, domyślnie wyłączona).

### 7.7 Ustawienia gracza (menu, zapis w `Save` jak „Liczby obrażeń”)

- **Efekty:** pełne / ograniczone (intensywność ×0,5, bez drobin, bez dymu) / minimalne (tylko statusy i Ultimate).
- **Drgania ekranu:** wł. / wył.
- **Błyski:** pełne / złagodzone (rozbłysk krytyka i przyciemnienie Ultimate ×0,4).

---

## 8. VFX Lab – ekran testowy

Dostępny z menu tylko w wersji deweloperskiej (`OS.is_debug_build()`), wejście `main.go("vfx_lab")`.

```
┌───────────────┬──────────────────────────────────────────────┬─────────────────┐
│ Postać        │   [Formacja 2×5 z bohaterami]   [3 cele:     │ JSON efektu     │
│ Efekt         │                                  szczur,      │ (podgląd na     │
│ Kolor ■       │   pola w zasięgu aury podświetlone  bohater,  │  żywo)          │
│ Skala ───●──  │                                  Czempion]    │                 │
│ Prędkość      │                                              │ [Kopiuj JSON]   │
│ Intensywność  │                                              │ [Zapisz preset] │
│ Kotwica ▾     │                                              │                 │
│ Przesunięcie  │                                              │ FPS: 60         │
│ Warstwa ▾     │                                              │ efekty: 12/120  │
│ Pętla ☐       │                                              │ cząstki: 84/300 │
│ [Odtwórz] [Nałóż status] [Odśwież] [Wygaś] [Puls aury] [Stres ×50] Tempo ×1 ×2 ×3 │
└───────────────┴──────────────────────────────────────────────┴─────────────────┘
```

Funkcje (zgodnie ze specyfikacją):

- wybór dowolnego bohatera lub wroga z `heroes.json` / `enemies.json` (prawdziwy `Actor`, więc prawdziwe rozmiary i kotwice);
- wybór efektu z biblioteki, Color Picker, skala, prędkość, intensywność, kotwica, przesunięcie, warstwa, pętla;
- kilka efektów naraz (każde „Odtwórz” dokłada kolejny; „Wyczyść” usuwa);
- symulacja statusu: nałóż (z czasem), odśwież, wygaś teraz;
- aury: wybór pola źródła i zasięgu z listy `Formation`, podświetlenie pól, puls;
- postaci różnych rozmiarów obok siebie (szczur 62 px, bohater 118 px, boss 170 px);
- licznik FPS, efektów i cząstek; test obciążenia ×50;
- „Kopiuj JSON” (`DisplayServer.clipboard_set`) daje gotowy obiekt `fx` do wklejenia w umiejętność; „Zapisz preset” do `user://vfx_presety.json`.

Lab korzysta z tego samego `VfxManager`, więc to, co widać w Labie, jest dokładnie tym, co zobaczy gracz.

---

## 9. Plan implementacji

| Etap | Zakres | Wymaga grafiki | Efekt dla gracza | Wielkość |
|---|---|---|---|---|
| **E0. Fundament danych** | `data/vfx.json`, `VfxLib` (wczytywanie, scalanie, walidacja), `"umiejetnosc"` w zdarzeniach `atak` i `ultimate`, testy | nie | brak | S |
| **E1. Rdzeń i efekty kodem** | `VfxManager`, warstwy, `NakladkaHp`, kotwice, pule, shader barwy, ustawienia w menu; efekty kodem: **krytyk, ogłuszenie, krąg statusu, puls aury, bańka tarczy** | nie | od razu widać aury, krytyki, wzmocnienia i ogłuszenia | M |
| **E2. VFX Lab** | ekran testowy z rozdziału 8 | nie | narzędzie do dalszych etapów | M |
| **E3. Grafika, partia 1 (ogień)** | PixelWright: płomienie, iskry, eksplozja, odłamki, dym; `tools/vfx_import.py`; efekty **podpalenie** i **wybuch** | tak | Gerda von Zola i wszystkie ciosy obszarowe | M |
| **E4. Grafika, partia 2** | opary, bąble, lód, rozpad tarczy, promień leczenia, uderzenie strzały, energia; efekty **zatrucie, spowolnienie, tarcza (rozpad), leczenie, deszcz strzał** | tak | komplet 12 efektów | L |
| **E5. Ultimate i dopracowanie** | `VfxBaner`, mapa `ultimate`, przegląd wydajności na Androidzie i w przeglądarce, strojenie limitów | nie | wejście Ultimate | S |
| **E6. Dane umiejętności** | `fx` dla obecnych bohaterów i wrogów tam, gdzie domyślny dobór nie wystarcza; reguła doboru dla 134 umiejętności WFRP, gdy trafią do gry | nie | spójne efekty wszystkich umiejętności | S |

Każdy etap kończy się zielonymi testami, zrzutami ekranu z walki i wgraniem na `main` (po Twojej akceptacji).
E1 i E2 nie czekają na grafikę, więc partie w PixelWright można robić równolegle.

---

## 10. Kryteria akceptacji i scenariusze testowe

### 10.1 Kryteria akceptacji

1. Dodanie umiejętności z istniejącym rodzajem efektu wymaga **tylko** wpisu w danych (sprawdzone przez dopisanie w teście umiejętności z `fx` i brak zmian w kodzie).
2. Zmiana koloru lub skali nie wymaga nowego arkusza ani kodu (ten sam wybuch: ogień, trucizna, klątwa, lód, boski, krew).
3. Wynik walki jest identyczny z VFX i bez VFX przy tym samym ziarnie losowania.
4. Ponowne nałożenie statusu nie tworzy drugiej instancji; wygaśnięcie usuwa efekt (tarcza – z animacją rozpadu).
5. Na jednej postaci czytelnie widać trzy statusy naraz (np. podpalenie, zatrucie, ogłuszenie), a sylwetka i pasek HP pozostają widoczne.
6. Efekty postaci w tylnym rzędzie chowają się za postaciami z przodu (y-sort).
7. Kotwice wyglądają dobrze na szczurze (62 px), bohaterze (~118 px) i Czempionie Chaosu (170 px).
8. Puls aury podświetla dokładnie pola, które daje `Formation.w_zasiegu()` z uwzględnieniem CP; nie pojawia się dla aur złota.
9. Po śmierci, zmianie planszy, „Spróbuj ponownie” i wyjściu z walki nie zostaje żaden efekt ani węzeł (licznik w Labie = 0).
10. Stałe 60 FPS w przeglądarce i na średnim Androidzie przy tempie ×3, 10 bohaterach, 15 wrogach i wszystkich statusach; limity 120 efektów / 300 cząstek nie są przekraczane.
11. Ustawienia „ograniczone/minimalne”, „drgania: wył.” i „błyski: złagodzone” działają i zapisują się.
12. VFX Lab pozwala odtworzyć każdy z 12 efektów i skopiować działający JSON.

### 10.2 Testy automatyczne (GUT, `tests/test_vfx.gd`)

| Test | Co sprawdza |
|---|---|
| `test_vfx_json_poprawny` | walidacja `data/vfx.json`, istnienie grafik, wpis dla każdego statusu z mechaniki |
| `test_fx_umiejetnosci_poprawne` | każde pole `fx` w `heroes.json` i `enemies.json` wskazuje istniejący efekt i poprawne parametry |
| `test_scalanie_parametrow` | definicja ⊕ status ⊕ `fx` ⊕ wywołanie; nazwy kolorów z `paleta` |
| `test_status_jedna_instancja` | nałóż → 1 efekt; nałóż ponownie → nadal 1, czas odświeżony |
| `test_status_wygasa` | po upływie czasu efekt znika, rozpad tarczy odtworzony raz |
| `test_kilka_statusow` | 3 statusy → 3 efekty w różnych gniazdach, limit na postać przestrzegany |
| `test_puls_aury_pola` | dla każdego zasięgu i CP 30/35/50 pola pulsu = pola z `Formation.w_zasiegu` |
| `test_puls_aury_odstep` | przy tempie ×3 nie częściej niż co `puls_aury_odstep_s` |
| `test_czyszczenie` | śmierć, `_start`, `_wskrzes_widok`, wyjście ze sceny → 0 aktywnych efektów |
| `test_limity_i_priorytety` | 200 żądań → ≤ 120 aktywnych, Ultimate zawsze widoczny |
| `test_determinizm` | ta sama walka z ziarnem N z `VfxManager` i bez niego → identyczne `events` i wynik |
| `test_ustawienia` | tryb minimalny nie tworzy drobin i drgań |

### 10.3 Scenariusze wizualne (zrzuty przez xvfb, jak przy kałuży krwi)

1. Gerda von Zola podpala trzy szczury → płomienie przy stopach, iskry, liczby ognia co 0,5 s.
2. Szczur truciciel zatruwa Ivo, a Czempion go osłabia → zielone opary i fioletowy krąg naraz.
3. Kula ognia w grupie szczurów → wybuch o promieniu zgodnym z mechaniką.
4. Zygfryd atakuje → puls: białe okręgi (Płaszcz Ulryka) na sąsiednich polach, niebieski okrąg w kolumnie (Wilcza straż).
5. Gniew Ulryka (Zygfryd, „tarcza_druzyny”) → baner, bańki na całej drużynie, rozpad po 5 s.
6. Salwa Smoczego Cechu (Cierń) → deszcz strzał na każdym wrogu; Strzała z siecią (Modraszka) → spowolnienie na wszystkich wrogach.
7. Boss Czempion ogłuszony → gwiazdki nad głową na właściwej wysokości (170 px).
8. Tempo ×3 przez 60 s walki w Piwnicach → brak spadków FPS, brak „zawieszonych” efektów po walce.

---

## Decyzje do podjęcia

1. Czy płomienie zostawiamy w naturalnych kolorach z PixelWright, czy także barwimy z szarości (prostsze dane, odrobinę mniej „ognia”)?
2. Czy dodajemy `krwawienie` do mechaniki razem z E4 (efekt jest gotowy w planie)?
3. Czy baner Ultimate ma na 0,3 s wstrzymywać walkę?
4. Droga przenoszenia grafiki: A (automatycznie, wolniej), B (zip od Ciebie) czy dopisanie domeny PixelWright?
5. Domyślne „Drgania ekranu”: włączone czy wyłączone (na telefonie bywają męczące)?
