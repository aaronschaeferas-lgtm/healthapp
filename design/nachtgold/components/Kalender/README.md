# Kalender

Der Kalender (`CalendarPage`), zoomt aus der Zeile „Kalender“ im Tab. Zwei Ansichten:

- **Planen** (`Planner`): drei Tage nebeneinander, 7–24 Uhr, Jetzt-Linie in Gold. Einen Termin halten und ziehen verschiebt ihn in 15-Minuten-Schritten, auch auf einen anderen Tag; der untere Rand ändert die Dauer. Überschneidungen stehen nebeneinander mit `copper`-Rand. Pfeiltasten verschieben (hoch/runter 15 min, links/rechts ein Tag). Nach dem Absetzen: „Zahnarzt · Samstag 15:30“ mit „Rückgängig“.
- **Monat:** Punkte je Tag, darunter der gewählte Tag als Ablauf; „Planen“ öffnet den Planer ab diesem Tag.

**Der Aufrufer liefert:** `data`, `day`, `now`, `onMove(id, day, start, end)`, `onOpenEvent`, `onNew`.

Verschobene Termine ziehen alles mit: Losgehen, Packliste und „richten“ am Vorabend rechnen sich neu.
