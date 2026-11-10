# Training

Der Trainingsbereich im Nachtgold-System: Tab „Training“, das Trainingsfenster (Start, Einrichtung, Countdown, Live, Abschluss), Ziele und Verlauf. Grundlage ist die Übergabe „Redesign Trainingsbereich“ vom 7. November 2026. Die Funktionen sind unverändert, neu sind Oberfläche, Struktur und Abläufe. Gestaltet ist alles nach Nachtgold und den Regeln für Unterseiten, nicht nach der Optik von Vela.

Überarbeitet am 7. November 2026 nach Rückmeldung: kompakte Köpfe statt leerer erster Bildschirme, Übergänge für alle Unterseiten und Fensterwechsel, Taste-Review aller Screens (siehe „Review“ unten).

Die durchspielbare Fassung ist die Seite **Training** (dazu im Prototyp über die Tab-Leiste). Jeder Screen hat außerdem eine eigene Vorschau in der Gruppe „Training“.

## Struktur in fünf Sätzen

1. **Der Tab beantwortet eine Frage: Was steht heute an?** Der erste Bildschirm zeigt die Heute-Karte mit genau einer Aktion (Schieber wie auf der Startseite) und darunter die Woche.
2. **Gestartet wird an einer Stelle.** Die Heute-Karte startet, was geplant ist; „Anderes Training“ öffnet die Auswahl. Vorlagen stehen nicht mehr doppelt im Tab.
3. **Ein Ziel, eine Karte.** Die Zielkarte wächst per Zoom zur Zielseite; dort steht alles: Plan, Prognose, Woche, Meilensteine, Vorschläge. Event-Tag und Ergebnis nehmen den Platz der Heute-Karte ein.
4. **Das Training läuft in einem eigenen Fenster über der App.** Es lässt sich minimieren und ist über die Live-Leiste von jedem Tab erreichbar. Live ist OLED-schwarz, mit einem Hauch Kupfer-Plasma im Herzschlag.
5. **Zahlen dort, wo man sie sucht.** Live zeigt eine riesige Zahl. Der Abschluss zeigt eine Zahl, einen Satz und drei Werte auf dem ersten Bildschirm, der Rest steht in Abschnitten darunter. Der Verlauf ist vollständig, nach Wochen gruppiert.

## Was die Struktur löst (aus „Bekannte Schwächen“)

| Schwäche | Lösung |
|---|---|
| 1. Kein echter Verlauf | `WorkoutsPage` zeigt alle Wochen, gruppiert, mit Filter und „Ältere Wochen laden“. |
| 2. Vorlagen nicht bearbeitbar | `TemplatesPage`: Bearbeiten und Sortieren (Vorschlag). Übungen bleiben Freitext, einen Katalog gibt es weiterhin nicht. |
| 3. Wochenziel doppelt, uneinheitlich | Eine Quelle: `WeekStrip` und `WeekSummary` lesen dieselben Wochendaten inklusive Pause, im Tab wie in „Alle Workouts“. |
| 4. Start an drei Stellen | Heute-Karte (eine Aktion) → sonst „Anderes Training“ → Auswahl. Vorlagen-Kacheln im Tab entfallen, sie stehen in der Auswahl und im Verlauf. |
| 5. Ziel-Elemente verstreut | `GoalCard` im Tab → Zoom zu `GoalPlan`. Event-Tag und Ergebnis im Platz der Heute-Karte. `GoalHomeCard` kann entfallen. |
| 6. Kraft ohne Sperre, anderes Beenden | Kraft-Live bekommt Sperre und „Halten zum Beenden“ wie Cardio (Vorschlag). |
| 7. Altlasten | `TrainingAvatarCard` (Rang) und Hintergrund-Leuchten nach Typ werden nicht übernommen. |
| 8. Eine Typfarbe | Typen unterscheiden sich über eigene Symbole (Laufen, Rad, Gehen, Schwimmen, HIIT, Mobility, Kraft, Sonstiges). Die Farbe bleibt Kupfer, denn Kupfer heißt Training und Belastung. |
| 9. Abschluss überladen | Erster Bildschirm: Hauptwert, Satz, drei Werte, Route. Darunter Kennzahlen, Zonen, Splits, Eindruck. Korrekturen sind eingeklappt. |

