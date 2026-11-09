# LoadSplit

Zeigt, wie viel der Belastung aus dem Training kam und wie viel aus dem Alltag.

**Der Aufrufer liefert:** `minutes` (Minuten je Zone für den ganzen Tag) und `workouts` (je `label`, `from`, `to`, `zones` mit Minuten je Zone, optional `strain`); optional `lead` und `title`.

- Der Anteil wird an der **Tageslast** gemessen, nicht an der Belastung – die Tageslast addiert sich, die Belastung nicht. Balken `copper` für Training, `fill-strong` für Alltag, darunter „Training 55 %“ und „Alltag 45 %“.
- Je Workout eine Zeile: Name, Startzeit und Dauer, ein schmaler Streifen mit der Zonenmischung, rechts die eigene Belastung in `copper-light` („5,3“).
- Ohne Workouts lässt `LoadPage` die Karte weg.
