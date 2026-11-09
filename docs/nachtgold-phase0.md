# Nachtgold – Phase 0: Einschätzung und Plan (kein Code)

Stand: 9. November 2026 · Branch `redesign/nachtgold` · Grundlage: `design/handoff/NACHTGOLD.md`, alles unter
`design/nachtgold/` (README, tokens.json, Bewegung.md, Training.md, Ernaehrung.md, Tag.md, index.d.ts, READMEs der
Vorschauen, Prototyp in Chromium bei 390 × 844 durchgesehen) und der Quellcode in `HealthMetricsApp/`.
In Phase 0 wurde **kein App-Code geändert**.

Pfade ohne Präfix sind relativ zu `HealthMetricsApp/HealthMetricsApp/`.

---

## 1. Die App heute (kurz)

**Umfang:** 257 Swift-Dateien, ≈ 82.500 Zeilen, kein SPM, xcodegen, iOS 17, Swift 5, fest dunkel, Schrift Geist.
Stand ist der abgeschlossene **Vela-Overhaul** (Phasen 0–6, `docs/vela-phase6.md`).

**Shell** (`Views/DashboardView.swift` + Extensions, `Views/Shell/VelaShell.swift`)
- Ein `ZStack` ohne `NavigationStack`. Ebenen: Tabs (lazy, Wechsel per Deckkraft, Scroll-Position bleibt) →
  Tab-Leiste z1 → Unterseite z2 → Layout-Edit 2.4 → Wochenplan 2.5 → Toast 3 → Splash 3.5 → Tour/Abend 3.6 →
  Tag planen 3.65 → Tag abschließen 3.7 → App-Tour als Overlay.
- **Fünf Tabs** `RootTab` = home · body · training · food · day (Heute, Körper, Training, Ernährung, Tag),
  `@AppStorage("hm.tab")`, tolerantes Lesen alter Werte. Tag-Tab = `PlannerView`.
- `VelaTabBar` (deckend 94 %, Haarlinie, dehnbare Chalk-Linie, Punkt bei erkanntem Training),
  `VelaLiveBar` (wegwischbar) bzw. `VelaStudioPromptBar` darüber, `VelaTabHeader` mit AyriAI- und Profil-Knopf.
- Unterseiten: **ein** `PremiumScreen?` (18 Fälle: sleep, recovery, strain, stress, review, checkIn, journal,
  routines, journalEntry, nutritionGoals, nutritionTrends, age, goal, reviewArchive, reviewWeek, vital, weight,
  steps). Übergang „Karte wird Seite“ (`CardRevealModifier`, Clip vom Kartenrechteck auf den Bildschirm,
  Heute zoomt auf 108 % und dunkelt ab), Zurück per Wischen vom linken Rand (`EdgeSwipeDismiss`). Kein Stapel.
- Blätter: einzelne `@State`-Flags (Einstellungen, Pause, Erkannt, AyriAI, Briefing, „+ n weitere“).
- Trainings laufen in einem **eigenen `UIWindow`** über der App (`TrainingWindowPresenter`,
  `ActiveWorkoutController.shared`, Screens picker/setup/countdown/live/summary/log/goalReview, Wiederherstellen
  nach Neustart, Live Activity).

**Daten und Dienste**
- `DashboardViewModel` → `HealthKitDataStore` (182 Tage Verlauf, Google Health für heute/gestern, sonst HealthKit).
- Rechner: Erholung (HRV 0,5 · Ruhepuls 0,2 · Schlaf 0,3, S-Kurve, Abzüge Atmung/Haut/SpO₂), Schlaf (vier
  Teilwerte, Phasen vorhanden), Belastung 0–21 (Zonenminuten, Ziel 12–15/8–12/0–8 aus der Erholung), Stress
  (15-min-Abschnitte), AyriAge.
- Training: `Services/Training/*` (GoalPlanner, GoalProgress, GoalSchedule, PlanTerms, ActiveWorkoutController
  1.366 Z.), `Models/ExerciseProgress.swift` (e1RM, `isPR` je Übung und Einheit), `TrainingAvatarStore`
  (Vorlagen, Workouts, Wochenserie), `WeekPlanStore`.
- Ernährung: `NutritionStore` (JSON, Einträge als Momentaufnahme), `NutritionGoals` (Grundumsatz + gelernter
  Verbrauch, Tempo, +250 kcal an Plan-Trainingstagen, Pausen), Open Food Facts, `NutritionAI`, Fasten.
- Tag: `PlannerStore`, `PlannerPhaseCalculator` (Phasen aus Weck-/Bettzeit), `PlannerDayContext.departure`
  (Abfahrt = Termin − feste Wegminuten), Packliste mit Regeln (Training, Regen, Termin, Reise), Routinen,
  Top 3, Journal, `DayPlanStore`, Kalender (`requestFullAccessToEvents`, liest heute/morgen, schreibt nur eigene
  Fokus-/Plan-Termine), Erinnerungen (nur überfällige lesen und erledigen), Wetter Open-Meteo, `WakeAlarm`
  (AlarmKit ab iOS 26).
- KI: `FitnessBriefingService` (Gemini, Ersatz Claude), AyriAI-Blatt (`AskAyriView`, `Models/AskAyri.swift`).

**Abläufe heute:** Morgen-Tour (automatisch morgens), Check-in, Tag planen (4 Schritte), Tag abschließen
(Stimmung → Top 3 → Gutes → Dankbarkeit → Kopf leeren → Morgen), Abend-Intro (automatisch abends), Wochenplan
(So 18:00), Pause/krank/Urlaub/Wochenende, App-Tour.

---

## 2. Gap-Analyse je Bereich

Legende: **bleibt** = Logik/Daten vorhanden, nur neue Oberfläche · **neu** = muss gebaut werden ·
**entfällt** = kommt in Nachtgold nicht mehr vor · **fehlt** = Daten, die das Design zeigt, die App nicht hat.

### 2.1 Fundament (Tokens, Schrift, Plasma, Glas, Tab-Leiste)

