# Vela · Phase 6 – Aufräumen & QA

Stand: Branch `redesign/vela`. Grundlage: `design/vela/DESIGN.md`, Prüfung ohne Compiler (Grep + Code-Lesen).
Was nur am Gerät prüfbar ist, steht unten unter „In Xcode prüfen“.

## 1. Grep-Nachweise (App, Widget, Shared – ohne `VelaTokens*.swift`)

| Muster | Treffer |
|---|---|
| `Color(hex:` | 0 |
| `Color.white.opacity` | 0 |
| `.font(.system(size:` | 0 |
| `Montserrat` / `Barlow` | 0 / 0 |
| `AppPalette` (Typ) | 0 – nur noch ein Kommentar in `AppPalette.swift` |
| `.pulseHeadline` / `PlayfulPressStyle` | 0 / 0 |
| `Color.black.opacity` | 0 – Abdunklung über `VelaColor.scrim` |
| `.blur(radius:` | 0 – keine Unschärfe in Übergängen |

Geprüft mit:

```sh
cd HealthMetricsApp
for p in 'Color(hex:' 'Color.white.opacity' '.font(.system(size:' Montserrat Barlow AppPalette \
         pulseHeadline PlayfulPressStyle 'Color.black.opacity' '.blur(radius'; do
  echo "$p: $(grep -rnF "$p" --include=*.swift HealthMetricsApp HealthWidgets Shared | grep -v VelaTokens | wc -l)"
done
```

`repeatForever` kommt nur noch in Ladezuständen vor: Spinner, KI-Analyse (Scan + Skeleton), Barcode-Laser
und Zielplan-Ladeanzeige. Der Live-Puls läuft über eine eigene Zeitsteuerung.

## 2. Was entfernt bzw. ersetzt wurde

- **`AppPalette`:** Die Übergangsschicht ist weg. `AppPalette.swift` enthält nur noch Karten-Modifier, Übergänge und
  `DashedDivider` auf Vela-Tokens. Der Dateiname bleibt, weil er in beiden Targets eingebunden ist.
- **Tote Dateien gelöscht:**
  - `MetricSummaryCard.swift`: alte Tagesform-Karte. `TagesMetric` ist nach `Today/TodayComponents.swift` umgezogen.
  - `Pulse/PulseComponents.swift`
  - `StudioIslandView.swift`: ersetzt durch den Studio-Hinweis in der Shell.
  - In `DashboardView+Home.swift`: `homeSections` und `homeCard`.
- **Neue Tokens:**
  - `VelaColor.mood`: Stimmung, Wert wie `stateMid`.
  - `VelaColor.score(_:)`
  - `VelaColor.scrim`
  - `VelaScoreState.name(_:)`
  - `VelaFont.sized/number/symbol`: nur für Größen, die sich aus dem Layout ergeben (Ringe, Live Activity), 26 Stellen.
- **`scripts/vela_restyle.py`:** setzt jetzt alle AppPalette-Namen 1:1, Hex-Farben,
  `Color.white.opacity` (je nach Linie/Text/Fläche) und `.font(.system(size:))` um (Gewicht und `monospacedDigit` bleiben).

## 3. Kontrast (WCAG, berechnet aus den Token-Werten)

| Vordergrund | bgBase | bgSurface | bgRaised | bgOverlay |
|---|---|---|---|---|
| textPrimary | 17,6 | 16,4 | 15,3 | 13,8 |
| textSecondary | 8,2 | 7,6 | 7,1 | 6,4 |
| textTertiary | 6,0 | 5,6 | 5,2 | 4,7 |
| accentRecovery (Tide) | 11,5 | 10,8 | 10,1 | 9,1 |
| accentStrain (Ember) | 7,9 | 7,4 | 6,9 | 6,2 |
| stateMid | 9,8 | 9,1 | 8,5 | 7,7 |
| statusCritical | 6,5 | 6,1 | 5,7 | 5,1 |
| dataNeutral (nur Grafik) | 3,6 | 3,4 | 3,1 | 2,8 |
| textDisabled (nur Linien/aus) | 2,5 | 2,3 | 2,2 | 1,9 |

- Alle Text-Tokens erfüllen **AA (≥ 4,5)** auf allen Ebenen.
- `textInverse` auf `actionPrimary`: 17,6. Chip-Text auf Tint: 11,5 (hoch) bzw. 9,7 (niedrig).
- `textDisabled` kommt nur bei Linien und ausgeschalteten Knöpfen vor. Das ist geprüft, an keiner Stelle ist es Lesetext.
- `dataNeutral` auf `bgOverlay` liegt unter 3:1. Es wird dort nicht für Balken verwendet.

## 4. Bedienung

- **Tippflächen 44 pt:**
  - Vela-Bausteine haben `VelaLayout.hitTarget` eingebaut.
  - 22 Icon-Knöpfe mit kleinerem Rahmen haben jetzt `minWidth/minHeight 44` plus `contentShape`. Betroffen sind die
    Einkauf-/Budget-/Rezept-/Aufgaben-Karten, die Trainingslog-Stepper und die Schließen-Knöpfe in Sheets.
