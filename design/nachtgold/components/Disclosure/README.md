# Disclosure

Ruhiger Aufklapper für alles, was nur auf Nachfrage gebraucht wird – vor allem „So wird … berechnet“ am Ende einer Bereichsseite.

**Der Aufrufer liefert:** `title` (sagt, was drin steht, keine Frage) und `children`; optional `defaultOpen`.

- Geschlossen eine Zeile aus Material: Titel in `headline`, rechts der Pfeil. Antippen klappt auf, der Pfeil dreht sich.
- Der Inhalt wird erst beim ersten Öffnen gebaut, damit Kurven und Graphen dann ihren Eintritt zeigen.
- Gleiche Faltung wie die Zeilen der `VitalsCard` (Gitterzeilen 0fr → 1fr, Inhalt blendet in 360 ms ein).
