# Vela Health – Inventur der App

Stand: Oktober 2026, Branch `claude/ios-health-whoop-metrics-flwyzp`. Grundlage ist eine Analyse des
Quellcodes in `HealthMetricsApp/`. Beim Erstellen dieser Datei wurde kein Code geändert.

> **Wichtige Korrektur vorab:** Die App hat **keine HTML-Oberfläche**. Sie ist eine rein native
> **SwiftUI-App**: kein `WKWebView`, kein JavaScript und keine Web-Bridge. Web kommt an genau einer Stelle
> vor: `ASWebAuthenticationSession` öffnet den Google-Login (OAuth) für Google Health
> (`Services/GoogleHealthAuthManager.swift`). Alle Angaben unten zu „Bridge“ und „Styles“ beziehen sich
> deshalb auf Swift-Dienste und SwiftUI-Design-Tokens.

Pfade sind relativ zu `HealthMetricsApp/HealthMetricsApp/`, soweit nicht anders angegeben.

---

## 1. Technischer Aufbau

### 1.1 Projekt und Targets

| Punkt | Wert |
|---|---|
| Projekt-Generator | xcodegen (`HealthMetricsApp/project.yml`). `Info.plist` wird generiert und liegt nicht im Repo. |
| Sprache / Ziel | Swift 5, iOS 17 als Mindestversion, Xcode-26-SDK, nur iPhone, nur Hochformat |
| App-Target | `HealthMetricsApp`, Anzeigename „Vela Health“, Bundle `com.example.HealthMetricsApp` |
| Extension | `HealthWidgets`: nur Live Activities, keine Home-Widgets (siehe 5.4). Teilt `Shared/*Attributes.swift` und `Utilities/AppPalette.swift` mit der App. |
| Tests | `HealthMetricsAppTests`, 9 Testdateien (Logik, keine UI-Tests) |
| Einstieg | `App/HealthMetricsAppApp.swift` (`@main`) → `DashboardView()`. Beim Start: `UNUserNotificationCenter.delegate = NotificationRouter.shared`, `LiveTrainingDetection.registerBackgroundTask()` und `.activate()` |
| Hintergrundmodi | `bluetooth-central`, `location`, `audio`, `fetch`; BGTask `hm.trainingDetection.refresh` |
| Schriftdateien | `Resources/Fonts` (Montserrat, Barlow), eingetragen über `UIAppFonts` in `project.yml` |
| Externe Pakete | keine (kein SPM, kein CocoaPods) |

### 1.2 Umfang (Swift-Dateien im Build)

| Ordner | Dateien | Zeilen |
|---|---:|---:|
| Views | 120 | 52.407 |
| Services | 38 | 9.822 |
| Models | 48 | 9.163 |
| Calculators | 9 | 838 |
| Utilities | 5 | 505 |
| ViewModels | 1 | 690 |
| HealthKit | 1 | 776 |
| App | 1 | – |
| **Gesamt** | **237** | **≈ 75.169** |

**Ruhender Code, in `project.yml` vom Build ausgeschlossen** (Budget und Haushalt): `BudgetGaugeCard`,
`BudgetGaugeView`, `MonthlyBudgetCard`, `NutritionCard`, `RecipeSheetView`, `ShoppingListsCard`, `TodoCard`,
`HouseholdSyncSheet`, `BudgetModels`/`BudgetStore`, `HouseholdSyncStore`, `NutritionGoalStore`, `RecipeModels`,
`TodoItem`, `CloudSyncService`, `FirebaseConfig`.

### 1.3 Ordnerstruktur

```
HealthMetricsApp/
├─ project.yml                 xcodegen-Definition (Targets, Rechte, Hintergrundmodi, Schriften)
├─ HealthMetricsApp/
│  ├─ App/                     @main
│  ├─ HealthKit/               HealthKitManager (Lesen/Schreiben, Abfragen)
│  ├─ ViewModels/              DashboardViewModel (lädt und kombiniert alle Gesundheitsdaten)
│  ├─ Calculators/             Schlaf, Erholung, Belastung, Stress, AyriAge, Pulszonen, Energie, Check-in-Einfluss
│  ├─ Models/                  Stores (UserDefaults/JSON) und Datentypen; Nutrition/*
│  ├─ Services/                KI, Google Health, Kalender, Wetter, Mitteilungen, Feedback, Training/*
│  ├─ Utilities/               AppPalette (Design-Tokens), Formatierung
│  ├─ Views/                   alle SwiftUI-Bildschirme (Premium/, Training/, Nutrition/, Components/)
│  ├─ Shared/                  ActivityKit-Attribute (mit der Widget-Extension geteilt)
│  └─ Resources/Fonts
├─ HealthWidgets/              Live Activities (RestTimer, LiveWorkout)
└─ HealthMetricsAppTests/
```

### 1.4 Verwendete Frameworks (Anzahl `import`)

| Framework | Importe | Zweck |
|---|---:|---|
| SwiftUI | 138 | gesamte Oberfläche |
| Foundation | 90 | Basis |
| UIKit | 18 | Haptik-Generatoren, Bildaufnahme, `UIApplication` (Bildschirm an), Kamera-Vorschau |
| UserNotifications | 10 | lokale Mitteilungen mit Aktionen |
| CoreLocation | 8 | Cardio-GPS, Ortsüberwachung (Studio, Orte), Wetter-Standort |
| ActivityKit | 6 | Live Activities |
| Combine | 5 | Timer, Publisher |
| WidgetKit | 3 | Live Activity im Widget-Target |
| EventKit | 3 | Kalender und Erinnerungen |
| AVFoundation | 3 | Barcode-Kamera, Sprachansagen (`AVSpeechSynthesizer`), Töne |
| MapKit | 2 | Routenkarte bei Cardio |
| HealthKit | 2 | Gesundheitsdaten |
| CoreMotion | 2 | Schritte, Höhe, Aktivitätserkennung |
| Speech | 1 | Diktat (`SpeechDictation`) |
| Security | 1 | Schlüsselbund für API-Schlüssel |
| PhotosUI | 1 | Fotoauswahl für Essensfotos |
| ImageIO | 1 | Bildverkleinerung vor dem KI-Upload |
| CryptoKit | 1 | PKCE für den Google-Login |
| CoreBluetooth | 1 | Pulsgurt oder Fitbit (`HeartRateMonitor`) |
| CallKit | 1 | Sprachansagen bei Anruf stumm |
| AuthenticationServices | 1 | Google-OAuth (einzige Web-Komponente) |
| AlarmKit | 1 | Wecker ab iOS 26 (`WakeAlarm`, abgesichert mit `#if canImport` und `#available`) |

### 1.5 Datenfluss und „Bridges“ zu nativen Funktionen

```
HealthKit ──────┐
                ├─► HealthDataProvider ─► DashboardViewModel ─► HealthKitDataStore (@Published) ─► Views
Google Health ──┘         (heute/gestern: Google, älter: HealthKit; Belastung und Ernährung immer HealthKit)
                                   │
                                   └─► Calculators (Schlaf, Erholung, Belastung, Stress, AyriAge …)
```

- **DashboardViewModel** (MVVM): Verlauf über 182 Tage. Zuerst werden 30 Tage geladen, der Rest per
  Backfill. Die letzten 3 Tage werden bei jedem Laden neu geholt. Zwischenspeicher: `HealthHistoryCache`.
  Fehler landen in `errorMessage` und erscheinen als globaler Alert „Fehler“.
- **HealthKitDataStore** veröffentlicht: `userProfile`, `sleepHistory`, `recoveryHistory`, `strainHistory`,
  `stressHistory`, `isAuthorized`, `historyRevision`.
- **HealthKit liest:** activeEnergyBurned, appleExerciseTime, appleSleepingWristTemperature, bodyMass,
  dietaryEnergyConsumed, distanceCycling/Swimming/WalkingRunning, flightsClimbed, heartRate,
  heartRateVariabilitySDNN, height, oxygenSaturation, respiratoryRate, restingHeartRate, stepCount,
  sleepAnalysis, Workouts, WorkoutRoute, VO2Max sowie Geburtsdatum und biologisches Geschlecht.
