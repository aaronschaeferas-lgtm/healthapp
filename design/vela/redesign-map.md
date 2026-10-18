# Vela – Redesign-Map (alt → neu)

Grundlage: `docs/inventory.md`. Jede Funktion der heutigen App hat hier einen neuen Ort.
**Nichts wird ersatzlos entfernt**, außer wo es ausdrücklich unter „Entfällt“ steht.
Datenlogik, Calculators, Stores, HealthKit/Google Health, AyriAI-Services bleiben unverändert.

Legende: **Tab** = Wurzel eines Tabs · **Seite** = Push-/„Karte wird Seite“-Unterseite · **Sheet** = von unten ·
**Ablauf** = vollflächiger Flow über allen Tabs · **Global** = in jedem Tab-Header

---

## 1. Neue Struktur auf einen Blick

```
Global (jeder Tab-Header): [AyriAI-Orbit-Knopf] [Profil-Knopf → Einstellungen-Sheet]
Global (über der Tab Bar):  Live-Leiste, solange ein Training läuft (ersetzt StudioIslandView)

Tab Bar: Heute · Körper · Training · Ernährung · Tag

HEUTE       handeln – „Wie geht es mir und was ist jetzt dran?“
KÖRPER      verstehen – alle Messwerte, Verläufe, AyriAge, Wochenrückblick
TRAINING    planen, starten, auswerten, Ziel-Event
ERNÄHRUNG   erfassen, Tagesbudget, Fasten, Ziele, Trends
TAG         organisieren – Planer, Los-Check, Top 3, Zeitleiste, Routinen, Journal

Abläufe:    Morgen-Tour · Abend-Intro · Check-in · Tag planen · Tag abschließen · Wochenplanung ·
            Ziel anlegen · Cardio-Setup → Live → Abschluss · Kraft-Live → Abschluss · Onboarding · AyriAge-Reveal
```

Tab-Reihenfolge und Zuständigkeit sind fest. Die Tab Bar hat 5 Einträge (RootTabBar heute: 3).
`hm.tab` muss auf die neuen Tab-IDs migriert werden (`home`, `body`, `training`, `food`, `day`).

---

## 2. Heute (Tab) – Aufbau

| # | Block | Inhalt | Quelle (alt) |
|---|---|---|---|
| 0 | Header | Datum, darunter ggf. „Wochenende · bis …“; rechts AyriAI-Orbit + Profil | Kopf, AskAyriButton, Einstellungen-Knopf |
| 1 | **Fokus** | Skala 240 mit Hauptwert (Standard Erholung), Zustands-Chip, Delta zu Ø 7 T. Tippen → Detailseite | MetricSummaryCard (Tagesform) |
| 2 | AyriAI-Zeile | 1–2 Sätze aus `FitnessBriefingStore` / `generateForNow`; Tippen → Briefing-Sheet | Morgen-Tour-Einschätzung, toter `FitnessBriefingRow` wird so wiederbelebt |
| 3 | Zwei Metrik-Karten | Belastung (0–21, Ziel 12–15) und Schlaf (Dauer + Score) → Detailseiten | Tagesform-Listenwerte |
| 4 | **Jetzt-Slot** | genau EINE Karte nach Priorität (s. u.); darunter „+ n weitere im Tab Tag“ | NextUpStrip + alle Kontext-Karten |
| 5 | Tagesziele | lineare Strich-Meter: Schritte, kcal, Training Woche x/Ziel | TrendCard (ziele), TrainingAvatarCard (Woche) |

Pull-to-Refresh bleibt. Ladeanzeige: Skeleton der Struktur + Tick-Spinner nach 2 s (ersetzt IslandRing).