- **VoiceOver:**
  - Die Icon-Knöpfe ohne Beschriftung wurden per Suche gefunden und haben jetzt ein Label.
  - Insgesamt gibt es 177 `accessibilityLabel`.
  - Skalen, Meter und Diagramme liefern Werte über `accessibilityText`/Readout (Phase 2).
- **Dynamic Type:**
  - Alle Text-Stile nutzen `Font.custom(…, relativeTo:)` und wachsen mit.
  - Fest bleiben nur die 26 aus dem Layout abgeleiteten Zahlen und Symbole (Ringe, Avatare, Live Activity).
- **Bewegung:**
  - Reduce Motion ergibt einen 160-ms-Crossfade.
  - Es gibt keine Dauer-Animationen außer Live-Puls und Ladeanzeigen (Phase 5).

## 5. Prüfliste je Screen

Legende: ✓ im Code geprüft · ◐ im Code angelegt, am Gerät bestätigen · – entfällt

| Screen | Kontrast | 44 pt | Dyn. Type | VoiceOver | Zustände (Laden/Leer/Fehler) |
|---|---|---|---|---|---|
| Heute | ✓ | ✓ | ✓ | ✓ Skala + Metrik-Karten | ✓ Skeleton · ✓ ohne Daten „–“ · ◐ KI-Fehler-Zeile |
| Körper | ✓ | ✓ | ✓ | ✓ | ✓ Skeleton · ✓ leere Vitalwerte |
| Detail Erholung/Schlaf/Belastung/Stress/Vital | ✓ | ✓ | ✓ | ✓ Readout | ✓ leer („Noch keine Daten“) |
| AyriAge | ✓ | ✓ | ✓ | ✓ | ◐ zu wenig Daten |
| Wochenrückblick + Archiv | ✓ | ✓ | ✓ | ✓ | ✓ leeres Archiv |
| Training (Tab) | ✓ | ✓ | ✓ | ✓ | ✓ keine Vorlagen/kein Ziel |
| Zielplan | ✓ | ✓ | ✓ | ✓ | ✓ Laden (Ladeanzeige) · ◐ KI-Fehler |
| Cardio-Setup | ✓ | ✓ | ✓ | ✓ (+/− jetzt beschriftet) | ◐ GPS/Puls getrennt |
| Cardio-Live | ✓ | ✓ | ◐ große Zahl fest | ✓ Halten zum Beenden | ◐ Auto-Pause |
| Kraft-Live | ✓ | ✓ | ◐ | ✓ | – |
| Abschluss | ✓ | ✓ | ✓ | ✓ | – |
| Trainingslog / Übungswahl | ✓ | ✓ (neu) | ✓ | ✓ (neu) | ✓ leer |
| Ernährung (Tab) | ✓ | ✓ | ✓ | ✓ | ✓ leerer Tag · ✓ Rückgängig |
| Erfassen / KI-Analyse / Barcode | ✓ | ✓ | ✓ | ✓ | ✓ Laden · ◐ Fehler/keine Kamera |
| Tag (Planer, alle Phasen) | ✓ | ✓ | ✓ | ✓ | ✓ leerer Tag |
| Tag planen / Tag abschließen | ✓ | ✓ | ✓ | ✓ | ◐ ohne KI-Schlüssel |
| Wochenplan | ✓ | ✓ | ✓ | ✓ | ✓ Laden · ◐ KI-Fehler |
| AyriAI-Blatt | ✓ | ✓ | ✓ | ✓ | ✓ Denken · ◐ Fehler/kein Schlüssel |
| Check-in / Morgen-Tour / Abend | ✓ | ✓ | ✓ | ✓ | – |
| Einstellungen | ✓ | ✓ | ✓ | ✓ | – |
| Einkauf/Budget/Rezepte/Aufgaben (Karten) | ✓ | ✓ (neu) | ✓ | ✓ (neu) | ✓ leer |
| Live Activity (Widget) | ✓ | – | fest (System) | – | – |

## 6. In Xcode prüfen

1. Nach dem Ziehen **`xcodegen generate`** ausführen, weil Dateien gelöscht wurden.
2. Bauen. Kritische Stellen:
   - Ternaries mit Tokens, z. B. `(x ? VelaColor.bgPressed : VelaColor.bgRaised)`
   - `VelaFont.sized` in der Live Activity
3. Bedienungshilfen → größere Schrift (AX3): Heute, Ernährung und Tag auf Abschneiden prüfen.
4. VoiceOver auf Heute, Cardio-Setup und Einkaufskarte.
5. Flächen, die vorher halbtransparentes Weiß waren, sind jetzt deckende Ebenen (`bgRaised`/`bgOverlay`).
   Auffälligkeiten melden, z. B. Bedienelemente über Kamera oder Karte.
