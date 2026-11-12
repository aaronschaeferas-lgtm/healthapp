# Einstellungen

Die Einstellungen als fertige Referenz: `Settings` zeigt eine Startseite mit Profil, Pause und acht Bereichen. Jede Zeile nennt in der zweiten Zeile die wichtigsten Werte des Bereichs; ein Tipp öffnet den Bereich als eigene Seite.

- Jede Änderung gilt sofort und wird über `onChange(key, value, all)` gemeldet.
- Zeilen, die woandershin führen (Profil, Pause, Ernährung, Trainingsziele, Schlüssel, App-Tour), melden `onAction(key)`.
- `focus` öffnet direkt einen Bereich.
- Bausteine: `SetGroup` (Karte mit Überschrift und Erklärung) und `SetRow` (Zeile mit Wert, Schalter oder Stepper).

In der Vorschau sind alle Schalter und Stepper bedienbar; die Kurzfassungen auf der Startseite folgen den Werten.

Aufbau, Regeln und die Liste der Bereiche stehen auf der Seite **Abläufe**.
