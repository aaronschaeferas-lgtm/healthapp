# Vela-Overhaul – Phase 0: Plan (kein Code)

Grundlage: `design/vela/DESIGN.md`, `design/vela/redesign-map.md`, `design/vela/VelaTokens.swift`, `docs/inventory.md`,
PNGs und Referenz-HTML. Branch `redesign/vela`. In Phase 0 wurde kein App-Code geändert.

---

## 1. Abgleich `redesign-map.md` ↔ Code

### 1.1 Funktionen, die in der Karte fehlen

| # | Funktion (heute) | Fundort im Code | Vorschlag für den neuen Ort |
|---|---|---|---|
| F1 | Hauptwert **„Tagesform“** (`TagesMetric.dayForm`); Listenwerte **HRV, Ruhepuls, Atemfrequenz, SpO₂, Schlafdauer, Stress** | `MetricSummaryCard.swift` (`mainOptions`: recovery, dayForm, sleep, strain; Pool mit 10 Werten) | Die Karte nennt nur Erholung/Schlaf/Belastung als Hauptwert und „zwei Karten“. Vorschlag: Hauptwert = Erholung · Tagesform · Schlaf · Belastung; die zwei Karten aus dem ganzen Pool. → **Frage 2** |
| F2 | **ⓘ Plan-Begriffe** (`PlanTermInfoButton`, Glossar „Steigerungen“, „Zone 2“ …) | Zielplan, „Heute laut Plan“, Cardio-Setup | Bleibt an denselben drei Stellen. Zusätzlich in der Jetzt-Slot-Karte „Geplantes Training“. Wird als Vela-Sheet (mittel) statt Popover umgesetzt. |
| F3 | **GoalHomeCard**: Fortschrittsdiagramm und Prognose-Verlauf | `Views/Training/Goal/GoalHomeCard.swift` | Ziel-Kopf im Training zeigt Countdown, Phasenleiste und Prognose. Das Fortschrittsdiagramm wandert auf die Seite Zielplan (oben, als Readout mit Diagramm). |
| F4 | **„Richtwert“ am Wochenende** bei Schritten und Kalorien | `TrendCard.swift` | Heute → Tagesziele: Zusatz „Richtwert“ in der Meter-Zeile |
| F5 | Planer-Abschnitte **„Für deinen Körper“, „Notiz für heute“, „Ausblick“, „Aktionen“, „Packliste“, „Wochenfokus“** und Phase **Nacht** | `PlannerView`, `PlannerNightSection`, LayoutStore `planMorning`/`planDay`/`planEvening` | Die Karte nennt sie nur unter „Abend“. Sie kommen aber auch morgens und tagsüber vor. Vorschlag: Tag-Tab bleibt phasenabhängig; die LayoutStore-Seiten bleiben gleich, nur die Darstellung wird neu (siehe §3.3). |
| F6 | **Pull-to-Refresh** und Datenquellen-Hinweis (Google Health / HealthKit) | `homeScroll`, `DataSourceLine` (bisher ungenutzt) | Pull-to-Refresh auch im Tab Körper. Quelle als Untertitel im Körper-Header („Letzte Nacht · aktualisiert 07:12“). |
| F7 | **Frag AyriAI**: „Letzte Fragen“ (`hm.ask.history`), Training eintragen mit Entwurf und Puls aus Google Health, Ziel erkennen → „Ziel anlegen“, „Erneut senden“ | `AskAyri.swift`, `AskAyriView.swift` | Alle Funktionen kommen ins AyriAI-Sheet: Verlauf als Liste unter dem Eingabefeld; Entwurf und „Ziel anlegen“ als Karte in der Antwort. |
| F8 | **Morgen-Tour „Angaben“** (Check-in in der Tour, „Angaben ändern“) und Ja/Nein zur Einschätzung | `TourSteps.swift` | Bleibt im Ablauf Morgen-Tour |
| F9 | **AyriAge-Leerzustände** („Geburtsdatum fehlt“ mit Eingabe, „x von 28 Tagen“) | `HomeAgeCard`, `BodyAgeView` | Körper → AyriAge-Karte als `VelaEmptyState` mit Secondary „Geburtsdatum eintragen“ |
| F10 | **„Training noch aktiv?“** (vergessenes Training) und „Läuft gerade“ im Training-Tab | `hm.workout.forgotten`, `TrainingTabView` | Live-Leiste, zusätzlich Jetzt-Slot (Prio 4). Präzisierung nötig: Die Live-Leiste lässt sich nicht ausblenden, deshalb entfällt Prio 4. Alternativ wird sie wegwischbar. → **Frage 8** |
| F11 | **Wochenend-Weckzeit** und Kalender-Treffer im PauseSheet | `PauseSheet.swift` | Bleibt im Pause-Sheet (Tag → Pause und Einstellungen → Pause) |
| F12 | **Ablauf-Automatik** (Morgen-Tour und Abend-Intro automatisch, `hm.tourDate`, `hm.eveningDate`) | `DashboardView+Launch` | Logik bleibt, nur Darstellung neu |
| F13 | **Bestätigungsdialoge** (Workout verwerfen, Ziel entfernen, Vorlage löschen, Listen zurücksetzen, Mahlzeit entfernen …) | verteilt | alle als `VelaDialog` mit konkret benannter Folge |
| F14 | **Toast „Rückgängig“** (Ernährung), Toast nach Sichern/Übernehmen | `Toast` in `PremiumStyle` | `VelaToast` mit Aktion |