**Jetzt-Slot – Priorität (höchste zuerst):**
1. PauseBand („Pause aktiv · Wieder fit“)
2. DetectedWorkoutStack (erkanntes Training übernehmen/verwerfen)
3. GoalEventCard / GoalResultCard (Event- oder Testtag, Ergebnis eintragen)
4. Laufendes Training „Fortsetzen“ (falls Live-Leiste ausgeblendet wurde)
5. Los-Check fällig (NextUpStrip: Abfahrt naht)
6. Geplantes Training heute + Start (WeekPlan / GoalHomeCard „nächste Einheit“)
7. CheckInBanner (Check-in fehlt)
8. TourHintRow (Morgen-Tour noch offen)
9. WeekPlanCard (Sonntag / kein Plan)
10. WeeklyReviewHintCard (Wochenanfang)
11. „Tag planen“ morgens / „Tag abschließen“ abends (NextUpStrip), RoutineBox abends
12. Nächster Termin („Nach Abschluss → nächster Termin“), sonst „Nichts mehr geplant“

---

## 3. Mapping – Heute (alt)

| Alt | Neu | Art | Hinweis |
|---|---|---|---|
| Kopf: Datum, Wochenend-Hinweis | Heute → Header | Tab | Untertitel statt Pille |
| AskAyriButton | Global: AyriAI-Orbit-Knopf | Global | in JEDEM Tab-Header |
| Einstellungen-Knopf | Global: Profil-Knopf (Initialen) → Einstellungen | Sheet | |
| Pull-to-Refresh, IslandRing | Heute, Skeleton + Tick-Spinner | Tab | IslandRing entfällt |
| NextUpStrip | Jetzt-Slot (Prio 5, 11, 12) | Tab | |
| Tagesform (MetricSummaryCard, Layouts A/B/C/Bögen) | Heute Fokus (1) + Karten (3); Körper: alle vier Scores | Tab | Layout-Varianten entfallen, s. 9 |
| TagesformCustomize (Hauptwert, drei Listenwerte) | Einstellungen → Heute: „Hauptwert“ (Erholung/Schlaf/Belastung) + „Zwei Karten“ | Sheet | `hm.tagesform.*` weiterverwenden |
| StressSummaryBlock | Körper → Stress-Karte | Tab | |
| HomeAgeCard (AyriAge) | Körper → AyriAge-Karte | Tab | |
| TrendCard Gewicht | Körper → Gewicht-Zeile → GoalDetailView | Seite | |
| TrendCard Schritte | Heute → Tagesziele | Tab | Tippen → GoalDetailView (Schritte) |
| TrendCard Kalorien | Heute → Tagesziele | Tab | Tippen → Tab Ernährung |
| VitalzeichenCard | Körper → Vitalwerte-Liste | Tab | |
| TrainingAvatarCard | Heute → Tagesziele (Woche) + Jetzt-Slot; Details im Tab Training | Tab | |
| HomeDayCard (Dein Tag) | Tab Tag | Tab | |
| GoalHomeCard | Training → Ziel-Kopf; nächste Einheit → Jetzt-Slot | Tab | |
| PauseBand, GoalResult/EventCard, DetectedWorkoutStack, WeekPlanCard, TourHintRow, RoutineBox, WeeklyReviewHintCard, CheckInBanner | Jetzt-Slot (Prioritätenliste oben) | Tab | nie mehr als eine gleichzeitig auf Heute |
| Langdruck → LayoutEditView („home“) | entfällt für Heute (feste Struktur); LayoutEdit für Körper und Tag | – | **bestätigen**; LayoutStore „home“ → „body“ migrieren |
| Globaler Alert „Fehler“ | Toast (Fehler) bzw. Karten-Fehlerzustand | – | Alert nur bei blockierendem Fehler |

---

## 4. Mapping – Körper (neu, Tab)

| Block | Inhalt | Ziel |
|---|---|---|
| Header | „Körper“, AyriAI, Profil | |
| Tagesform 2×2 | Erholung, Schlaf, Belastung (0–21), Stress – je Metrik-Karte mit Skala 40 | Detailseiten |
| AyriAge | Wert, Abstand zum Kalenderalter, Alterungstempo | AyriAge-Seite |
| Vitalwerte | Liste: Ruhepuls, HRV, VO₂max, Atemfrequenz, SpO₂, Hauttemperatur – Wert, Sparkline, Normalbereich-Status | VitalDetailView (jetzt Seite statt Sheet) |
| Körperdaten | Gewicht vs. Ziel, Schritte-Verlauf | GoalDetailView |
| Rückblick | Wochenrückblick (sonntags/Montag hervorgehoben), Archiv der Vorwochen | `.review` |