## Ausdruck und Ordnung (8. November 2026)

Die erste Fassung war funktional, aber jede Karte hatte dasselbe Gewicht. Die Überarbeitung gibt jedem Bildschirm ein Gefühl, das zur Sache passt, und dem Tab eine feste Reihenfolge.

- **Vorfreude – Heute als Bühne (`TodayStage`):** Die heutige Einheit steht als Name in `copper-light` und große, dünne Zahl („Intervalle / 6 × 800 m“). Darunter liegt ihre **Form** (`SessionShape`): Einlaufen, sechs Belastungen, Trabpausen und Auslaufen als leuchtende Balken. Beim Schieben glühen die Belastungen nacheinander auf, und der Kupferschein der Karte wird heller. Darunter Start, Dauer und Pace, die Bereitschaft aus der Erholung und der Schieber.
- **Stolz – die Woche als Ring (`WeekDial`):** Wie das Zifferblatt auf „Heute“: 270° für Mo–So, die Striche leuchten in Kupfer bis heute, die Marke mit Schein steht auf heute. Geplante Einheiten sitzen als Punkte auf dem Ring – erledigt Kupfer gefüllt, verpasst gestrichelt, geplant hohl, Schlüssel-Einheit mit goldenem Punkt; die Tage stehen außen. In der Mitte „DIESE WOCHE“, groß „2/4“, „noch 2 offen“. Darunter Kapseln „6 Wochen in Folge“ und „Woche planen“. `WeekMedals` bleibt für die Wochenseite.
- **Ziel vor Augen – das Ziel als Weg (`GoalJourney`):** „30 Tage“ groß, dazu ein Weg von der Startzeit (57:30) zur Zielzeit (55:00). Er zeigt erreichte Meilensteine mit Haken, das Rennen als Fahne und „W5“ als goldenen Punkt: hier bist du. Der gegangene Teil leuchtet von Kupfer nach Gold und zeichnet sich beim Öffnen. Derselbe Weg steht groß oben auf der Seite **Zielplan**.
- **Anerkennung – Momente (`MomentCard`):** Der jüngste Bestwert steht in „Zuletzt“ über der Liste, als goldene Medaille mit Wert („Bankdrücken 82,5 kg × 7“). Ein Lichtschein läuft einmal darüber. Im **Abschluss** werden Bestwerte und „Ziel erreicht“ zu solchen Momenten, und die große Zahl glänzt einmal golden. In **Entwicklung** fasst ein Moment die Bestwerte des Zeitraums zusammen, im Workout steht er bei einem Bestwert.
- **Ordnung im Tab:** Kopf (Woche · Phase), dann **Diese Woche** ganz oben als Ring mit Kapseln, direkt darunter **Heute** zugeklappt in einer Karte (Art, Name, Zahl, „18:00 · 50 min · 4:05–4:15 /km“). Ein Tipp klappt Heute auf: Form der Einheit, Start, Dauer, Pace, Bereitschaft, Schieber, „Danach“, ⓘ und „Anderes Training“. Danach Dein Ziel, Zuletzt. Läuft gerade, krank, erledigt und Event-Tag stehen als eigene Karte darunter. „Training erkannt“ ist eine Mitteilung oben links.
- **Mitteilungen gehören nicht zur Übersicht:** „Training erkannt · gestern · 45 min“ steht als Glas-Kapsel im Kopf rechts neben dem Titel „Training“, mit goldenem Punkt; Tippen öffnet „Training übernehmen“. Nach dem Übernehmen verschwindet sie.
- **Bewegung nur auf Handlung:** Balken steigen, Ringe zeichnen sich, der Weg wächst und der Schein läuft, wenn eine Ansicht geöffnet wird. Beim Scrollen bewegt sich nichts. Bei „Bewegung reduzieren“ steht alles sofort.

