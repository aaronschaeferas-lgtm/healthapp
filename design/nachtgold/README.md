Nachtgold ist ein dunkles, warmes System für eine iOS-Fitness-App: warmes Fast-Schwarz, Champagner-Gold als einzige Aktionsfarbe, ein lebendiges Plasma als Licht im Hintergrund und Apples Liquid Glass für alles, was bedient wird. Es soll sich anfühlen wie ein gutes Uhrwerk – ruhig, präzise, hochwertig – und nie wie ein Dashboard.

## Haltung

- **Ruhe vor Reiz.** Pro Ansicht eine Hero-Zahl, eine goldene Aktion, ein Plasma. Alles andere tritt zurück.
- **Licht statt Farbe.** Die Stimmung kommt aus dem Plasma, nicht aus bunten Flächen. Farbe trägt nur Bedeutung: jede Messgröße hat genau einen Ton.
- **Zahlen wie auf einem Zifferblatt.** Große Werte sind dünn (`numeral-xl`, `metric`), immer mit tabellarischen Ziffern.
- **Alles reagiert.** Jede Berührung bekommt eine Antwort – Karten sinken ein, Glas federt, das Plasma glüht unter dem Finger.

## Ebenen

Von hinten nach vorn, nie vermischt:

1. **Plasma** – `Plasma`, randlos hinter allem, auf `ground`.
2. **Inhalt** – Karten aus `material` mit `blur-material` und `shadow-material`. Inhalt ist nie Glas.
3. **Funktion** – Liquid Glass (`glass`, `blur-glass`, Glanzkante aus `glass-rim`): Tab-Leiste, Glas-Knöpfe, Live-Leiste. Glas liegt nie auf Glas.
4. **Blatt** – `Sheet` aus `glass-sheet`, darunter `dim`.
5. **Detailseite** – zoomt aus ihrer Zeile (`ZoomTransition`) auf `zoom-page` mit `blur-zoom`; die Ansicht dahinter weicht zurück und vereist.

## Farbe

- Hintergrund `ground`; deckend `surface`, sonst immer `material` über dem Plasma.
- Text: `ink` für alles Wichtige, `ink-body` für Fließtext im Blatt, `ink-soft` für Nebentext direkt auf dem Plasma (mit `scrim` darunter), `ink-muted` für Einheiten und Ziele auf `material`.
- **Gold:** `gold` ist die eine Fläche pro Ansicht – auf der Startseite der Knopf des Schiebers zum Starten (`SlideToConfirm`), sonst der `PlayButton`; dazu Fortschritt und Fokus. Als Text und Linie `gold-light`, auf Gold immer `on-gold`.
- **Töne der Messgrößen** (Punkt und Grafik im Ton, Werte als Text in der `-light`-Variante):
  - Erholung `jade` / `jade-light`
  - Belastung, Training und Aktivität (Kalorien, Schritte) `copper` / `copper-light`; die Pulszonen werden von Zone 1 bis 5 kräftiger (`copper` 30 / 50 / 74 %, `copper`, `copper-light`), der Zielbereich ist ein gestricheltes `copper`-Band
  - Schlaf `moon` / `moon-light`, Phasen `stage-deep`, `stage-core`, `stage-rem`, `stage-awake` – die Phasenfarben färben auch die Nachtlinie und die Schlaf-Bausteine
  - HRV und AyriAI-nahe Werte `gold` / `gold-light`
  - Tag: die Tageszeit färbt das Plasma – morgens `dawn` / `dawn-light` (Apricot, `plasma-dawn`), tagsüber Gold, abends `moon`; erledigt ist `jade`
  - Ernährung `leaf` / `leaf-light` (helles Oliv, Plasma `plasma-leaf`); die Makros sind drei Stufen davon: Eiweiß `macro-protein`, Kohlenhydrate `macro-carbs`, Fett `macro-fat`. Über dem Kalorienziel wird es `copper`, nie `alert`
  - Vitalwerte: Atmung und Blutsauerstoff `moon`, Ruhepuls `jade`, HRV `gold`, VO₂max und Hauttemperatur `copper` – nur in ihren Graphen.
- **Auffällig:** `alert` / `alert-light` nur für einen Wert außerhalb seines Normalbereichs – Punkt, Linienteil, Zahl und das Wort („erhöht“, „niedrig“). Nie als Akzent, nie ohne das Wort. Auf der Detailseite eines auffälligen Werts wird das Plasma `plasma-alert`.
- Listen bleiben farblos: Werte in `ink`, Bereichsbalken aus `range-groove` und `range-normal`. So fällt der eine auffällige Wert sofort auf.
- **Zonen eines Scores:** `zone-high` (jade, ab 67), `zone-mid` (neutral, 34–66), `zone-low` (copper, unter 34). Niedrig ist warm, nicht alarmierend; `alert` bleibt für auffällige Messwerte und Abzüge.
- Kein Violett, keine Verlaufsflächen außer dem Plasma, keine bunten Karten.

