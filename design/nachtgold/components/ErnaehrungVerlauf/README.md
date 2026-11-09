# ErnaehrungVerlauf

Der Verlauf (`HistoryPage` mit `KcalBars`), zoomt aus der Karte „Diese Woche“.

**Der Aufrufer liefert:** `history` (aus `Nachtgold.nutrition.history`: diese Woche aus dem Protokoll, davor die Historie), `week`, `waterGoal`, `onWeight`.

- Zeitraum 1 W, 4 W, 3 M. Ø Kalorien am Tag als Zahl, „im Ziel an 20 von 28 Tagen“; der laufende Tag zählt nicht mit.
- Balken je Tag gegen das Ziel des Tages (gestrichelt), ab 15 Tagen schmal mit Datum an den Enden.
- Makros im Schnitt, Gewicht als `TrendChart` in `leaf` mit Veränderung im Zeitraum und „Eintragen“, Wasser als Ø und Tage im Ziel.
