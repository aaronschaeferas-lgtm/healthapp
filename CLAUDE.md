# Vela Health – Arbeitsregeln und Übergabe

SwiftUI-App „Vela Health“ (Bundle/Target heißt weiter `HealthMetricsApp`) im Ordner `HealthMetricsApp/`.
Gesundheits- und Fitness-App im WHOOP-Stil mit Planer, Training, Ernährung und dem KI-Coach „AyriAI“.
Dieses Dokument ist die Übergabe aus einer langen Sitzung – erst lesen, dann loslegen.

## Feste Regeln

- **Antworten immer auf Deutsch**, kurz und klar.
- **Immer die iOS-App bauen** (SwiftUI) – keine HTML-Prototypen.
- **Einziger Arbeits-Branch: `redesign/nachtgold`.** Nach jeder Aufgabe/Etappe dort committen und pushen
  (`git push -u origin redesign/nachtgold`). **Keinen Pull Request** anlegen. `redesign/vela` und
  `claude/ios-health-whoop-metrics-flwyzp` sind ältere Stände und werden nicht mehr benutzt.
- Commit-Nachrichten auf Deutsch, enden mit den Attributionszeilen aus dem System-Hinweis der Sitzung.
- **Keine Modellbezeichnungen** (z. B. Claude-Modellnamen) in Code-Kommentaren oder Commits – Ausnahme: die
  technische Modell-ID in `Services/ClaudeService.swift`.
- **Hier gibt es keinen Compiler** – der Nutzer baut selbst in Xcode. Deshalb sorgfältig selbst prüfen und
  Warnungen vermeiden. Vor jedem Commit: `python3 scripts/check_braces.py` (muss `ALL OK` melden).
- Projekt wird mit **xcodegen** erzeugt (`HealthMetricsApp/project.yml`). Kommen Dateien dazu oder ändert sich
  `project.yml`, den Nutzer erinnern: **`xcodegen generate`** ausführen. `Info.plist` ist generiert (nicht im Repo).
- Neue Teile kommen meist als ZIP mit `CLAUDE_CODE_BRIEFING_TEILxx.md` + Design-Referenzen; große Teile in
  Etappen umsetzen und nach jeder Etappe pushen.

## Swift-Fallstricke (aus Erfahrung)

- Swift 5, iOS 17 als Ziel, Xcode-26-SDK: Views sind MainActor; Stores sind `@MainActor`.
- Kein `let x = x`/`guard let x = x`, wenn `x` eine lokale Variable im selben Scope ist (Fehler) – umbenennen.
- Tupel immer mit Labels (`(start: a, end: b)`); keine Ternaries, die gelabelte Tupel liefern.
- Neue `Codable`-Felder optional, damit gespeicherte Daten lesbar bleiben.
- Memberwise-Inits folgen der Deklarationsreihenfolge.
- Dateien mit `Timer.publish`/Combine-Typen in Properties brauchen `import Combine`.
- `[weak x]` nicht in inneren Closures, wenn `x` außen schon stark gefangen ist – vorher `let model = x`.
- APIs, die erst ab iOS 26.x existieren, mit `#if canImport(…)` + `if #available` absichern (siehe `WakeAlarm`).

## Architektur – wo was liegt

`HealthMetricsApp/HealthMetricsApp/`:
- `Views/DashboardView.swift` (+ Extensions `+Home`, `+Launch`, `+Planner`, `+Onboarding`, `+WeekPlan`):
  Wurzel mit eigenen ZStack-Ebenen. z-Reihenfolge: Root, Tab-Leiste 1, Planer-Sheet 1.5, Premium-Screens 2,
  Layout-Edit 2.4, Wochenplan 2.5, Toast 3, Splash 3.5, Tour/Abend 3.6, Tag planen 3.65, Tag abschließen 3.7.
- Tabs: **Heute · Training · Ernährung** (`RootTab`). Der Planer ist kein Tab mehr, sondern ein Sheet
  (`Views/Premium/PlannerSheet.swift`, `PlannerView.swift`).