| Thema | Heute | Nachtgold | Bewertung |
|---|---|---|---|
| Farben | `VelaColor` (Ink/Chalk/Tide/Ember, kühl) | warmes Fast-Schwarz, Gold als einzige Aktionsfarbe, Töne je Bereich (jade, copper, moon, leaf, dawn), alert nur für Messwerte, Plasma-Töne | **neu** – eigener Token-Satz aus `tokens.json`. Die Semantik passt gut auf Vela (stateHigh/Mid/Low = zone-high/mid/low, Ember → copper, Tide → jade/moon, Critical → alert). |
| Schrift | Geist (5 Schnitte, App + Widget) | SF Pro, dünne Ziffern 200–300, tabellarisch | **neu, wird einfacher**: Systemschrift, `.monospacedDigit()`, Gewichte über `Font.Weight` (ultraLight/thin/light). Geist kann aus App und Widget raus. |
| Größen | Vela-Stile mit Dynamic Type | px-Werte (title-large 36 … eyebrow 11, tab-label 10) | **neu** – je Stil `relativeTo:` setzen, Ziffern (112/76/46/40) layoutabhängig fest, wie bisher `VelaFont.number`. |
| Abstände/Radien | Raster 4, Rand 20, Radien 4–30 | Rand 16, 4/8/12/14/16/18/22/26, Karte 26, Blatt 42 | **neu**, kleiner Aufwand. |
| Plasma | gibt es nicht | WebGL-Raymarching (60 Schritte), Ton/Tempo/Deckkraft weich, Puls im Training, kippt beim Scrollen und unter dem Finger | **neu, größter technischer Brocken** – siehe 3.1. |
| Material | `VelaCard` deckend (`bgSurface`) | `material` 56 % + 28 px Hintergrund-Unschärfe + Lichtkante + Schatten | **neu** – Performance-Frage, siehe 3.1. |
| Liquid Glass | keins; kein `glassEffect` im Code | Tab-Leiste, Glas-Knöpfe, Live-Leiste, Zurück-Knopf, Mitteilungs-Kapseln | **neu** – ab iOS 26 echtes `.glassEffect`, iOS 17–25 Ersatz. |
| Tab-Leiste | 5 Tabs, deckend, Linie | 4 Tabs, schwebende Glas-Kapsel 64 px, 26 px über dem Rand, gleitende Linse, Punkt in Gold | **neu** (Vela-Leiste ersetzen). |
| Kopf | `VelaTabHeader` (Untertitel, Titel 30, AyriAI-Avatar, Profil) | großer Titel 36 links, Datum darüber; **`GlassGroup` oben rechts** (AiOrb + Profil); Titel klappt in die Leiste ein, Scroll-Kante mit Unschärfe | **neu**; Logik (Kontextmenü, Profil → Einstellungen) bleibt. |
| Ikonen | `VelaIcon` (eigene Pfade) | eigene Strich-Icons 24er Raster, 1,8–1,9 | **neu** – Pfade aus `bundle.js` übernehmen (wie bei Vela aus der Referenz). |
| Bewegung | `VelaMotion` (Federn, 160 ms Crossfade bei Reduce Motion), keine Hochzähler | `ease-luxe` für Inhalt, `ease-spring` für Glas, `ease-zoom`, Dauern 140–1.700 ms, Eintritt gestaffelt, Zahlen zählen hoch | **neu**; Kurven als `timingCurve`, Federn für Glas. Hochzähler siehe [E8]. |
| Haptik | `Feedback.vela` zentral, gedrosselt | `Bewegung.md` (Satz fertig kräftig, Phasenwechsel 2 × mittel, Halten steigend → rigid, Bestwert Erfolg …) | **bleibt** fast 1:1 – die Vela-Zuordnung deckt das schon ab; ergänzt werden Schieber (einrasten/bestätigen), Termin ziehen (15-min-Raster), Hinzufügen (Ernährung). |
| Widget | Live Activities mit Vela-Tokens + Geist | Kupfer/Gold, SF Pro | **neu** (klein). |

### 2.2 Heute (+ Erholung, Schlaf, Belastung)

| Element | Heute | Nachtgold | Bewertung |
|---|---|---|---|
| Hero | `TodayFocus` mit wählbarem Hauptwert (Erholung/Schlaf/Belastung, `hm.tagesform.main`) | `RecoveryDial` fest Erholung, darunter `StatusPill` | **bleibt** (Daten), Wahl → [E2] |
| AyriAI | `TodayAyriRow` (Pille, Metall-Rahmen, Orb) | `InsightRow` (Kernaussage, klappt auf) | **bleibt** (Briefing), neue Form; Metall-Rahmen **entfällt** |
| Karten | zwei `TodayMetricCard` (die übrigen Hauptwerte) | Belastung (`LoadBars`, Ziel) + Schlaf (`StageBar`), darunter **Kalorien** (`HourBars`, aktiv je Stunde) + **Schritte** (`GoalCurve`) | Belastung/Schlaf **bleibt**; Kalorien/Schritte **neu** auf Heute |
| Vitalwerte | Tab Körper (6 Werte + Sparkline) | `VitalsCard` auf Heute, aufklappbare Zeilen mit Bereichsbalken, „5 von 6 im Normalbereich“ | **bleibt** (Werte, Normalbereich ± 1 SD) |
| Training | Jetzt-Slot „Geplantes Training“ | `SessionCard` mit goldenem Schieber | **bleibt**, Schieber **neu** |
| Jetzt-Slot | 12 Prioritäten (Pause, erkannt, Event, läuft, Los-Check, geplant, Check-in, Tour, Woche planen, Rückblick, Tag planen/abschließen, nächster Termin) + Blatt „+ n weitere“ | **gibt es nicht** | **Lücke** → [E3] |
| Tagesziele | `TodayGoalsCard` (Schritte, kcal, Trainings) | aufgeteilt: Schritte/Kalorien-Karten; Trainings im Wochenring | **entfällt** als Karte |
| Erholung-Seite | `RecoveryDetailScreen` (Faktoren gegen 30 Tage, „Dein Einfluss“) | `RecoveryPage`: Zifferblatt wächst als Kreis, Zonen-Skala „Normal 70“, Zusammensetzung (Bausteine + Abzug), 30 Tage, Rechnung aufklappbar | Daten **bleiben**; der Rechner muss seine Teilwerte und Abzüge **herausgeben** (heute nur intern in `RecoveryScoreCalculator`) – rein additiv, Rechnung unverändert. Das Design ist sichtbar gegen den echten Rechner geschrieben (Gewichte, S-Kurve, Abzüge stimmen). |
| Schlaf-Seite | Nacht mit Phasenleiste, Bedarf, Puls, Kennzahlen | `SleepPage`: Nachtlinie (Hypnogramm) in Phasenfarben, Dauer je Phase, Schlaffenster, Score-Zusammensetzung | **bleibt** (`stageSamples` vorhanden) |
| Belastung-Seite | Tag = nur Skala; Woche–Jahr Balken, Zonen, 7:28 | `LoadPage`: **Tageskurve** mit Training und „jetzt“, Zonen, Split Training/Alltag, Verlauf | Tageskurve **fehlt**, ist aber aus `StrainMetrics.heartRateSamples` berechenbar (kumulierte Belastung je Stunde) |
| Kalorien | – | verbrannt heute, „davon aktiv“, aktive kcal je Stunde | **fehlt**: Stundenwerte aktiver Energie. Neue HealthKit-Abfrage nach dem Muster `fetchHourlySteps`. |
| Schritte je Stunde | `fetchHourlySteps` vorhanden | `GoalCurve` (Tagessumme gegen Ziel) | **bleibt** |
| Zeitraum Tag/Woche/Monat/Jahr | in `VelaDetailPage` je Seite | Seiten zeigen feste „Letzte 30 Tage/Nächte“ | Einschränkung → [E17] |
| Stress | Körper + eigene Seite | **kommt nicht vor** | → [E1] |

### 2.3 Training

Training.md hat eine sehr gute Liste „Wo jede Funktion landet“. Abgleich mit dem Code:

