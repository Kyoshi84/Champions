# Specyfikacja funkcjonalna

Reguły i liczby opisuje [MECHANIKA](MECHANIKA.md) — tu tylko zakres, scenariusze i status.

## Scenariusze użytkownika
1. **Nowa gra:** menu → karczma (łapanie kufli, strzały) → droga z Hufduhofu → nieunikniona porażka → Koszary.
   Można pominąć prolog.
2. **Misja:** Koszary → Misje → trudność, wsparcie, dowódca → 5 plansz bez przerw → nagrody / porażka (ponów albo wróć).
3. **Rozwój:** awans za korony, specjalizacja od poziomu 10, ekwipunek, Zbrojownia, wykup pól szyku.
4. **Werbunek:** karczma (sala albo lista) → karta najemnika → werbuj.
5. **Arena** (od 10 bohaterów): karta drużyny → przygotowanie → pojedynek → podsumowanie.
6. **Poboczne:** kościany poker, kram, osiągnięcia, kody w menu, ustawienia.

## Reguły i przypadki szczególne (poza MECHANIKĄ)
- Nagroda za przygodę: pełna za pierwszym razem, potem 25%; łup z bossa przy każdym ukończeniu.
- Trudność wymaga ukończenia poprzedniej; przygody wymagają się łańcuchowo.
- Porażka w kampanii: eliksiry zużyte, nowa dostawa w kramie, możliwe „Spróbuj ponownie” z pełnym HP.
- Wyjście z misji przyciskiem „Koszary”: HP zapisane, korony z ukończonych plansz zostają, eliksiry zużyte, nowa dostawa w kramie.
- Zamknięcie gry w trakcie misji: misja przepada, HP bohaterów nie jest zapisane, a eliksir nie zużyty (CR-08).
- Arena nie rani i nie daje monet z wrogów; ma własny szyk i dowódcę.

## Status funkcji
| Status | Funkcje |
|---|---|
| **Zaimplementowane** | prolog, 3 przygody, 3 trudności, walka z WFRP-lite, szyk i aury, Rozkazy, wsparcie, arena (2 drużyny), lazaret, kram + generator, Zbrojownia, karczma i kości, osiągnięcia, samouczek z głosem, dźwięk, VFX, kody, zapis z kopią |
| **Częściowo** | przedmioty legendarne (mechanizm jest, lista pusta); klejnoty (zbierane, brak wydawania); ranking Hardcore (zapisywany, widoczny tylko rekord przy misji); grafiki części postaci (placeholdery — ZASOBY_DO_DOSTARCZENIA) |
| **Planowane** (wg dokumentacji) | sklep za klejnoty i skrzynie, ekran rankingu, kolejne kampanie, osobna rola uzdrowiciela, sprzedaż w kramie |
| **Niepotwierdzone** | działanie na fizycznym Androidzie i w przeglądarkach (audyt: tylko testy headless na Linuksie); wygląd i balans w rozgrywce |
