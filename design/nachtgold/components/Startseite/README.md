# Startseite

Die Startseite „Heute“ als fertige Referenz für die Umsetzung: Aufbau, Daten, Zustände und Bewegung, zusammengesetzt nur aus Komponenten dieses Systems.

Die Vorschau ist voll bedienbar. Ihr Code in `preview.html` ist die Vorlage: jede Fläche, jeder Abstand und jeder Übergang dort ist so gemeint.

## Ebenen (hinten nach vorn)

1. `Plasma` randlos auf `ground`.
2. Zoom-Ebene (`behindRef` für `ZoomTransition`), darin der Scrollbereich.
3. Scroll-Kante oben (`blur-edge`, blendet ab 46 px Scrollweg ein) mit eingeklapptem Titel „Heute“ in `headline`, weiche Unschärfe unten hinter der Tab-Leiste.
4. Glas: `GlassGroup` oben rechts (AyriAI als `AyriButton` mit goldenem Punkt bei Neuem, Profil), `LiveActivity` 98 px über dem Rand, `TabBar` 26 px über dem Rand.
5. `ZoomTransition` mit der Bereichs- oder Detailseite.
6. `AyriChat` als Ebene im Stil von Siri (Lichtrand, Eingabefeld aus Glas, Antworten als Karten; die Einschätzung des Tages als erste Karte mit „Neu“), `MorningTour` und `Settings` als Fenster.

Die Ebenen 2–3 und die Bereiche der anderen Tabs liegen in einer `TabStage` (eine Ebene je Tab, Übergang siehe **Bewegung.md**, „Bereich wechseln“).

Auf dem Tab „Training“ tritt `TrainingArea` an die Stelle der Inhaltsebene (siehe Seite **Training**), auf dem Tab „Ernährung“ `NutritionArea` (siehe Seite **Ernährung**), auf dem Tab „Tag“ `DayArea` (siehe Seite **Tag**).

## Inhalt in Reihenfolge

Seitenrand 16 px, Abstand 14 px, oben 58 px: die kleine Zeile steht auf Höhe des Schnellzugriffs.

1. Kopf (`ng-trtab-head`): Datum („Freitag, 6. November“, `meta` in `ink-soft`) oben links neben dem Schnellzugriff, darunter `title-large` „Heute“. Keine AyriAI-Zeile: die Einschätzung steht im Chat.
3. `RecoveryDial` (Erholung 78, öffnet die Seite **Erholung**), darunter `StatusPill` „Bereit für Intensität“.
4. Zwei `MetricCard`s nebeneinander, 178 px hoch: Belastung mit `LoadBars` (Ziel 12–15, öffnet die Seite **Belastung**) und Schlaf mit `StageBar` (öffnet die Seite **Schlaf**).
5. Darunter zwei weitere für den Tag bis jetzt, beide in `copper` wie alles, was Bewegung ist: **Kalorien** – verbrannt heute (Grundumsatz plus aktiv), „davon 527 aktiv“, `HourBars` mit den aktiven Kalorien je Stunde – und **Schritte** – „Ziel 10.000“, `GoalCurve` mit der Tagessumme gegen die Ziellinie.
6. `VitalsCard` – ersetzt die frühere HRV-Karte. Sechs Werte: Atemfrequenz, Ruhepuls, HRV, VO₂max, Blutsauerstoff, Hauttemperatur.
7. `SessionCard` „Intervalle 6 × 800 m“, unten der goldene Schieber „Zum Starten schieben“ (`SlideToConfirm`).

Unten 128 px Luft, während ein Training läuft 200 px (Live-Leiste).

## Daten

- Vitalwerte als `VitalItem` (siehe `index.d.ts`): Wert, persönlicher Normalbereich `low`/`high`, Skala `min`/`max`, Verlauf der letzten 12 Nächte (VO₂max: 12 Wochen) mit Labels, Ø. Die Kopfzeile „5 von 6 im Normalbereich“ zählt die Karte selbst.
- Der Normalbereich kommt aus der persönlichen Basislinie (z. B. Ø ± Streuung der letzten 30 Tage), nicht aus Lehrbuchwerten.
- Die Werte in der Vorschau sind Beispiele.

## Zustände und Bewegung