| Element | Heute | Nachtgold | Bewertung |
|---|---|---|---|
| Kopf | „Woche N · X von Y“, „Neues Ziel“-Knopf | „Woche 45 · Entwicklungsphase“, „Wochenziel erreicht“ | klein, **neu** |
| Woche | `TrainingWeekDays` (Mo–So-Kacheln) | `WeekDial` (270°-Ring, Einheiten als Punkte, Schlüssel-Einheit gold), Kapseln „6 Wochen in Folge“, „Woche planen“ | Daten **bleiben** (`WeekPlan`, `GoalSchedule.statuses`, `activeWeekStreak`); Ring **neu** |
| Heute-Karte | Zustände läuft/krank/Ziel-Einheit/Vorlage/frei, Knöpfe „…starten“/„Anderes“/„Tauschen“ | zugeklappt, Aufklappen zeigt `SessionShape`, Bereitschaft, **Schieber**, Danach, ⓘ | Zustände **bleiben**; Schieber, Aufklappen, Zustand **„heute erledigt“ neu** |
| Form der Einheit | – | Balken: Einlaufen, Belastungen, Pausen, Auslaufen | **fehlt teilweise**: `GoalPlanSession` hat nur `kind`, `title`, `detail` (Freitext), `km`. Runden, Belastung, Pause und Pace liefert `GoalProgress` per Regex; **Ein-/Auslaufen und Intensität je Phase gibt es nicht** → [E11] |
| Ziel | Zielkarten mit Phasenleiste, Prognose | `GoalJourney` (Weg Start → Ziel, Meilensteine mit Haken, Fahne, „du bist hier“) | Daten **bleiben** (`startValue`, `targetValue`, `history`, `plan.milestones`, `planWeek`); „Meilenstein erreicht“ **fehlt** als Feld → aus Woche/Testergebnis ableiten |
| Bestwerte | Satz-Rekord live, Rekorde im Abschluss | `MomentCard` (jüngster Bestwert über „Zuletzt“, im Abschluss, in Entwicklung, im Workout) | Berechnung **bleibt** (`ExerciseProgress.isPR`, `bestEfforts`); **ein Protokoll „Bestwert am …“ fehlt** → ableiten statt speichern [E11] |
| Erkannt | Karte in der Liste, Punkt am Tab | Glas-Kapsel oben links („Mitteilung“) | **bleibt**, neue Form |
| Vorlagen | Karussell im Tab, nur Anlegen/Löschen | raus aus dem Tab → Startauswahl + Karussell in „Alle Workouts“; **Bearbeiten und Sortieren neu** | Store braucht `updateTemplate`, Reihenfolge (optionales Feld) |
| Event-Tag/Ergebnis | nur auf Heute (`GoalEventCard`, `GoalResultCard`) | im Platz der Heute-Karte im Tab | verschieben (auf Heute „unverändert“ laut Doku – siehe [E3]) |
| Verlauf | `WorkoutsView` **nur laufende Woche** | alle Wochen, gruppiert, Filter, „Ältere Wochen laden“ | **neu** (Daten sind da) |
| Cardio-Live | Sperre (1 s), Halten 0,8 s, Split-Toast 4 s, 3 Seiten | dasselbe, OLED-schwarz, Hauptwert 104 px, Kupfer-Plasma im Herzschlag | **bleibt**, neue Optik |
| Kraft-Live | **keine Sperre**, Stopp = Knopf | Sperre + Halten zum Beenden | **neu** (Logik aus Cardio übernehmen) |
| Übergänge im Fenster | harte Schnitte bzw. Vela-Übergänge | Kachel → Bildschirm wächst, Start als schwarzer Kreis, Countdown mit Teilstrichen, Abschluss setzt sich auf | **neu** |
| Abschluss | Korrekturen offen, Kennzahlen-Raster | erster Bildschirm: Zahl, Satz, drei Werte, Route; Korrekturen eingeklappt; Momente | Daten **bleiben** |
| Übernehmen | Zeitraum mit Griffen | Stepper in 5-min-Schritten | klein, **neu** |
| Altlasten | `GoalHomeCard` (tot), `TrainingAvatarCard` (tot), `AuroraOrb` (noch in Wochenplan/Plan-Laden) | – | **entfällt** |
| Geplanter Verbrauch | – (nur `WeekPlanner` kennt kcal/h-Faustwerte) | Ernährung rechnet „Hälfte des geplanten Verbrauchs“ ein | **fehlt** → [E11] |

### 2.4 Ernährung

| Element | Heute | Nachtgold | Bewertung |
|---|---|---|---|
| Hero | „Noch übrig“ + Meter-Balken | `TabDial` Kalorien-Ring, Mahlzeiten als Punkte, Kapseln „Ziel“/„gegessen“ | Daten **bleiben**, Ring **neu** |
| Woche | ‹ Datum › | `DayStrip` Mo–So mit Urteil-Punkt je Tag | **neu** (Urteil aus Einträgen + Tagesziel berechenbar) |
| Makros | drei Meter, „über“ ab 105 % | `MacroTrio`, über ab 110 %, drei Leaf-Stufen | **bleibt**, Schwelle → [E11] |
| AyriAI-Hinweis | Zeile im Tab | **keine** AyriAI-Zeile | **entfällt** |
| Mahlzeiten | Abschnitte, Menü (Speichern, Kopieren, Alle löschen), Wischen = Verschieben/Löschen | `MealRow` mit Uhrzeit → Zoom zu `MealPage` (Anteil am Tag, Makros, Einträge, als Gericht sichern, auf heute kopieren, leeren) | Funktionen **bleiben**; Seite **neu**. Eigene Mahlzeiten (mehr als vier, frei benannt) gibt es in der App – Design rechnet mit genau vier. |
| Erfassen | Blatt: Suche, Barcode, Foto, Beschreiben, Schnell; Zuletzt/Favoriten/Rezepte/Mahlzeiten | Fenster wie Training: Suche, 4 Wege, Zuletzt/Favoriten/Meine Gerichte; **zweites Tippen auf Plus = zurück**, Toast „Rückgängig“ nach Hinzufügen | Funktionen **bleiben**; Plus-Verhalten und Toast nach Hinzufügen **neu** |
| Barcode | unbekannter Code → Etikett fotografieren oder anlegen | + **Nummer eintippen** | klein, **neu** |
| Wasser | **gibt es nicht** | Gläser à 250 ml, Ziel | **neu** (Store, optional HealthKit `dietaryWater`) |
| Nährwerte-Seite | Teile in Trends | `NutrientsPage`: Makros mit Anteil, Ballaststoffe, Zucker, ges. Fett (≤ 10 % kcal), Salz, Wasser | **neu**, Daten sind da (Einträge tragen fiber/sugar/satFat/salt) |
| Verlauf | Trends 7/30/90 Tage, „im Zielbereich ± 5 %“, Verbrauch, Top-Quellen | `HistoryPage` 1 W/4 W/3 M, Tage im Ziel (90–110 %), Makros, Gewicht, Wasser | **bleibt** im Kern; „Dein echter Verbrauch“ und Top-Quellen kommen im Design nicht vor → behalten als Abschnitte |
| Gewicht | nur in Körper/Gewicht-Seite | Zeile im Tab „−0,4 kg in 30 Tagen“ + `WeightForm` | **verschoben** hierher (passt) |
| Ziele | Abnehmen/Halten/Aufbauen, Tempo, Eiweiß/Fett per Regler, Mahlzeiten-Anteile, Smart-Anpassung, Pausen | dasselbe + Verteilungs-Vorlagen (Ausgewogen, Sportlich, Eiweißreich, Low Carb, Eigene), Wasser | Vorlagen **neu** (setzen nur die Regler); Rechnung siehe [E11] |
| Fasten | Karte + Mitteilung | „bewusst nicht enthalten“ | → [E12] |

