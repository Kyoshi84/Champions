# Decyzje architektoniczne

Odtworzone z kodu i dokumentacji. „Nieznane” = źródła nie podają uzasadnienia/alternatyw. Nowe decyzje dopisuj na końcu.

| # | Kontekst → decyzja | Uzasadnienie | Alternatywy | Konsekwencje |
|---|---|---|---|---|
| 1 | silnik → Godot 4.3, GDScript, `gl_compatibility` | nieznane | nieznane | Android i Web z jednego kodu |
| 2 | treści → JSON w `data/`, odczyt przez `Data` | dodawanie zawartości bez kodu (MECHANIKA) | nieznane | brak typów i schematu (CR-11) |
| 3 | walka → czysta symulacja o stałym kroku + zdarzenia | powtarzalność i testy (komentarz w `combat.gd`) | nieznane | widok musi obsłużyć opóźnienia (`_za`) |
| 4 | interfejs → budowany w kodzie, jedna scena `.tscn` | nieznane | sceny edytora | brak podglądu w edytorze, duże pliki |
| 5 | Koszary → stos ekranów przebudowywanych z `state` | widok nie rozjeżdża się ze stanem (`barracks.gd`) | nieznane | trzeba ręcznie zachować przewinięcia |
| 6 | zapis → jeden JSON, tmp + kopia `.bak` | odporność na przerwanie (`save.gd`) | nieznane | walidacja ręczna |
| 7 | zasięg aur i Rozkazy → aura pozycyjna i oddziałowa w jednym przeliczeniu | wspólny limit redukcji (`rozkaz.gd`) | nieznane | wrogowie mają osobną pętlę aur |
| 8 | zmiana imienia postaci → id w danych bez zmian | zgodność zapisów (historia commitów) | migracja id | id ≠ imię |
| 9 | audio → magistrale w `default_bus_layout.tres` | Web nie gra magistral dodanych w kodzie (`audio.gd`) | tworzenie w kodzie | plik wymagany |
| 10 | testy → GUT w repozytorium | nieznane | instalacja w CI | aktualizacja ręczna |

## Otwarte
- Czy arena ma uwzględniać eliksiry? (CR-02)
- Czy porażka z ponowieniem ma dawać nową dostawę? (CR-07)
- Czy kod testera zostaje w publicznym buildzie? (CR-18)
- Docelowy kanał dystrybucji Androida i klucz podpisu (CR-05).
