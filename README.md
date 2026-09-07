# healthapp

Erste iOS-App im Bereich **Gesundheit & Fitness**. Liest Daten aus Apple Health (HealthKit) aus und
zeigt – ähnlich wie WHOOP – drei primäre Metriken über animierte Ringe an: **Schlaf**, **Erholung**, **Belastung**.

> Dieses Repo enthält aktuell nur den Swift-Quellcode (kein `.xcodeproj`, da hier keine Xcode-Umgebung
> zur Verfügung steht). Die Dateien sind so strukturiert, dass sie 1:1 in ein neues Xcode-Projekt
> übernommen werden können – siehe [Setup](#setup) unten.

## Architektur

MVVM, in vier klar getrennte Schichten:

```
HealthMetricsApp/HealthMetricsApp/
├── App/
│   └── HealthMetricsAppApp.swift        # @main Einstiegspunkt
├── Models/                              # reine Datenstrukturen, keine HealthKit-Abhängigkeit
│   ├── UserProfile.swift                # Alter, Geschlecht, Sleep-Need-Baseline, Max-HF
│   ├── SleepMetrics.swift                # inkl. SleepStageSample / SleepStage
│   ├── RecoveryMetrics.swift
│   ├── StrainMetrics.swift               # inkl. HeartRateZone(Duration), WorkoutSummary
│   └── HealthKitDataStore.swift          # ObservableObject: Historie + Baseline-Helfer
├── HealthKit/
│   └── HealthKitManager.swift            # Autorisierung + alle HK-Queries (async/await)
├── Calculators/                          # reine Berechnungslogik, unit-testbar ohne HealthKit
│   ├── SleepScoreCalculator.swift
│   ├── RecoveryScoreCalculator.swift
│   ├── StrainScoreCalculator.swift
│   └── HeartRateZoneCalculator.swift
├── ViewModels/
│   └── DashboardViewModel.swift          # orchestriert HealthKitManager + Calculators → DataStore
├── Views/
│   ├── DashboardView.swift
│   └── Components/
│       ├── MetricRingView.swift          # wiederverwendbarer animierter Ring
│       ├── MetricRingsHeaderView.swift   # die drei Ringe oben
│       ├── RawMetricRow.swift
│       ├── SleepDetailCard.swift
│       ├── RecoveryDetailCard.swift
│       └── StrainDetailCard.swift
├── Utilities/
│   ├── Statistics.swift                  # mean/stdDev/zScore/sigmoid/triangularScore/clamp
│   ├── DateHelpers.swift                 # Tages-/Schlaffenster, zirkuläre Uhrzeit-Referenz
│   └── HKWorkoutActivityType+DisplayName.swift
└── Resources/
    └── HealthMetricsApp.entitlements     # HealthKit-Capability
```

Die Info.plist wird von Xcode automatisch generiert (`GENERATE_INFOPLIST_FILE: YES` in `project.yml`);
die HealthKit-Beschreibungstexte (`NSHealthShareUsageDescription` etc.) stehen dort als
`INFOPLIST_KEY_*`-Build-Settings statt in einer eigenen Datei.

**Datenfluss:** `DashboardView` → `DashboardViewModel` (fordert HealthKit-Autorisierung an, lädt
Rohdaten über `HealthKitManager`, berechnet Scores über die `Calculators`) → schreibt Ergebnisse in
`HealthKitDataStore` (`@Published`) → `DashboardView` reagiert automatisch auf Änderungen.

## Berechnungslogik (WHOOP-ähnlich, dokumentierte Annahmen)

Exakte WHOOP-Formeln sind nicht öffentlich – die Implementierung ist eine plausible Annäherung mit
klar benannten, in den Dateien selbst kommentierten Konstanten, die sich leicht kalibrieren lassen.

- **Schlaf** (`SleepScoreCalculator.swift`): Sleep Need = Basis (Default 8h, `UserProfile.baselineSleepNeed`)
  + gedeckeltes Schlafdefizit der letzten 3 Nächte + Zuschlag je nach Vortages-Strain. Gesamtscore =
  gewichtete Summe aus Suffizienz (45%), Konsistenz (20%, Standardabweichung von Einschlaf-/Aufwachzeit
  der letzten 4 Nächte), Effizienz (15%), Qualität (20%, REM-/Tiefschlafanteil ggü. Zielkorridor + Wachzeit-Abzug).
- **Erholung** (`RecoveryScoreCalculator.swift`): HRV (65%) und RHR (35%) als z-Score gegen die
  persönliche 30-Tage-Baseline, über eine Sigmoid-Funktion auf 0-100 gemappt. Modifiziert durch den
  Sleep-Performance-Score der Vornacht (bis -15%) sowie Abzüge bei auffälliger Atemfrequenz,
  Hauttemperatur oder SpO₂ < 94%.
- **Belastung** (`StrainScoreCalculator.swift` + `HeartRateZoneCalculator.swift`): Herzfrequenz wird
  in 5 Zonen (%HRmax, Tanaka-Formel oder manueller Override) eingeteilt, Zeit je Zone gewichtet
  aufsummiert und über eine Sättigungskurve (exponentiell abnehmender Grenznutzen) auf die 0-21-Skala
  gemappt – analog zu WHOOPs Strain-Charakteristik, bei der hohe Werte überproportional schwer zu
  erreichen sind. Workouts erhalten denselben Algorithmus separat für ihren eigenen Beitrag.

Alle Gewichtungen liegen als benannte Konstanten/Structs (`SleepScoreWeights`, `RecoveryScoreWeights`,
Zonen-Multiplikatoren) vor und sollten nach ersten echten Nutzungsdaten kalibriert werden.

## Setup

Der gesamte Code liegt hier nur als Swift-Quelltext vor (kein `.xcodeproj`), da diese Session in einem
Linux-Container ohne macOS/Xcode läuft und kein Projekt selbst erzeugen oder kompilieren kann. Es gibt
zwei Wege, daraus auf deinem Mac ein lauffähiges Xcode-Projekt zu machen:

### Option A – XcodeGen (empfohlen, ein Befehl)

Im Ordner `HealthMetricsApp/` liegt eine `project.yml`. Damit erzeugst du das `.xcodeproj` automatisch,
inkl. korrekt verknüpfter `Info.plist` und `.entitlements`:

```bash
brew install xcodegen        # einmalig, falls noch nicht installiert
cd HealthMetricsApp
xcodegen generate
open HealthMetricsApp.xcodeproj
```

Danach in Xcode nur noch:
1. **Signing & Capabilities** → dein Team auswählen (Bundle-ID `com.example.HealthMetricsApp` in
   `project.yml` vorher auf deine eigene ändern, sonst Signing-Fehler).
2. Falls HealthKit dort nicht automatisch als aktivierte Capability erscheint: **+ Capability** →
   *HealthKit* hinzufügen – Xcode übernimmt dabei die bereits vorhandene `.entitlements`-Datei.
3. Auf einem **echten iPhone** ausführen (siehe Hinweis unten zum Simulator).

### Option B – Manuell in Xcode

1. Neues Xcode-Projekt anlegen: **App** → Interface: SwiftUI, Language: Swift, Deployment Target **iOS 17.0**.
2. Die generierten Standarddateien (`ContentView.swift`, `…App.swift`) löschen.
3. Den kompletten Ordner `HealthMetricsApp/HealthMetricsApp/*` per Drag & Drop in den Xcode-Projektnavigator
   ziehen ("Copy items if needed", Zielgruppe = App-Target auswählen).
4. **Signing & Capabilities** → **+ Capability** → *HealthKit* hinzufügen (übernimmt/ersetzt die
   mitgelieferte `.entitlements`-Datei automatisch; alternativ die mitgelieferte Datei referenzieren).
5. Die HealthKit-Beschreibungstexte (`NSHealthShareUsageDescription` etc., siehe `project.yml` für den
   genauen Wortlaut) unter *Custom iOS Target Properties* in den Target-Info-Einstellungen ergänzen.
6. Bundle Identifier + Team setzen.

Bei beiden Optionen gilt: Auf einem **echten iPhone** ausführen. HealthKit-Sensordaten wie
HRV/SpO₂/Hauttemperatur sind im Simulator nicht verfügbar; Schlaf/HF-Werte lassen sich im Simulator
nur über die Health-App manuell nachtragen. Da der Code hier nicht kompiliert werden konnte, prüfe
beim ersten Build in Xcode auf Tippfehler/API-Abweichungen – ich habe die HealthKit-Aufrufe sorgfältig
nach der offiziellen API geschrieben, aber ein echter Compiler-Lauf fehlt.

## Offene Punkte / nächste Schritte

- **Hintergrund-Updates:** `HKObserverQuery` + `enableBackgroundDelivery` für automatische Aktualisierung,
  wenn neue Watch-Daten einlaufen (aktuell wird nur bei App-Start / Pull-to-Refresh geladen).
- **Performance:** `DashboardViewModel.loadHistory()` lädt aktuell sequenziell Tag für Tag; für 30 Tage
  Historie lohnt sich eine Parallelisierung (z.B. `TaskGroup`) oder ein einzelner Batch-Fetch pro
  Metriktyp mit lokaler Tages-Bucketierung.
- **Einstellungen-UI:** `UserProfile` (Sleep-Need-Baseline, Max-HF-Override) ist bereits als Modell da,
  aber noch nicht über eine Settings-View editierbar.
- **Unit-Tests:** Die `Calculators/`-Schicht hat keine HealthKit-Abhängigkeit und eignet sich sehr gut
  für Unit-Tests mit synthetischen `SleepMetrics`/`RecoveryMetrics`/`HeartRateSample`-Daten.
- **Kalibrierung:** Gewichtungen und Konstanten (Sleep-Need-Zuschläge, Recovery-Penalties,
  Strain-Sättigungskonstante) sind bewusst zentral und benannt, um sie später gegen echte
  WHOOP-Vergleichsdaten zu justieren.