### 1.2 Zielorte, die nicht stimmen oder unklar sind

| # | Karte sagt | Problem | Vorschlag |
|---|---|---|---|
| Z1 | Jetzt-Slot: „+ n weitere im Tab Tag“ | Viele Slot-Karten gehören nicht in den Tab Tag: Pause, erkanntes Training, Ziel-Event, Check-in, Tour-Hinweis, Wochenrückblick-Hinweis. | „+ n weitere“ öffnet ein mittleres Sheet mit den übrigen Karten in Prioritätsfolge. Nur Planer-Karten (Los-Check, Tag planen/abschließen, Termin, Abendroutine) führen zusätzlich in den Tab Tag. → **Frage 4** |
| Z2 | Heute → AyriAI-Zeile aus `FitnessBriefingStore` | Du hattest die Briefing-Karte auf Heute ausdrücklich entfernen lassen. Außerdem gibt es nur dann ein Briefing, wenn es in der Morgen-Tour geholt wurde. | → **Frage 1** |
| Z3 | Tagesform-Anpassung → Einstellungen | Du wolltest ausdrücklich einen Stift-Knopf direkt in der Karte. | → **Frage 2** |
| Z4 | Detailseiten mit Zeitraum **Tag/Woche/Monat/Jahr** | **Jahr:** Der Verlauf umfasst 182 Tage (`DashboardViewModel.historyDays`). Ein echtes Jahr gibt es nicht. **Tag:** Rohwerte über den Tag gibt es nur für die Herzfrequenz (`heartRateSamples(from:to:)`). Für Erholung oder Nacht-HRV als Tageslinie bräuchte es neue HealthKit-Abfragen, und die sind laut PROMPT verboten. | → **Frage 5** |
| Z5 | Stress: Halbstunden-Abschnitte ab 06:00 | `StressDay.bucketSeconds` = 15 min. Die Berechnung darf sich nicht ändern. | Die Darstellung fasst je zwei 15-min-Abschnitte zu 30 min zusammen (nur in der View). Ein Abschnitt gilt als Training, sobald einer der beiden Training ist. → **Frage 6** |
| Z6 | Körper → Rückblick: „Archiv der Vorwochen“ | Gibt es heute nicht. `WeeklyReviewScreen` kennt nur die letzte Woche gegenüber der Vorwoche. Das Archiv wäre eine neue Funktion. | → **Frage 7** |
| Z7 | Heute → „LayoutStore home → body migrieren“ | Die Abschnitte von „home“ (tagesform, ziele, vital, training, ayriage, deintag, ziel) passen nur teilweise zu Körper. | Neue Seite `body` mit eigenen IDs, Übernahme der Reihenfolge, siehe §3.2 |
| Z8 | „Training starten“-Sheet → Nachtragen (TrainingLogView) als Sheet | Ein Sheet würde auf einem Sheet liegen. Laut DESIGN.md dürfen Sheets nie gestapelt werden. | „Nachtragen“ wird eine Unterseite im selben Sheet (NavigationStack im Sheet). Dasselbe gilt für die Unterseiten im Erfassen-Sheet und das Vorlagen-Sheet. |
| Z9 | AyriAI-Sheet aus dem Einstellungen-Sheet | Wäre ebenfalls ein gestapeltes Sheet. | Im Einstellungen-Sheet gibt es keinen AyriAI-Knopf. Der Header des Sheets hat nur „Fertig“. |
| Z10 | Detailseiten auch von Heute aus (Fokus, Belastung, Schlaf) | Unklar: Wechselt der Tab nach Körper, oder öffnet die Seite in Heute? | Vorschlag: Die Seite öffnet im aktuellen Tab-Stapel. Zurück führt nach Heute, die Tab Bar bleibt auf Heute. |