## Regeln für Trainings-Screens

- **Eine Aktion in Gold je Ansicht:** Schieber auf der Heute-Karte, „Intervalle starten“ in der Plan-Karte, „Lauf starten“, „Satz fertig“, „Training sichern“, „Plan erstellen“, „Plan übernehmen“. Alles andere sind Textknöpfe, Chips oder Glas.
- **Live:** reines Schwarz, Glas nur für die Steuerung (Minimieren, Sperre, Runde, Pause, Halten). Der Hauptwert ist 104 px dünn, die Arbeitsphase erscheint in `copper-light`.
- **Beenden immer durch Halten** (0,8 s, der Ring füllt sich in Gold, die Haptik steigt an, am Ende rigid). Entsperren durch 1 s Halten.
- **Bewegung:** Jeder Wechsel hat einen Ort. Seiten über dem Tab zoomen aus ihrer Zeile, Bildschirme im Fenster wachsen aus der Kachel, der Start öffnet sich als Kreis aus dem Knopf, nach dem Training setzt sich der Abschluss auf. Linien zeichnen sich und Balken wachsen einmal beim Öffnen, nie beim Scrollen. Alle Zeiten stehen in **Bewegung**.
- **Kopf und Zahl sind kompakt:** Kicker, Titel, die eine Zahl, ein Satz und drei bis vier Werte; der Inhalt folgt direkt darunter. Trainingsseiten haben kein Bild, das einen leeren ersten Bildschirm füllen könnte – darum kein Auffüllen bis zum Rand.
- **Pulsieren** nur im echten Takt: Herz und Puls-Punkt im Tempo der bpm, der Halo bei „jetzt“.
- **Haptik:** Satz fertig = kräftig. Intervall- oder Phasenwechsel = 2 × mittel (auch gesperrt). Halten = steigend, dann rigid. Bestwert = Erfolg. Split = kurz doppelt.
- **Farben:** Kupfer für Training, Pulszonen und Belastung. Jade für „erholt“, „erledigt“ und „passt“. `alert` nur für Verwerfen, Löschen und Fehler. Gold für Bestwert, Ziel und heute. Vela-Begriffe: Ember → `copper`, Tide → `jade`/`moon`, Critical → `alert`, Chalk-Primär → `gold`.
- **Texte:** Du-Form, keine Ausrufezeichen. Überschriften benennen etwas, Fragen sind keine Überschriften („Was war es?“ wird zu „Art“). Zahlen deutsch, echtes Minus.

## Screens und Zustände