### 2.5 Tag + Kalender

Hier ist die **Lücke am größten**: Nachtgold baut den Tag-Tab neu als geführten Ablauf; die App hat einen
Planer mit Abschnitten.

| Element | Heute | Nachtgold | Bewertung |
|---|---|---|---|
| Phasen | aus Weck-/Bettzeit (Morgen bis max(12:00, Aufstehen + 4 h), Tag bis Bett − 3 h, Abend, Nacht) | Morgen bis Losgehen bzw. „Losgehen“ gedrückt; tagsüber bis 19:30 bzw. 30 min nach dem letzten Termin; dann Abend; nach dem Wecker Nacht | Rechnung **neu**, `departedAt` gibt es schon → [E4] |
| Tagesring | – | `DayDial`: Aufstehen bis Bett, Termine als Punkte, die eine Zeit (Losgehen / Beginn / ins Bett / Weckzeit), Kapseln Anlass + Wetter, Sterne nach dem Wecker | **neu**, Daten da |
| Morgens | Los-Check-Karte = Routine + Packliste, Zeitleiste, Top 3, Körper, Notiz | ① Erledigen (Routine mit Bedingungen) ② Einpacken (immer dabei + aus Terminen/Training/Wetter) ③ Losgehen; „Weiter, Rest später“; Agenda | Packliste/Regeln **bleiben** (Regel „Sportsachen ab 11 Uhr“, „Mitbringen“ je Termin **neu**); **eigene Morgen-Routine fehlt** (heute ist der Los-Check die Routine) |
| Losgehen | erster Termin − feste `commuteMinutes` (30) | Beginn − **Weg** − **Puffer 10 min** | Puffer **neu**; echte Wege **fehlen** → [E5] |
| Tagsüber | „Als Nächstes“, Top 3, Zeitleiste | Termine als Schritte mit Weg, Mitbringen, **einer Aktion** (Route starten, Beitreten, Training öffnen); **Aufgaben mit Frist** + schnell hinzufügen | Aktionen **neu** (Karten-URL, Meeting-Link aus `event.url`/Notizen); Aufgabenliste **neu** – Erinnerungen-App kann heute nichts anlegen → [E6] |
| Abends | Abendroutine, Rückblick-Karte, Kopf leeren, Vorschau | ① Tag abschließen (drei Ringe Termine/Training/Aufgaben, offene Aufgaben erledigen oder verschieben) ② Für morgen richten ③ Vor dem Schlafen ④ Wecker | Abendroutine/Wecker **bleiben**; ① **neu**; Stimmung/Gutes/Dankbarkeit/Kopf leeren → [E3] |
| Termin-Seite | – | Zeit, Ort mit Skizze und Weg, Mitbringen, Notiz, Dabei, Erinnerung, Bearbeiten, Löschen mit Rückgängig | **neu** (MapKit-Snapshot, EventKit schreiben) |
| Kalender | – | **Planer**: drei Tage, 7–24 Uhr, Termine halten + ziehen (15-min-Raster, anderer Tag), Dauer am unteren Rand, Überschneidungen, Rückgängig; **Monat** mit Punkten | **ganz neu**, größtes Einzelstück |
| Neu | Termin nur aus „Kopf leeren“ | `NewEntry`: Termin oder Aufgabe, „Sag oder schreib es einfach“ füllt die Felder | **neu**; `BrainDumpSorter` + Diktat sind die Grundlage |
| Routinen | `RoutinesScreen` (Abfahrt, Wege, Packliste, Abendschritte) | `RoutinesPage`: Aufstehen, Puffer, Ins Bett, Wecker, Listen | **bleibt** (+ Morgenliste, Puffer) |
| Journal, Top 3, Wochenfokus, Layout je Phase | vorhanden | kommen nicht vor | → [E3] |
| Wetter | Open-Meteo, Regen ab Stunde | Kapsel mit Temperatur/Symbol, Regenjacke | **bleibt** |

### 2.6 Detailseiten

- **Gerüst:** `VelaDetailPage` (Zeitraum, Readout, Diagramm mit Scrubbing, Normalband) ersetzen durch das
  Nachtgold-Muster „eine Aussage je Bildschirm“: Kopf (`DetailHeader`), Hero, Satz, Bild; Abschnitte mit
  `Disclosure` „So wird … berechnet“; Fußzeile mit Quelle/Basis/Zeit. Scrubbing bleibt (Design: „Datum und Wert
  erst beim Abfahren“).
- **Übergang:** `CardRevealModifier` reicht für „Karte wächst zur Seite“. **Neu** sind: Seite wächst als **Kreis**
  aus dem Zifferblatt, **fliegende Einzelelemente** (Label → Titel, Wert → Hero, Phasenleiste), die Ansicht
  dahinter weicht auf 0,95 zurück (heute: zoomt auf 108 %), **Wischen nach unten** schließt (heute nur vom Rand),
  **Stapel** (Workout → Übung). `PremiumScreen?` wird zu einem Stapel `[Route]`.
- **Vitalwerte:** im Design noch Platzhalter („Noch offen“) → die vorhandene `VitalDetailView` im neuen Gerüst.
- **AyriAge, Wochenrückblick + Archiv, Gewicht, Schritte, Stress:** im Design ohne eigene Seite → [E1].

### 2.7 Abläufe

| Ablauf | Überschneidung mit Nachtgold | Vorschlag |
|---|---|---|
| Morgen-Tour | Heute zeigt InsightRow + Zifferblatt + Vitalwerte selbst | **bleibt** als optionaler Ablauf (Fragen für „Dein Einfluss“), neue Optik, Automatik bleibt abschaltbar → [E3] |
| Check-in | – | **bleibt** (Blatt), Einstieg aus InsightRow bzw. Mitteilungs-Kapsel |
| Tag planen (4 Schritte) | Tag-Tab führt morgens selbst | **entfällt**; Energie-Kurve entfällt, Top 3 werden Aufgaben, Fokusblöcke nur noch im Kalender-Planer |
| Tag abschließen (5 Schritte) | Abends ① bis ④ | **geht auf** im Abend-Teil; Stimmung + „ein Satz zum Tag“ + Kopf leeren als einklappbarer Teil von ① → [E3] |
| Abend-Intro | Tag-Tab abends | **entfällt** (oder: öffnet abends einmal den Tab Tag) |
| Wochenplan | Kapsel „Woche planen“ am Wochenring | **bleibt**, neue Optik (Training.md: „Ablauf nicht Teil dieses Redesigns“) |
| Pause/krank/Urlaub | Heute-Karte „krank“ im Training | **bleibt**, Einstieg Profil/Kopf-Menü |
| App-Tour | neue Anker | **bleibt**, Stationen neu (Zifferblatt, InsightRow, Vitalwerte, 4 Tabs, Orb, Profil), einmal nach Update |