### 1.3 Abgedeckt (geprüft, passt)

NextUpStrip und alle Kontextkarten → Jetzt-Slot · Vitalwerte und AyriAge → Körper · Wochenrückblick · Training (Ziel-Kopf,
Heute laut Plan, Pause-Zustand, Wochenziel-Frage, Erkannt, Vorlagen, Verlauf, Entwicklung) · Cardio/Kraft-Live mit Satzpause,
Sperre, Steigerungen · Abschluss mit RPE, Notiz, Wochenziel und KI-Einordnung · Ziel-Ablauf inkl. Regel-Ersatz-Hinweis ·
Ernährung komplett (Erfassen, Barcode, Foto, Beschreiben, Schnell, Rezepte, Eigenes, Kopieren/Verschieben/Alle löschen,
Mahlzeit speichern, Datum, Fasten, Ziele, Trends) · Planer (Los-Check mit Wetter und Kalender, Top 3 inkl. Auf morgen, Schlafenszeit, Routinen,
Journal) · alle Abläufe · Einstellungen (alle 12 Gruppen) · Mitteilungen (Logik unverändert) · Live Activities.

---

## 2. Technische Umsetzung der 5-Tab-Struktur

### Ausgangslage

- `DashboardView` ist ein `ZStack` mit festen Ebenen. Es gibt keinen `NavigationStack`.
- Unterseiten sind ein einziger `PremiumScreen?`-Zustand, Übergang über `cardFrame` und `CardTransition`, Schließen durch Wischen vom linken Rand.
- Abläufe, Toast, Splash und Onboarding liegen als Ebenen darüber. Mindestziel ist iOS 17.

### Variante A – ZStack-Shell beibehalten, eigener Stapel je Tab (Empfehlung)

```
DashboardView (ZStack)
├─ TabContent: 5 Wurzeln, je ein eigener Stapel  [VelaRoute] pro Tab (@State routes: [VelaTab: [VelaRoute]])
│    └─ oberste Route über der Tab-Wurzel, Übergang „Karte wird Seite“ (CardTransition, sheet-Spring, ohne Blur)
├─ VelaLiveBar (über der Tab Bar, solange ein Training läuft)
├─ VelaTabBar
├─ Abläufe (Morgen-Tour, Tag planen/abschließen, Check-in, Wochenplanung, Ziel anlegen, Live, Abschluss …)
├─ Toast · Splash · Onboarding-Overlay
└─ .sheet: genau EIN aktives Sheet (enum VelaSheet: ayri(topic), settings, startTraining, capture, metricInfo, …)
```

- `PremiumScreen` wird zu `VelaRoute`, aufgeteilt nach Tab:
  - **Körper:** sleep, recovery, strain, stress, age, review, vital(kind), weight, steps
  - **Training:** goal(UUID), workouts, workoutDetail, exercise, development, template
  - **Ernährung:** nutritionGoals, nutritionTrends
  - **Tag:** routines, journal, journalEntry
- Der Fall `checkIn` wird ein Ablauf.
- Erneutes Tippen auf den aktiven Tab leert dessen Stapel bzw. scrollt nach oben.

