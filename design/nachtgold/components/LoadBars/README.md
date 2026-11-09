# LoadBars

Kleines Balkendiagramm für eine Woche: alle Tage in `fill-strong`, der letzte (heute) in der Tonfarbe, dahinter ein gestricheltes Zielband.

**Der Aufrufer liefert:** `values` (älteste zuerst, heute zuletzt), optional `target` als `[von, bis]`, `max` für eine feste Skala und `label` für Screenreader.

- Balken wachsen beim Erscheinen nacheinander (60 ms Versatz) von unten.
- Nur in Karten, Höhe 50–64 px. Keine Achsen, keine Zahlen an den Balken – der Wert steht groß in der Karte.