## Typografie

Eine Familie (`sans`): SF Pro auf Apple-Geräten, Inter als Ersatz.

- `title-large` für den Seitentitel („Heute“), klappt beim Scrollen in `headline` in der Leiste ein.
- `numeral-xl` für die eine Hero-Zahl, `numeral-l` im Blatt, `metric-l` und `metric` in Karten.
- `eyebrow` für Kartenlabels in Versalien mit Tonpunkt (`Eyebrow`).
- `title` für Kartentitel, `section-title` für Listen-Karten („Vitalwerte“), `vital-value` für Werte in Listenzeilen, `body` für Sätze, `callout` für Pills und Phasen, `meta` für Einheiten, `tab-label` unter Tab-Icons.
- Hierarchie über Größe und Gewicht, nicht über blassere Farben – besonders auf Glas.

## Abstände und Radien

- Seitenrand `space-l` (16 px), zwischen Abschnitten `space-m`, im Kartenraster `space-s`.
- Karten innen `space-l` (halb) oder `space-xl` (breit), Blatt innen `space-2xl`.
- Radien: Karten `radius-card`, AyriAI-Zeile `radius-insight`, Chips `radius-chip`, Blatt `radius-sheet`, Kapseln und Kreise `radius-full`.
- Innere Flächen sind konzentrisch: Eine Zeile mit 6 px Abstand in einer Karte mit 26 hat Radius 20.
- Tab-Leiste `space-3xl` über dem unteren Rand, Live-Leiste 98 px.

## Material und Glas

- **Material:** `material` + `blur-material` + `shadow-material` (Lichtkante oben, Haarlinie, weicher Schatten). Für alles, was man liest.
- **Glas:** `glass` + `blur-glass` mit Sättigung, Glanzkante aus `glass-rim`/`glass-rim-soft`, Lichtfleck `glass-sheen`, Schatten `shadow-glass`. Nur für das, was man bedient; drückt sich nach außen (1,06) und federt.
- **Scroll-Kante:** Unter der eingeklappten Titelleiste liegt eine Unschärfe mit `blur-edge`, die nach unten ausläuft; der große Titel steht auf `scrim`.
- Bei „Transparenz reduzieren“ werden Material und Glas deckend (`material-solid`, `glass-solid`) – das erledigt `bundle.css`.

## Ikonografie

Eigene Strich-Icons (`Icon`): 24er-Raster, Strich 1,8–1,9, runde Enden. Play, Pause und Stop gefüllt. AyriAI hat kein Icon, sondern den `AiOrb`. Keine Emoji.

## Sprache und Inhalte

- Du-Form, kurze Sätze, kein Ausrufezeichen. AyriAI erklärt erst die Zahl und nennt dann eine konkrete Handlung: „Deine HRV liegt 9 ms über dem Schnitt … Halte die 800er bei 4:05–4:15.“
- Zahlen deutsch: Dezimalkomma („8,7“), Tausenderpunkt („8.412“), Spannen mit Halbgeviertstrich („12–15“), „Ø“ für Schnitt, „×“ für Wiederholungen („6 × 800 m“), Zeit als „7:42 h“.
- Labels kurz und mit Mittelpunkt: „HRV · 12 Nächte“, „52 min · Zone 4“.
- Knöpfe als Verb und Objekt: „Training starten“, „Details öffnen“.
- Schieber sagen, was zu tun ist: „Zum Starten schieben“, „Zum Beenden schieben“.

## Barrierefreiheit

- `ink` auf `ground` 17,9:1, `ink-muted` auf `surface` 6,8:1, `on-gold` auf `gold` 8,4:1, `gold-light` auf `ground` 12,4:1; die `-light`-Töne auf `surface` zwischen 9:1 und 12,5:1, `alert-light` 9,1:1.
- Auffällige Werte tragen immer ihr Wort; der Bereichsbalken hat ein aria-label mit Wert, Bereich und Status.
- Text direkt auf dem Plasma nur ab `title-large` oder mit `scrim`/`scrim-pill` darunter; Fließtext immer auf `material`.
- Fokus: 2 px `focus` mit 3 px Abstand.
- Tonfarben unterscheiden sich auch in der Helligkeit; jede Grafik hat ein Label mit dem Wert als Text.
- „Bewegung reduzieren“: Plasma steht, Zahlen stehen sofort, alle Übergänge entfallen. „Transparenz reduzieren“: deckende Flächen.

## Komponenten benutzen