**Vorteile**
- „Karte wird Seite“ bleibt erhalten. Unter iOS 17 gibt es keinen System-Zoom-Übergang, `.navigationTransition(.zoom)` kommt erst mit iOS 18.
- Die Onboarding-Anker funktionieren weiter: Die Tour misst Frames über `anchorPreference` im selben Koordinatenraum, ohne NavigationStack-Grenzen.
- Der NotificationRouter kann direkt `selectedTab` setzen und eine Route anhängen.
- Abläufe liegen weiterhin sauber über allem und blenden die Tab Bar aus.
- Eigener `VelaHeader` (Large/Kompakt), ohne gegen die System-Navigationsleiste zu arbeiten.

**Risiken**
- Wischen-zum-Zurück bleibt Eigenbau, die Geste vom linken Rand existiert schon. Dafür gibt es kein System-Verhalten (z. B. langes Drücken auf Zurück).
- Zustand und Scroll-Position je Tab muss selbst gehalten werden: Die Tab-Wurzeln bleiben aufgebaut (lazy beim ersten Öffnen, wie heute) und werden nur ausgeblendet.
- `DashboardView` wird nicht kleiner. Vorschlag: Shell-Logik nach `Views/Shell/VelaShell.swift` (+ `VelaRouter`) auslagern, `DashboardView` behält Daten und Abläufe.

### Variante B – `NavigationStack` pro Tab

**Vorteile**
- System-Push mit Wischen-zurück.
- Pfad als `NavigationPath`.
- Später leichter zu Deep Links.

**Risiken**
- **„Karte wird Seite“:** unter iOS 17 nicht möglich, nur Standard-Push. Ein Matched-Geometry-Übergang über NavigationStack-Grenzen funktioniert nicht zuverlässig.
- **Header:** Der eigene `VelaHeader` (Untertitel, AyriAI und Profil, Kompakt mit Haarlinie) heißt, die Systemleiste auszublenden (`.toolbar(.hidden)`). Damit gehen auch Zurück-Knopf und Wischgeste verloren, die man dann doch wieder selbst bauen muss. Oder man nutzt die Systemleiste und weicht vom Design ab.
- **Onboarding-Anker:** Stationen in anderen Tabs (Tab Körper/Training/…) und Anker in einem nicht sichtbaren Stack liefern keine Frames. Die Tour muss den Tab wechseln und auf das Layout warten. Fehleranfälliger als heute.
- **NotificationRouter:** muss je Tab einen Pfad halten und manipulieren. Bei kalten Starts gibt es Timing-Probleme: Der Pfad wird gesetzt, bevor der Stack existiert.
- **Abläufe als Overlay:** gehen weiterhin, aber die Tab Bar ist in B eine `TabView`, sonst sind es wieder fünf NavigationStacks in einem ZStack. Ausblenden für Live und Abläufe über `.toolbar(.hidden, for: .tabBar)` ist je Ebene zu setzen. Die `TabView` zeichnet außerdem ihre eigene Leiste, das widerspricht der `VelaTabBar` (kein Blur, Punkt-Marker).

**Empfehlung: Variante A.** Sie hält die drei heiklen Stellen stabil (Router, Anker, Übergang) und passt zu iOS 17. Variante B lohnt sich erst mit iOS 18 als Mindestversion.

---

## 3. Migrationen

### 3.1 `hm.tab`

- **Neue IDs:** `home`, `body`, `training`, `food`, `day`.
- `RootTab` bekommt diese Fälle und einen toleranten Init:

| alt | neu |
|---|---|
| today | home |
| training | training |
| nutrition | food |
| plan (sehr alt) | day |
| age (sehr alt) | body |
| unbekannt | home |

- Der Schlüssel bleibt `hm.tab`. Beim ersten Lesen wird der neue Wert zurückgeschrieben.
- `NotificationRouter.tabKey` und `pendingTab: RootTab?` funktionieren mit den neuen Fällen weiter.

### 3.2 LayoutStore „home“ → „body“

- Neue Seite `body` mit den Abschnitten `tagesform`, `ayriage`, `vital`, `koerperdaten`, `rueckblick`.
- **Einmalige Migration:** Reihenfolge und ausgeblendete Abschnitte aus „home“ übernehmen.
  - Übernommen: `tagesform` → `tagesform`, `ayriage` → `ayriage`, `vital` → `vital`, `ziele` → `koerperdaten`.
  - Entfallen (jetzt in anderen Tabs): `training`, `deintag`, `ziel`.
  - `rueckblick` wird hinten angehängt.