| Screen | Vorschau | Komponente | Zustände in der Vorschau |
|---|---|---|---|
| Tab Training | **Training**, **HeuteKarte**, **ZielKarten** | `TrainingTab`, `TodayCard`, `WeekStrip`, `GoalCard`, `DetectedBanner` | Ziel-Einheit, Tauschen, Vorlage, freier Tag mit und ohne Vorlagen, läuft, krank, erledigt, Event-Tag, Ergebnis, ohne Ziel, Wochenziel-Frage, leer „Noch keine Workouts“ |
| Training starten | **TrainingStarten** | `StartPicker` | mit und ohne Plan-Karte, Puls und GPS in je vier Zuständen |
| Cardio-Einrichtung | **CardioEinrichtung** | `CardioSetup` | 7 Typen, Ziel-Einheit, alle Zielarten, Laufband/Indoor ohne Karte |
| Countdown | **Countdown** | `Countdown` | 3 · 2 · 1 · Los, Überspringen |
| Cardio-Live | **CardioLive** | `CardioLive` | Distanz, Zeit, Zone, Intervalle, Bahnen, offen; Pausiert, Auto-Pause, Sperre, Split-Toast, Puls getrennt, ohne Puls |
| Kraft-Live | **KraftLive** | `StrengthLive` | Satz, Pause, Pause vorbei, Bestwert, leer, alles erledigt, ohne Puls, Übungs-Auswahl |
| Nach der Ziel-Einheit | **ZielEinheitGeschafft** | `GoalReview` | |
| Abschluss | **Abschluss** | `WorkoutSummary` | Cardio, Kraft, HIIT, unter 60 s, Ernährungshinweis ab 400 kcal, Korrekturen |
| Ziel anlegen | **ZielAnlegen** | `GoalForm` | Lauf, Kraft, eigenes; drei Einschätzungen; Datum & Name |
| Plan wird erstellt | **PlanWirdErstellt** | `GoalPlanLoading` | mit KI, Regelplan, Abbrechen nach 6 s |
| Plan / Zieldetail | **Zielplan** | `GoalPlan` | Detail, Übernehmen mit Konfetti und Wochenplan-Szene, hinter Plan mit Vorschlägen |
| Alle Workouts | **AlleWorkouts** | `WorkoutsPage` | Filter, leer, ältere Wochen |
| Workout-Detail | **WorkoutDetail** | `WorkoutDetail` | Kraft, Lauf, Import; Abschnitte nur mit Daten |
| Übung | **Uebung** | `ExerciseDetail` | |
| Entwicklung | **Entwicklung** | `DevelopmentPage` | 4 W, 3 M, 6 M, 1 J |
| Vorlagen | **Vorlagen** | `TemplatesPage` | Liste, bearbeiten, neu, löschen |
| Training übernehmen | **TrainingUebernehmen** | `AdoptSheet` | |
| Nachtragen | **Nachtragen** | `LogPage` | Erkennen, Puls suchen, gefunden, keine Werte |

Bausteine: **TrainingEingaben** (`Segmented`, `ChipRow`, `Stepper`, `Toggle`, `OptionRow`, `HoldButton`, `SensorPill`, `WeekStrip`, `WorkoutRow`). Ganzer Ablauf mit Zustand und Simulation: `TrainingArea`.

## Wo jede Funktion landet

✓ = gebaut wie bisher · **neu** = Vorschlag · **verschoben** = an anderer Stelle · **Logik** = Verhalten der App ohne eigene Oberfläche, unverändert

### Einstiege und Rahmen (§2)

| Funktion | Neu |
|---|---|
| Trainingsfenster über der App, minimierbar, Live-Leiste führt zurück | ✓ `TrainingArea` – Fenster gleitet hoch, Minimieren mit Pfeil, Live-Leiste über der Tab-Leiste auf jedem Tab |
| Höchstens ein Training; jeder Start öffnet das laufende | ✓ Heute-Karte zeigt „Läuft gerade · Fortsetzen“; Logik |
| „Training wiederhergestellt“ nach Neustart | ✓ Hinweiszeile in Live (`live.notice`) |
| Heute: Jetzt-Slot (erkannt, läuft, geplant) | unverändert auf Heute |
| Heute: Tagesziel „Training diese Woche“ → Tab | unverändert |
| Mitteilungen (Erinnerung, erkannt, Ziel, Event-Tag, Studio) | Logik, unverändert |
| AyriAI-Chat: Ziel anlegen mit Vorbelegung | ✓ `GoalForm initial` |
| AyriAI-Chat: Nachtrag-Entwurf | ✓ `LogPage` |
| Punkt am Tab-Symbol bei offenem erkanntem Training | ✓ `TabBar dots` |
| Live-Leiste: Typ, Zeit, Puls, Pausiert, Tippen → Live | ✓ `LiveActivity`; Wischen zum Ausblenden bleibt Verhalten der Leiste |
| Studio-Leiste „Im Studio angekommen“ mit Start/Andere | Logik, unverändert; sie erscheint als Live-Leiste mit Start (hier nicht nachgebaut) |

### Tab Training (§3)

