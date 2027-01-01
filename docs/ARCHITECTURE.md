# Architektura

```mermaid
flowchart TD
  JSON[data/*.json] --> Data
  Main[main.gd: go] --> Menu[MenuScene] & Tavern[TavernScene] & Battle[BattleScene] & Barracks[BarracksScene]
  Barracks --> K[koszary/*: ekrany statyczne K*]
  Menu & K & Battle --> Game
  Game <--> Save[(user://)]
  Game --> core[scripts/core]
  Battle --> Combat
  Combat --> core
  Battle --> view[view/ + vfx/]
  Battle & Tavern & K --> Tut[TutorialManager]
  Data --> core
  Tut --> Audio
```

## Warstwy
| Warstwa | Odpowiedzialność | Uwagi |
|---|---|---|
| Dane | JSON wczytywany raz przy starcie | bez schematu; walidowane są tylko wybrane obszary w testach |
| Mechanika (`core/`) | reguły, symulacja, losowania | bez węzłów; część klas czyta/zapisuje autoload `Game` (`KosciPartia`, `Karczma`, `Zbrojownia`, `Kody`) |
| Stan (`Game`, `Save`) | jeden słownik `state`, zapis po zmianach | jedyne miejsce operacji na koronach i ekwipunku (wyjątek: kości i kody) |
| Ekrany (`scenes/`) | układ, wejście gracza, przepływ | `BattleScene` prowadzi też rozliczenie misji |
| Widok (`view/`, `vfx/`) | rysowanie | nie zmienia symulacji |

Rdzeń zależy od widoku w jednym miejscu: `Karczma.rozstaw` woła `KTawerna.do_wynajecia()`.

## Przepływ walki
```mermaid
sequenceDiagram
  participant B as BattleScene
  participant C as Combat
  participant G as Game
  B->>G: druzyna(adv) / arena_druzyna()
  B->>C: setup(bohaterowie, przygoda, plansza, trudność, seed)
  loop co klatkę
    B->>C: step(delta × tempo)
    C-->>B: events
    B->>B: kolejka _za(): skutek w klatce trafienia
  end
  B->>G: dodaj_korony, zapisz_zdrowie, ukoncz_przygode, zuzyj_eliksiry, sklep_nowa_dostawa
```

## Przełączanie ekranów
`main.go()` zwalnia bieżący węzeł i tworzy nowy (`menu`, `karczma`, `bitwa`, `koszary`, `vfx_lab`).
`BarracksScene` trzyma stos `[[ekran, parametry]]` i po każdej zmianie buduje ekran od nowa z `Game.state`.

Decyzje stojące za tym układem: [DECISIONS](DECISIONS.md). Słabe punkty: [CODE_REVIEW](CODE_REVIEW.md).
