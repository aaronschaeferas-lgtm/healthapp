# LiveActivity

Die Glas-Leiste für ein laufendes Training über der Tab-Leiste: Fortschrittsring mit Wiederholung, Phase, Zeit und Pace, Pause-Knopf.

**Der Aufrufer liefert:** `visible`, `title` („6 × 800 m · Wdh. 2 von 6“), `subtitle` („19:48 · Pace 4:08 /km“), `progress` (0–1), `badge` („2/6“, „EL“, „AL“), `paused` und `onTogglePause`. Die Werte kommen meist aus `SessionCard.onTick`.

- Sitzt 98 px über dem unteren Rand, 62 px hoch; der Inhalt darunter bekommt entsprechend mehr Abstand.
- Erscheint mit 24 px Gleiten und Einblenden, verschwindet bei offenem Blatt.
- Nur während eines Trainings sichtbar.