| Funktion | Neu |
|---|---|
| Kopf „Training“, „Woche 45 · 2 von 4 Einheiten“, „· Ziel pausiert“ | ✓ Kopf; ist das Ziel erreicht: „Wochenziel erreicht · 5 Einheiten“ |
| Knopf „Neues Ziel“ | **verschoben** in den Abschnitt „Dein Ziel“ (+ Neues Ziel) bzw. in die leere Ziel-Zeile |
| Ziel-Zeile ohne Ziel (gestrichelt) | ✓ `GoalCard goal={null}` |
| Ziel-Karten (höchstens Lauf + Kraft/eigenes) mit Event, Datum, Titel, Countdown, Phasenleiste, Woche · Phase, Prognose | ✓ `GoalCard`, `PhaseBar` |
| Tippen → Zieldetail | ✓ Zoom zu `GoalPlan` |
| Ankunfts-Animation nach „Plan übernehmen“ | ✓ Zielkarte leuchtet einmal golden |
| Frage „Ziel-Läufe zählen zum Wochenziel“ | ✓ `WeekPrompt` |
| Heute-Karte: läuft, krank, Ziel-Einheit, Vorlage, freier Tag mit/ohne Vorlagen | ✓ `TodayCard` |
| Primärknopf je Art („Intervalle starten“ …) | ✓ als Schieber „Zum Starten schieben“, Bezeichnung je Art als aria-label und in der Plan-Karte |
| „Tauschen“ bei Erholung unter 50 | ✓ |
| „Anderes“ | ✓ „Anderes Training“ |
| Zeile „Danach · Vorlage“, ⓘ-Begriffserklärung | ✓ |
| Erholungssatz (hoch/mittel/niedrig) | ✓ ohne Prozentzeichen, weil Erholung ein Score ist |
| Zustand „heute erledigt“ | **neu** |
| Erkannt · gestern mit Badge, Tippen → Übernehmen | ✓ `DetectedBanner` ganz oben |
| Diese Woche Mo–So mit sechs Zuständen und Zusammenfassung | ✓ `WeekStrip` |
| „Planen“ → Wochenplanung | ✓ Link (Ablauf nicht Teil dieses Redesigns) |
| Vorlagen-Kacheln (Tippen startet), Bearbeiten, Neue Vorlage | **verschoben**: Start in „Training starten“ (Kraft) und im Karussell in „Alle Workouts“; Bearbeiten und Neu in `TemplatesPage` |
| Zuletzt: 3 Workouts, „Alle“, „Entwicklung“, Leerzustand | ✓ |

### Training starten (§4)

| Funktion | Neu |
|---|---|
| Kopf mit Datum, Uhrzeit, Titel, Schließen | ✓ `StartPicker` |
| Status-Pillen Puls (4 Zustände) und GPS (4 Zustände), Tippen → Puls verbinden | ✓ `SensorPill` |
| Vorwärmen von Puls und GPS | Logik |
| Plan-Karte mit AyriAI, Regelsatz, Startknopf | ✓ |
| Kraft: Vorlagen-Raster, „Frei“, „Vorlagen bearbeiten“ | ✓ |
| Cardio: 7 Kacheln mit Untertitel | ✓ eigene Symbole je Typ |
| Wiederholen (direkt in den Countdown) | ✓ |
| Nachtragen | ✓ |

### Cardio (§5)

