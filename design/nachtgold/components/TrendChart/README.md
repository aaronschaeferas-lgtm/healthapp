# TrendChart

Eine weiche Verlaufslinie über mehrere Tage, die sich beim Erscheinen selbst zeichnet und mit dem Finger abgefahren werden kann.

**Der Aufrufer liefert:** `values`, passende `labels` (z. B. Wochentage, der letzte „Heute“), optional `average` (gestrichelte Linie mit „Ø“), `unit`, `decimals` oder `format`, `min`/`max` für eine feste Skala, `band` für den Normalbereich und `width`. Mit `onScrub(index)` spiegelt die Karte den abgefahrenen Wert in ihrer großen Zahl; `-1` heißt losgelassen, `tooltip={false}` lässt das Schild dann weg.

- Linie in `gold-light` (oder `…-light` des Tons), Fläche darunter als Verlauf des Tons von 32 % auf 0.
- Ein leuchtender Punkt markiert den letzten Wert; beim Abfahren gleitet er mit und ein Schild zeigt „Tag · Wert“.
- Nur Linien, keine Achsen und kein Raster. Höhe 96 px in einer breiten Karte.
- Mit `band` liegt der Normalbereich als helles Band mit Haarkanten hinter der Linie; was außerhalb verläuft, wird `alert-light`, der Punkt dort leuchtet in `alert`.
- `instant` zeichnet sofort fertig (Ziel eines Zoom-Übergangs), `drawMs` verkürzt das Zeichnen, z. B. 1150 ms beim Aufklappen.
