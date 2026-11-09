# LoadDay

Die Belastung über den Tag: von 0 bis 24 Uhr, wie sie mit jeder Minute erhöhten Pulses steigt. Das Zielband zeigt, wo sie hin soll.

**Der Aufrufer liefert:** `segments` (Zeitspannen mit Pulszone als `[von, bis, zone]`, z. B. `['8:24', '8:29', 3]`), `now` („13:10“), `target` (`[12, 15]`); optional `workouts` (je `label`, `from`, `to`) und `height` (240).

- Die Kurve rechnet selbst: Tageslast bis zu jedem Zeitpunkt, durch die Sättigungskurve auf 0–21. So steigt sie im Training steil und flacht oben ab – genau wie der Wert.
- Linie in `copper` mit leichtem Schein, Fläche darunter läuft nach unten aus. Workouts hell (`copper-light`) mit ihrem Namen in einer kleinen Kapsel.
- Zielband gestrichelt in `copper`, rechts „Ziel“; oben eine feine Linie bei 21. Punkt bei jetzt mit ruhigem Halo (3 s), danach gepunktet bis Mitternacht.
- Achse nur mit 0, 6, 12, 18, 24. Abfahren zeigt „8:40 · 4,9“.
- Eintritt: Linie zeichnet sich in 1,8 s von links (`ease-travel`), dann Fläche, Training, Punkt.
