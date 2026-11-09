# ScoreBreakdown

Zeigt, was einen Wert heute ausmacht: Zusammensetzung als Balken, darunter jeder Baustein als aufklappbare Zeile, dann Abzüge und Prüfungen ohne Abzug.

**Ruhig (Standard, `quiet`):** Jede Zeile trägt rechts ein Urteil in Worten (`verdict`, z. B. „etwas besser als üblich“; mit `verdictTone` farbig, wenn es auffallen soll) und darunter nur die Skala. Gewicht, Teilwert und Punkte stehen erst aufgeklappt in einer kleinen Zeile („Teilwert 80 · zählt 50 % · 40,0 Punkte“). Abzüge zeigen „−5“. Keine Rechenzeile, die Prüfungen nur mit Namen. Mit `quiet: false` kommen Gewicht, Teilwert, Punkte, Werte und die Rechnung zurück.

**Der Aufrufer liefert:** `parts` (je `key`, `label`, `tone`, `weight`, `score` = Teilwert, `sub` = Zeile wie „71 ms · Basis 62 ms“, `z` oder `value` für die Skala, optional `detail`, `series`, `labels`, `band`, `bandLabel`, `average`; `missing: true`, wenn heute keine Daten da sind), `deductions` (je `key`, `label`, `points`, `over`, `threshold`, `scaleMax`, `sub`, `detail`, `series`, `band`), `checks` (je `label`, `value`), `total`, `summary` (AyriAI-Satz).

- Punkte = Teilwert × Gewicht. Fehlt ein Baustein, rechnet die Karte die Gewichte der übrigen hoch (z. B. HRV fehlt: Ruhepuls 40 %, Schlaf 60 %) und zeigt die Zeile als „Keine Daten heute · Gewicht verteilt“. Fehlt alles: neutral 50.
- Zeilen wie in der `VitalsCard`: eine offen, Graph der letzten 30 Nächte mit Band „üblich“ (Basis ± Streuung); die offene Zeile hebt ihren Abschnitt im Balken hervor.
- Abzüge stehen als eigene Zeile in `alert-light` mit pulsierendem Punkt und Schwellen-Skala. Sie sind selten und bekommen deshalb einen klaren Namen („Atemfrequenz erhöht“).
- Nur mit `quiet: false`: unten die Rechnung in Klartext („40,0 + 17,2 + 25,8 − 5,0“) und das Ergebnis in `metric` im Ton des Bereichs.
- Die Zahlen kommen fertig aus der App (`RecoveryScoreCalculator`); die Karte rechnet nur Punkte und Umgewichtung für die Anzeige.
- Je Baustein optional `color` (Punkt, Abschnitt, Skala), `normal` (Marke in der Skala, z. B. dein üblicher Teilwert) und `format` (Anzeige im Graphen, z. B. Minuten als „7:42“ oder Uhrzeit).
- `normalLabel` geht an den Balken weiter.