- **HealthKit schreibt:** Körpergewicht, HRV, Hauttemperatur, eigene Workouts mit Route und Mahlzeiten
  (Nährwerte).
- **Google Health** (`health.googleapis.com/v4`, `GoogleHealthService`): heart-rate, sleep,
  daily-resting-heart-rate, daily-heart-rate-variability, daily-respiratory-rate, daily-oxygen-saturation,
  daily-sleep-temperature-derivations, weight, active-energy-burned, distance, steps.
- **Weitere native Dienste:**

| Dienst | Datei | Funktion |
|---|---|---|
| Kalender | `Services/PlannerContextService.swift` | Termine, Abfahrt, Fokuszeiten eintragen, Ziel-Events |
| Erinnerungen | `Services/RemindersService.swift` | Erinnerungen-App für Planer und Kopf leeren |
| Wetter | `Services/WeatherService.swift` | Wetter im Planer und in der Tour |
| Standort | `Services/Training/*` | GPS-Strecke, Splits, Auto-Pause, Orte und Studio erkennen |
| Bewegung | CoreMotion | Schritte, Höhenmeter, Trainingserkennung |
| Bluetooth | `HeartRateMonitor` | Live-Puls vom Gurt oder Fitbit Air |
| Sprache | `SpeechDictation`, `WorkoutAnnouncer` | Diktat, Sprachansagen beim Training |
| Kamera | `Views/Nutrition/NutritionCamera.swift` | Barcode und Essensfoto (UIViewRepresentable) |
| Open Food Facts | Nutrition-Services | Barcode- und Produktsuche |
| Wecker | `Services/WakeAlarm.swift` | AlarmKit ab iOS 26, sonst Mitteilung |
| Live Activities | `Services/Training/*`, `HealthWidgets` | Training und Satzpause in Dynamic Island und Sperrbildschirm |

### 1.6 Haptik und Töne

- **Zentrale Datei:** `Services/Feedback.swift`.
- `Feedback.play(_:)` kennt die Ereignisse `.success`, `.pr`, `.plan`, `.tick`, `.error`, `.soft`,
  `.press` und `.select`. Dahinter stehen `UIImpactFeedbackGenerator`, `UINotificationFeedbackGenerator`
  und `UISelectionFeedbackGenerator`.
- **Töne:** selbst erzeugte Sinus-Klänge (`ToneSynth`, Audio-Kategorie ambient, daher keine Audiodateien).
- **Schalter:** `hm.settings.sounds` und `hm.settings.haptics` (Einstellungen → Mitteilungen).
- `.appHaptic(_:trigger:)` umhüllt SwiftUI `sensoryFeedback` und beachtet den Haptik-Schalter.
- **Nutzung:** etwa 180 Aufrufe von `Feedback.play` und etwa 32 von `.appHaptic`, über fast alle Bildschirme
  verteilt.

### 1.7 Styles: Farben, Schriften, Bausteine

Alle Styles sind Swift-Code. Es gibt kein CSS und keine Asset-Farben.

| Ebene | Datei | Inhalt |
|---|---|---|
| Tokens | `Utilities/AppPalette.swift` | Pulse-Farben: Hintergrund, `surface`, Text-Stufen, `fillSuccess` (Teal, Aktion), `accentCoral` (Belastungsblau), `accentBlue` (Schlaf), `recoveryBand(score)`, `zoneColors`, `sleep*`-Phasenfarben. Radien `radiusCard` 16, `radiusSub` 8, `radiusSheet` 24. |
| Schrift | `AppPalette.font(size, weight)` | Montserrat; ab 34 pt automatisch Barlow |
| Zahlen | `AppPalette.number(...)` | Barlow |
| Überschrift | `AppPalette.headline`, `.pulseHeadline(size)` | Versalien mit Laufweite |
| Kartenstile | `PlayfulCardStyle`, `SubTileStyle` (in AppPalette) | Surface-Karten |
| Pulse-Bausteine | `Views/Components/Pulse/PulseComponents.swift` | `PulseButtonStyle`, `SectionLabel`, `PulseHeader`, `PulseNumber`, `ScoreRing`, `PulseChip`, `PulseSegment`, `StatTile`, `PulseListRow`, `BandBar`, `DataSourceLine` |
| Premium-Bausteine | `Views/Premium/PremiumStyle.swift` | `ScreenGlow` (Hintergrundverlauf), `PremiumLabel`, `CardHeader`, `InsightBox`, `MetricTile`, `SolidBar`, `RangeToggle`, `DetailHeader`, `IconCircleButton`, `Toast` |
| Bewegung | `Views/Premium/PremiumMotion.swift` | `ArcGauge`, `AnimatedNumber`, `fadeUp`, `growX/Y`, `PulsingDot`, `decorativeMotion` |
| Diagramme | `PremiumCharts.swift`, `ProgressCharts.swift`, `ChartInteraction.swift` | eigene Canvas- und Shape-Diagramme, kein Swift Charts |
| Nebenpaletten | `NutritionPalette` (NutritionComponents), `GoalCardPalette` (GoalCardStyle), `TrainingStyle.zoneColors` | bereichsspezifische Farben |

**Streuung außerhalb der Tokens:** 72 fest kodierte `Color(hex:)` in 24 View-Dateien, 598×
`Color.white.opacity(...)`, 392× `.font(.system(size:))` (vor allem SF Symbols).

---

## 2. Screens und Navigation als Baum

Es gibt **keinen `NavigationStack`**. `DashboardView` ist ein großer `ZStack` mit festen Ebenen (`zIndex`).
Alle Unterseiten, Sheets und Abläufe sind Zustände in `DashboardView` und seinen Extensions
(`+Home`, `+Launch`, `+Planner`, `+Onboarding`, `+WeekPlan`).

