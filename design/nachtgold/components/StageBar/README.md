# StageBar

Zeigt Anteile als segmentierte Leiste – gemacht für Schlafphasen in den Tönen `stage-deep`, `stage-core`, `stage-rem` und `stage-awake`.

**Der Aufrufer liefert:** `stages` mit `label`, `value` (Anteil, beliebige Einheit) und optional `duration`; `legend` zeigt die Legende darunter.

- Segmente wischen nacheinander von links ein.
- In halben Karten ohne Legende (8 px hoch), im Blatt oder breit mit Legende (12 px).
- `zoom` setzt `data-zoom` auf die Leiste selbst (nicht auf die Legende), `instant` zeigt sie sofort gefüllt – so fliegt die Leiste der Schlaf-Karte in die Karte „Deine Nacht“.
- Werte dürfen Minuten sein; die Leiste rechnet Anteile.