### 2.8 AyriAI

| Element | Heute | Nachtgold | Bewertung |
|---|---|---|---|
| Zeichen | `VelaOrb` (Punkte-Orb, 9 Zustände), `VelaBotAvatar` (Geist), `AuroraOrb` | `AiOrb`: kleine Kugel, vier Tonfarben kreisen, 22–44 px, **nie Ladeanzeige** | `AiOrb` **neu**; Orb/Avatar → [E15] |
| Einstieg | Avatar-Knopf in jedem Tab-Kopf, Zeile auf Heute | Orb in der `GlassGroup` oben rechts, Zeile nur auf Heute | **bleibt** |
| Blatt | `AskAyriView` mit Border Beam, Avatar | `Sheet` aus `glass-sheet`, Hinweisblock mit Orb | neue Optik; Border Beam **entfällt** (Regel „kein Glanz, der über Flächen wischt“) |
| Arbeitet | Orb `.working` statt Spinner | „Keine Ladeschleifen als Deko“, ruhiger Platzhalter / Skeleton | → [E15] |

---

## 3. Ehrliche Einschätzung: was am Design angepasst werden sollte

### 3.1 Technik und Performance

1. **Plasma als Raymarching-Shader in Vollauflösung kostet Akku.** 60 Schritte je Pixel bei 60 fps auf einem
   OLED-iPhone, dauerhaft hinter jeder Ansicht, ist spürbar (Wärme, Akku, Ruckler beim Scrollen). Vorschlag:
   - Eigener `MTKView` (UIViewRepresentable) mit **halber bis drittel Auflösung**, hochskaliert (das Plasma ist
     weich, man sieht es nicht). SwiftUI-`ShaderLibrary` rendert immer in voller Auflösung.
   - **30 fps in Ruhe**, 60 fps nur bei Übergängen und im Training-Puls; Pause im Hintergrund, bei Stromsparen
     (dann stehendes Bild), bei Reduce Motion, wenn ein deckendes Fenster darüber liegt (Live ist OLED-schwarz).
   - Weniger Schritte (z. B. 24–32) oder ein günstigeres 2D-Rauschen mit gleichem Look; vorher am Gerät messen.
   - **„Kippt unter dem Finger, glüht an der Berührung“ streichen**: Auf iOS liegt über dem Plasma eine
     ScrollView; ein bildschirmweiter Gesten-Empfänger kollidiert mit Scrollen und Tippen. Neigung über
     Scroll-Offset bleibt.
2. **Hintergrund-Unschärfe auf jeder Karte über einem animierten Hintergrund** (`blur-material` 28 px) heißt: jede
   Karte zieht in jedem Plasma-Frame eine Unschärfe neu. Mit 6–8 Karten pro Bildschirm ist das teuer. Weil das
   Plasma ohnehin weich ist, sieht man den Unterschied kaum. Vorschlag: **Material = getönte Fläche ohne echte
   Unschärfe** (Deckkraft ggf. 0,62 statt 0,56) + Lichtkante + Haarlinie; echte Unschärfe nur für Glas (wenige
   Flächen) und die Scroll-Kante. → [E6]
3. **„Vereisen“ beim Zoom** (`blur-zoom` 40 px über den ganzen Bildschirm, stufenlos animiert): animierte
   Vollbild-Unschärfe ruckelt in SwiftUI. Vela hat sie in Phase 6 bewusst entfernt. Vorschlag: Zurückweichen auf
   0,95 + Rundung + `zoom-page`-Tönung + Dimmen; Unschärfe nur als fester Wert nach der Ankunft oder gar nicht.
4. **Liquid Glass auf iOS 17–25:** Echtes Glas (`.glassEffect`, `GlassEffectContainer`, Morphing der Linse) gibt es
   erst ab iOS 26 (Xcode-26-SDK ist da). Ersatz darunter: `.ultraThinMaterial` + Sättigung über Tönung +
   Glanzkante als Verlaufsstrich (`glass-rim` → `glass-rim-soft`) + `shadow-glass`. Eine Komponente
   `NGGlass` kapselt beides mit `#available(iOS 26, *)`. Die Linse der Tab-Leiste wird in beiden Fällen selbst
   gezeichnet (eine System-`TabView` passt nicht zur ZStack-Shell).
5. **ZoomTransition:** Die README schlägt `.navigationTransition(.zoom)` vor – das gibt es erst ab iOS 18 und nur im
   `NavigationStack`. Die Shell bleibt (wie bei Vela begründet) ein ZStack; der Zoom wird als Erweiterung von
   `CardRevealModifier` gebaut, fliegende Elemente per `matchedGeometryEffect` im selben Namespace. Machbar, aber
   jede Quelle (Zifferblatt, Karte, Zeile) braucht IDs für ihre gemeinsamen Elemente – Aufwand je Seite.
6. **Termin ziehen** im 3-Tage-Planer: Long-Press (260 ms) + Drag in einer ScrollView mit Auto-Scroll am Rand ist
   in SwiftUI fummelig, aber lösbar (`LongPressGesture.sequenced(before: DragGesture)`, eigener Scroll-Proxy).
   Zurückschreiben in EventKit siehe [E4].
7. **Animationen beim Öffnen:** Viele gleichzeitige Aufbauten (Striche je 17 ms, Balken, Linien, Zahlen) sind
   einzeln billig, zusammen mit Plasma + Glas + Zoom aber am Rand. Vorschlag: Eintritt nur beim **ersten Öffnen
   je App-Start** (Design: „Nach dem Eintritt fallen alle Verzögerungen weg“), danach sofort.

### 3.2 Barrierefreiheit

- **Kontrast hängt am Plasma.** Die Werte in README (17,9:1 usw.) gelten auf `ground`/`surface`. Über hellem Plasma
  (im Prototyp ist es auf „Heute“ fast beige) und mit Material 56 % gerechnet (Plasma ≈ 80 % `gold-light`,
  schlechtester Fall): `ink` 6,8:1 ok, **`ink-muted` 2,8:1** (Einheiten, „Ziel 12–15“) **zu wenig**,
  `gold-light` 4,7:1 knapp. Auf Glas 22 % (Tab-Labels 10 px!): `ink` nur 3,1:1, `ink-soft` 2,2:1.
  Vorschlag: Plasma-Helligkeit hinter Inhalt deckeln (max. Luminanz), Material ≥ 0,62, Tab-Labels in `ink` auf
  etwas dichterem Glas; am Gerät mit hellstem Plasma messen und in Phase 7 dokumentieren.
- **Dynamic Type:** Das Design ist in px gedacht. Text folgt Dynamic Type (`relativeTo:`), Ziffern und Ringe nicht.
  Bei großen Schriften brechen „Bereit für Intensität“-Kapseln, Kartenpaare (178 px hoch) und die Tab-Leiste:
  Kartenpaare ab XXL untereinander, Höhe nicht fest. `eyebrow` 11 und `tab-label` 10 sind am unteren Rand.