```
App-Start
└─ DashboardView (ZStack)
   ├─ [z 0] Root-Screen je Tab (Tabs werden erst beim ersten Öffnen aufgebaut; letzter Tab in hm.tab)
   │   ├─ HEUTE  homeScroll (PulseSectionScroll, Reihenfolge aus LayoutStore „home“)
   │   │   ├─ Kopf: Datum (+ Wochenend-Hinweis), AskAyriButton, Einstellungen-Knopf
   │   │   ├─ NextUpStrip „Als Nächstes“
   │   │   ├─ Kontext-Karten (je nach Lage): PauseBand, GoalResultCard, GoalEventCard,
   │   │   │   DetectedWorkoutStack, WeekPlanCard, TourHintRow, RoutineBox (abends),
   │   │   │   WeeklyReviewHintCard, CheckInBanner
   │   │   └─ Sektionen (anpassbar): tagesform · ayriage · ziele · vital · training · deintag · ziel
   │   │       ├─ tagesform → MetricSummaryCard ──► Schlaf / Erholung / Belastung / Stress (PremiumScreen)
   │   │       │                └─ Stift ► TagesformCustomize-Sheet
   │   │       ├─ ayriage   → HomeAgeCard ──► AyriAge (.age)
   │   │       ├─ ziele     → TrendCard ──► GoalDetailView (Gewicht/Schritte) | Ernährung-Tab (Kalorien)
   │   │       ├─ vital     → VitalzeichenCard ──► VitalDetailView (Sheet)
   │   │       ├─ training  → TrainingAvatarCard ──► Training-Tab / TrainingFlow
   │   │       ├─ deintag   → HomeDayCard ──► Planer-Sheet
   │   │       └─ ziel      → GoalHomeCard ──► Ziel-Seite (.goal(UUID))
   │   ├─ TRAINING  TrainingTabView
   │   │   ├─ Ziel-Karte / „Ziel setzen“ ──► GoalCreateView ► GoalPlanLoadingView ► GoalPlanView ► GoalAdoptStage
   │   │   │                                └─ GoalReviewView, GoalEventViews (Event-Tag, Ergebnis)
   │   │   ├─ „Training starten“ ──► TrainingFlowView (Sheet)
   │   │   │     ├─ Krafttraining (Vorlage | Frei) ──► StrengthLiveView ──► WorkoutSummaryView
   │   │   │     ├─ Cardio ──► CardioSetupView ──► CardioLiveView ──► WorkoutSummaryView
   │   │   │     ├─ Wiederholen
   │   │   │     └─ Nachtragen ──► TrainingLogView (AyriAI)
   │   │   ├─ StudioIslandView (z 3.2, schwebend während des Trainings)
   │   │   ├─ Erkannte Trainings ──► DetectedWorkoutSheet
   │   │   ├─ Diese Woche / Wochenplan ──► WeekPlanFlowView
   │   │   ├─ Vorlagen ──► Vorlagen-Editor, ExercisePickerSheet
   │   │   ├─ Zuletzt / Alle Workouts ──► WorkoutsView ──► WorkoutDetailView ──► ExerciseDetailView
   │   │   └─ Trainingsentwicklung ──► TrainingDevelopmentView
   │   └─ ERNÄHRUNG  NutritionView
   │       ├─ Erfassen-Leiste ──► FoodCaptureView (Sheet)
   │       │     ├─ Suche / Open Food Facts ──► FoodDetailView
   │       │     ├─ Barcode ──► BarcodeScanView (NutritionCamera)
   │       │     ├─ Foto / Beschreiben ──► AIFoodReviewView (AyriAI)
   │       │     ├─ Eigenes Lebensmittel ──► CustomFoodView
   │       │     └─ Rezept ──► RecipeViews
   │       ├─ Mahlzeit-Menü: Kopieren nach … / Alle löschen / Verschieben
   │       ├─ Intervallfasten ──► FastingViews (Einrichten-Sheet)
   │       ├─ Ziele ──► NutritionGoalsView (.nutritionGoals)
   │       └─ Trends ──► NutritionTrendsView (.nutritionTrends)
   ├─ [z 1]    RootTabBar: Heute · Training · Ernährung
   ├─ [z 1.5]  PlannerSheet (PlannerView mit Phasen Morgen/Tag/Abend/Nacht)
   │             ├─ Planer-Einstellungen ──► RoutinesScreen (.routines)
   │             ├─ Top-3-Editor, PlannerItemEditor
   │             ├─ Journal ──► JournalScreens (.journal, .journalEntry(String))
   │             └─ Anpassen ──► LayoutEditView (planMorning/planDay/planEvening)
   ├─ [z 2]    PremiumScreen-Unterseiten („Karte wird Seite“, Wischen vom linken Rand schließt):
   │             sleep · recovery · strain · stress · review (Wochenrückblick) · checkIn · journal ·
   │             routines · journalEntry · nutritionGoals · nutritionTrends · age · goal(UUID)
   ├─ [z 2.4]  LayoutEditView (Langdruck auf eine Sektion oder Einstellungen → Anpassen)
   ├─ [z 2.5]  WeekPlanFlowView (Wochenplanung, mehrere Schritte)
   ├─ [z 3]    Toast
   ├─ [z 3.2]  StudioIslandView
   ├─ [z 3.5]  StartSplashView (Verlauf + Wortmarke „VELA“)
   ├─ [z 3.6]  MorningTourView / EveningIntroView
   ├─ [z 3.65] DayPlanFlowView („Tag planen“, 4 Schritte)
   ├─ [z 3.7]  DayReviewFlowView („Tag abschließen“, 5 Schritte)
   ├─ [z 4]    IslandRing (Ladeanzeige der Health-Daten)
   ├─ Overlay  OnboardingTour
   ├─ Overlay  AppSettingsView ──► GoalsSettingsView, TrainingDetectionSettingsView, PauseSheet, Hilfe/Über
   └─ Sheet    AskAyriView (askAyriPresenter, global aus jedem Bereich)
```

**Weitere Sheets und Modale:** PauseSheet, CheckInFlowView, MetricInfo (ⓘ-Erklärungen), PlanTermInfoButton
(Popover), AyriAgeReveal, IntroQuestions (Einstiegsfragen), RoutineChoiceCard, Bestätigungsdialoge
(Löschen, Verwerfen, Zurücksetzen).

**Einsprünge aus Mitteilungen** über `NotificationRouter`: `pendingTab`, `pendingPlanner`, `pendingWeekPlan`,
`pendingGoalID`, `pendingDetectedID`, `pendingTemplate`.

---

## 3. Inhalte je Screen

Legende für Datenquellen: **HK** = HealthKit, **GH** = Google Health, **lokal** = UserDefaults/JSON-Store,
**KI** = AyriAI (Gemini, Ersatz Claude), **Regel** = lokale Berechnung.

### 3.1 Heute (homeScroll)

| Metrik / Funktion | Datenquelle | Interaktionen | Zustände |
|---|---|---|---|
| Kopf: Datum, Wochenend-Hinweis „Wochenende · bis …“ | Uhr, `PauseStore`/Wochenendzeiten | – | Hinweis nur am Wochenende |
| AskAyriButton | – | Tippen öffnet Frag AyriAI | ohne Schlüssel: Hinweis im Chat |
| Einstellungen-Knopf | – | öffnet AppSettingsView | – |
| Pull-to-Refresh | DashboardViewModel | ziehen lädt neu | IslandRing während des Ladens |
| **NextUpStrip** | PauseStore, PlannerStore, DayPlanStore, Kalender | Tippen startet den jeweiligen Ablauf | Reihenfolge: Pause → Los-Check → Tag planen → Tag abschließen / Nach Abschluss → nächster Termin → „nichts mehr“ |
| **Tagesform** (MetricSummaryCard), Layout B „Zahl + Liste“ oder A Ringe, C Balken, Bögen | Calculators aus HK/GH | Tippen auf einen Wert öffnet die Detailseite; Stift öffnet Customize (Layout, Hauptwert, drei Listenwerte; `hm.tagesform.*`) | keine Daten: „–“; lädt: IslandRing; keine Berechtigung: leere Werte |
| TagesMetric-Pool: Erholung, Schlaf, Belastung, Stress, HRV, Ruhepuls … | HK/GH | – | – |
| StressSummaryBlock | `StressCalculator` | öffnet Stress | vor 06:00 noch kein Verlauf |
| **AyriAge** (HomeAgeCard): Wert, Abstand in Jahren, zwei Faktoren | `BodyAgeCalculator` (HK) | „Details“ öffnet `.age` | „Geburtsdatum fehlt“; „4 Wochen Daten“ mit „x von N Tagen“ |
| **Ziele** (TrendCard): Gewicht/Ziel, Schritte/Ziel, Kalorien/Ziel | HK `bodyWeight`, HK Schritte, NutritionStore, NutritionGoals | Gewicht/Schritte → GoalDetailView; Kalorien → Ernährung | Wochenende: „Richtwert“; ohne Ziel: Wert ohne Bezug |
| **Vitalzeichen** (VitalzeichenCard): Ruhepuls, HRV, VO₂max, Atemfrequenz, SpO₂, Hauttemperatur gegen den Normalbereich | HK/GH | Tippen → VitalDetailView | „Noch keine Daten“ je Kachel |
| **Training** (TrainingAvatarCard): Woche x/Ziel, Wochenstreifen, letzte Workouts | WorkoutStore, HK-Workouts, Wochenziel | Training starten / fortsetzen | „Noch nichts erfasst“; laufendes Training |
| **Dein Tag** (HomeDayCard): Phase, Top 3, Los-Check, Abendroutine, Bett/Wecker, nächster Termin | PlannerStore, Kalender, Schlafplan | öffnet das Planer-Sheet | ohne Kalenderzugriff keine Termine |
| **Ziel** (GoalHomeCard): Status-Pille, Countdown, Prognose, Fortschrittsdiagramm, Phasenleiste, nächste Einheit | GoalStore, GoalProgress | nächste Einheit starten; öffnet `.goal` | kein Ziel: Sektion leer bzw. ausgeblendet |
| PauseBand | PauseStore | „Wieder fit“ beendet die Pause | nur bei aktiver Pause (nicht am Wochenende) |
| GoalResultCard / GoalEventCard | GoalLifecycle | Ergebnis eintragen, Event-Tag öffnen | nur am Event- oder Testtag bzw. danach |
| DetectedWorkoutStack | LiveTrainingDetection | Übernehmen / Verwerfen → DetectedWorkoutSheet | nur bei erkannten Trainings |
| WeekPlanCard | WeekPlanStore | öffnet WeekPlanFlow | Sonntag bzw. ohne Plan |
| TourHintRow | hm.tourDate | Morgen-Tour öffnen | nur wenn die Tour heute noch offen ist |
| RoutineBox | PlannerStore | Abendroutine abhaken | nur abends |
| WeeklyReviewHintCard | Wochenwechsel | öffnet `.review` | nur am Wochenanfang |
| CheckInBanner | CheckInStore | öffnet CheckInFlow | wenn der Check-in heute fehlt |
| Langdruck auf eine Sektion | LayoutStore „home“ | öffnet LayoutEditView (Reihenfolge, ein/aus) | Standard: tagesform, ayriage, ziele, vital |
| Globaler Alert „Fehler“ | `viewModel.errorMessage` | OK | Ladefehler HK/GH |

