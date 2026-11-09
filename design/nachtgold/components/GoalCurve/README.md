# GoalCurve

Wie sich eine Tagessumme bis jetzt aufgebaut hat, gegen eine gestrichelte Ziellinie – auf der Startseite die Schritte. Die Linie endet bei „jetzt“ mit einem Punkt; rechts davon bleibt der Rest des Tages frei.

**Der Aufrufer liefert:** `values` (je Stunde ab 0 Uhr), `goal`, optional `nowHour` (z. B. 17,9 für 17:54), `tone` (Standard `copper`), `height` (Standard 50), `delay`, `label`.

- Beim Erscheinen zeichnet sich die Linie von links (1,1 s, `ease-travel`), die Fläche darunter dunkelt nach, zuletzt federt der Punkt herein.
- Ziellinie in `ink-muted`; ist das Ziel erreicht, wird sie zur Tonfarbe.
- Nur in Karten, ohne Achsen – Wert und „Ziel 10.000“ stehen in der Karte.