- **Leiste „Als Nächstes“** auf Heute: `Views/Premium/NextUpStrip.swift` (Pause → Los-Check → Tag planen →
  Tag abschließen/Nach Abschluss → nächster Termin → nichts mehr).
- **Tag planen** (morgens, 4 Schritte): `Views/Premium/DayPlan/*`, Logik `Services/DayPlanner.swift`,
  Daten `Models/DayPlan.swift` (`DayPlanStore`, UserDefaults `hm.days`).
- **Tag abschließen** (abends, 5 Schritte, Dankbarkeit optional): `Views/Premium/DayReviewFlowView.swift` +
  `Views/Premium/DayClose/*` (Top 3, Kopf leeren mit `Services/BrainDumpSorter.swift`, Morgen vorbereiten mit
  Wecker `Services/WakeAlarm.swift` – AlarmKit ab iOS 26, sonst Mitteilung).
- Planer-Daten: `Models/PlannerStore.swift` (Top 3, Routinen, Journal), Kalender/Wetter
  `Services/PlannerContextService.swift`, Erinnerungen-App `Services/RemindersService.swift`.
- Auftakt (App-Start): `Views/Launch/NGLaunchSequence.swift`; Morgen-Tour: `Views/Tour/*` (`NGMorningTour`, Daten
  `NGTourData`, Bausteine `NGTourParts`); Abend-Intro `Views/Premium/EveningIntroView.swift` startet nicht mehr von selbst.
- Training (Teil 14/18/20): `Services/Training/*` (u. a. `ActiveWorkoutController`, `GoalPlanner`,
  `GoalProgress` – Cardio-Vorgaben aus Ziel-Einheiten), Views unter `Views/Training/*`.
- Wochenplanung: `Models/WeekPlan.swift`, `Services/WeekPlanner.swift`, `Views/Premium/WeekPlan/*`.
- Ernährung (Teil 16): `Services/NutritionAI.swift`, `Models/Nutrition/*`.
- Einstellungen: `Views/Premium/Settings/AppSettingsView.swift`, Werte in `Models/AppSettings.swift`.
- **Design (Vela):** Tokens in `Utilities/VelaTokens.swift` (+ `VelaTokens+Extras.swift`): `VelaColor`, `VelaFont`
  (Geist, Text-Stile mit Dynamic Type; `VelaFont.sized/number/symbol` nur für layoutabhängige Größen), `VelaSpace`,
  `VelaRadius`, `VelaMotion`, `VelaHaptic` (abspielen über `Feedback.vela`). Bausteine in `Views/Components/Vela/`.
  Regeln: kein `Color(hex:)`, kein `Color.white.opacity`, kein `.font(.system(size:))` außerhalb der Tokens.
  `AppPalette` gibt es nicht mehr (`AppPalette.swift` hält nur Karten-Modifier/Übergänge). Umstellhilfe:
  `scripts/vela_restyle.py <dateien>`.
- **KI-Orb:** `Views/Components/Vela/VelaOrb.swift` = SwiftUI-Port von „thinking-orbs“ 0.3.2 (MIT, Hinweis im
  Dateikopf): `VelaOrb(state:size:tint:)`, 9 Zustände, Größen 64/32/20, steht bei Reduce Motion. Eingesetzt statt
  Spinnern bei KI-Arbeit (AyriAI-Blatt, Heute, Briefing, Essen erkennen, Kopf leeren, Wochenplan-Wünsche) und
  als „listening“ im Diktat-Knopf. Nur zeigen, solange die KI wirklich arbeitet.
- **Metall-Rahmen:** `Views/Components/Vela/VelaMetal.swift` (`VelaMetalBorder(preset:cornerRadius:animated:)`) +
  `VelaMetal.metal` (Port von Paper Shaders „liquidMetal“, Apache-2.0; Presets nach metal-fx, MIT). Shader als
  ShapeStyle des Strichs, 15 fps, steht bei Reduce Motion/Stromsparen/Hintergrund. Einsatz: AyriAI-Briefing-Karte
  auf Heute (`TodayAyriRow`, Pillenform `TodayAyriPillChrome` Radius 32), fließt immer.