### 3.2 Detailseiten (PremiumScreen)

**Schlaf (`.sleep`)**

| Metrik / Funktion | Datenquelle | Interaktionen | Zustände |
|---|---|---|---|
| Schlaf-Score, Dauer, Ring | SleepCalculator (HK/GH sleep) | ⓘ MetricInfo, AskTopicChip „Schlaf“ | ohne Nacht: „–“ |
| Schlafphasen (Anteile %, Farben `sleep*`) | HK/GH | Diagramm antippen | „Für die letzte Nacht liegen keine Schlafphasen vor.“ |
| Schlafbedarf heute Nacht, „Empfohlen“ | SleepCalculator, Belastung, Schlafschuld | – | – |
| Herzfrequenz in der Nacht | HK/GH heartRate | Diagramm-Scrubbing | „Für diese Nacht liegen keine Pulswerte vor.“ |
| Letzte 7 Nächte, gestrichelt Ø Bedarf | sleepHistory | Balken antippen | fehlende Nächte leer |

**Erholung (`.recovery`)**

| Metrik / Funktion | Datenquelle | Interaktionen | Zustände |
|---|---|---|---|
| Erholungs-Score mit Band | RecoveryCalculator | ⓘ, AskTopicChip | – |
| HRV, Ruhepuls, Schlafleistung, Atemfrequenz, Hauttemperatur | HK/GH | Kacheln | einzelne Werte „–“ |
| Was deine Erholung ausmacht | 30-Tage-Schnitt | – | „Sobald genug Messwerte für deinen 30-Tage-Schnitt vorliegen …“ |
| Letzte 30 Tage (Verlauf) | recoveryHistory | Scrubbing | – |
| Dein Einfluss (Check-in-Tags → Effekt am Folgetag in %) | CheckInInfluence (lokal) | – | „Noch x Check-ins …“, „Noch zu wenige Wiederholungen …“ |

**Belastung (`.strain`)**

| Metrik / Funktion | Datenquelle | Interaktionen | Zustände |
|---|---|---|---|
| Belastung 0–21, Zielbereich | StrainCalculator (HK) | ⓘ, AskTopicChip | – |
| Herzfrequenz-Zonen (Zeit je Zone) | HK heartRate, HeartRateZoneCalculator | – | „Heute noch keine Zeit in den Herzfrequenz-Zonen.“ |
| Woraus sich der Wert ergibt: Workouts und Alltag | HK Workouts, Schritte | – | Hinweis zur nicht linearen Summe |
| Trainingslast (7 zu 28 Tage: Erhalt < 0,8 · 0,8–1,3 · Risiko > 1,5) | strainHistory | – | „… braucht es mindestens zwei Wochen Daten.“ |
| Belastung vs. Erholung | Verlauf | – | – |

**Stress (`.stress`)**

| Metrik / Funktion | Datenquelle | Interaktionen | Zustände |
|---|---|---|---|
| Verlauf heute (Buckets, WORKOUT markiert) | StressCalculator (HK Puls in Ruhe) | Bucket antippen zeigt die Zeitspanne | „Ab 06:00 erscheint hier dein Verlauf …“ |
| Verteilung heute (%) | stressHistory | – | „Noch keine gewerteten Zeiten heute.“ |
| Diese Woche | stressHistory | – | – |

**Weitere Detailseiten**

| Screen | Metriken / Funktionen | Datenquelle | Interaktionen | Zustände |
|---|---|---|---|---|
| Wochenrückblick (`.review`) | Belastung & Erholung, Training x/Ziel und Stunden, Plan eingehalten, Schlaf-Regelmäßigkeit, Höhepunkte, Check-in-Tags, Journal x/7, Fokus nächste Woche | Verläufe, WorkoutStore, WeekPlan, CheckIns, Journal | „Nächste Woche planen“ öffnet WeekPlanFlow | „Keine Vorwoche“, „Für diese Woche liegen keine Bettzeiten vor.“, „keine Daten“ |
| AyriAge (`.age`) | AyriAge vs. Kalenderalter, Alterungstempo, größter Hebel (4 Wochen), Verlauf, „Was wäre, wenn …“ (Regler), „Was dein Alter bestimmt“ (Gruppen, aufklappbar) | BodyAgeCalculator (HK), LayoutStore „age“ | Geburtsdatum eintragen, Regler, Zurücksetzen, aufklappen, AskTopicChip | „… sobald 4 Wochen Daten vorliegen“ (x von N Tagen), „… fehlt noch dein Geburtsdatum“, „Der Verlauf erscheint nach den ersten Wochen …“ |
| VitalDetailView (Sheet) | Verlauf je Vitalwert, Normalbereich | HK/GH | Zeitraum wechseln | keine Daten |
| GoalDetailView (Sheet) | Gewicht- oder Schritte-Verlauf gegen das Ziel | HK | Zeitraum | ProgressView beim Laden |
| Check-in (`.checkIn`, CheckInFlowView) | 5 Fragen: erholt aufgewacht, Körper, Muskelkater, Stimmung, Angespannt | lokal (`hm.checkins`) | Auswahl, „Weiter“ (kein Auto-Weiter) | – |
| MetricInfo | Erklärung je Metrik | statisch | ⓘ öffnen/schließen | – |

### 3.3 Training

