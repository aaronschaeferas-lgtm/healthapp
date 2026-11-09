# ZoneScale

Ordnet einen Score von 0 bis 100 in seine Zone ein: drei Abschnitte Niedrig, Mittel, Hoch, ein Punkt auf dem Wert und eine Marke bei „Normal 70“.

**Der Aufrufer liefert:** `value`, optional `zones` (Standard Erholung: unter 34 Niedrig, 34–66 Mittel, ab 67 Hoch) und `normal` (Standard 70).

- Farben `zone-low` (copper), `zone-mid` (neutral), `zone-high` (jade). Die aktive Zone steht voll, die anderen auf 32 %; das Label der aktiven Zone in `ink`.
- Die Marke „Normal 70“ ist Pflicht: Ein ganz normaler Tag ergibt 70, nicht 50. Ohne die Marke liest jeder 70 als „mittel“.
- Eintritt: Abschnitte wachsen nacheinander (90 ms Versatz), der Punkt gleitet von 0 auf den Wert (1,2 s, `ease-luxe`) und springt auf.
