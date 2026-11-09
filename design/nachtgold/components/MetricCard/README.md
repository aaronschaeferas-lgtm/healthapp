# MetricCard

Eine Material-Karte für genau einen Messwert: Label, Wert in der Tonfarbe, Nebenzeile und unten eine kleine Visualisierung.

**Der Aufrufer liefert:** `label`, `value` (fertig formatiert, Dezimalkomma), optional `unit`, `caption` und als `children` eine `LoadBars`, `StageBar`, `HourBars`, `GoalCurve` oder `TrendChart`. Mit `onPress` wird die Karte zum Knopf und öffnet ihre Bereichsseite (Belastung, Schlaf) oder ein `Sheet`.

- Halbe Karten im 2er-Raster (`space-s` Lücke) mit 178 px Höhe; breite Karten mit `size="l"`.
- Wert in `metric` bzw. `metric-l`, Farbe `…-light` des Tons, immer in einer Zeile; Nebenzeile `meta` in `ink-muted`. Passt die Einheit nicht neben den Wert (Kalorien), nennt das Label sie.
- Eine Karte, eine Aussage. Keine zwei Werte gleich groß in einer Karte.
- Karten liegen auf dem Plasma und sind nie Glas.
- `zoom` macht die Karte zur Quelle eines Zoom-Übergangs: Label (`title`), Wert (`value`) und Untertitel (`caption`) bekommen `data-zoom` und fliegen zur Bereichsseite. `onPress` bekommt das Klick-Ereignis, `event.currentTarget` ist die Quelle.