| Screen | Metrik / Funktion | Datenquelle | Interaktionen | Zustände |
|---|---|---|---|---|
| TrainingTabView | Ziel-Kopf (Event · Countdown) oder „Ziel setzen“ | GoalStore | öffnet Ziel bzw. GoalCreate | kein Ziel |
| | Heute laut Plan (Vorlage, Start, Dauer), Erholungs-Hinweis „heute lieber locker …“, „Tauschen“ | WeekPlan, Erholung | Starten, Tauschen | „Bereit für heute?“; bei Pause „Erholung geht vor“ mit „Trotzdem trainieren“ |
| | Läuft gerade · Zeit | ActiveWorkoutController | Fortsetzen | nur bei laufendem Training |
| | Training erkannt · Tag | LiveTrainingDetection | übernehmen/verwerfen | – |
| | Wochenziel-Frage („Wochenziel anheben“ / „Kraft reduzieren“) | WeekPlan, Ziel | Auswahl, „Später“ | nur bei Konflikt |
| | Diese Woche, Wochenplan | WeekPlanStore | öffnet WeekPlanFlow | ohne Plan |
| | Vorlagen (Liste, Neue Vorlage, Löschen) | TemplateStore | Bearbeiten, Löschen | – |
| | Zuletzt, Alle Workouts | WorkoutStore + HK | öffnet Detail bzw. Liste | „Noch keine Workouts – starte oben dein erstes Training.“ |
| | Trainingsentwicklung | Verlauf | öffnet TrainingDevelopmentView | – |
| TrainingFlowView | Laut Wochenplan, Krafttraining (Vorlage/Frei), Cardio, Wiederholen, Nachtragen | WeekPlan, Vorlagen | Auswahl startet Live | – |
| CardioSetupView | Ziel-Einheit (aus Zielplan), Typ, Becken­länge, Ziel-Pulszone mit bpm, Ansagen, Zonen-Hinweis, Auto-Pause, Steigerungen | CardioPrefs, GoalProgress, Profil | Regler ±, Schalter, Start mit Countdown („Tippen zum Überspringen“), ⓘ PlanTermInfo | „Standort aus“-Hinweis ohne GPS-Berechtigung |
| CardioLiveView | Zeit, Distanz, Pace, Puls mit Zone, Runden/Intervalle, Steigerungs-Timer, Bahnen (Schwimmen, +1 per Tipp), Km-Splits, Zeit je Zone, Pulsverlauf, Route (MapKit) | GPS, BLE-Puls/HK, Timer | Pause, Fortsetzen, Beenden, Sperre (halten zum Entsperren) | „Die Route erscheint, sobald du dich bewegst.“, „Splits erscheinen nach dem ersten …“ |
| StrengthLiveView | Übung x von n, Satz x von n, kg/Wdh./Haken, Spitzenpuls letzter Satz, Satzpause mit +30 s/Skip, Puls | Vorlage, BLE/HK | Satz fertig, + Satz, + Übung, Reihenfolge, Entfernen, „Jetzt machen“ | Pause vorbei → Ansage |
| StudioIslandView | schwebende Mini-Anzeige des laufenden Trainings | ActiveWorkoutController | Tippen öffnet Live | nur bei laufendem Training |
| WorkoutSummaryView | Pulszonen, Puls je Runde, Puls & Sätze, Übungen, Bestwert, Bahnen, RPE 1–10, Notiz, „Zählt zum Wochenziel“, KI-Einordnung | Workout, KI (`assessment`, Regeltext als Ersatz) | Sichern, Verwerfen (Bestätigung) | „Die Einheit war kürzer als eine Minute.“ |
| WorkoutsView | Wochenziel x/y, Serie, Verlauf nach Woche, Import, Vorlagen | WorkoutStore, HK | Löschen, Vorlage speichern | „Diese Woche noch keine Workouts in dieser Ansicht.“ |
| WorkoutDetailView / ExerciseDetailView | Puls, Zonen, Route, Sätze, Bestwerte, Verlauf je Übung | Workout, HK | AskTopicChip „Übung“ | ProgressView beim Laden |
| TrainingDevelopmentView | Trends gegen die Vorperiode, Kraft-Fortschritt je Übung, Bester Satz, Letzte Einheit, Nächstes Mal, neue Bestwerte, Herzfrequenzzonen | WorkoutStore, HK | Zeitraum, Übung antippen | „In diesem Zeitraum gibt es noch keine Krafteinheiten …“, „Noch keine Workouts mit Puls …“ |
| TrainingLogView | Text oder Diktat → Trainingsentwurf, Puls aus Google Health | KI, GH | Senden, Übernehmen | ProgressView, KI-Fehler |
| DetectedWorkoutSheet | erkannte Aktivität mit Zeiten | LiveTrainingDetection, HK | Übernehmen, Verwerfen | – |
| ExercisePickerSheet | Übungskatalog | lokal | Suche, Auswahl | – |
| GoalCreateView | Zielart (Distanz, Wiederholungen), Datum & Name, „Heute schaffe ich“, Lauftage, AyriAI-Einschätzung (lokal), In Kalender eintragen | Eingabe, Regel | Regler, Plan erstellen | Ersetzt ein bestehendes Ziel (Hinweis) |
| GoalPlanLoadingView | Ladeanimation | KI (GoalPlanner) | – | lädt |
| GoalPlanView | Wochen mit Phasen und Umfang, Peak, Testlauf, Einheiten (erledigt/verpasst), Meilensteine, geschätztes 1RM, Stand eintragen, „AyriAI schlägt vor“ | KI oder Regel-Ersatz, GoalProgress | Plan übernehmen, Ziel entfernen, Stand eintragen, ⓘ PlanTermInfo | „Nach festen Regeln erstellt – AyriAI war gerade nicht erreichbar.“ |
| GoalAdoptStage / GoalReviewView / GoalEventViews | Übernahme, Anpassung, Event-Tag, Ergebnis | GoalLifecycle | Bestätigen | – |
| GoalsSettingsView | Ziele verwalten, Archiv | GoalStore | Bearbeiten, Löschen | – |
| TrainingDetectionSettingsView | Erkennung an/aus, Orte/Studio, Bewegung, Standort „Immer“ | CoreMotion, CoreLocation | Schalter, Orte | Hinweise „Bewegung & Fitness aus“, „Standort aus“; ProgressView |
| WeekPlanFlowView | Woche mit Einheiten, „Warum so?“, Geplante Belastung, Balance, Ziehen zum Tauschen, Einheit ändern, freie Lücken aus dem Kalender | KI (WeekPlanner), Kalender | Anpassen, Übernehmen, Ziehen | ProgressView; „Offline geplant – AyriAI verfeinert, sobald verbunden“ |

### 3.4 Ernährung

| Screen | Metrik / Funktion | Datenquelle | Interaktionen | Zustände |
|---|---|---|---|---|
| NutritionView | Tages-kcal gegen Ziel, Protein, Kohlenhydrate, Fett | NutritionStore (`hm.nutrition.json`), NutritionGoals | – | 0 bei leerem Tag |
| | Mahlzeiten mit Einträgen („Schätzung“-Marke) | NutritionStore | Wischen: Löschen/Verschieben; Menü: Kopieren nach …, Alle löschen; Mahlzeit speichern | „Noch frei – gestriges … kopieren“ |
| | Tipp-Zeile (z. B. Skyr-Portion) | Regel | – | – |
| | Rückgängig-Toast | – | Rückgängig | – |
| | Erfassen-Leiste (Teal): Suche, Barcode, Kamera | – | öffnet FoodCapture | – |
| | Intervallfasten-Karte | FastingStore | Einrichten / Anpassen | aus: Hinweis „optional“ |
| | Datum wechseln (Heute/Morgen) | – | Wechseln | – |
| FoodCaptureView | Suche (lokal + Open Food Facts „Markenprodukte“), Barcode, Foto, „Schnell“ (nur kcal & Makros), Beschreiben, gespeicherte Mahlzeiten, Rezepte, gestrige Mahlzeit kopieren | lokal, Open Food Facts, KI | Hinzufügen, Löschen, Rezept bearbeiten | „Wird gesucht, sobald du online bist.“ |
| BarcodeScanView | Kamera-Scan | AVFoundation, Open Food Facts | – | „Kein Kamerazugriff“, ProgressView, nicht gefunden |
| AIFoodReviewView | erkannte Lebensmittel mit Mengen, Nährwerten, Nährwerttabelle | KI (NutritionAI) | Mengen ändern, Übernehmen | Skeleton/AuroraSweep beim Laden, KI-Fehler |
| FoodDetailView | Nährwerte je Portion | OFF / lokal | Menge, Hinzufügen | – |
| CustomFoodView | eigenes Lebensmittel | Eingabe | Speichern | – |
| RecipeViews | Rezept mit Zutaten, Portionen | lokal | Bearbeiten, Löschen | ProgressView |
| FastingViews | Plan 16:8 / 18:6 / eigener, Essensfenster, Erinnerung | FastingStore, Mitteilungen | Einrichten, Ausschalten | Gesundheitshinweis |
| NutritionGoalsView (`.nutritionGoals`) | Ziel (Gewicht → Zielgewicht), Tempo pro Woche, Prognose, Tagesziel, Makros, Smarte Anpassung (Trainingstage höher, Trainingskalorien gutschreiben), Mahlzeiten-Verteilung | NutritionGoals, HK Gewicht und Energie, EnergyBalanceCalculator | Regler, Schalter, Mahlzeit hinzufügen/entfernen | „Sobald deine Gesundheitsdaten geladen sind …“, „Setz ein Zielgewicht in den Einstellungen …“ |
| NutritionTrendsView (`.nutritionTrends`) | Kalorien je Tag gegen Ziel, Makro-Verteilung, „Dein echter Verbrauch“ (Regel, mit AyriAI beschriftet), Trendgewicht 4 Wochen, größte Kalorienquellen | NutritionStore, HK Gewicht | Zeitraum | „Noch keine Einträge in diesem Zeitraum.“ |

