# DeviationGauge

Kleine Skala für eine Zeile: wie weit ein Wert von der eigenen Basis abweicht, wo ein Score liegt oder wie weit eine Schwelle überschritten ist.

**Der Aufrufer liefert:** `mode` und `value`, dazu `tone` und ein `label` fürs aria-label.

- `mode="z"`: Abweichung in üblichen Schwankungen, ausgerichtet auf „gut“ (rechts ist immer besser, beim Ruhepuls also niedriger). Mitte = deine Basis, Füllung von der Mitte zum Punkt im Ton, Skala ±2,5.
- `mode="score"`: 0–100 mit Marke bei `normal` (70), Füllung von links.
- `mode="threshold"`: `value`, `threshold`, `max` – bis zur Schwelle neutral, darüber schraffiert in `alert`, Punkt dann `alert`. Für Abzüge.
- Werte in Worte fassen steht daneben in der Zeile („etwas besser als üblich“), die Skala ist nur das Bild dazu.
- `color` überschreibt die Füllfarbe des Tons.