Die Komponenten liegen in `components/bundle.js` als `window.Nachtgold` und brauchen React 18 auf der Seite; Styles in `components/bundle.css`. Eine Ansicht setzt sich so zusammen: `Plasma` hinten, darüber die `TabStage` mit einer Ebene je Tab; auf „Heute“ eine scrollende Inhaltsebene mit `RecoveryDial`, `MetricCard`s (Belastung, Schlaf, Kalorien, Schritte), `VitalsCard` und `SessionCard`, darüber `GlassGroup` oben rechts (AyriAI als `AyriButton`, Profil), `LiveActivity` und `TabBar` unten, dann `Sheet` (auch der Chat `AyriChat`), ganz vorn `ZoomTransition` mit `DetailHeader`. Wie sich das alles bewegt, steht im Abschnitt **Bewegung**.

**Seiten:** Die Startseite „Heute“ liegt fertig zusammengesetzt unter `components/Startseite/` – Vorschau zum Ausprobieren, `preview.html` als Vorlage für die Umsetzung, `README.md` mit Aufbau, Daten und Zuständen.

**Bereichsseiten:** Die größeren Bereiche bekommen eigene Unterseiten, die aus ihrem Element auf der Startseite heranzoomen: **Erholung** (`components/Erholung/`, Inhalt als `RecoveryPage`), **Schlaf** (`components/Schlaf/`, `SleepPage`) und **Belastung** (`components/Belastung/`, `LoadPage`).

**Trainingsbereich:** Der Tab „Training“ mit Trainingsfenster, Ziel und Verlauf liegt fertig als `TrainingArea` unter `components/Training/`. Jeder Screen hat eine eigene Vorschau in der Gruppe „Training“. Struktur, Regeln für Live-Screens und die Liste, wo jede bisherige Funktion landet, stehen in **Training.md**. Kurz: Der Tab beantwortet „Was steht heute an?“ mit einer Heute-Karte und einer Aktion. Trainings laufen in einem eigenen Fenster über der App, Live ist OLED-schwarz, beendet wird immer durch Halten. Jeder Wechsel hat einen Ort: Seiten zoomen aus ihrer Zeile, Bildschirme im Fenster wachsen aus der Kachel. Seit dem 8. November hat jeder Trainings-Screen ein eigenes Gefühl: die heutige Einheit als Bühne mit ihrer Form (`TodayStage`, `SessionShape`), die Woche als Medaillen (`WeekMedals`), das Ziel als Weg (`GoalJourney`) und Bestwerte als Momente (`MomentCard`); siehe „Ausdruck und Ordnung“ in **Training.md**.

**Ernährung:** Der Tab „Ernährung“ mit dem Fenster zum Erfassen und den Seiten Mahlzeit, Nährwerte und Verlauf liegt fertig als `NutritionArea` unter `components/Ernaehrung/`. Jeder Screen hat eine eigene Vorschau in der Gruppe „Ernährung“. Funktionen, Rechnung und Regeln stehen in **Ernaehrung.md**. Kurz: Der Tab beantwortet „Wie viel ist heute noch frei?“ mit einer Zahl und einer Aktion („Essen erfassen“). Erfasst wird an einer Stelle, per Suche, Foto, Barcode, Sprache oder nur Kalorien. Mahlzeiten zoomen zu ihrer Seite, nach jedem Eintrag gibt es „Rückgängig“.

**Tag:** Der Tab „Tag“ liegt fertig als `DayArea` unter `components/Tag/`. Er führt durch die Tageszeit, die gerade dran ist: oben der Tagesring mit der einen Zeit, die jetzt zählt (Losgehen, nächster Beginn, ins Bett) und den Terminen als Punkten, darunter die Schritte der Phase – morgens Erledigen, Einpacken, Losgehen; tagsüber die Termine; abends Tag abschließen, richten, vor dem Schlafen, Wecker. Offen ist immer nur der Schritt, der dran ist. Im Kalender werden Termine im Planer gezogen und verschoben. Jeder Screen hat eine eigene Vorschau in der Gruppe „Tag“; Funktionen, Rechnung und Regeln stehen in **Tag.md**.

**Ein Ring oben in jedem Tab:** Wie das Zifferblatt auf „Heute“ (270°, 60 Striche, Bezel, Marke mit Schein) steht oben in Training, Ernährung und Tag ein Ring aus `TabDial`: Training die Woche Mo–So mit den geplanten Einheiten als Punkten (`WeekDial`), Ernährung die Kalorien mit den Mahlzeiten als Punkten, Tag der Tag vom Aufstehen bis ins Bett mit den Terminen als Punkten (`DayDial`). Darunter Kapseln auf `scrim-pill` statt einer Karte.