### 3.5 Planer (Sheet) und Tagesabläufe

| Screen | Metrik / Funktion | Datenquelle | Interaktionen | Zustände |
|---|---|---|---|---|
| PlannerView | Phase (Morgen/Tag/Abend/Nacht) mit „bis …“, Zeiten ändern | PlannerLogic, Settings | Zeiten ändern | – |
| | Los-Check: Abfahrt, Immer dabei, Heute zusätzlich (automatisch aus Kalender, Training, Wetter) | PlannerStore, Kalender, Wetter | abhaken, „Trotzdem los“ | „Alles dabei – los geht's“, „Los-Check nachholen“ |
| | Kalender heute, „Los …“, Wochenfokus | EventKit | – | „Kalenderzugriff erlauben, um Termine zu sehen“ |
| | Top 3 für heute | PlannerStore | Hinzufügen, Bearbeiten, Auf morgen, Löschen, Verschieben | leer: „Was sind heute deine drei wichtigsten Dinge?“ |
| | Als Nächstes | Kalender | – | „Nichts mehr geplant“ |
| | Schlafenszeit: Bedarf, Wecker, Bett um … | SleepPlan | – | – |
| | Abendroutine & Rückblick, Für deinen Körper, Notiz für heute, Ausblick | PlannerStore, Erholung | abhaken, Notiz | – |
| | Sektionen anpassbar (planMorning/planDay/planEvening) | LayoutStore | Langdruck → LayoutEdit | – |
| RoutinesScreen (`.routines`) | Abfahrt, Wegzeit, Unterwegs mit, Immer dabei, Automatisch ergänzen, Abendroutine, Supplements, Erinnerungen (Los-Check, Runterfahren, Tagesrückblick) | PlannerStore | Bearbeiten, Sortieren, Zurücksetzen | – |
| JournalScreens | Einträge, Suche, Serie, Stimmungsverlauf, „Was deine Stimmung hebt“, Eintrag (gut, dankbar, morgen, Tagesbilanz) | PlannerStore Journal | Suche, Eintrag öffnen | „Tag abgeschlossen – dieser Eintrag ist final.“ |
| DayPlanFlowView („Tag planen“, 4 Schritte) | Energie, Top 3, Zeitleiste mit Vorschlägen („Vorschlag von AyriAI“ = Regel), Fertig | DayPlanner (Regel), Kalender, Erinnerungen | Auswahl, Ziehen, „Später“ | ohne Kalender nur Top 3 |
| DayReviewFlowView („Tag abschließen“, 5 Schritte) | Wie war dein Tag (Zahlen + Gefühl), Top 3, Was lief gut, Dankbarkeit (optional), Kopf leeren, Morgen vorbereiten mit Wecker | PlannerStore, BrainDumpSorter (KI), WakeAlarm | Sprechen/Tippen, „Weiter“, „Abendroutine starten“ | ProgressView beim Sortieren; AlarmKit nicht verfügbar → Mitteilung |
| MorningTourView | Schlaf (Bettzeit), Erholung, Vitalwerte (x von n normal), Belastungsziel 0–21, Angaben/Check-in, optional Einschätzung (KI, Text läuft live ein), Übergang zu „Tag planen“ | HK/GH, CheckIn, KI | Ja/Nein Einschätzung, Angaben ändern, „Tag planen · 1 Min.“, „Später · zum Dashboard“ | „Noch keine Vitalwerte der letzten Nacht.“, „AyriAI ist gerade nicht erreichbar“ |
| EveningIntroView | Abend-Einstieg, Übergang zu Routine und Abschluss | PlannerStore | Starten / Später | – |
| PauseSheet | Pause-Zeitraum (Tage, bis, offen), Kalender-Treffer, Wochenend-Weckzeit | PauseStore, Kalender | Starten, Beenden | – |

### 3.6 AskAyri, Einstellungen, Onboarding

| Screen | Metrik / Funktion | Datenquelle | Interaktionen | Zustände |
|---|---|---|---|---|
| AskAyriView | Chat mit Verlauf („Letzte Fragen“, `hm.ask.history`), Thema (AskTopic), Quellen-Zeile mit Mini-Diagramm, Ziel-Erkennung → „Ziel anlegen“, Training eintragen mit Entwurf und Puls aus GH | KI (streamJSON, generateJSON), 90 Tage Daten | Senden, Erneut senden, Eintragen, Verwerfen | „AyriAI denkt nach“, „AyriAI ist gerade nicht erreichbar“, „Keine Pulswerte für diesen Zeitraum …“ |
| AppSettingsView | siehe 5.1 | lokal, Schlüsselbund | – | Kalender: „In iOS erlauben“ |
| OnboardingTour | siehe 5.2 | – | Weiter, Überspringen | – |
| LayoutEditView | Sektionen einer Seite ordnen und ein-/ausblenden | LayoutStore | Ziehen, Schalter, Zurücksetzen | – |
| StartSplashView / IslandRing | Start und Ladeanzeige | – | – | lädt |

---

## 4. AyriAI – alle Stellen

### 4.1 Technik

- **Zentrale:** `Services/FitnessBriefingService.swift`.
  - `generateBriefing(...)`: Gemini `gemini-flash-latest`, maxOutputTokens 1500, Timeout 20 s, bis zu 4 Versuche.
  - `generateJSON(prompt:apiKey:maxOutputTokens:thinkingBudget:timeout:retryOnTimeout:imageJPEG:)`:
    Standard 3000 Tokens, thinkingBudget 512, Timeout 20 s; optional mit Bild.
  - `streamJSON(...)`: SSE-Streaming mit `gemini-flash-lite-latest`, Ausweichmodell `gemini-flash-latest`.
  - `generateForNow(...)`: Briefing für morgens bzw. abends ab 17 Uhr, mit Check-in und Ernährungs-Zusammenfassung.
- **Ersatz:** Liefert Gemini keine Antwort oder fehlt der Schlüssel, übernimmt `withClaudeFallback` →
  `Services/ClaudeService.swift` (Messages-API per HTTP, `complete`/`stream`, `fallbacks: "default"`, effort).
- **Schlüssel:** `Models/APIKeySettingsStore.swift`, Schlüsselbund `geminiApiKey` und `claudeApiKey`;
  optionale Workspace-ID `hm.ai.claudeWorkspace` → Header `anthropic-workspace-id`. Prüfung über
  `APIKeySettingsStore.hasAnyKey`.
- **Fehlerfälle** (`FitnessBriefingError`): `missingAPIKey`, `noData`, `network`, `apiError`.
- **Briefing-Eingaben** (`dataSummary`): Schlafdauer und Score, Erholung mit Zone, Ruhepuls, Belastung
  (heute bzw. gestern) mit Workouts, Ø 7 Tage Erholung und Belastung, Check-in (Text und JSON),
  Ernährungs-Zusammenfassung.

### 4.2 Echte KI-Aufrufe