- Die Daten von „home“ bleiben gespeichert, für ein Zurück.
- „home“ selbst wird nicht mehr angezeigt, weil Heute eine feste Struktur hat. → **Frage 3**
- `age`, `planMorning`, `planDay` und `planEvening` bleiben mit denselben IDs.

### 3.3 Tag-Tab und Planer-Layouts

- Der Planer wechselt vom Sheet (`PlannerSheet`) in den Tab `day`, die Phasenlogik (`PlannerLogic`) bleibt.
- Die Abschnitts-IDs der drei Planer-Seiten bleiben. Sie werden nur neu dargestellt:
  - Los-Check als Fokus-Block, sobald die Abfahrt in weniger als 60 min ist.
  - `top3`, `heute` als Zeitleiste.
  - Abend-Abschnitte.
- `pendingPlanner` öffnet künftig den Tab `day` statt des Sheets.

### 3.4 Tagesform-Einstellungen

- `hm.tagesform.main`: Werte bleiben gültig (Hauptwert der Skala auf Heute).
- `hm.tagesform.list`: Die ersten zwei Einträge werden die „zwei Karten“ auf Heute.
- `hm.tagesform.variant` (Layout A/B/C/Bögen) wird nicht mehr gelesen, der Schlüssel bleibt liegen.

### 3.5 Onboarding-Anker (`TourTarget`)

| alt | neu |
|---|---|
| tagesformHead, tagesformGauges | `todayFocus` (Skala) |
| briefingRow (schon entfernt) | – (bei Ja zu Frage 1: `todayAyri`) |
| nextStrip | `nowSlot` |
| homeRail, ageSection | `tabBody` |
| tabTraining, tabFood | `tabTraining`, `tabFood` |
| – | `tabDay`, `ayriButton` |
| settingsButton | `profileButton` |

- Die Texte der Stationen werden neu geschrieben.
- `hm.onboardingDone` bleibt. → **Frage 9** (Tour nach dem Update einmal neu zeigen?)

### 3.6 NotificationRouter-Ziele

| Feld / Mitteilung | heute | neu |
|---|---|---|
| `pendingTab` | today / training / nutrition | neue Fälle; Erkennung setzt weiter `.training` |
| `pendingPlanner` (Los-Check, Abfahrt, Runterfahren, „Los in 10 Min.“) | Planer-Sheet | Tab `day` (Wurzel) |
| `hm.plan.review` / Abend | Tag abschließen / Abend-Intro | unverändert (Abläufe) |
| `pendingGoalID` (Event-/Testtag, Anpassung) | `.goal(UUID)` auf Heute | Tab `training` + Route Zielplan |
| `pendingDetectedID` | Erkannt-Sheet | Tab `training`, Sheet „Erkannt“ |
| `pendingTemplate` („Vorlage in 30 Min.“, Studio) | Training starten | unverändert (Ablauf Kraft-Live) |
| `pendingWeekPlan` (Sonntag 18:00) | WeekPlanFlow | unverändert |
| `hm.fasting.windowEnd` | Ernährung | Tab `food` |
| `hm.wakeAlarm` | Morgen-Tour | unverändert |

### 3.7 Live Activities (Widget-Target)

- `project.yml` → `HealthWidgets.sources`: zusätzlich `HealthMetricsApp/Utilities/VelaTokens.swift`.
- `AppPalette.swift` bleibt in Phase 1 als dünne Weiterleitung und ebenfalls im Widget.
- Das Widget nutzt bisher `AppPalette.display`, `.body`, `.fillSuccess` und `.accentRed`. Das läuft über die Weiterleitung, in Phase 4/6 wird es direkt auf `VelaColor` und `VelaFont` umgestellt.
- **Schrift im Widget:** Die Extension bündelt heute keine Schriften, Montserrat fällt dort also schon jetzt auf die Systemschrift zurück. Zwei Wege:
  - Geist auch in die Extension aufnehmen (Ressourcen + `UIAppFonts` in `HealthWidgets/Info.plist`).
  - Bewusst SF Pro mit `.monospacedDigit()` verwenden.
  - Vorschlag: Geist aufnehmen. → **Frage 10**