- **Eintritt:** `.ng-enter` an jedem Block, `ng-enter-out` bis zum ersten Frame, Versatz 75 ms je Block; nach 1,9 s fallen alle Verzögerungen weg.
- **Zifferblatt antippen:** `ZoomTransition` mit dem Zifferblatt als Quelle zur Seite `RecoveryPage` (siehe Seite **Erholung**): vereister Kreis wächst aus dem Zifferblatt, Plasma wird jade.
- **Schlaf-Karte antippen:** `ZoomTransition` mit der Karte als Quelle zur Seite `SleepPage` (siehe Seite **Schlaf**): Label, Wert, Score und Phasenleiste fliegen, Plasma wird `moon`.
- **Belastungs-Karte antippen:** `ZoomTransition` mit der Karte als Quelle zur Seite `LoadPage` (siehe Seite **Belastung**): Label, Wert und „Ziel 12–15“ fliegen, Plasma wird `copper`.
- **Vitalwert antippen:** Zeile klappt auf, Graph zeichnet sich, Wert rückt zur Seite, das i erscheint.
- **i antippen:** `ZoomTransition` von der Zeile zur Detailseite. Währenddessen: Plasma im Ton des Werts (außerhalb des Bereichs `plasma-alert`), Tempo 0,55, Intensität 1,12; Tab-Leiste gleitet weg, die Glas-Knöpfe oben blenden aus. Zurück, Esc oder Wischen nach unten schließt; alles kehrt in die offene Zeile zurück.
- **Training starten:** Schieber nach rechts ziehen. Während des Ziehens heizt sich das Plasma auf (`onSlide`: heller, schneller, Richtung `copper`). Nach dem Einrasten: Plasma `copper`, Tempo 2,3, pulsiert; Live-Leiste mit Ring, Wiederholung und Pace; Pause in der Live-Leiste. Beenden durch Zurückschieben.
- **Tabs:** Heute, Training, Ernährung, Tag. „Körper“ ist gestrichen; was dort stand, steht als Vitalwerte auf Heute.
- **Tab Training:** Die Tab-Leiste wechselt auf Training, das Plasma wird `copper` (0,62, beim laufenden Training 0,9 und im Takt). `TrainingArea` meldet über `onState`, ob ein Fenster offen ist (dann gehen Tab-Leiste und Glas weg), ob ein Training läuft und ob ein erkanntes Training offen ist – dann trägt das Tab-Symbol einen Punkt (`TabBar dots`). Ein laufendes Training zeigt seine Live-Leiste auf jedem Tab.
- **Tab Ernährung:** Das Plasma wird `leaf` (0,6). `NutritionArea` meldet über `onState`, ob das Fenster zum Erfassen oder eine Seite offen ist; dann gehen Tab-Leiste und Glas weg. Die Beispieldaten (`NUTRI`) passen zum Tag: Frühstück, Mittag und Snack sind erfasst, das Abendessen ist offen, die Intervalle um 18:00 sind im Ziel eingerechnet.
- **Tab Tag:** Das Plasma folgt der gezeigten Tageszeit (`onState.tone`: `dawn`, `gold`, `moon`; 0,62). Ist ein Fenster oder eine Seite offen, gehen Tab-Leiste und Glas weg. „Training öffnen“ im Tag wechselt auf den Tab Training (`onTraining`). Im Prototyp lässt sich die Uhrzeit im Kopf antippen und simulieren (`simulate`).
- **Scrollen:** Plasma dimmt bis 50 % und neigt sich; Titel klappt ein. Das Plasma liegt in einer eigenen kleinen Komponente, damit Scrollen nicht die ganze Seite neu rendert.

## Noch offen

- Die Detailseiten der Vitalwerte. Gebaut sind Übergang und Kopf (`DetailHeader`); darunter steht ein Platzhalter.
- Der Schieber auf „Heute“ startet in der Vorschau noch die eigene kleine Simulation; in der App öffnet er dasselbe Trainingsfenster wie die Heute-Karte im Tab Training.
- Profil, Einstellungen (dort auch Maximalpuls, Trainingserkennung und Ziele-Archiv).

Im Prototyp spielt vor der Startseite der Auftakt (`LaunchSequence`, Baustein „App-Start“): `BOOT_MS` in der Vorschau ist die simulierte Ladezeit, 0 lässt ihn weg. Die Seite wird erst bei der Übergabe eingehängt und spielt dann ihren normalen Eintritt.