- **VoiceOver:** Schieber zum Starten und Halten zum Beenden brauchen je eine `accessibilityAction`
  („Training starten“, „Training beenden“ mit Rückfrage), weil Wischen/Halten mit VoiceOver anders funktioniert.
  Ringe brauchen einen Text („Diese Woche 2 von 4, nächste Einheit Freitag“). Termin ziehen braucht eine
  Alternative (Aktionen „15 min früher/später“, „auf morgen“).
- **Transparenz reduzieren:** deckende Flächen (`material-solid`, `glass-solid`) – klar, wird mitgebaut.
- **Bewegung reduzieren:** alles steht, Plasma still – passt zu Vela-Regeln.

### 3.3 Widersprüche in der Doku

1. **Beenden:** Startseite-README „Beenden durch Zurückschieben“ vs. Training.md „**Beenden immer durch Halten**“.
   Vorschlag: überall Halten; die Startseite startet nur.
2. **Ringe:** Training.md (`WeekSummary`) „Balken statt Ring, denn Ringe sind im System durch Skalen ersetzt“ vs.
   README seit 8.11. „Ein Ring oben in jedem Tab“. Vorschlag: `WeekSummary` bleibt Balken, Tab-Ringe sind die
   Skala im 270°-Format – Formulierung in Training.md anpassen.
3. **Glanz:** Bewegung.md „kein Glanz, der über Flächen wischt; einzige Ausnahme Lichtlauf im Schieber“ vs.
   `MomentCard` (Lichtschein über die Karte) und „große Zahl glänzt einmal golden“. Vorschlag: zweite Ausnahme
   „Bestwert-Moment“ ausdrücklich zulassen.
4. **Hochzählen:** `dur-count` 1.400 ms und mehrere „zählt hoch“ vs. deine Vela-Entscheidung „keine
   Zahlen-Hochzähler“ (Phase 5). → [E8]
5. **Start an einer Stelle** (Training.md) vs. Schieber auch auf Heute. Kein echter Widerspruch, wenn beide
   dasselbe Fenster öffnen – so umsetzen.
6. **Event-Tag/Ergebnis** „im Platz der Heute-Karte (Training)“ und „auf Heute unverändert“ – aber Heute hat in
   Nachtgold keinen Jetzt-Slot mehr. → [E3]
7. **Über dem Ziel:** Makros „über 110 % kupfern“, App 105 %; Tagesurteil 90–110 % vs. App ± 5 %; Abnehmen −500
   vs. App 7.700/7 × Tempo (−550). → [E11]
8. **Tageszeiten:** Tag.md (Losgehen, 19:30, letzter Termin) vs. App (aus Weck-/Bettzeit). → [E4]
9. **Tab-Punkt in Gold** vs. „eine goldene Fläche je Ansicht“ – unkritisch (Punkt ist keine Fläche), nur notiert.
10. **Tastatur/Esc/Maus** in mehreren READMEs – für iOS ohne Bedeutung, ignorieren.

### 3.4 Mit echten Daten sieht es anders aus

- **Neue Nutzer / Lücken:** Unter 5 Tagen Basis gibt es keinen Erholungswert und keinen Normalbereich – Zifferblatt
  und Bereichsbalken brauchen einen Leerzustand („noch 3 Nächte“). Google Health liefert nicht alle Vitalwerte
  (Hauttemperatur, VO₂max fehlen oft) → „4 von 4 im Normalbereich“ statt 6.
- **Ohne Uhr/Puls:** Belastung, Zonen und Tageskurve leer; Kalorien-Stunden nur aus iPhone-Schritten.
- **Ohne Termine:** Tagsüber hat keine Schritte; Losgehen fällt auf Aufstehen zurück – der Ring zeigt dann
  „Ins Bett 23:00“ schon mittags. Braucht einen ruhigen Zustand „Freier Tag“.
- **Viele Termine / Ganztägiges / Überlappendes:** Punkte auf dem Tagesring überlagern sich; ganztägige Termine
  brauchen einen Platz (Kapsel statt Punkt).
- **Ziele:** Kraft- und eigene Ziele haben keinen „Weg in Sekunden“ – `GoalJourney` für Kraft in kg, für eigene
  Ziele nur Meilensteine. Zwei Ziele gleichzeitig (Lauf + Kraft) → zwei Wege untereinander.
- **Ernährung:** mehr als vier oder umbenannte Mahlzeiten; Tage ohne Ziel (Urlaubs-Pause) → Ring ohne Ziel;
  importierte Einträge aus anderen Apps nur als kcal.
- **Lange Namen:** Übungen, Termine, Lebensmittel aus Open Food Facts sind oft lang; Titel im Kopf müssen kürzen.
- **Plasma-Ton „alert“** bei einem auffälligen Wert: Mit echten Daten ist fast immer irgendein Wert ≥ 1 SD weg –
  das Plasma wäre oft rot. Vorschlag: `plasma-alert` erst ab 2 SD (bzw. der Regel, ab der `alert` überhaupt
  verwendet wird).

---

## 4. Umsetzungsplan in Phasen

Grundsatz: Jede Phase ist für sich lauffähig. Neue Tokens und Bausteine kommen **neben** Vela
(`Utilities/NachtgoldTokens.swift`, `Views/Components/Nachtgold/`). Damit noch nicht umgebaute Screens nicht
fremd aussehen, werden in Phase 1 die **Vela-Farben und -Schrift auf Nachtgold-Werte umgelenkt**
(warmer Grund, Gold statt Chalk-Primär, SF Pro) – so ist die App nach jeder Phase optisch zusammenhängend.
Vela verschwindet in Phase 7. Nach jeder Phase: STOPP, Zusammenfassung, Testliste.

