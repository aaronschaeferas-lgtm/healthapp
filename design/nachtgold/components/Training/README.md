# Training

Der Tab „Training“, durchspielbar. Der ganze Ablauf liegt in `TrainingArea`: Tab, Trainingsfenster, Detailseiten, Zoom zum Ziel, Live-Leiste und Rückfragen. Grundregeln und die Liste, wo jede bisherige Funktion landet, stehen in **Training.md**.

## Was man ausprobieren kann

- **Heute** in „Diese Woche“ aufklappen und **schieben** → Intervalle mit Ziel-Banner → Countdown → Live. Die Werte laufen simuliert und fünfmal so schnell wie echt.
- Im Live: wischen zwischen drei Seiten, Pause, Sperre (1 s halten), Minimieren. Danach läuft die Live-Leiste über jedem Tab, Tippen führt zurück. Beenden durch Halten.
- Nach den Intervallen: **Ziel-Einheit geschafft** → Abschluss → „Training sichern“. Danach ist die Heute-Karte „erledigt“, die Woche zählt mit, das Workout steht in „Zuletzt“.
- **Anderes Training** (in Heute, aufgeklappt) → Auswahl: Kraft-Vorlage (Sätze, Pause, Bestwert, + Übung), Cardio-Typ mit Einrichtung, Wiederholen, Nachtragen.
- **Mitteilung im Kopf rechts neben dem Titel** („Training erkannt“) → Training übernehmen → Abschluss.
- **Zielkarte** → Zoom zum Zielplan. **+ Neues Ziel** → Formular, Datumsblatt, Einschätzung, Plan wird erstellt, Plan übernehmen mit Konfetti und Wochenplan.
- **Alle** → Verlauf mit Filter → Workout-Detail → Übung. **Entwicklung**, **Vorlagen** bearbeiten.

## Komponente

`TrainingArea({ data, visible, onState, onScroll, onSlide })`. `onScroll` und `onSlide` steuern das Plasma wie auf der Startseite (Scrollen dimmt, der Schieber heizt auf). `onState` meldet `{ windowOpen, pageOpen, running, paused, detected }`, damit die Startseite Tab-Leiste, Plasma und den Punkt am Tab steuern kann.

## Bühne

Auf dem Tab ist das Plasma `copper` bei 0,62 (beim laufenden Training 0,9, im Takt). Fenster sind dunkel mit Kupfer-Plasma bei 0,42. Live und Countdown sind OLED-schwarz.

## Übergänge

Jeder Wechsel hat einen Ort (Einzelheiten in **Bewegung**): Seiten über dem Tab zoomen aus ihrer Zeile und stapeln sich, Bildschirme im Fenster wachsen aus der angetippten Kachel und schrumpfen beim Zurück in sie, der Start öffnet sich als Kreis aus dem Knopf, nach dem Training setzt sich der Abschluss auf, beim Sichern gleitet das Fenster weg und das neue Workout leuchtet in „Zuletzt“. Steuerung: `WinStage` in `TrainingArea`.