| Funktion | Neu |
|---|---|
| Kopf: Zurück, Typ, Puls-Pille | ✓ `CardioSetup` |
| Ziel-Banner bei Ziel-Einheit mit Vorgabe, Zone, Zusatz, Pace-Plan, ⓘ | ✓ `GoalBanner` |
| Modus Draußen/Laufband bzw. Indoor; Karte mit Genauigkeit | ✓ `Segmented`, `MapPreview` |
| Name (Sonstiges), Becken 25/50 m | ✓ |
| Zielarten Offen, Distanz, Zeit, Pace, Zone, Intervalle, Bahnen mit allen Schritten und Hinweisen | ✓ `ChipRow`, `Stepper` |
| Ansagen, Zonen-Hinweis, Auto-Pause (nur draußen) | ✓ |
| Start-Knopf und Statuszeile | ✓ |
| Einstellungen je Typ merken | Logik |
| Countdown 3 · 2 · 1, Haptik, Überspringen, Kreis füllt, Reduce Motion | ✓ `Countdown` (Teilstriche statt Ring) |
| Live-Kopf: Minimieren, Titel, Statuspunkt mit Text, Seitenanzeige, Sperre | ✓ `CardioLive` |
| Hauptwert je Ziel (Distanz, Zeit, Zone, Intervalle mit Rundensegmenten und Pace-Check, Steigerungen, Bahnen) | ✓ `LiveReadout`; Steigerungen über dieselbe Anzeige („Steigerung 2/4 · zügig“) |
| Puls mit Herz, Zone, Zonenbalken, Ø/max, Linie 5 min | ✓ |
| Kacheln je Typ, letzter Split | ✓ |
| Seite 2 Puls & Zonen, Seite 3 Karte mit Splits und Leerzuständen | ✓ `ZoneTimes`, `RouteMap`, `SplitList` |
| Runde / Bahn +, Pause/Weiter, Halten zum Beenden | ✓ `HoldButton` |
| Pausiert/Auto-Pause, Split-Toast 4 s, Sperre 1 s halten | ✓ |
| Ansagen, Auto-Pause, Zonen-Hinweis, Ziel erreicht, Puls verloren, vergessenes Training, Bildschirm an | Logik; Toasts und Hinweiszeile sind gestaltet |

### Kraft-Live (§6)

| Funktion | Neu |
|---|---|
| Sofortstart ohne Einrichtung | ✓ |
| Kopf: Minimieren, Titel, „23:41 · 5 von 15 Sätzen“, Puls-Punkt im Takt | ✓ `StrengthLive` |
| Übungs-Segmente | ✓ |
| Aktuelle Übung, ⋯-Menü, „Letztes Mal“ / „Noch keine Referenz“ | ✓ |
| Satz-Tabelle: erledigt (Tippen = rückgängig), Stepper kg ±2,5 und Wdh. ±1 mit Halten, Zusatz kg, kommende grau, „+ Satz“ | ✓ `SetTable`; Tippen auf den Wert zur Direkteingabe bleibt Verhalten des Steppers |
| Leer, alles erledigt | ✓ |
| Puls, Spitze letzter Satz, Pausenabfall, Volumen, kcal, ohne Puls | ✓ |
| Übungsliste mit Zusammenfassung, Bestwert, geplant; Menü Jetzt machen / Nach oben / Nach unten / Entfernen | ✓ |
| „+ Übung“ mit Suche, Freitext, nach Vorlage gruppiert | ✓ `ExercisePicker` |
| Dock: Satz fertig · Pause, + Satz, + Übung, Stopp | ✓; Stopp **neu** als Halten zum Beenden |
| Pausenleiste mit Puls → erholt, +30 s, Überspringen; „Pause vorbei“ | ✓ (Jade statt Grün) |
| Neuer Bestwert leuchtet | ✓ in Gold |
| Ziel-Einheit mit vorbelegten Sätzen | Logik (Daten) |
| Sperre | **neu** |
| Live Activity / Dynamic Island | System-Oberfläche, Inhalte unverändert |

### Abschluss (§7)