| Phase | Inhalt | Ergebnis |
|---|---|---|
| **1 Fundament** | `NachtgoldTokens.swift` (Farben inkl. Töne/Plasma/Zonen, `NGFont` SF Pro mit Dynamic Type, Abstände, Radien, Kurven, Dauern, Haptik-Zuordnung) aus `tokens.json`; Vela-Umlenkung; **Plasma** (MTKView, Ton/Tempo/Deckkraft weich, Puls, Pausen-Regeln, Ersatzverlauf); `NGMaterial`, `NGGlass` (iOS 26 / Ersatz, Transparenz reduzieren); Icons; Grundbausteine: Eyebrow, StatusPill, GlassButton/-Group, AiOrb, Disclosure, Sheet, Toast mit Rückgängig, SlideToConfirm, HoldButton, Segmented/Chips/Stepper, `TabDial` (270°-Ring mit Punkten), Bereichsbalken; Geist raus (App + Widget, `project.yml`) | App läuft unverändert im Aufbau, aber in Nachtgold-Farben/Schrift; Plasma testbar |
| **2 Shell + Tab-Leiste** | 4 Tabs (`RootTab` tolerant: body → home, `hm.tab`), Glas-Tab-Leiste mit Linse und Punkt, `GlassGroup` oben rechts, großer Titel mit Einklappen + Scroll-Kante, Live-Leiste aus Glas, Mitteilungs-Kapsel oben links; Routen-**Stapel** statt `PremiumScreen?`; **Zoom-Übergang** (Kreis/Karte/Zeile, fliegende Elemente, Wischen nach unten/links); Plasma-Ton je Tab und Seite; Körper-Inhalte vorläufig auf Heute angehängt | Navigation fühlt sich nach Nachtgold an |
| **3 Heute + Unterseiten** | InsightRow, RecoveryDial, Belastung/Schlaf-Karten, Kalorien (neue Stundenabfrage aktive Energie) + Schritte, VitalsCard, SessionCard mit Schieber; Seiten Erholung (Teilwerte aus dem Rechner), Schlaf (Nachtlinie), Belastung (Tageskurve); Vital-Seiten, Stress, AyriAge, Rückblick + Archiv, Schritte, Gewicht nach [E1] | Heute fertig, Körper-Tab weg |
| **4 Training** | Tab (WeekDial, Heute aufklappbar mit SessionShape + Schieber, GoalJourney, MomentCard, Zuletzt), Startauswahl, Einrichtung, Countdown, Cardio-/Kraft-Live (Kraft mit Sperre + Halten), Abschluss, Ziel anlegen/Plan, Workouts über alle Wochen, Workout/Übung/Entwicklung, Vorlagen bearbeiten/sortieren, Übernehmen, Nachtragen; Übergänge im Fenster | Training fertig |
| **5 Ernährung** | Tab (Kalorien-Ring, DayStrip, Makros, Mahlzeiten mit Uhrzeit, Wasser, Woche, Gewicht), Erfassen-Fenster (Plus/zurück, Rückgängig-Toast), Foto/Barcode (Nummer)/Sprechen/Schnell, Gericht, Seiten Mahlzeit/Nährwerte/Verlauf, Ziele mit Vorlagen | Ernährung fertig |
| **6 Tag + Kalender** | neue Phasen-Rechnung, DayDial, Schritte-Modell (Morgen/Tagsüber/Abend), Morgenliste, Packliste erweitert, Losgehen mit Puffer + Wegen [E5], Aufgaben [E6], Tag abschließen ①, Wecker; Termin-Seite (Karte, Aktionen), **Kalender-Planer** (ziehen, Dauer, Rückgängig, EventKit [E4]), Monat, Neu (Sprache), Routinen | Tag fertig – größte Phase, ggf. in 6a (Tab) und 6b (Kalender) teilen |
| **7 Abläufe + Feinschliff** | Morgen-Tour, Check-in, Wochenplan, Pause, App-Tour (Anker), AyriAI-Blatt, Einstellungen/Profil, Splash, Live Activities im Widget; Tag planen/Abend-Intro/alte Planer-Abschnitte entfernen; Bewegung/Haptik-Durchgang; Vela-Altlasten raus (Tokens, Orb, Avatar, Metall, Beam, Kaskade, tote Dateien) mit Grep-Nachweis; Kontraste am hellsten Plasma messen; Bericht `docs/nachtgold-phase7.md` | Nachtgold komplett |

Bei jeder Phase mit neuen Dateien oder `project.yml`-Änderung: Hinweis **`xcodegen generate`**.

---

## 5. [ENTSCHEIDUNG] – bitte freigeben oder ändern

Zu jedem Punkt steht ein Vorschlag (**V**). „OK“ zu allen heißt: so umsetzen.

1. **[E1] Wohin kommt der Körper-Tab?**
   **V:** Vitalwerte auf Heute (wie Design). Erholung, Schlaf, Belastung als Seiten aus Heute. **Stress** als
   Abschnitt „Anspannung über den Tag“ auf der Belastungsseite (mit eigener Seite dahinter). **AyriAge** als
   schmale Zeile unter den Vitalwerten („AyriAge 31 · 3 Jahre jünger“) → Zoom zur AyriAge-Seite.
   **Gewicht** in Ernährung (wie Design), **Schritte** aus der Schritte-Karte auf Heute.
   **Wochenrückblick + Archiv**: Mitteilungs-Kapsel montags auf Heute und Eintrag im Kopf-Menü (Datum antippen).
2. **[E2] Hero auf Heute fest Erholung?** Vela erlaubte die Wahl Erholung/Schlaf/Belastung.
   **V:** Fest Erholung (der Kreis-Zoom und die Seite sind dafür gebaut); Einstellung entfällt.
3. **[E3] Jetzt-Slot und Abläufe.** Nachtgold hat keinen Jetzt-Slot.
   **V:** Trainingsbezogenes (läuft, erkannt, geplant, Event-Tag, Ergebnis) steckt in der **SessionCard**.
   Alles andere (Pause, Check-in fehlt, Morgen-Tour, Woche planen, Rückblick) wird **Mitteilungs-Kapsel oben
   links** wie „Training erkannt“ (höchstens eine, nach Priorität). Tag-bezogenes (Los-Check, Tag
   planen/abschließen, nächster Termin) lebt nur im Tab Tag. Abläufe: Morgen-Tour und Check-in **bleiben**,
   Wochenplan **bleibt**, **Tag planen und Abend-Intro entfallen**, **Tag abschließen geht im Abend-Teil auf**
   (Stimmung, ein Satz, optional Dankbarkeit und Kopf leeren als einklappbarer Teil von ①; Journal-Seite bleibt
   über die Routinen/den Kalender erreichbar). Top 3 werden zu Aufgaben, Wochenfokus und Planer-Layout entfallen.
4. **[E4] Kalender und Tageszeiten.**
   **V:** Phasen nach Tag.md (Losgehen, 19:30/letzter Termin + 30 min, Wecker). Ziehen nur bei Terminen aus
   beschreibbaren Kalendern (`allowsContentModifications`) und nicht bei Einladungen anderer; bei
   **wiederkehrenden Terminen** Rückfrage „Nur dieser Termin / Alle folgenden“ (Standard: nur dieser,
   `.thisEvent`). Rückgängig setzt die alten Zeiten zurück. Zugriff bleibt „voller Zugriff“ (ist schon so).
5. **[E5] Wege für „Losgehen“.**
   **V:** `MKDirections` mit `expectedTravelTime` zum Termin-Ort (Ort aus `structuredLocation`, sonst
   Geokodierung), Verkehrsmittel aus der Routinen-Einstellung, Abfrage früh morgens und 60 min vor Losgehen,
   zwischengespeichert; ohne Ort/Netz die feste Wegzeit wie heute. **Puffer 10 min** als neue Einstellung.
6. **[E6] Aufgaben mit Frist.**
   **V:** Aufgaben **in der Erinnerungen-App** (anlegen, Frist, erledigen über EventKit, eigene Liste
   „Vela“), damit sie mit iPhone/Watch syncen. Alternative: nur in der App speichern (einfacher, kein Sync).
7. **[E7] Material ohne echte Unschärfe, Zoom ohne animierte Vollbild-Unschärfe, Plasma in reduzierter
   Auflösung und 30 fps, ohne Finger-Glühen** (siehe 3.1). **V:** Ja; am Gerät gegen echte Unschärfe
   vergleichen, falls du sie willst, einschaltbar lassen.
