# ScoreCurve

Erklärt, wie aus einer Abweichung Punkte werden: die S-Kurve von „schlechter“ über „wie üblich“ (70) zu „besser“, mit den Werten des Tages als Punkte darauf.

**Der Aufrufer liefert:** `markers` (je `label`, `z`, `score`, `tone`, `place` `nw`/`se`/`n`/`s` für das Label), optional `anchors` (Standard: −2 → 24, −1 → 46, 0 → 70, +1 → 86, +2 → 94).

- Die Kurve läuft monoton durch die Ankerpunkte, im Verlauf von `zone-low` über `ink-soft` zu `zone-high`; gestrichelte Linie bei 70, senkrechte Linie bei „wie üblich“.
- Ankerwerte stehen klein an der Kurve, außer dort, wo ein Tageswert liegt.
- Die Anker entsprechen der Rechnung in `RecoveryScoreCalculator.swift`; ändert sich die Rechnung, ändern sich nur die `anchors`.