Detailseiten (alle mit gleichem Gerüst: Header mit Zurück + AyriAI-Themen-Knopf + ⓘ, Zeitraum T/W/M/J, Readout, Diagramm, Abschnitte):

| Alt | Neu | Änderungen |
|---|---|---|
| `.sleep` | Seite Schlaf | Score-Skala, Dauer als Readout, Phasen als gestapelter Balken (Tide-Stufen), Bedarf heute Nacht, Nacht-HF als Linie, 7 Nächte als Balken mit Ø-Bedarf-Linie |
| `.recovery` | Seite Erholung | wie S2; „Was deine Erholung ausmacht“ = Einflussfaktoren-Liste; „Dein Einfluss“ (Check-in-Tags) als eigener Abschnitt |
| `.strain` | Seite Belastung | Skala 0–21 mit Zielklammer, Zonen-Liste, „Woraus sich der Wert ergibt“ (Workouts/Alltag), Trainingslast 7:28 als Band-Meter (Erhalt / Aufbau / Risiko), Belastung vs. Erholung |
| `.stress` | Seite Stress | Tagesverlauf als Bucket-Streifen (Workout markiert), Verteilung als Strich-Meter, Woche als Balken |
| `.age` | Seite AyriAge | Readout „AyriAge 27,4 · 4,6 Jahre jünger“, Alterungstempo, größter Hebel, Verlauf, „Was wäre, wenn“ (Slider), Faktoren-Gruppen aufklappbar; LayoutStore „age“ bleibt |
| VitalDetailView (Sheet) | Seite Vitalwert | Einheitliches Detail-Gerüst |
| GoalDetailView (Sheet) | Seite Gewicht / Schritte | Linie gegen Ziel-Band |
| `.review` | Seite Wochenrückblick | Kapitel-Struktur (Körper · Training · Plan · Schlaf · Höhepunkte · Fokus nächste Woche), CTA „Nächste Woche planen“ |
| MetricInfo (ⓘ) | Sheet (mittel) | |
| AskTopicChip | AyriAI-Knopf im Detail-Header, öffnet AyriAI-Sheet mit Thema | |

---

## 5. Mapping – Training

| Alt | Neu | Art |
|---|---|---|
| Ziel-Karte / „Ziel setzen“ | Training → Ziel-Kopf (Event, Countdown, Prognose, Phasenleiste) | Tab |
| Heute laut Plan, Start, Tauschen, Erholungs-Hinweis | Training → „Heute“-Karte mit Primary „Starten“ | Tab |
| „Erholung geht vor · Trotzdem trainieren“ (Pause) | gleiche Karte, Zustand „Pause“ | Tab |
| Läuft gerade · Fortsetzen | Live-Leiste (global) | Global |
| Training erkannt | Training → Abschnitt „Erkannt“ + Heute Jetzt-Slot | Tab |
| Wochenziel-Frage (Konflikt) | Inline-Hinweis in „Diese Woche“ | Tab |
| Diese Woche / Wochenplan | Training → Wochenstreifen (7 Tage, geplant/erledigt/verpasst) → WeekPlanFlowView | Ablauf |
| „Training starten“ → TrainingFlowView | Sheet „Training starten“: Laut Plan · Kraft (Vorlage/Frei) · Cardio · Wiederholen · Nachtragen | Sheet |
| Vorlagen (Liste, Neu, Löschen), Vorlagen-Editor, ExercisePicker | Training → Vorlagen (horizontal) → Seite Vorlage | Seite |
| Zuletzt / Alle Workouts → WorkoutsView → Detail → Übung | Training → Verlauf (3 letzte) → Seite Alle Workouts → Workout-Detail → Übung | Seite |
| TrainingDevelopmentView | Training → „Entwicklung“ → Seite | Seite |
| CardioSetupView | Ablauf, Schritt 1 (Sheet groß) | Ablauf |
| CardioLiveView | Live-Workout (S3), Sperre = Halten | Ablauf |
| StrengthLiveView | Kraft-Live (Satz + Satzpause-Skala) | Ablauf |
| WorkoutSummaryView | Workout-Abschluss (S4) inkl. RPE, Notiz, „Zählt zum Wochenziel“, KI-Einordnung, Sichern/Verwerfen | Ablauf |
| TrainingLogView (Nachtragen mit AyriAI) | Sheet aus „Training starten“ | Sheet |
| DetectedWorkoutSheet | Sheet | Sheet |
| GoalCreate → Loading → Plan → Adopt / Review / EventViews | Ablauf „Ziel anlegen“ (3 Schritte + Vorschau) → Seite Zielplan | Ablauf |
| GoalsSettingsView, TrainingDetectionSettingsView | Einstellungen → Training | Sheet |
| StudioIslandView | Live-Leiste über der Tab Bar | Global |

