# LoadHistory

Belastung der letzten 30 Tage. Dahinter ein gestrichelter Zielkorridor, der jeden Tag der Erholung dieses Tages folgt – so sieht man, ob man auf seinen Körper gehört hat.

**Der Aufrufer liefert:** `values`, `targets` (je Tag `[von, bis]`, z. B. `erholung.map(loadTarget)`), `labels`; optional `partial` (heute läuft noch), `max` (21), `title`, `caption`.

- Kopf: „An 17 von 30 Tagen im Ziel“. Datum, Wert und Ziel erscheinen erst beim Abfahren.
- Im Ziel `copper`, darunter `fill-strong`, darüber `copper-light`. Heute blendet oben aus, solange der Tag läuft.
- Gleiches Abfahren und Eintreten wie `ScoreHistory`.
