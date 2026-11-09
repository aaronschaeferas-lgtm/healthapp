# HourBars

Der heutige Tag in Stunden, bis jetzt: 24 schmale Balken. Vergangene Stunden in `fill-strong`, die laufende Stunde in der Tonfarbe, kommende Stunden als kurze Striche auf der Grundlinie – so sieht man, wie viel vom Tag noch vor einem liegt.

**Der Aufrufer liefert:** `values` (ab 0 Uhr, die letzte ist die laufende Stunde), optional `tone` (Standard `copper`), `max` für eine feste Skala, `height` (Standard 50), `delay` und `label` für Screenreader.

- Auf der Startseite in der Karte **Kalorien**: die aktiven Kalorien je Stunde. Der Grundumsatz bleibt außen vor, sonst sähe die Nacht wie Bewegung aus.
- Balken wachsen beim Erscheinen von links nach rechts (22 ms Versatz) von unten.
- Nur in Karten, ohne Achsen und Zahlen – der Wert steht groß in der Karte.
