# Tagesablauf

`DayTimeline`: die Termine eines Tages als Ablauf.

**Der Aufrufer liefert:** `events`, `now`, `isToday`, `buffer` (Minuten vor dem Weg), `onOpen`.

- Zeile: Beginn und Ende, Punkt auf einer Linie, Titel und Ort (online mit Kamera-Symbol). Training hat einen Punkt in `copper`, der nächste Termin in `gold-light` mit „in 6 min“.
- Heute: vergangene Termine gedimmt, ein laufender füllt seine Linie in Jade und trägt „läuft“; die goldene Jetzt-Linie steht an ihrem Platz.
- Vor dem nächsten Termin außer Haus eine Zeile „Losgehen 17:44 · 6 min Weg“, wird es eng: „Jetzt losgehen“ in `copper`.
- Ganztägige Termine stehen oben als Fläche. Zeilen gleiten an ihren neuen Platz, wenn sich die Uhrzeit ändert.