8. **[E8] Zahlen zählen hoch?** Nachtgold will es (1,4 s), bei Vela hast du Hochzähler abgeschafft.
   **V:** Nur die eine Hero-Zahl beim ersten Öffnen am Tag und die Abschluss-Zahl nach dem Training; sonst
   gleiten Zahlen (`numericText`) oder stehen.
9. **[E9] Schrift.** **V:** SF Pro wie im Design, Geist aus App und Widget entfernen.
10. **[E10] Beenden.** **V:** Überall Halten (0,8 s); der Schieber auf Heute und im Training startet nur.
11. **[E11] Daten, die fehlen, und Rechnungen.**
    - **Form der Einheit:** aus `detail` abgeleitet (Runden, Belastung, Pause, Pace); Ein- und Auslaufen fest
      10 min bei Intervall/Tempo, sonst ein Block. **V:** so, kein neues Datenfeld. (Alternative: GoalPlanner
      erzeugt künftig strukturierte Phasen – größerer Eingriff.)
    - **Bestwert-Momente:** aus `ExerciseProgress` und `bestEfforts` berechnet, nicht gespeichert. **V:** so.
    - **Geplanter Verbrauch:** Schätzung je geplanter Einheit (Dauer × kcal/h nach Art/Intensität wie in
      `WeekPlanner`). **V:** Ersetzt die pauschalen +250 kcal; „Hälfte des geplanten Verbrauchs“ wie im Design.
    - **Übrige Rechnungen bleiben wie in der App** (Verbrauch aus aktiver Energie statt Schritten, 7.700 kcal/kg,
      Smart-Anpassung). Schwellen nach Design: Makro „über“ ab 110 %, Tag im Ziel 90–110 %. **V:** so.
    - **Wasser** neu, mit Schreiben nach Apple Health (`dietaryWater`). **V:** ja.
    - **Makro-Vorlagen** setzen nur die vorhandenen Regler, auf 5 g gerundet. **V:** ja.
12. **[E12] Fasten** (im Design nicht enthalten). **V:** bleibt als schmale Zeile unter Wasser, nur wenn ein
    Fastenplan aktiv ist; Einstellungen in den Ernährungszielen.
13. **[E13] Vorlagen aus dem Tab**, dafür Bearbeiten/Sortieren neu; **Verlauf über alle Wochen**. **V:** ja.
14. **[E14] Kraft-Live mit Sperre und Halten zum Beenden.** **V:** ja.
15. **[E15] AyriAI-Zeichen.** **V:** `AiOrb` überall als Zeichen. `VelaOrb` (Denken), `VelaBotAvatar` (Geist im
    Blatt), `VelaMetalBorder` und `VelaBorderBeam` **entfallen** – während die KI arbeitet: ruhiger Platzhalter
    (Skeleton) + Text „AyriAI denkt nach“. Das sind die Ports, in die viel Arbeit geflossen ist – bitte bewusst
    entscheiden.
16. **[E16] Tab-Wechsel.** **V:** Kaskade entfällt; stattdessen gleitet die Linse, der Inhalt blendet kurz über,
    Eintritt gestaffelt nur beim ersten Öffnen eines Tabs je App-Start.
17. **[E17] Zeiträume auf den Seiten.** Design zeigt „Letzte 30 Tage“. **V:** Zeitraum-Wahl (Woche/Monat/Jahr)
    bleibt **im Verlauf-Abschnitt** der Seiten; der erste Bildschirm bleibt „heute“.
18. **[E18] Plasma „alert“** erst ab 2 SD Abweichung (sonst ist es mit echten Daten oft rot). **V:** ja.
19. **[E19] Übergangsweise Vela-Umlenkung** in Phase 1, damit die App zwischen den Phasen einheitlich aussieht.
    **V:** ja.

### Ergänzung aus einem zweiten Durchlauf (9. November, 12:3x)

Ein zweiter, unabhängiger Durchlauf von Phase 0 kam zu denselben Vorschlägen wie E1–E19. Die folgenden Punkte
fehlten oben noch:

20. **[E20] Zonenwort bei der Erholung.** Laut Design heißt 70 „wie immer“ („Normal 70“), aber ab 67 steht im
    Auge „Hoch“. Ein ganz normaler Tag liest sich also als „Hoch“. **V:** Das Wort „Hoch“ erst ab 80, 34–79
    „Normal“, unter 34 „Niedrig“; die Farbe bleibt jade ab 67. Alternative: Zonen lassen und im Auge den Satz
    statt des Zonenworts zeigen.
21. **[E21] Schlafscore-Bausteine.** Das Design markiert seine Gewichte als Platzhalter (Dauer 40 / Tief 15 /
    REM 15 / Effizienz 15 / Regelmäßigkeit 15). Die App rechnet Dauer 45 / Regelmäßigkeit 20 / Effizienz 15 /
    Qualität 20. **V:** Die App-Rechnung bleibt, die Schlaf-Seite zeigt diese vier Bausteine, Tief und REM
    stehen im Aufklapper von „Qualität“.
22. **[E22] Normalbereich.** Die Vela-Seiten rechnen Ø ± 1 SD über 60 Tage (`VelaDetailSeries.normalBand`),
    Design und Erholungsrechner nutzen 30 Tage. **V:** überall 30 Tage, damit Seite, Bereichsbalken und Score
    zusammenpassen.
23. **[E23] Bettzeit direkt einstellen.** Bisher ist die Bettzeit nur aus Weckzeit und Schlafbedarf abgeleitet
    (`SleepPlan`), Tag.md nimmt „Ins Bett“ aus den Routinen. **V:** In den Routinen einstellbar; der Bedarf
    schlägt sie nur vor („Für 8:10 h Schlaf: 22:50“).
24. **[E24] „Außer Haus“.** `EventClassifier` wertet heute jeden Termin mit Ort als „außer Haus“. **V:**
    Online-Termine (Teams-/Zoom-/Meet-Link in Ort, URL oder Notiz) zählen nicht für Losgehen und Weg. Für die
    Aktion „Beitreten“ wird der Link aus `EKEvent.url` bzw. den Notizen gelesen.

Nebenbei: `design/nachtgold/prototyp.html` hat kein `<meta charset>`. Über `python3 -m http.server` erscheinen
die Umlaute deshalb kaputt; das betrifft nur die Vorschau.

---

## 6. Freigabe (9. November 2026)

Alle Vorschläge sind freigegeben, mit einer Änderung: **Akku ist vorerst egal** – „kann man im Zweifelsfall später
optimieren“. Damit gilt für **[E7]**: Plasma wie im Design (Volumen in 0,62-Auflösung, 60 Bilder/s, Kippen und
Glühen unter dem Finger), Material mit echter Unschärfe, Vereisen beim Zoom mit Unschärfe. Optimierung erst, wenn
es am Gerät ruckelt oder warm wird.

Die Ergänzungen E20–E24 aus dem zweiten Durchlauf werden ebenfalls nach Vorschlag umgesetzt, sofern nichts
anderes kommt.

**Nächster Schritt:** Phase 1 (Fundament) – erledigt, siehe CLAUDE.md. Danach Phase 2 nach OK.