| Funktion | Neu |
|---|---|
| Nach der Ziel-Einheit: Titel, Prognose alt → neu, Plan-Woche, AyriAI, weiter | ✓ `GoalReview` |
| Hero mit Zeitraum, Bestwert/Ziel erreicht, Hauptwert, Satz, Badges | ✓ erster Bildschirm |
| Kennzahlen-Raster | ✓ drei auf dem ersten Bildschirm, der Rest in „Kennzahlen“ |
| Route, Zonen (ab 60 s), Splits, HIIT je Runde, Kraft-Übungen | ✓ |
| Ernährungshinweis ab 400 kcal | ✓ |
| Korrekturen | ✓ eingeklappt („Werte korrigieren“) |
| AyriAI-Einordnung mit Skeleton | ✓ `AiNote` |
| RPE 1–10, Notiz | ✓ `RpeScale` |
| „Zählt zum Wochenziel“ | ✓ |
| Verwerfen mit Rückfrage, Sichern | ✓ |
| Unter 60 s „Verwerfen?“ mit „Trotzdem sichern“ | ✓ |

### Ziele (§8)

| Funktion | Neu |
|---|---|
| Arten Lauf-Event, Kraft-Ziel, Eigenes; höchstens Lauf + Kraft/eigenes | ✓ `GoalForm` |
| Lauf: Distanz-Chips und eigene Distanz, Zielzeit in 30-s-Schritten mit Pace und Vorschlag, Lauftage (mindestens 2) | ✓ |
| Kraft: Übungs-Chips, kg ±2,5, Wdh. 1–12, 1RM | ✓ |
| Eigenes: Titel, Ziel, „Heute schaffe ich“ | ✓ |
| Datum & Name (14–365 Tage), In Kalender eintragen | ✓ `MonthGrid` im Blatt |
| Einschätzung mit Pille, Kacheln, Satz, Alternativen | ✓ |
| „Ersetzt dein Ziel …“, „Plan erstellen“ erst wenn gültig | ✓ |
| Plan wird erstellt: Weg, Wochenpunkte, Testwochen, 4 Zeilen, min. 2,8 s, Abbrechen nach 6 s, Regelplan | ✓ `GoalPlanLoading` |
| Plan/Zieldetail: Titel, Kennzahlen mit Maßstab, Prognoseverlauf mit Status, Vorschläge nach 2 Wochen hinter Plan, Wochenbalken mit Markierungen, diese Woche, Meilensteine, Notiz, Ziel entfernen | ✓ `GoalPlan` |
| Kraft im Detail (1RM, Status, nächste Einheit mit Rollen) | ✓ Kennzahlen und nächste Einheit; 1RM-Verlauf wie auf der Übungsseite |
| Eigenes Ziel: „Stand eintragen“ | offen, als Zeile im Zieldetail nachzuziehen |
| Übernehmen mit Konfetti, Szene „Dein Wochenplan“, Ankunft im Tab | ✓ |
| Event-Tag (Kacheln, Pace-Plan, Start) und Ergebnis (Pokal, Kacheln, Nächstes Ziel) | ✓ `EventDayCard`, `GoalResultCard` im Platz der Heute-Karte; auf Heute unverändert |
| Abgelaufene Ziele still archivieren; Einstellungen → Ziele | Logik bzw. Einstellungen, unverändert |

### Verlauf (§9)

| Funktion | Neu |
|---|---|
| Woche mit Wochenziel, Serie, Tagespunkten, drei Kacheln, Link Entwicklung | ✓ `WeekSummary` (Balken statt Ring, denn Ringe sind im System durch Skalen ersetzt) |
| Vorlagen-Karussell, „Neue Vorlage“, Starten | ✓ |
| Verlauf mit Filter, Import-Badge | ✓ jetzt über alle Wochen |
| Langes Drücken → Löschen | ✓ Löschen im Workout-Detail; langes Drücken bleibt als Abkürzung |
| Workout-Detail mit allen Abschnitten, Quelle, „Tippen zum Bestätigen“, Puls neu laden, Löschen | ✓ `WorkoutDetail` |
| Entwicklung: Zeitraum, Trends, Einheiten pro Woche mit Ziel und Scrubbing, Satz, Kraft-Kacheln, Übungsliste mit Status, Zonen | ✓ `DevelopmentPage` |
| Übung: e1RM-Hero, Chart mit vier Kennzahlen, Prognose, Nächstes Mal, In Vorlage übernehmen, Maxima, Verlauf, Notiz, Frag AyriAI | ✓ `ExerciseDetail`; Prognose als Satz mit Wert, Bestleistungen in Maxima und Verlauf |
| Vorlagen: Neu mit Name, Typ, Übungen je Zeile, Löschen mit Hinweis | ✓ `TemplatesPage` |
| Vorlagen bearbeiten und sortieren | **neu** |

