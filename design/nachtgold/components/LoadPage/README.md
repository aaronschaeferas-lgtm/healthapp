# LoadPage

Der Inhalt der Unterseite „Belastung“, fertig zusammengesetzt; öffnet sich in `ZoomTransition` aus der Belastungs-Karte der Startseite.

**Der Aufrufer liefert:** `data` mit `value` (sonst aus `zones` gerechnet), `recovery` (für Ziel und Kapsel) oder `target`, `kicker`, `lead`, `now`, `segments`, `zones`, `workouts`, `maxHr`, `maxHrEstimated`, `zonesLead`, `splitLead`, `history`, `historyTargets`, `historyLabels`, `partialToday`, `explainLead`, `rules`, `foot`; optional `onAdjustMaxHr` und `curveHeight`. Vollständiges Beispiel in `components/Belastung/preview.html`, Struktur in `index.d.ts` (`LoadData`).

Aufbau:

1. **Erster Bildschirm, allein:** Datum, Titel, Wert in `numeral-xl` und `copper-light`, ein Satz, Kapsel mit Zielbereich; unten `LoadDay`. Die Kurve nimmt sich die Höhe, die übrig bleibt (höchstens 320 px).
2. `LoadZones` „Zeit in den Pulszonen“ mit Hinweis zum Maximalpuls.
3. `LoadSplit` „Training und Alltag“ – nur, wenn es Workouts gibt.
4. `LoadHistory` „Letzte 30 Tage“.
5. `Disclosure` „So wird die Belastung berechnet“ mit `LoadCurve` und Regeln.
6. Eine Fußzeile.

Hilfen im Bundle: `strainFromLoad(tageslast)`, `zonesLoad(minutenJeZone)`, `loadTarget(erholung)`, `heartZones`.
