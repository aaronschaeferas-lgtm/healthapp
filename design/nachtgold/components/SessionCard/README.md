# SessionCard

Die Karte für das nächste Training: Label, Titel, eine Zeitleiste der Phasen mit den Wiederholungen, die Phasen-Chips und unten der Schieber zum Starten (`SlideToConfirm`).

**Der Aufrufer liefert:** `title`, `meta` („52 min · Zone 4“), `phases` (je `name`, `detail`, `minutes`; die Hauptphase mit `main: true`) und `reps`. Mit `onStart`, `onStop` und `onTick({ phase, rep, elapsed, progress })` hält er `LiveActivity` und `Plasma` synchron; `paused` hält die Zeit an. `onSlide(0–1)` meldet, wie weit der Schieber gezogen ist.

- Laufend: Label wird „Läuft“ oder „Pausiert“, Fortschritt füllt die Zeitleiste in Gold, ein Abspielkopf leuchtet, die aktuelle Wiederholung hebt sich in `copper-light` ab, der Chip der aktuellen Phase wird aktiv.
- Im Prototyp läuft die Zeit im Zeitraffer (`timeScale`, Standard 30).
- Pace und Zielwerte der Hauptphase in `copper-light`.
- Gestartet wird nur per Schieber: nach rechts schieben startet, während des Trainings liegt der Knopf rechts mit Stop-Icon und wird zum Beenden zurückgeschoben. Pause läuft über die Live-Leiste.