- **Border Beam:** `Views/Components/Vela/VelaBorderBeam.swift` = Port von border-beam 1.4.1 „md“ (MIT):
  `VelaBorderBeam(size:variant:strength:)` als Overlay, um das Eingabefeld im AyriAI-Blatt (colorful, 0,7).
- **Touren:** AyriAI-Zeichen in Morgen-Tour, Onboarding-/Vela-Tour, Abend-Intro und Tour-Hinweis = `VelaOrb`
  (`.breathing`, beim Denken `.working`) statt `AuroraOrb`.
- **AyriAI-Avatar:** `Views/Components/Vela/VelaBotAvatar.swift` = SwiftUI-Port des „ghost“ aus bot-avatars 0.2.2
  (MIT): Rig 1:1 (Blick, Blinzeln, Sprung mit Drehung, Hüpfen beim Arbeiten, Schlaf), Körper als 17 Schichten mit
  „smooth“-Schattierung (kein Fell). Im AyriAI-Blatt mittig im Leerzustand (`working`, solange AyriAI denkt);
  „Letzte Fragen“ und der 90-Tage-Satz sind dafür entfallen.
- **Übergänge (umgesetzt):** Tab-Wechsel = T4 „Kaskade“: `Views/Components/Vela/VelaTransitions.swift`
  (`.velaCascade(index)`, Umgebung `velaCascadeActive/At/Style`; Auslöser `tabSwitchAt` in `selectTab`, Crossfade
  140 ms in `RootVisibility`), dehnbare Chalk-Linie in `VelaTabBar`. Seite öffnen = „Karte wird Seite“ wie der
  App-Start (`CardRevealModifier`: Seite skaliert aus der Karte, Radius → Displayecken; `CardMotion` =
  `VelaMotion.launch/launchClose`; Heute zoomt um die Kartenmitte auf 108 % + 45 % dunkler, `rootRecedeAnchor`). Neue Blöcke: oben in Tabs/Seiten `.velaCascade(0…3)` setzen.
- **Gewicht & Schritte (Handoff 20.10.):** `Views/Detail/BodyGoalDetailViews.swift` – `WeightDetailView`
  (Trendgewicht, Messpunkte, Ziel/Prognose bis Zieldatum, Ziel-Meter, Tempo vs. Plan aus `NutritionGoals`,
  „+“ = Gewicht eintragen) und `StepsDetailView` (Tag/Woche/Monat/Jahr-Balken, Ziel gestrichelt, Ø/Ziel erreicht/
  Distanz, „Über den Tag“, Schrittziel-Blatt). Als `PremiumScreen.weight/.steps` (Karte wird Seite) aus Körper →
  Körperdaten und Heute → Tagesziele. `GoalDetailView` hängt nur noch an der ungenutzten `TrendCard`.

## KI (AyriAI)

- Alle KI-Aufrufe laufen über `Services/FitnessBriefingService.swift` (`generateBriefing`, `generateJSON`,
  `streamJSON`). **Gemini ist Standard**; liefert es keine Antwort, übernimmt automatisch **Claude**
  (`Services/ClaudeService.swift`, Messages-API per HTTP, `fallbacks: "default"`). Ohne Gemini-Schlüssel läuft
  alles über Claude.
- Schlüssel: `Models/APIKeySettingsStore.swift` (Schlüsselbund `geminiApiKey`, `claudeApiKey`; optionale
  Claude-Workspace-ID in UserDefaults `hm.ai.claudeWorkspace` → Header `anthropic-workspace-id`).
  Prüfen, ob KI nutzbar ist: `APIKeySettingsStore.hasAnyKey`.

## Stand (zuletzt erledigt)

