# ScoreHistory

Verlauf eines Scores über 30 Tage als schmale Balken in den Farben ihrer Zone, mit gestrichelter Linie bei „Normal 70“.

**Der Aufrufer liefert:** `values`, `labels` (Datum, der letzte „Heute“), optional `zones`, `normal`, `title`.

- Kopf: Titel, darunter gezählt „22 hoch · 7 mittel · 1 niedrig“, rechts „Ø 30 Tage“ mit Wert.
- Heute steht voll, die anderen Tage auf 62 %. Abfahren hebt einen Tag hervor (andere 32 %) und zeigt Datum und Wert oben rechts; nach dem Loslassen 1,1 s stehen.
- Eintritt: Balken wachsen von unten, 14 ms Versatz.
- `normalLabel` (z. B. „Ø“) und `avgLabel` (z. B. „Ø 30 Nächte“) passen die Beschriftung an; beim Schlaf ist der eigene Schnitt die Linie.
- `quiet`: Kopf nur mit einem Satz aus der obersten Zone („22 von 30 Tagen hoch“, mit `unitLabel` „Nächten“); Datum und Wert erscheinen erst beim Abfahren. So stehen Bereichsseiten.