### Erkannt und Nachtragen (§10)

| Funktion | Neu |
|---|---|
| Erkannt-Karte auf Heute | unverändert |
| Training übernehmen: Art mit Vorschlag und Prozent, Zeitraum kürzen (mindestens 5 min), vorhandene Daten, Vorlage übernehmen, weiter zum Abschluss, Kein Training | ✓ `AdoptSheet`; Kürzen mit Steppern in 5-Minuten-Schritten statt zwei Griffen |
| Live-Erkennung, Studio-Leiste, Einstellungen Trainingserkennung | Logik bzw. Einstellungen, unverändert |
| Nachtragen: Text oder Diktat → Erkennen, Formular, Puls-Karte, Eintragen | ✓ `LogPage` |

## Im Prototyp

- Die Werte laufen simuliert, fünfmal so schnell wie echt (Kraft dreimal). Intervalle: 90 s einlaufen, 6 × 800 m, 2 min Trab, 90 s auslaufen.
- Gespeicherte Workouts erscheinen unter „Zuletzt“ und im Verlauf. Die Woche zählt mit, die Heute-Karte wird „erledigt“, die Prognose fällt nach den Intervallen auf 55:22.
- Der Schieber auf der Startseite startet noch die bisherige Simulation der Startseite. In der App öffnet er dasselbe Trainingsfenster wie die Heute-Karte.

## Review

Alle Trainings-Screens nach dem Taste-Skill durchgesehen. Geändert:

- **Erste Bildschirme:** Abschluss, Workout, Übung, Zielplan und „Ziel-Einheit geschafft“ füllten den ersten Bildschirm künstlich auf; zwischen Hauptwert und Inhalt lag bis zu einem halben Bildschirm Leere. Jetzt folgen Kopf, Zahl, Satz, Werte und Inhalt in einem Rhythmus (`TrHead`, `TrHero`).
- **Übergänge:** Fensterwechsel waren harte Schnitte; jetzt mit Ort (siehe **Bewegung**, Trainingsbereich). Seiten über dem Tab zoomen statt seitlich einzuschieben.
- **Aufbau:** Pulslinien, Zonen-, Wochen- und Planbalken, Route und Effekt bauen sich beim Öffnen auf.
- **Unterzeilen als Sätze:** „9 Wochen, 3 Läufe pro Woche, Kraft läuft weiter.“ statt einer umbrechenden Mittelpunkt-Liste.
- **Keine Bildunterschrift unter dem Chart:** Die Prognose einer Übung steht als Satz über dem Verlauf.
- **Eigengewicht:** Dips zeigen „10 Wdh.“, Klimmzüge „Eigengewicht + 6 kg“ statt „KG“.
- **Übernehmen:** Beginn und Ende zeigen Uhrzeiten (18:02 → 18:07) statt „+0/−0“.
- **Auswahl-Chips** brechen in Karten um, statt am Rand abgeschnitten zu scrollen (Zielart, Distanz, Übung, Vorlage).
- **Kleinigkeiten:** „1 Satz“ statt „1 Sätze“, „etwa 29 min“ statt „ca. 29 Min.“, „Alle 5 min“, Zonenzeiten ab einer Stunde als „14:26 h“, Puls-Kennzahlen kürzer („Ø Spitze“, „Ø Abfall“, „Satzzeit“), „Nächstes Mal“ einzeilig, Seitentitel „Entwicklung“ passt in die Breite, ein Bestwert je Übung, Rückfragen fast deckend.