- Teil 22 komplett (3 Tabs, Leiste, Planer-Sheet, Tag planen, Tag abschließen in 5 Schritten).
- Fragen in Morgen-Tour, Tag abschließen und Check-in springen nicht mehr automatisch weiter („Weiter“-Taste).
- Morgenroutine-Kasten auf Heute entfernt (Los-Check nur noch in der Leiste).
- Claude als automatischer Ersatz für Gemini inkl. Workspace-ID.
- Plan-Begriffe erklärt und Steigerungen begleitet: `Services/Training/PlanTerms.swift` (Glossar + Erkennung
  „mit 4 Steigerungen“ → `CardioPrefs.strides`, Standard 4 × 20 s / 60 s locker), ⓘ-Knopf
  `Views/Training/PlanTermInfoButton.swift` (Ziel-Plan, „Heute laut Plan“, Cardio-Setup). Live: nach der
  lockeren Strecke Ansage, 15 s Vorlauf, dann Timer „Steigerung 2/4“ / „Locker“ (`ActiveWorkout.stridesFrom`),
  Zonen-Hinweis ab dann stumm.

## Offen / nächste Schritte

- **Hinweis Training-Redesign:** `design/handoff/TRAINING_REDESIGN.md` ist eine Funktions-Inventur des
  Trainingsbereichs (noch mit Vela-Regeln geschrieben); Inhalte, Zustände und Daten gelten weiter, Gestaltung
  richtet sich nach Nachtgold.

- **Design-Nachtrag 12.11.:** Auftakt und Morgen-Tour sind eingebaut (Phase 7a/7b, Testliste
  `docs/nachtgold-phase7-tests.md`). Auftakt `Views/Launch/NGLaunchSequence.swift` (`NGBeat`, `NGFlyLine`/`NGWordFlow`
  = Satz mit Schwung, `NGRibbon` = Lichtband im Canvas, `NGLaunchDirector` = Regie): spielt bei jedem Kaltstart
  (`launch == .splash`), Sätze aus `launchFacts`/`launchMoments`/`launchGreeting` (`DashboardView+Launch.swift`, Satzbausteine
  `NGTourData.sleepBeat/recoveryBeat/loadBeat`), Plasma gedimmt im Ton des Satzes (`launchTone`), Übergabe bei
  `launchReady`, danach am Morgen automatisch die Tour (`finishLaunch`). Morgen-Tour `Views/Tour/NGMorningTour.swift`:
  sechs Blicke (Urlaub vier), `NGFeelScale` (Index ab 0, Check-in 1-basiert), speichert bei jeder Änderung (Quelle
  „tour“), AyriAI ab „Heute“ (`generateAyriBriefing` → erste Chat-Nachricht), Ende „In den Tag“/„Nachfragen“
  (`closeTour`). Alte `MorningTourView`/`TourSteps`/`MorningTourData`/`StartSplashView` gelöscht (`TourMotion` bleibt).
  **Design-Nachtrag 13.11. (offen):** AyriAI im Siri-Stil (`design/handoff/NACHTGOLD.md` §7.2) und Einstellungen mit acht
  Bereichen (§7.3) sind entworfen und können gebaut werden; Beschreibung in `design/nachtgold/Ablaeufe.md`. App-Tour, Check-in,
  Wochenplan und Pause-Blatt sind zurückgestellt: dort nur Farben und Flächen angleichen.