| Stelle | Datei | Aufruf | Eingaben | Wo erscheint der Text |
|---|---|---|---|---|
| Morgen-Tour, Einschätzung | `DashboardView+Launch` (`generateAyriBriefing`) | generateBriefing / Stream | dataSummary, Check-in, Tagesplan | Tour-Schritt „Einschätzung“; gespeichert in `FitnessBriefingStore` |
| Frag AyriAI (Chat) | `Services/AskAyri.swift`, `Views/Premium/AskAyriView.swift` | streamJSON | Frage, Thema, 90 Tage Kontext (DataTopic), Verlauf | Chat-Blasen mit Quellen-Diagramm |
| Frag AyriAI: Training eintragen, Ziel erkennen | `AskAyri.swift` | generateJSON | Freitext | Entwurfskarte bzw. „Ziel anlegen“ |
| Einstiege in Frag AyriAI | AskAyriButton (Heute-Kopf), AskTopicChip (Schlaf, Erholung, Belastung, Stress, AyriAge, Übung), Langdruck auf AuroraOrb | – | Thema | AskAyriView |
| Training nachtragen | `Views/Training/TrainingLogView.swift` | generateJSON | Text oder Diktat, Puls aus GH | Entwurf zum Übernehmen |
| Kopf leeren | `Services/BrainDumpSorter.swift` | generateJSON | Freitext | Tag abschließen, Schritt „Kopf leeren“ (sortiert in Erinnerungen, Top 3, Morgen) |
| Wochenplanung | `Services/WeekPlanner.swift` | generateJSON | Ziel, Vorlagen, Kalender-Lücken, Erholung | WeekPlanFlow („Warum so?“); Regel-Ersatz „Offline geplant“ |
| Zielplan | `Services/Training/GoalPlanner.swift` | generateJSON (maxTokens 8000) | Ziel, Stand, Lauftage, Verlauf | GoalPlanView; Regel-Ersatz mit Hinweis |
| Einordnung nach dem Training | `ActiveWorkoutController.assessment` | generateBriefing | Workout-Werte | WorkoutSummaryView; Regeltext als Ersatz |
| Essen erkennen | `Services/NutritionAI.swift` | generateJSON mit Bild | Foto, Beschreibung, Nährwerttabelle | AIFoodReviewView |

### 4.3 Regelbasiert, aber mit „AyriAI“ beschriftet

| Stelle | Datei |
|---|---|
| Tagesvorschläge, „Vorschlag von AyriAI“, „AyriAI-Satz“ | `Services/DayPlanner.swift` |
| „Dein echter Verbrauch“ | NutritionTrendsView |
| Smarte Anpassung | NutritionGoalsView |
| „AyriAI-Einschätzung“ beim Ziel anlegen | GoalCreateView |
| „Offline geplant“ (Wochenplan-Ersatz) | WeekPlanner |
| Einstiegsfragen-Text | IntroQuestions |

### 4.4 Gestaltung von AyriAI

- **Zeichen:** `AuroraOrb` (ruhiger Teal-Ring), Wortmarke in Teal, `AuroraSweep` als Ladeeffekt.
- **AyriAge:** neutral bzw. weiß.
- **Toter Code:** `FitnessBriefingRow` (Briefing-Karte auf Heute) wird nicht mehr verwendet.

---

## 5. Einstellungen, Onboarding, Benachrichtigungen, Widgets, Animationen

### 5.1 Einstellungen (`Views/Premium/Settings/AppSettingsView.swift`, Werte in `Models/AppSettings.swift`)

| Gruppe | Einträge |
|---|---|
| Profil | Name, Geburtsdatum, Größe/Gewicht (aus HK) |
| Pause | Pause starten oder beenden (PauseSheet) |
| Allgemein | Startseite anpassen, AyriAge anpassen, Planer anpassen (LayoutEdit) |
| Ziele | Training pro Woche, Zielgewicht, Schritte, Kalorien |
| Schlaf | Weckzeit, Grundbedarf |
| Kalender & AyriAI | Kalender verbinden, Termintitel an die KI senden, Fokuszeiten in den Kalender, Gemini-Schlüssel, Claude-Schlüssel mit Workspace-ID |
| Datenquelle | Google Health verbinden/trennen (OAuth) |
| Mitteilungen | Los-Check, Abendroutine, Wochenplanung Sonntag, Töne, Haptik |
| Abläufe | Morgen-Tour automatisch, Abend-Intro automatisch, Bildschirm an beim Training |
| Tag abschließen | Dankbarkeit an/aus |
| Training | Ziele (GoalsSettingsView), Trainingserkennung (TrainingDetectionSettingsView) |
| Hilfe | App-Tour erneut, Tipps & Erklärungen, Über (Datenquellen, Open Food Facts ODbL) |

**Speicherung:** 101 Schlüssel mit `hm.*` in UserDefaults, z. B. `hm.days`, `hm.checkins`, `hm.goals`,
`hm.pauses`, `hm.plan.*`, `hm.settings.*`, `hm.tagesform.*`, `hm.nutrition.json`, `hm.activeWorkout.json`,
`hm.ask.history`, `hm.tab`, `hm.tourDate`, `hm.eveningDate`, `hm.onboardingDone`. API-Schlüssel liegen im
Schlüsselbund.

### 5.2 Onboarding

- **OnboardingTour** (`Views/Premium/Onboarding/OnboardingTour.swift`, `DashboardView+Onboarding`).
- **Ablauf:**
  1. Willkommen.
  2. Stationen mit Hervorhebung echter UI-Teile über Anker-Frames: tagesformHead, tagesformGauges,
     homeRail „Deine Bereiche“, ageSection, tabTraining, tabFood, nextStrip, settingsButton.
  3. Ready: Ziele, Weckzeit/Schlaf, Kalender verbinden.
- Nach dem Abschluss wird `hm.onboardingDone` gesetzt. Erneut abrufbar unter Einstellungen → Hilfe.
- **Dazu gehören:**
  - IntroQuestions (Einstiegsfragen).
  - AyriAgeReveal (erste Enthüllung des AyriAge).
  - Berechtigungsabfragen beim ersten Bedarf (HealthKit beim Start, die übrigen kontextbezogen).

### 5.3 Benachrichtigungen (alle lokal, `UNUserNotificationCenter`, Router `NotificationRouter`)

| Kennung | Inhalt | Aktionen / Ziel |
|---|---|---|
| `hm.plan.departure` | Los-Check: „In 20 Minuten geht's los …“ | öffnet Planer |
| `hm.plan.los.today` | „Los in 10 Min.“ | Planer |
| `hm.plan.review` | Tagesrückblick | Tag abschließen |
| `hm.plan.evening` | Abend | Abend-Intro |
| `hm.windDownReminder` | „Zeit runterzufahren“ | Planer Abend |
| `hm.wakeAlarm` | Wecker „Guten Morgen“ (AlarmKit ab iOS 26, sonst Mitteilung) | Morgen-Tour |
| `hm.weekplan.*` | „<Vorlage> in 30 Min.“ | Vorlage starten (pendingTemplate) |
| `hm.weekprompt.sunday` | Sonntag 18:00 „Nächste Woche planen“ | WeekPlanFlow |
| `hm.fasting.windowEnd` | „Dein Essensfenster endet“ | Ernährung |
| GoalLifecycle | „Heute ist dein <Event>/Testtag“, „Dein Ziel braucht eine Anpassung“ | Ziel-Seite (pendingGoalID) |
| `hm.workout.forgotten` | „Training noch aktiv?“ | „Beenden um …“ |
| Trainingserkennung | „Sieht nach X aus“ | Aufzeichnen, Später, Kein Training |
| Trainingserkennung | „X wird aufgezeichnet“ | Verwerfen |
| Trainingserkennung | „Training beenden?“ beim Verlassen eines Orts | Beenden |
| Trainingserkennung | „Im Studio angekommen“ | Vorlage starten, Andere |

Hintergrund: BGTask `hm.trainingDetection.refresh`, Ortsüberwachung, Bluetooth und Audio im Hintergrund.

### 5.4 Widgets und Live Activities

- **Keine Home- oder Sperrbildschirm-Widgets.** Das Target `HealthWidgets` enthält nur Live Activities.
- **LiveWorkoutLiveActivity:** Dynamic Island (kompakt, minimal, erweitert) und Sperrbildschirm mit
  Timer, Puls, Detail (Distanz, Satz) und Countdown der Satzpause.
- **RestTimerLiveActivity:** Countdown der Satzpause.
- **Attribute:** `Shared/*Attributes.swift`. Farben und Schriften kommen aus der gemeinsamen `AppPalette.swift`.

### 5.5 Animationen

