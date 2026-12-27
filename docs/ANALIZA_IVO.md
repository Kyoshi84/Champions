# Ivo Eggert: analiza ataków i ruchów

Stan na 27.12.2026. Obrażenia i tempo policzone funkcjami gry (`Wfrp`, `Progression`), z ekwipunkiem startowym, średnio z krytykami, bez pancerza wroga.

## 1. Najważniejsze wnioski

1. Mechanika Ivo to seria: cios, cios, Super Cios. Dotąd nie było tego widać, bo wszystkie trzy uderzenia miały te same 4 klatki.
2. Po trafieniu miecz znikał: z pełnego wyprostu wracał na bark w jednej klatce. Brakowało wyhamowania.
3. Ultimate nie miał klatek. Kapitan stał w spoczynku, a całą pracę wykonywał efekt.
4. Od poziomu 10 „Mistrz Szybkości” bije mocniej niż „Mistrz Potężnego Uderzenia” w każdym policzonym przypadku (rozdział 5). To sprawa balansu, nic tu nie zmieniałem.

## 2. Seria ciosów

| Uderzenie | Od poziomu | Mnożnik | Zasięg skutku | Klip |
|---|---:|---:|---|---|
| Cios 1 | 1 | ×1 (od 3. poziomu ×1,35) | jeden wróg | `attack`: cięcie z góry |
| Cios 2 | 1 | jak wyżej | jeden wróg | `attack_2`: cięcie od dołu |
| Super Cios | 5 | dodatkowo ×2,2 | promień ok. 105 px, od 8. poziomu odrzut 130 | `attack_heavy`: poziomy zamach dookoła |

Po Super Ciosie seria zaczyna się od ciosu 1. „Mistrz Szybkości” skraca ją do: cios 1, Super Cios. Przed 5. poziomem ciosy 1 i 2 idą na przemian.

## 3. Oś czasu jednego uderzenia (tempo ×1)

| Moment | Przedtem | Cios 1 i 2 | Super Cios |
|---|---:|---:|---:|
| Lądowanie przy wrogu | 170 ms | 170 ms | 170 ms |
| **Trafienie** | **315 ms** | **220 ms** | **350 ms** |
| Start odskoku | 420 ms | 390 ms | 520 ms |
| Powrót na pole | 570 ms | 540 ms | 670 ms |
| Koniec klipu | 420 ms | 540 ms | 730 ms |

- Zwykły cios trafia 50 ms po lądowaniu, a nie 145 ms. Doskok i cięcie to teraz jeden ruch.
- Super Cios ma zamach 160 ms w jednej pozie, a potem dwie klatki po 50 ms. Ciężar bierze się z tej różnicy.
- Wyhamowanie gra w odskoku, więc nie wydłuża ataku. Cały ruch mieści się w cyklu 3,75 s i w 2,7 s po specjalizacji. Przy tempie ×2 i ×3 skraca się razem z walką.
- Obrażenia, cykl, cele i losowość są bez zmian. Zmienił się tylko obraz.

## 4. Ruchy

| Klip | Klatki | Czas | Co się dzieje |
|---|---:|---:|---|
| `idle` | 2 → 6 | 1,4 s | oddech; głowa i włosy opóźnione względem tułowia, herb się kołysze |
| `walk` | 6 → 8 | 0,76 s | zginane kolana, stopa podparta na ziemi, wolna ręka pracuje przeciwnie do nogi |
| `attack` | 4 → 7 | 0,54 s | zdjęcie z barku, zamach za głowę, cięcie z wypadem, wyhamowanie |
| `attack_2` | nowy, 7 | 0,54 s | miecz schodzi za biodro, cięcie idzie od ziemi w górę |
| `attack_heavy` | nowy, 8 | 0,73 s | skręt, poziomy zamach ze szkarłatną smugą, okrzyk, beret odskakuje |
| `ultimate` | nowy, 9 | 1,13 s | przysiad, miecz w niebo, okrzyk; szczyt przypada na start efektu (0,42 s) |
| `order` | nowy, 8 | 0,96 s | gest Rozkazu: miecz na barku, pięść dwa razy w górę |
| `hurt` | 2 → 3 | 0,26 s | odrzut w tył, krok, beret podskakuje |
| `death` | 6 → 8 | 1,05 s (gra pokazuje w 0,9 s) | miecz wbity jako podpora, klęk, upadek w przód, beret spada obok |

Razem 20 → 64 klatki. Każda poza ataku zmienia sylwetkę: wysoko, nisko, szeroko. Dzięki temu uderzenia da się rozróżnić bez napisu.

## 5. Obrażenia i specjalizacje

| Poziom, specjalizacja | Cios | Super Cios | Cykl | DPS, 1 cel | DPS, 3 cele |
|---|---:|---:|---:|---:|---:|
| 1 | 15,2 | – | 3,75 s | 4,1 | 4,1 |
| 5 | 22,7 | 49,9 | 3,75 s | 8,5 | 17,3 |
| 8 | 24,4 | 53,7 | 3,75 s | 9,1 | 18,6 |
| 10, bez specjalizacji | 25,5 | 56,2 | 3,75 s | 9,5 | 19,5 |
| 10, Potężne Uderzenie | 28,3 | 90,2 | 3,75 s | 13,1 | 29,1 |
| 10, **Szybkość** | 25,5 | 56,2 | 2,70 s | **15,1** | **36,0** |
| 20, Potężne Uderzenie | 34,5 | 110,2 | 3,75 s | 15,9 | 35,5 |
| 20, **Szybkość** | 31,7 | 69,7 | 2,70 s | **18,8** | **44,6** |

Na 10. poziomie Szybkość daje o 16% więcej obrażeń na jeden cel i o 24% więcej na trzy. Potężne Uderzenie ma w zamian odrzut 208 zamiast 130
i mocniejszy pojedynczy cios. DPS nie uwzględnia ciosów „na zapas” w dobitego wroga.

Propozycja do decyzji: mnożnik Super Ciosu w Potężnym Uderzeniu ×1,45 → ×1,8. Na 10. poziomie daje to ok. 15,0 na jeden cel (Szybkość: 15,1)
i ok. 35 na trzy.

## 6. Technika

- Rig: PixelWright, projekt „Kapitan Ivo Eggert”: 20 części, dwa stawy w każdej ręce i nodze, osobne stopy, beret, włosy, herb, pochwa i smuga ostrza.
- Klatki w grze: `python3 tools/rig_ivo.py --zapisz`. Te same części, stawy i pozy (`tools/rig/ivo.json`), ale z części w 4-krotnej rozdzielczości.
  Piksele i kolory palety powstają dopiero po obrocie, więc krawędzie są czystsze niż przy obracaniu gotowych pikseli.
- Nowe pola `sprite.json`: `trafienie` (indeks klatki trafienia; dalej jest wyhamowanie) i `cialo_x` (środek leżącego ciała dla kałuży krwi).
- `attack_2` i `order` działają dla każdego bohatera, który dostanie takie klatki. Bohaterowie bez nich atakują jak dotąd.
- Na arenie drużyna przeciwna też używa własnych klipów umiejętności; wcześniej grała zawsze `attack`.

## 7. Czego brakuje

- Własnych dźwięków: Super Cios, okrzyk i Rozkaz używają dotychczasowych.
- Podczas marszu między planszami klatek bólu nie widać, bo marsz je przerywa. Tak jest u wszystkich bohaterów.