- **Nachtgold (aktuell, Branch `redesign/nachtgold`):** neues Design-System, ersetzt Vela. Alles unter
  `design/nachtgold/`, Auftrag und Ablauf in `design/handoff/NACHTGOLD.md` – **zuerst lesen**. Push auf
  `redesign/nachtgold`. Phase 0 (Plan, `docs/nachtgold-phase0.md`) erledigt, Entscheidungen freigegeben (Abschnitt
  „Freigabe“ dort; Akku ist vorerst egal → Plasma, Unschärfe und Zoom wie im Design). Nach jeder Phase STOPP.
  **Phase 1 (Fundament) erledigt:** `Utilities/NachtgoldTokens.swift` (NGColor, NGTone, NGFont/`.ngFont`, NGSpace,
  NGLayout, NGRadius, NGShadow, NGBlur, NGMotion), Vela-Tokens auf Nachtgold umgelenkt, SF Pro statt Geist (Schriften
  entfernt), Bausteine in `Views/Components/Nachtgold/`: `NGPlasma` (+ `.metal`, MTKView), `NGIcon` (erzeugt mit
  `scripts/nachtgold_icons.py`), `NGSurfaces` (.ngMaterial, .ngGlass – ab iOS 26 `glassEffect` –, Blatt, Drück-Stile),
  `NGBasics`, `NGControls`, `NGDial` (TabDial, RangeIndicator), Vorschau `NGGallery`; Haptik `Feedback.ng(_:)`.
  **Phase 2 (Shell) erledigt:** 4 Tabs (`RootTab` ohne body), `Views/Shell/NGShell.swift` (Plasma-Stimmung `plasmaMood`, `NGChrome` Scroll-Lage, `NGTabPane` =
  TabStage), `NGTabBar.swift` (Glas-Tab-Leiste mit Linse, Live-Leiste, Studio-Hinweis), `NGTabHead.swift` (Schnellzugriff
  mit AyriAI-Punkt, Scroll-Kante, „Training erkannt“-Kapsel, `NGDayStrip`), `VelaTabHeader` im Kopf-Layout `ng-trtab-head`
  (`aside`), AyriAI-Chat = `AskAyriView` im Nachtgold-Stil mit Einschätzung als erster Nachricht
  (`DashboardView+Ayri.swift`, `\.ayriBriefing`), `NGZoom.swift` (Routen-Stapel `screenStack`, Zoom, Vereisen, Wischen).
  **Phase 3 (Heute + Unterseiten) erledigt, wartet auf OK** – Testliste `docs/nachtgold-phase3-tests.md`. Heute
  (`DashboardView+Today.swift`, Karten `Views/Today/NGTodayCards.swift`): Erholungs-Zifferblatt (fest, E2), Belastung/Schlaf,
  Kalorien (`fetchHourlyActiveEnergy`)/Schritte, `NGVitalsCard`, `NGBodyLinks` (AyriAge + Gewicht bis Phase 5,
  `Views/Body/BodyComponents.swift`), `NGSessionCard`, Mitteilungs-Kapsel `todayNoteAside` (E3). Grafiken
  `NGCharts`/`NGScores`/`NGSleepCharts`/`NGLoadCharts`. Seiten im Gerüst `Views/Detail/NGAreaPage.swift`: `NGRecoveryPage`
  (Teilwerte `RecoveryScoreCalculator.breakdown`), `NGSleepPage`, `NGLoadPage` (Tageskurve über
  `StrainScoreCalculator.cumulative`, Stress-Streifen `NGStressStrip` → Stress-Seite). Übrige Seiten (Vital, Stress, AyriAge,
  Rückblick/Archiv, Gewicht, Schritte) behalten ihren Inhalt; Kopf `VelaCompactHeader` = Glas-Zurück + Glas-Gruppe, kein
  eigener Grund. Archiv über langes Drücken auf den Kopf von Heute. Alte Recovery/Sleep/StrainDetailScreen gelöscht.
  „Maximalpuls anpassen“ fehlt (kein Eingabefeld in der App).
  **Phase 4 (Training) erledigt, wartet auf OK** – Testliste `docs/nachtgold-phase4-tests.md`. Bausteine
  `Views/Training/NGTrainingParts.swift` (Typ-Symbol, `NGSessionShape`, `NGTodayFold`, `NGTodayStateCard`, `NGGoalJourney`,
  `NGPhaseBar`, `NGMomentCard`, `NGWorkoutRow`, `NGGoldButton`), Fenster `NGTrainingWindow.swift` (`NGTrainingBackdrop` mit
  Kupfer-Plasma, `NGWindowHead`, Sensor-Pillen, `NGStartTile`), Live `NGLiveChrome.swift` (Kopf, Glas-Knöpfe, Sperre). Tab =
  Wochenring + Heute zugeklappt + Ziel als Weg + Zuletzt mit Bestwert-Moment (Vorlagen-Karussell nur noch in Auswahl/Alle
  Workouts). Kraft-Live mit Sperre und Halten zum Beenden. Übernehmen mit 5-min-Steppern. Alle Workouts über alle Wochen
  („Ältere Wochen laden“). Vorlagen bearbeiten/sortieren (`TrainingAvatarStore.updateTemplate`, `moveTemplate`).
  Umstellhilfe `scripts/nachtgold_restyle.py` (Vela-Farben/Flächen → Nachtgold). Offen: Wochenplan im Zielplan als Säulen,
  Kraft-Ziel-Seite und Entwicklung/Übung nur farblich/Flächen.
  **Phase 5 (Ernährung) erledigt, wartet auf OK** – Testliste `docs/nachtgold-phase5-tests.md`. Tab (`NutritionView`):
  Kalorien-Ring leaf, Kapseln Ziel/gegessen, Karte mit Satz + `NGMacroTrio` + „Essen erfassen“, Mahlzeiten (`NGMealRow`),
  Wasser (`Models/Nutrition/WaterStore.swift`, 250-ml-Gläser, schreibt `dietaryWater`), Fasten-Zeile nur mit Plan (E12),
  Woche (`NGWeekBars`), Gewicht-Zeile (Gewicht nicht mehr auf Heute). Bausteine `Views/Nutrition/NGNutritionParts.swift`,
  Seiten/Fenster `NGNutritionPages.swift`: `NGMealPage` (`.nutritionMeal(day, meal)`), `NGNutrientsPage` (`.nutrients(day)`),
  `NGNutritionHistoryPage` (ersetzt NutritionTrendsView, `.nutritionTrends`), `NGWeightForm`, `NGNutritionWindow`
  (Gerüst mit Leaf-Plasma = `NGTrainingBackdrop(tone: .leaf)`), `NGTextLogView` (Sprechen). Erfassen-Fenster
  (`FoodCaptureView`): Plus/zweites Tippen zurück, Leiste „Fertig“, `onFinished` → Rückgängig-Toast (`NGNutritionUndo`).
  Portion = `FoodDetailView`, Schnell = `QuickAddView`, Foto/Sprechen = `AIFoodReviewView`, Gericht = `RecipeEditorView`,
  Barcode mit „Nummer eingeben“. Ziele (`NutritionGoalsView`): Vorlagen `MacroPreset` (setzen nur die Regler,
  `settings.macroPreset`), Wasserziel, Fasten; Trainingstag = Hälfte des geplanten Verbrauchs (`NutritionGoals.plannedKcal`,
  MET × kg × h) statt +250. Offen: Zutat-Suche und „Produkt anlegen“ nur farblich.
  **Phase 6 (Tag + Kalender) erledigt, wartet auf OK** – Testliste `docs/nachtgold-phase6-tests.md`. Rechnung
  `Models/DayFlow.swift` (`NGDayFlow`, `NGDayPhase`: morgens bis Losgehen/„Losgehen“ gedrückt, tagsüber bis 19:30 bzw.
  letzter Termin + 30 min, abends, nach dem Wecker Nacht; Losgehen = Beginn − Weg − Puffer; Online-Termine ohne Weg),
  in der Shell `dayFlow` (Plasma `dayPhaseTone`). Tab `Views/Day/NGDayTab.swift` (Ring `NGDayDial`, Schritte `NGDaySteps`,
  Haken `NGDayCheckRow` in `NGDayParts.swift`); Haken in `PlannerDayState.checks` (Packliste = UUID, Morgen `m:`, Richten
  `p:`, Abend `e:`, Ergänzungen über `supplements`, Schritt-Marken `m:todo`, `a:close` …). Wege `Services/TravelTimes.swift`
  (MKDirections, E5), Aufgaben in Erinnerungen-Liste „Vela“ (`RemindersService.tasks/addTask/setDone/postpone`, E6),
  Wecker merkt sich `WakeAlarm.scheduledAt`. Seiten `NGDayPages.swift`: `NGEventPage` (`.event(PlannerEvent)`),
  `NGNewEntryView`, `NGRoutinesPage` (ersetzt RoutinesScreen); Kalender `NGCalendarPage.swift` (`.calendar(Date)`, Planer mit
  Ziehen, Monat). `CalendarService`: `events(from:to:)`, `create/update/move/setAlarm/delete` (EventDraft); `PlannerEvent`
  hat Link, Notiz, Kennung, `canEdit`, Wiederholung, Koordinaten, Teilnehmende, Erinnerung. Shell-Toast mit „Rückgängig“.
  Alter Planer (`PlannerView`, Tag planen, Abend-Intro, Tag abschließen-Ablauf) ist nicht mehr verdrahtet – Aufräumen in
  Phase 7. Nächste: Phase 7 (Abläufe + Feinschliff).