| Art | Wo |
|---|---|
| „Karte wird Seite“ (cardFrame + `CardTransition`), Wischen vom linken Rand zum Schließen | alle PremiumScreen-Unterseiten |
| `PulseSectionScroll` (Sektionen mit Einblenden) | Heute, `PremiumFocusScaffold`, Planer, AyriAge |
| `ArcGauge`, `ScoreRing`, `AnimatedNumber` (Zahlen zählen hoch) | Tagesform, Detailseiten, Tour |
| `fadeUp`, `growX/Y` (Balken wachsen) | Karten und Diagramme |
| `PulsingDot` (UIViewRepresentable `PulseDotLayer`) | Live-Puls, laufendes Training |
| `TourMotion` | Morgen-Tour (Stationen, Zahlen, Übergänge) |
| `AuroraOrb` / `AuroraSweep` | AyriAI-Zeichen, KI-Ladezustand |
| IslandRing, StartSplashView | Laden und App-Start |
| `TimelineView` (39×) | Uhren, Live-Timer, Countdown, Stress-Verlauf |
| `Canvas` (26×) | eigene Diagramme, Pulsverlauf, Route |
| `withAnimation` (307×), `asyncAfter` (52×) | Zustandswechsel, gestaffelte Abläufe |
| `decorativeMotion` | respektiert „Bewegung reduzieren“ |
| Haptik und Töne passend zu Animationen | `Feedback.play`, `.appHaptic` |

---

## 6. Was ein komplettes Redesign technisch einschränkt

### 6.1 Architektur und Navigation

1. **Eigene Navigation statt NavigationStack.**
   - `DashboardView` steuert alle Ebenen über ein Dutzend Zustände und feste `zIndex`-Werte
     (0 bis 4 plus Overlays).
   - Neue Hierarchien, echte Push-Navigation oder iPad-Layouts würden einen Umbau dieser Zentrale
     erfordern. Davon betroffen sind Mitteilungs-Einsprünge, Onboarding-Anker und der Übergang
     „Karte wird Seite“.
2. **Ein großer Wurzel-View.**
   - `DashboardView` mit fünf Extensions hält Tabs, Abläufe, Sheets, Startlogik und `scenePhase`.
   - Änderungen dort haben hohe Seiteneffekte, etwa auf die Reihenfolge von Tour, Splash, Tag planen
     und Tag abschließen.
3. **Mitteilungs-Router** (`pendingTab`, `pendingGoalID` …) verweist auf konkrete Screens. Wer Screens
   umbenennt oder zusammenlegt, muss den Router mitziehen.
4. **Onboarding-Anker.**
   - Die Tour hebt echte UI-Elemente über gemessene Frames hervor: tagesformHead, nextStrip, tabTraining …
   - Verschobene oder entfernte Elemente brechen die Tour.
5. **LayoutStore-IDs** (`home`, `age`, `planMorning`, `planDay`, `planEvening` mit festen Sektions-IDs)
   sind beim Nutzer gespeichert. Neue Sektionen brauchen Migration oder Standardwerte.

### 6.2 Fest verdrahtete Layouts

- **Feste Größen:** 393× `.frame(width:)` und 368× `.frame(height:)`, dazu 1.127 Paddings mit Zahlen.
  Viele Karten, Ringe und Diagramme sind auf iPhone-Breite im Hochformat abgestimmt.
- **Schriften:** 1.444× `AppPalette.font(size, …)` mit festen Punktgrößen und 392× `.system(size:)`.
  Dynamic Type wird praktisch nicht unterstützt; eine Umstellung ist flächendeckend.
- **Farben außerhalb der Tokens:**
  - 991× `.opacity`, davon 598× `Color.white.opacity(...)`.
  - 72× `Color(hex:)` in 24 Dateien.
  - Nebenpaletten (`NutritionPalette`, `GoalCardPalette`, `TrainingStyle`).
  - Ein Hell-Modus oder ein neues Farbsystem greift nicht nur über `AppPalette`. Die App ist dunkel ausgelegt.
- **Geometrie:** 86 `GeometryReader`, eigene Diagramme mit Canvas und Shape statt Swift Charts. Jedes
  Diagramm ist Einzelarbeit.
- **Texte im Code:** keine `Localizable.strings`. Alle Texte sind deutsch und fest in den Views. Längere
  oder andere Texte können feste Breiten sprengen.
- **Wenig wiederverwendet:** Viele Screens bauen Karten selbst, statt Pulse-Bausteine zu nutzen.
  `PulseHeader`, `PulseListRow`, `DataSourceLine` und `PulseSegment` sind definiert, aber ungenutzt.
- **Ältere Schichten:** `FocusStackView`, Atmosphere- und ScreenGlowStyle-Farben werden ignoriert, sind
  aber noch vorhanden.

### 6.3 Logik in Views

- Formatierung, Leerzustände und teils Berechnungen stehen direkt in den Views (z. B. Tagesform, Planer,
  Wochenrückblick). Ein visuelles Redesign muss diese Logik mitnehmen oder vorher herauslösen.
- **52× `asyncAfter`:** zeitgesteuerte Abläufe in Tour, Abläufen und Toasts hängen an Animationsdauern.
- **11× `AnyView`:** dynamische Kartenwahl (homeCard-Switch).

### 6.4 Plattform-Abhängigkeiten

- **HealthKit und Google Health:**
  - Datenlage bestimmt viele Leerzustände (4 Wochen für AyriAge, 2 Wochen für die Trainingslast,
    30 Tage für Erholungs-Treiber, Check-in-Mindestanzahl).
  - Ein Redesign muss alle diese Zustände abbilden.
- **Live Activities:** teilen `AppPalette.swift` mit der Extension. Token-Änderungen wirken auch dort, und
  Dynamic Island hat feste Größen.
- **AlarmKit** nur ab iOS 26, abgesichert. Kamera, Standort, Bluetooth, Bewegung und Sprache brauchen
  jeweils Berechtigungs- und Fehlerzustände.
- **Schriftdateien:** Montserrat und Barlow, über `UIAppFonts` eingebunden. Neue Schriften erfordern
  Änderungen an `project.yml` und `xcodegen generate`.
- **Gespeicherte Daten:** `Codable`-Modelle in UserDefaults. Neue Felder müssen optional sein, damit
  vorhandene Daten lesbar bleiben.

### 6.5 Performance

- **Heute:** sehr viele Karten mit Animationen. Tabs werden erst beim Öffnen aufgebaut; das bitte
  beibehalten.
- **Laufende Neuberechnung:** `TimelineView` (39×) und Live-Timer berechnen ständig neu. In Live-Trainings
  laufen GPS, BLE-Puls, Sprachansagen und Live Activity gleichzeitig. Zusätzliche Effekte (Blur, Material,
  Schatten) kosten dort Akku.
- **Datenmenge:** 182 Tage Verlauf mit Backfill. Diagramme über 30–182 Tage zeichnen in `Canvas`. Neue
  Diagramme sollten Daten vorab verdichten.
- **Unnötiges Neuzeichnen:** Große `@Published`-Stores (`HealthKitDataStore`, `historyRevision`) zeichnen
  bei jedem Laden viele Views neu. Feinere Zustände würden helfen.

### 6.6 Arbeitsumgebung

- Hier gibt es keinen Compiler. Änderungen werden vom Nutzer in Xcode gebaut. Große Umbauten deshalb in
  Etappen und mit `scripts/check_braces.py` absichern.
- Hilfsskript `scripts/pulse_restyle.py` für mechanische Stilumstellungen: Radien, Teal-Knöpfe, Surface,
  keine Schatten.

### 6.7 Bekannte Altlasten (ohne Funktion, beim Redesign aufräumbar)

- **Ungenutzter Code:** `FitnessBriefingRow`, `FocusStackView`, Atmosphere- und ScreenGlowStyle-Farben,
  `GoalCardPalette`-Logik, ungenutzte Pulse-Bausteine.
- **Vom Build ausgeschlossen:** die Budget- und Haushaltsdateien (siehe 1.2).
- **Veraltete Texte:**
  - Untertitel der Startseiten-Sektion „Tagesform“: „Erholung, Schlaf, Belastung · Briefing“, obwohl das
    Briefing entfernt ist.
  - Kommentar zur TrendCard verweist auf ein nicht mehr vorhandenes `AppPalette.theme`.