**Kopf jedes Tabs** (`ng-trtab-head`): oben links auf Höhe des Schnellzugriffs die kleine Zeile (Datum, Woche), direkt darunter der große Titel, beide bündig am Seitenrand (16 px). Rechts neben dem Titel ist Platz für genau eine Sache (`ng-trhead-aside`): in Ernährung die Tagesauswahl (so viele Tage, wie passen, seitlich scrollbar, der gewählte Tag mittig), in Training die Mitteilung „Training erkannt“.

**App-Start:** Beim Start spielt der Auftakt (`LaunchSequence`), bis die Daten da sind. Er zeigt keine Werte, keine Ringe und keinen Fortschritt: Ein Lichtband zieht mit Schwung durch den Schirm, dazu erscheinen große Sätze in Worten („Deine Nacht war ruhig.“), jeder einmal und in eigenem Ton. Am Ende fegt ein Lichtstreif über den Schirm und gibt die Startseite frei. Einzelheiten im Baustein „App-Start“ und in „Bewegung“.

**Abläufe** (Morgen-Tour, Check-in, Wochenplan …) sind Fenster über dem Tab mit gemeinsamer Sprache: ein großer Satz in Worten führt (`SayLine`), darunter die Werte in einer Karte, Fragen über die Gefühls-Skala (`FeelScale`), eine goldene Aktion unten, nichts läuft von selbst weiter. Entworfen ist die Morgen-Tour (`MorningTour`); siehe Seite „Abläufe“.

**AyriAI** hat keine Zeile mehr in den Tabs und kein Blatt: Ein Tipp auf den Orb oben rechts legt AyriAI als Ebene über alles, im Stil von Siri (`AyriChat`). Ein Lichtrand läuft um den ganzen Schirm, die Seite dahinter wird dunkel und unscharf, unten liegt das Eingabefeld aus Glas, darüber stehen die Antworten als Karten. Die Einschätzung des Tages ist die erste Karte; am Orb zeigt ein goldener Punkt, dass etwas Neues da ist (`AyriButton`). Siehe Seite „Abläufe“.

**Einstellungen** (`Settings`) öffnen über das Profilbild oben rechts: Profil, Pause und acht Bereiche mit Kurzfassung, jeder Bereich eine eigene Seite. Siehe Seite „Abläufe“.

**Bereichswechsel:** Die Tabs liegen in einer `TabStage`. Wer unten wechselt, sieht den alten Bereich leicht gegen die Richtung gleiten und ausblenden, der neue kommt aus der Richtung des Tabs, seine Blöcke steigen nacheinander auf und sein Ring leuchtet neu auf; das Plasma gleitet in den Ton des Bereichs. Details in **Bewegung.md**.

**So entsteht jede Unterseite:**

- **Eine Aussage je Bildschirm.** Der erste Bildschirm steht allein: Titel, eine harte Zahl, ein Satz, was sie heute heißt, und ein Bild (Zifferblatt, Nachtlinie). Der nächste Abschnitt ragt nicht herein (`ng-page-first`). Das gilt, wenn ein Bild den Bildschirm füllt. Seiten ohne solches Bild (die Trainingsseiten) bleiben kompakt: Kopf, Zahl, Satz, Werte, darunter direkt der Inhalt – nie leerer Raum, nur um den Bildschirm zu füllen.
- **Zahlen nur auf Nachfrage – außer der Antwort der Seite.** Was man dort nachschauen will, steht direkt da (beim Schlaf die Dauer jeder Phase). Zeilen sagen ihr Urteil in Worten („etwas besser als üblich“); Teilwerte, Gewichte, Punkte, Daten und Uhrzeiten erscheinen erst beim Aufklappen oder Abfahren. Abzüge bleiben als Zahl sichtbar, weil sie selten sind.
- **Überschriften benennen etwas**, keine Fragen: „Was den Wert ausmacht“, „Schlafenszeit“, „Letzte 30 Nächte“.
- **Kurz.** Etwa 60–80 Wörter je Bildschirm; ein Satz pro Abschnitt, nicht drei.
- **Keine Bildunterschriften** unter Diagrammen. Quelle, Basis und Zeitpunkt stehen in einer Fußzeile ganz unten (`ng-page-foot`).
- **Die Rechnung klappt auf** (`Disclosure` „So wird … berechnet“), statt die Seite zu verlängern.
- **Bewegung nur, wenn jemand etwas tut:** Öffnen, Aufklappen, Abfahren. Nichts blendet beim Scrollen ein.

**Scores erklären:** Ein normaler Tag ist 70, nicht 50 – jede Skala zeigt „Normal 70“. Bei der Belastung (0–21, nicht linear) ist der Zielbereich der Bezugspunkt. Begründungen nennen erst den größten Baustein, dann Abzüge mit Namen („Atemfrequenz erhöht −5“); die Rechnung steht aufgeklappt in einer kleinen Zeile je Baustein.

---