- **Vela-Overhaul (Branch `redesign/vela`):** kompletter Umbau nach `design/vela/` (DESIGN.md, redesign-map.md,
  VelaTokens.swift, Referenz-HTML/PNG), Arbeitsauftrag in Phasen 0–6, Plan und Entscheidungen in
  `docs/vela-phase0.md`. Nach jeder Phase STOPP und auf OK warten. Erledigt: Phase 0 (Plan), Phase 1 (Fundament:
  `Utilities/VelaTokens.swift` in App und Widget, Geist statt Montserrat/Barlow auch im Widget, App fest dunkel,
  `AppPalette` nur noch Weiterleitung auf Vela-Tokens), Phase 2 (Bausteine in `Views/Components/Vela/`: `VelaDial`
  (Skala), `VelaIcon` (Pfade aus der Referenz), Buttons/Spinner, Feld/Stepper/Toggle/Segmented/Tabs, Karte/Liste/
  Sheet/Dialog/Toast, Chip/Badge/Avatar/Skeleton/Leer/Fehler/Trend, Tab Bar/Header/`VelaScreen`/Live-Leiste,
  Meter/Sparkline/Zonen/Heatmap/Maßstab, Linien-/Balkendiagramm mit Scrubbing + Readout; Zusatz-Tokens in
  `Utilities/VelaTokens+Extras.swift`), Phase 3 (Shell: `RootTab` = home/body/training/food/day mit tolerantem
  Lesen alter Werte, `VelaTabBar` + Live-Leiste/Studio-Hinweis in `DashboardView+Shell.swift`, `VelaTabHeader`
  mit AyriAI/Profil in jedem Tab (`Views/Shell/VelaShell.swift`), Planer = Tab „Tag“, Einstellungen als Sheet,
  Tour-Anker todayFocus/nowSlot/tabBody…/ayriButton/profileButton, neue Tour einmal nach Update
  `hm.vela.tourShown`; Tab „Körper“ vorerst mit den alten Karten). Phase 4 läuft (je Screen ein Commit):
  Heute fertig (`DashboardView+Today.swift`, `Views/Today/TodayComponents.swift`: Fokus-Skala mit Hauptwert
  `TodayMainMetric` = `hm.tagesform.main`, AyriAI-Zeile mit Briefing/„Einschätzung holen“, zwei Metrik-Karten,
  Jetzt-Slot nach Priorität + Sheet „Außerdem heute“, Tagesziele als Meter, Skeleton statt IslandRing;
  Zahlen über `VelaFormat`). Körper fertig (`Views/Body/BodyComponents.swift`, `bodyTab` in
  `DashboardView+Shell.swift`: Layout-Seite `body` mit einmaliger Übernahme der alten Startseite, 2 × 2-Skalen,
  AyriAge mit Maßstab, Vitalwert-Liste mit Sparklines, Körperdaten, Rückblick + Archiv `.reviewArchive`/
  `.reviewWeek(Date)` über `makeReview(weekStart:)`). Detailseiten fertig: Gerüst `Views/Detail/VelaDetailPage.swift` (Zeitraum, Readout, Diagramm mit Scrubbing,
  Normalbereich) für Erholung, Schlaf, Belastung, Stress (30-min-Segmente) und Vitalwerte (`VitalDetailView`, jetzt
  Seite `.vital(key)`); AyriAge neu (`BodyAgeView`: Hero + Maßstab, Tempo/Hebel-Karten, Simulator, Verlauf mit
  Kalenderalter-Linie); Wochenrückblick in Kapiteln mit CTA „Nächste Woche planen“. Abweichungs-Marker
  `VelaDeviation` (≥ 1 SD) in den Übersichten. Danach fertig: Training (Tab, Zielplan, Cardio-/Kraft-Live, Abschluss),
  Ernährung (Tab, Erfassen), Tag (alle Phasen), AyriAI-Blatt, Abläufe (Check-in nach Referenz, Morgen-Tour, übrige
  per `scripts/vela_restyle.py` + flache Hintergründe/Vela-Primary), Einstellungen. **Phase 4 abgeschlossen.**
  Phase 5 erledigt: Haptik zentral in `Feedback.vela(_:)` (§2.7, 300-ms-Drosselung, Scrub 40 ms, `.press` stumm,
  Halten = `Feedback.holdRamp` → rigid, Satz fertig = rigid, Intervall-/Steigerungswechsel = 2 × medium),
  Bewegung auf `VelaMotion` (alle `timingCurve`/`spring` gemappt, `PremiumMotion`/`CardMotion`/`.premium` = Vela,
  keine Zahlen-Hochzähler, keine Dauer-Pulse außer Live-Puls/Spinner, Reduce Motion = 160 ms Crossfade).
  Phase 6 erledigt: Altlasten auf null (Grep-Nachweis), `AppPalette`-Schicht und tote Dateien entfernt, keine
  Unschärfe in Übergängen, Kontraste berechnet, 44 pt/VoiceOver nachgezogen – Bericht `docs/vela-phase6.md`.
  **Vela-Overhaul abgeschlossen**; Feinschliff nach Rückmeldung.