---

## 6. Mapping – Ernährung

| Alt | Neu | Art |
|---|---|---|
| Tages-kcal gegen Ziel, Makros | Fokus: „verbleibend“ als Readout + Strich-Meter kcal; 3 Makro-Meter (neutral Chalk; über Ziel → Ember-Text) | Tab |
| Erfassen-Leiste (Teal) | Erfassen-Leiste: Suche-Feld + Barcode + Kamera (Chalk/neutral) | Tab |
| Mahlzeiten mit Einträgen, Wischaktionen, Menü (Kopieren, Alle löschen, Verschieben), „Schätzung“-Marke | Mahlzeiten als gruppierte Liste; Badge „Schätzung“ | Tab |
| Tipp-Zeile | AyriAI-Zeile (gleiches Pattern wie Heute) | Tab |
| Rückgängig-Toast | Toast mit Aktion | – |
| Intervallfasten-Karte | Fasten-Karte (Fenster als Zeitleiste) | Tab |
| Datum wechseln | Header: Datum mit ‹ › | Tab |
| FoodCaptureView, FoodDetail, Barcode, AIFoodReview, CustomFood, Rezepte | Sheet „Erfassen“ (groß) mit Unterseiten | Sheet |
| FastingViews | Sheet | Sheet |
| NutritionGoalsView, NutritionTrendsView | Seiten aus Ernährung → „Ziele“, „Trends“ | Seite |
| NutritionPalette | entfällt – nur Vela-Tokens | – |

---

## 7. Mapping – Tag (neu, Tab; vorher PlannerSheet)

| Alt | Neu |
|---|---|
| Phase Morgen/Tag/Abend/Nacht „bis …“, Zeiten ändern | Header: „Morgen · bis 11:30“ (Tippen → Zeiten) |
| Los-Check (Abfahrt, Immer dabei, Heute zusätzlich, „Trotzdem los“) | Fokus-Block, sobald Abfahrt < 60 min, als Checkliste mit Countdown |
| Kalender heute, Als Nächstes, Wochenfokus | Zeitleiste heute (Termine, geplantes Training, Fokuszeiten) |
| Top 3 (+, Bearbeiten, Auf morgen, Löschen, Verschieben) | Abschnitt Top 3 |
| Schlafenszeit, Wecker, Bett um … | Abschnitt Abend: „Bett um 22:45 · Wecker 06:30“ |
| Abendroutine & Rückblick, Für deinen Körper, Notiz, Ausblick | Abschnitt Abend (ab Abendphase oben) |
| Planer-Einstellungen → RoutinesScreen | Seite Routinen |
| Journal (Suche, Serie, Stimmung, Eintrag) | Seite Journal |
| Anpassen (planMorning/planDay/planEvening) | LayoutEdit bleibt (Langdruck) |
| DayPlanFlowView, DayReviewFlowView | Abläufe „Tag planen“, „Tag abschließen“ (CTA im Tab + Jetzt-Slot) |
| PauseSheet | Tag → Pause (und Einstellungen) |

---

## 8. Global, Abläufe, Einstellungen

