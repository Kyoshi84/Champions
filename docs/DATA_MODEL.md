# Model danych

## Źródła prawdy
| Dane | Źródło |
|---|---|
| treści i balans | `data/*.json` |
| postęp gracza | `Game.state` ↔ `user://champions_zapis.json` |
| ustawienia | `Save` ↔ `user://champions_ustawienia.json` |
| przedmioty losowe | `state.generowane` (ten sam obiekt co `Data.generowane`) |
| właściciel przedmiotu | `state.magazyn` **albo** `state.bohaterowie[id].ekwipunek` |
| statystyki bojowe | liczone: `Progression.zbuduj` (nie są zapisywane) |
| wersja gry | `VERSION` / tag → `wersja.json` (CI) |

## Pliki `data/`
| Plik | Zawartość |
|---|---|
| balance | `walka`, `progresja`, `ekonomia`, `boss`, `lazaret` |
| heroes | `kolejnosc`, `bohaterowie[id]`: imie, profil, wzrost, atak{typ,bron,czas,zasieg,cel,fx}, umiejetnosci[{id,typ,prog,…}], specjalizacja{prog,galezie}, odblokowanie{typ: start/prolog/koszary/sklep, koszt, wymaga}, oddzial, ekwipunek, grafika, wypowiedzi, karta |
| enemies | `wrogowie[id]`: profil, atak, zachowanie (wrecz/dystans/magia/skok), predkosc, zloto, boss, umiejetnosci, grafika/grafiki, odcien |
| adventures | `przygody[id].plansze[]` {cel, fale[{t,wrogowie}], boss, typ…}, `trudnosci`, `kampanie`, `prolog_karczma` |
| arena | `przeciwnicy[]` (opis pól w `_opis`), parametry ruchu i nagród |
| items | `sloty`, `przedmioty`, `sklep`, `generator`, `legendarne` |
| pozostałe | achievements, audio, music, levels_art, vfx, tutorial, karczma, wsparcie, oddzialy, rozkazy, kody |

## Zapis (`Game.state`, `wersja: 1`)
| Klucz | Typ / domyślnie |
|---|---|
| prolog_ukonczony | bool, false |
| korony, klejnoty, favor | int, int, float; 0 |
| bohaterowie | id → {poziom, spec, ekwipunek{slot:id}, hp, hp_czas, polegly, polegly_do} |
| formacja / pola | 10 × id lub "" / odblokowane pola (start 1,2,3,7) |
| magazyn, generowane | [id], id → przedmiot |
| postep | przygoda → {trudność: true} |
| ranking | [{przygoda (nazwa!), trudnosc, plansza, czas, sklad}] — do 5 na planszę |
| osiagniecia, kody | id → true; [kod] |
| arena | {formacja, pokonani, rekordy, walki, wygrane, dowodca} |
| sklep | {oferta, kupione, dostawa, historia, licznik} |
| kosci | `KosciPartia.pusta()` |
| wsparcie, dowodca | {wybrane, misja, gotowe_o}; {wybrany, misja} |
| samouczek | {pokazane, pominiety} |

## Walidacja
`load_game`: pomija klucze górnego poziomu o złym typie, uzupełnia brakujące, `_napraw_zapis` usuwa nieznanych bohaterów
i przedmioty oraz dublety szyku. **Wnętrza** `postep`, `arena.*`, `ranking`, `sklep.oferta`, pól HP nie są sprawdzane (CR-03).
Pole `wersja` nie steruje migracją. Ranking jest wiązany po nazwie przygody — zmiana nazwy gubi rekordy.

## Konwencje grafik
`assets/characters|enemies/<id>/<animacja>/<east|west>/N.png` + `sprite.json` (pivot, fps, czasy, trafienie, cialo_x, patrzy).