- **Pulse-Umbau (Variante A: direkt umbauen):** komplette Oberfläche auf das „Pulse Design System“
  (Artifact in Nutzerkonto) umstellen, Funktion bleibt gleich. Konzept und Etappen: `design/PULSE_UMBAU.md`.
  Alle [ENTSCHEIDUNG]-Vorschläge sind freigegeben. Erledigt: Etappe 0 (Konzept), 1 (Fundament),
  2 (Heute + Detailseiten: `PulseSectionScroll` statt Fokus-Spur auf Heute und in `PremiumFocusScaffold`,
  Erholungs-Ring als Held in `MetricSummaryCard`, Schlafphasen-Farben `AppPalette.sleep*`).
  Tagesform anpassbar (Stift-Knopf → Blatt): Layout `TagesformVariant` (Standard B „Zahl + Liste“, dazu A Ringe,
  C Balken, Bögen), Hauptwert und drei Listenwerte `TagesMetric` (UserDefaults `hm.tagesform.*`); Briefing-Zeile
  aus der Tagesform entfernt (Tour-Station ebenfalls).
  Erledigt: Etappe 3 (Training-Tab, Ziel-Seiten, Setup, Zusammenfassung, Workouts/Entwicklung).
  Hilfsskript `scripts/pulse_restyle.py <dateien>`: Radien aufs Raster, weiße Hauptknöpfe → Teal-Pille,
  Verlaufskarten → Surface, keine Schatten, keine negative Laufweite unter großen Zahlen – danach von Hand
  Überschriften (Versalien) und Anordnung.
  Erledigt: Etappe 4 (Cardio-Live, Kraft-Live, Studio-Insel, Start-/Pause-Knöpfe in Teal).
  Erledigt: Etappe 5 (Ernährung: Surface-Karten, Teal-Erfassen-Leiste, KI/Fasten in Teal statt Lila).
  Erledigt: Etappe 6 (Planer-Sheet auf Surface/Radius 24, Planer als `PulseSectionScroll`, Wochenplan).
  Erledigt: Etappe 7 (Abläufe: Titel in Versalien, Akzente Teal; Stimmung/Anspannung bleibt Lila).
  Erledigt: Etappe 8 (AyriAI-Zeichen `AuroraOrb` = ruhiger Teal-Ring, Wortmarke Teal, AyriAge neutral/Weiß und
  als `PulseSectionScroll`, Splash mit Verlauf und Wortmarke „VELA“, Einstellungen/Onboarding/Pause/Rückblick,
  restliche Kartenverläufe → Surface). **Pulse-Umbau damit abgeschlossen**; Feinschliff nach Rückmeldung.
- Verworfen, nicht wieder anbieten: Krank-Modus/„Willkommen zurück“, Trends/AyriAge/Kalender-Vorschlag,
  GoalPlanner-Schwächen, nachgetragene Läufe, Garmin-Anbindung, Tabs unter dem Splash.