- ActivityKit-Attribute (`Shared/*Attributes.swift`) bleiben unverändert, keine Datenmigration.

### 3.8 Weitere kleine Migrationen

- **Zeitraum je Metrik:** neue Schlüssel `hm.detail.range.<metric>`, Standard Woche.
- **Einstellungen:** Overlay → Sheet; alle `AppSettings`-Werte bleiben.
- **Toter Code:** `IslandRing`, `StartSplashView` (alt), `FocusStackView` und `FitnessBriefingRow` (als Datei) werden in Phase 6 entfernt, laut Karte §9.
- **Alert „Fehler“:** wird `VelaToast` bzw. Fehlerzustand der Karte. Der Alert bleibt nur bei blockierenden Fehlern.
- **Gespeicherte Daten:** Keine Store-Felder werden geändert. Neue Felder sind nur optional nötig, falls Frage 7 mit Ja beantwortet wird. Das Archiv lässt sich aber auch aus dem Verlauf berechnen.

---

## 4. Offene Fragen (bitte beantworten vor Phase 1 bzw. vor dem betroffenen Screen)

1. **AyriAI-Zeile auf Heute:** Du hattest die Briefing-Karte entfernen lassen. Soll die neue, kleine Zeile trotzdem kommen?
   - Wenn ja: Was zeigt sie, wenn heute kein Briefing geholt wurde? Vorschlag: Die Zeile wird ausgeblendet, oder sie zeigt „Einschätzung holen“.
2. **Tagesform anpassen:**
   - Stift-Knopf direkt auf Heute (wie bisher gewünscht) oder nur in den Einstellungen (laut Karte)?
   - Bleibt „Tagesform“ als Hauptwert wählbar?
   - Kommen die zwei Karten aus dem ganzen Pool (HRV, Ruhepuls, Stress …)?
3. **LayoutEdit für Heute entfällt** (feste Struktur): bestätigst du das?
4. **Jetzt-Slot „+ n weitere“:** Ist ein Sheet mit allen weiteren Karten okay, statt Verweis in den Tab Tag?
5. **Zeiträume der Detailseiten:**
   - **Jahr:** `historyDays` auf 365 erhöhen? Das ist ein Parameter im ViewModel; es bedeutet mehr Ladezeit beim Backfill, aber keine neue Logik. Alternativ heißt das Segment „6 Mon.“.
   - **Tag:** nur dort anbieten, wo es Rohwerte gibt (Schlaf-Nacht-HF, Stress, Belastungszonen, Vitalwert-Herzfrequenz). Erholung, HRV und Gewicht zeigen dann nur W/M/J.
6. **Stress-Abschnitte:** 15-min-Werte für die Anzeige zu 30 min zusammenfassen (Berechnung bleibt), oder 15 min zeigen?
7. **Wochenrückblick-Archiv:** neu bauen (aus dem Verlauf berechnet, max. 26 Wochen), oder weglassen?
8. **Live-Leiste:** immer sichtbar, solange ein Training läuft (dann entfällt Jetzt-Slot-Prio 4), oder wegwischbar?
9. **Onboarding:** Soll die neue Tour nach dem Update einmal automatisch erscheinen?
10. **Live Activities:** Geist auch im Widget bündeln, oder Systemschrift?

## 5. Ablauf ab Phase 1 (zur Erinnerung)

| Phase | Inhalt |
|---|---|
| 1 | Fundament (Tokens, Geist, Dark Mode, AppPalette-Weiterleitung) |
| 2 | Komponenten (VelaDial zuerst) |
| 3 | Shell (Tab Bar, Header, Live-Leiste, Router, Anker, `hm.tab`) |
| 4 | Screens, je Commit |
| 5 | Motion und Haptik |
| 6 | Aufräumen und QA |

- Nach jeder Phase: STOPP mit Zusammenfassung und Testliste.
- Bei jeder Änderung an `project.yml` oder neuen Dateien: `xcodegen generate`.
