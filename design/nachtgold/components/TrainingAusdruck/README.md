# TrainingAusdruck

Die Bausteine, die dem Training Gefühl geben (siehe „Ausdruck und Ordnung“ in **Training.md**).

- `SessionShape`: die Form einer Einheit als Balken – Einlaufen, Belastungen, Pausen, Auslaufen. `charge` (0–1) lässt die Belastungen nacheinander aufglühen; in `TodayStage` hängt das am Schieber. Für Kraft entstehen die Balken aus Sätzen und Gewichten.
- `WeekMedals`: Zahl und Serie, darunter sieben Ringe – erledigt Kupfer mit Haken, heute Gold, verpasst gestrichelt, Schlüssel-Einheit mit goldenem Punkt.
- `GoalJourney`: der Weg von der Start- zur Zielzeit mit Meilensteinen, Fahne für das Rennen und „W5“ als goldenem Punkt.
- `MomentCard`: goldene Medaille, Anlass, Titel und Wert; ein Lichtschein läuft einmal darüber.

**Der Aufrufer liefert:** `today` bzw. `week`, `goal` und `milestones`, `moment` aus den Trainingsdaten.