| Alt | Neu |
|---|---|
| AskAyriView | AyriAI-Sheet (groß), aus jedem Header; Thema vorbelegt aus Detailseiten |
| AuroraOrb, AuroraSweep | Orbit-Zeichen (statisch); KI lädt = Tick-Spinner + „AyriAI denkt nach“, Text streamt ein |
| AppSettingsView (Overlay) | Einstellungen-Sheet (groß) aus Profil-Knopf, gruppierte Listen wie bisher (Profil, Pause, Allgemein, Ziele, Schlaf, Kalender & AyriAI, Datenquelle, Mitteilungen, Abläufe, Tag abschließen, Training, Hilfe) + neu „Heute: Hauptwert“ |
| MorningTourView | Ablauf Morgen-Tour (Stationen als Vollbild-Karten, Skala füllt sich, AyriAI-Einschätzung streamt) |
| EveningIntroView | Ablauf Abend-Intro |
| CheckInFlowView | Ablauf Check-in (eine Frage pro Screen, Auswahlkarten) |
| WeekPlanFlowView | Ablauf Wochenplanung |
| OnboardingTour (Anker) | Ablauf Onboarding – **Anker neu setzen** auf: Heute-Fokus, Jetzt-Slot, Tab Körper, Tab Training, Tab Ernährung, Tab Tag, AyriAI-Knopf, Profil-Knopf |
| IntroQuestions, AyriAgeReveal | Abläufe im neuen Stil (AyriAgeReveal = Meilenstein-Choreografie) |
| StartSplashView (Verlauf + „VELA“) | Splash: ink.0, Wortmarke „vela“ + Skala-Zeichen, kein Verlauf |
| Toast | Vela-Toast |
| Bestätigungsdialoge | Vela-Dialog (Folge konkret benennen) |
| Live Activities (RestTimer, LiveWorkout) | gleiche Funktion, Vela-Tokens (AppPalette wird von VelaTokens ersetzt – Extension teilt die Datei) |
| NotificationRouter (`pendingTab` …) | Ziele auf neue Tabs/Seiten umbiegen: Planer → Tab Tag; Morgen-Tour bleibt; Ziel → Training/Zielplan |

---

## 9. Entfällt / wird zusammengelegt

| Was | Warum | Ersatz |
|---|---|---|
| Tagesform-Layouts A/B/C/Bögen | ein Fokus pro Screen | Skala-Hero, Hauptwert wählbar |
| LayoutEdit für Heute | Heute hat feste Hierarchie | LayoutEdit für Körper und Tag (**bestätigen**) |
| Bis zu 9 Kontextkarten gleichzeitig | Überladung | Jetzt-Slot (1 Karte) |
| ScreenGlow (Hintergrundverlauf), AuroraSweep | keine Verläufe | flache Ebenen |
| AnimatedNumber (Hochzählen) | Zahlen zählen nicht hoch | Crossfade 160 ms |
| ArcGauge, ScoreRing, BandBar, SolidBar | ersetzt | `VelaDial` (Skala), `VelaMeter` |
| PulsingDot als Deko | Bewegung nur mit Ursache | Live-Puls-Punkt nur im Training, schlägt im echten Takt |
| IslandRing | | Skeleton + Tick-Spinner |
| Montserrat, Barlow, Versalien-Headlines (`pulseHeadline`) | | Geist, Satzschreibung |
| NutritionPalette, GoalCardPalette, TrainingStyle.zoneColors, Atmosphere/ScreenGlowStyle | eine Token-Quelle | VelaTokens |
| Toter Code: FitnessBriefingRow (als Datei), FocusStackView, ungenutzte Pulse-Bausteine | | löschen |

## 10. Neu

- Tabs **Körper** und **Tag**
- **Jetzt-Slot** auf Heute
- **Live-Leiste** (laufendes Training über der Tab Bar, Tippen → Live)
- **Skala** (`VelaDial`) als einzige Kreis-Visualisierung
- Einheitliches **Detailseiten-Gerüst** mit Zeitraum T/W/M/J + Scrubbing-Readout
- **AyriAI global** im Header
