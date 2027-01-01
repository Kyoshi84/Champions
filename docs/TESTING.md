# Testy

GUT 9.3.0, 21 skryptów w `tests/`. Polecenia: [CLAUDE.md](../CLAUDE.md). Hook `tests/hooks/przed_testami.gd` wyłącza samouczek.

**Ostatni wynik (2027-01-01, Godot 4.3, Linux headless):** 239/239 zaliczonych, 9230 asercji, ok. 63 s.
Zastrzeżenia: 1 `SCRIPT ERROR` w zaliczonym teście (CR-06), osierocone węzły i zasoby przy wyjściu (CR-16).
Nie ma lintera ani osobnej kontroli typów.

## Pokrycie (obszar → pliki `test_*.gd`)
Mechanika: core, combat, wsparcie, dowodca, arena, skaveni · Bohaterowie: nowi_bohaterowie, artur_shaily, ivo, karta_postaci ·
Ekonomia: generator, kosci, kody, pakiet_aktualizacji · Ekrany: scenes, koszary, karczma, tavern, samouczek, vfx · Zapis: rewizja.

## Braki
- dźwięki i efekt trafienia przy zabiciu wroga (CR-01),
- rozliczenie przy wyjściu z misji (CR-02),
- zepsute pola zagnieżdżone zapisu (CR-03),
- spójność referencji w JSON (id wrogów, przedmiotów, umiejętności, pliki grafik),
- eksport Android / Web i uruchomienie wyeksportowanej gry.

## Scenariusze regresji (ręczne)
1. Nowa gra → prolog do końca → Koszary.
2. Misja 5 plansz z eliksirem: wygrana, porażka + ponów, wyjście w połowie — sprawdź korony, HP, eliksir, kram.
3. Zamknięcie i ponowne otwarcie gry (zapis, lazaret, odnowienie wsparcia, partia kości).
4. Arena: wygrana, porażka, „Poddaj się”.
5. Web: dźwięk słychać na wszystkich magistralach; Android: przycisk „wstecz” w menu, Koszarach i walce.
