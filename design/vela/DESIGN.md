# Vela Design System 1.0 – Spezifikation für die Umsetzung (SwiftUI, iOS 17+, nur Dark Mode)

Dieses Dokument ist die verbindliche Beschreibung. Ergänzend:

| Datei | Inhalt |
|---|---|
| `VelaTokens.swift` | Alle Tokens als Swift-Code. Ersetzt `AppPalette.swift`. |
| `tokens.json` | Dieselben Tokens maschinenlesbar |
| `redesign-map.md` | Jede bestehende Funktion → neuer Ort. Pflichtlektüre vor jeder Strukturänderung. |
| `png/*.png` | Gerenderte Ziel-Screens und Foundations (Screens @2x) |
| `reference/*.html` | Quellcode der Designs. Exakte Abstände, Größen und Texte stehen hier. Bei Abweichung zwischen PNG und HTML gilt das HTML. |
| `fonts/` | Geist-TTFs (OFL-Lizenz liegt bei) |

---

## 1. Haltung

**„Ruhe ist die präziseste Form von Information.“** Vela zeigt in Sekunden, wie es dem Körper geht.

1. **Ein Fokus pro Screen.** Die Antwort steht oben und groß, alles andere stützt sie.
2. **Farbe ist Information.** Die Oberfläche ist monochrom (Ink/Chalk). Tide = Erholung, Ember = Belastung. Interaktion ist neutral (Chalk), Bedeutung ist farbig.
3. **Zahlen führen.** Kennwerte sind die größten Elemente: leicht (200–300), tabellarische Ziffern.
4. **Raster vor Gefühl.** 4-pt-Raster, Radien-Skala, verschachtelte Radien werden gerechnet.
5. **Tiefe durch Licht.** Ebenen werden heller, Haarlinie statt Schatten. Schatten nur für Overlays. Keine Verläufe, kein Glas, kein Blur.
6. **Bewegung mit Gewicht.** Kurz, gedämpft, immer mit Ursache. Haptik bestätigt und kündigt nie an.

**Signatur: die Skala** (`VelaDial`). 270° Bogen aus Teilstrichen mit Öffnung unten, abgeleitet von nautischen Instrumenten. Sie ersetzt ALLE Ringe, Bögen und Gauges (`ArcGauge`, `ScoreRing`, Tagesform-Bögen).

**Tonalität:** Du-Form, sachlich-warm, keine Ausrufezeichen, keine Fitness-Floskeln. Vela erklärt, was ein Wert bedeutet, und drängt nicht.
- Do: „Gute Basis für Intensität heute.“
- Don’t: „Wow, heute gibst du alles!!“

---

## 2. Foundations

### 2.1 Farbe
Siehe `VelaTokens.swift → VelaColor`. Regeln:
- In Views nur semantische Tokens. Kein `Color(hex:)`, kein `Color.white.opacity(…)`, keine Nebenpaletten (`NutritionPalette`, `GoalCardPalette`, `TrainingStyle.zoneColors` werden gelöscht).
- **Scores 0–100** haben drei Zustände: niedrig 0–33 (Ember), mittel 34–66 (Stone), hoch 67–100 (Tide). Ein Zustand erscheint **immer** dreifach: Farbe + Strich-Glyphe (1/2/3 Balken) + Wort.
- **Belastung 0–21** ist kein Gut-Schlecht-Wert. Sie erscheint immer in Ember und wird nur relativ zum Tagesziel bewertet („im Zielbereich“, „über Ziel“). Anzeige mit einer Nachkommastelle (8,7).
- Metrik-Farben: Erholung, Schlaf, HRV → Tide. Belastung, Stress, Herzfrequenz → Ember. Ernährung → neutral (Chalk); über Ziel wird nur der Text ember.300.
- Critical (#F06A5E) nur für Systemfehler und destruktive Aktionen, nie für Daten.
- Primäraktionen: Chalk-Fläche mit Ink-Text (17,6 : 1).
- Reines Schwarz nur im Live-Workout.
- Kontrast: Alle Text-Tokens erreichen AA auf base/surface/raised. text.tertiary nicht auf overlay. data.neutral (Grafik) ≥ 3 : 1 auf base/surface/raised.

### 2.2 Typografie
- **Geist** (UltraLight 200, Light 300, Regular 400, Medium 500, SemiBold 600). Montserrat und Barlow entfallen. Keine Versalien-Überschriften (`pulseHeadline` entfällt).
- Einbindung: TTFs nach `Resources/Fonts`, in `project.yml` unter `UIAppFonts` eintragen, `xcodegen generate`.
- Immer `Font.custom(name, size:, relativeTo:)` (siehe `VelaFont`), damit Dynamic Type funktioniert. Zahlen immer `.monospacedDigit()`.
- Skala und Einsatz: `tokens.json → type`. Max. ein `display.xl` pro Screen.
- Zahlen setzen: Einheit ≈ 30 % der Zahlgröße, text.secondary, gleiche Grundlinie (`VelaValue`). Kontext steht darunter, nie darüber.
- Deutsch: 5,62 km · 12.480 Schritte · 7:42 h · 4:08 /km · echtes Minus (−) · Delta immer mit Vorzeichen, ± bei null.

### 2.3 Raster, Layout, Radien
- 4-pt-Basis (`VelaSpace`). Innerhalb einer Gruppe 4–12, zwischen Elementen 12–16, zwischen Abschnitten 24–32.
- iPhone: Seitenrand 20, Karten-Gutter 12, 2-spaltige Karten = (Breite − 52) / 2. Touch-Target ≥ 44.
- Radien: xs 4 · sm 8 · md 12 · lg 14 · xl 22 · 2xl 30 · full. Immer `.continuous`. Verschachtelt gilt: innen = außen − Padding (Segmented: 12 außen, Padding 3, Segment 9).

### 2.4 Elevation
| Ebene | Fläche | Linie | Schatten | Einsatz |
|---|---|---|---|---|
| 0 | bg.base | – | – | Screen |
| 1 | bg.surface | border.subtle | – | Karten, Listen |
| 2 | bg.raised | border.default | – | Inputs, Elemente in Karten, Pressed-Karte |
| 3 | bg.overlay | border.default | shadow.overlay | Sheets, Toasts, Dialoge |

Pressed: Fläche eine Stufe heller + scale 0,98 (100 ms). Mehr als zwei Ebenen übereinander → Verschachtelung reduzieren.

### 2.5 Icons
- 24-pt-Raster, Strich 1,5 (bei 20 pt: 1,75), runde Enden und Ecken, keine Füllung. Ausnahmen: Play, Pause, Stopp.
- Icons übernehmen die Textfarbe. Farbig nur, wenn sie eine Metrik benennen (Herz in Ember).
- Umsetzung: eigene SF-Symbol-Templates oder `Shape`-Pfade aus `reference/Tiefe-Motion.html` (SVG-Pfade dort). SF Symbols mit `.fontWeight(.light)` sind als Übergang erlaubt, wenn die Form passt.
- Tab-Icons: Heute (Sonne am Horizont), Körper (Puls-Linie), Training (Hantel), Ernährung (Schale), Tag (Kalender). AyriAI: Orbit (Kreis + zwei Bögen).
- Kein Emoji in der UI.

### 2.6 Bewegung
| Token | Dauer | Einsatz |
|---|---|---|
| instant | 100 ms | Press-Feedback |
| fast | 160 ms | Toggle, Farbwechsel, Exit, Zahlen-Crossfade |
| base | 240 ms | Segment, Crossfade, Toast |
| slow | 360 ms | Chart-Morph, Zeitraumwechsel |
| reveal | 640 ms | Skala füllt sich, nur beim ersten Öffnen am Tag (10 ms Versatz pro Strich) |
| moment | 900 ms | Meilenstein-Choreografie |

Kurven: `standard` (0.2, 0, 0, 1) für Zustandswechsel, `enter` (0.05, 0.7, 0.1, 1), `exit` (0.3, 0, 0.8, 0.15), `sheet`-Spring (0.42 / 0.86).
- **Zahlen zählen nicht hoch** (`AnimatedNumber` entfällt), sondern blenden über (`.contentTransition(.numericText())` ist erlaubt).
- Keine Idle-Animationen, kein Pulsieren (Ausnahmen: Live-Puls-Punkt im Training schlägt im echten Takt; `VelaOrb`, solange AyriAI wirklich arbeitet, siehe §3), keine Parallax, kein `ScreenGlow`, kein `AuroraSweep`.
- **Tab-Wechsel = „Kaskade“ (T4, entschieden):** alter Inhalt blendet in 140 ms aus (standard), der neue blendet in 140 ms ein; danach steigen Titel, Hauptelement (Skala) und Karten je **10 pt** auf und blenden ein – **320 ms `enter`, Start nach 100 ms, je Block 40 ms versetzt** (höchstens die ersten 4 sichtbaren Blöcke, der Rest steht sofort). Tab Bar: **2-pt-Chalk-Linie** über dem aktiven Tab, die sich zum Ziel dehnt – vordere Kante 260 ms, hintere 380 ms (`sheet`-Kurve). Haptik: selection (§2.7). Nur beim Tab-Wechsel, nie beim Scrollen; erneutes Tippen auf den aktiven Tab scrollt nur nach oben.
- **Seite öffnen = „Karte wird Seite“ wie der App-Start auf dem iPhone (P1, überarbeitet):** die Seite liegt verkleinert in der angetippten Karte (volle Kartenbreite, oben bündig) und wächst mit ihrem Rahmen auf den ganzen Bildschirm; Radius 22 → Displayradius (50, ohne Home-Indikator 0). Feder `VelaMotion.launch` (Antwort 0,5 s, Dämpfung 0,88), zurück `launchClose` (0,44 s / 0,92), ohne Blur. Die echte Karte scheint zu Beginn durch, der Seiteninhalt ist nach ~30 % voll da – keine Kaskade. Dahinter zoomt Heute um die Kartenmitte auf 108 % und dunkelt um 45 % ab; beim Schließen umgekehrt. Wischen vom Rand folgt dem Finger. Seiten ohne Herkunftskarte öffnen wie bisher von unten.
- Referenz: Tafel „03b · Übergänge“ im Vela-Design-System (alle acht Vorschläge, T4 und P1 markiert). Umsetzung: `.velaCascade(index)` (VelaTransitions.swift), Linie in `VelaTabBar`, „Karte wird Seite“ in `CardTransition.swift`.
- Reduce Motion: Bewegung → Crossfade 160 ms.

### 2.7 Haptik
Über bestehendes `Feedback.play` / `.appHaptic` (respektiert `hm.settings.haptics`). Mapping in `VelaTokens.swift → VelaHaptic`.
| Ereignis | Haptik |
|---|---|
| Toggle, Auswahl in Liste | impact light |
| Segment, Zeitraumwechsel | selection |
| Scrubbing über Datenpunkte | selection pro Punkt, gedrosselt 40 ms |
| Satz erledigt, Segment markiert | impact rigid |
| Intervall-/Phasenwechsel | 2 × impact medium, 120 ms Abstand, auch bei Sperre |
| Halten zum Beenden | soft steigend 800 ms → rigid |
| Meilenstein | notification success, synchron mit letztem Teilstrich |
| Fehler (nur nach Nutzeraktion) | notification error |

Primäre Buttons haben keine eigene Haptik. Höchstens eine Haptik pro 300 ms (außer Scrubbing).

---

## 3. Komponenten (Referenz: `reference/Komponenten-Basis.html`, `Komponenten-Inhalt.html`)

Jede Komponente hat die Zustände Default, Pressed, Disabled, Focus und, wo relevant, Loading.

| Komponente | Spezifikation |
|---|---|
| `VelaButtonStyle(.primary)` | 52 hoch, Radius 14, Chalk/Ink, title.s. Pressed #D6D6D2 + 0,98. Disabled bg.overlay + text.disabled. Loading: Tick-Spinner. **Max. 1 pro Screen.** |
| `.secondary` | bg.raised + border.default, Text Chalk. Pressed bg.pressed. |
| `.tertiary` | 44 hoch, transparent, text.secondary. Pressed 6 % weiß. |
| `.destructive` | critical.900-Fläche, critical.400-Text, immer mit Bestätigungs-Dialog |
| Größen | L 52 / M 44 (Radius 12) / S 32 Pill (+ Hit-Fläche bis 44) / Icon 44 rund / Hero 80 rund (Play, Pause) |
| `VelaField` | Label immer sichtbar darüber (label, secondary). 52 hoch, Radius 12, bg.raised. Focus: Rand focus.ring + 3-pt-Halo 18 %. Fehler: Rand critical + Text darunter mit Warn-Icon. Disabled: transparent. |
| `VelaStepper` | 52 hoch, ± als 44er-Knöpfe, Wert mittig tabellarisch; Langdruck beschleunigt |
| `VelaToggleStyle` | 51×31. An: Chalk-Track, Ink-Knopf. Aus: ink.4, Knopf chalk.70. Pressed: Knopf 33 breit. Disabled: 32 % Deckkraft. |
| `VelaSegmented` | 40 hoch, Radius 12, Padding 3, max. 4 Segmente; aktiv bg.overlay + 8-%-Inset-Linie, gleitet 240 ms |
| `VelaTabs` | 44 hoch, Text 15/500; aktiv Chalk + 2-pt-Unterstrich, inaktiv tertiary |
| `VelaTabBar` | 5 Tabs: Heute · Körper · Training · Ernährung · Tag. 50 + Safe Area, ink.0 bei 94 %, Haarlinie oben, kein Blur. Aktiv Chalk, inaktiv tertiary, Punkt (7 pt, Tide) = offen. Erneutes Tippen scrollt nach oben. |
| `VelaHeader` | Large: Untertitel (13, secondary) + title.l; rechts AyriAI-Orbit-Knopf (44, Tide-Tint) und Profil (44, Initialen). Kompakt beim Scrollen: 17/500 mittig + Haarlinie. Detailseiten: Zurück mit Elterntitel, rechts AyriAI + ⓘ. |
| `VelaCard` | Radius 22, Padding 16 (kompakt 14), Ebene 1. Ganze Karte tippbar. Selected: 1,5-pt-Chalk-Rand + Check-Badge. Keine Karten in Karten. |
| `VelaListRow` | 56 (einzeilig) / 68 (zweizeilig), Trennlinie ab Textbeginn eingerückt, Wert rechts secondary, Chevron nur bei Navigation |
| `VelaSheet` | Radius 30 oben, Grabber 36×5, Ebene 3, Scrim 50 % in 240 ms, Detents medium/large. Sheets werden nie gestapelt. |
| `VelaDialog` | 300 breit, Radius 22. Folge konkret benennen, sichere Option unten. Kein „Bist du sicher?“. |
| `VelaToast` | oben unter Safe Area, 48 hoch, Radius 16, Ebene 3, 4 s, nach oben wegwischen; optional eine Aktion. Fehler mit Entscheidung → inline. |
| `VelaStateChip` | 28 hoch, Pill, Tint-Grund + 300er-Text + Strich-Glyphe |
| `VelaBadge` | 24 hoch, Radius 8 („Geplant“, „Bestzeit“, „Schätzung“); Zähler 20 rund Chalk; Punkt 8 Tide |
| `VelaAvatar` | 24 / 32 / 44 / 64, Initialen auf raised. AyriAI = Orbit auf Tide-Tint. |
| `VelaSkeleton` | Struktur der echten Karte in bg.raised, **statisch** (kein Shimmer); nach 2 s Tick-Spinner |
| `VelaSpinner` | Kreis aus 12 Teilstrichen, Bogen von 3 Strichen hell, rotiert linear |
| `VelaOrb` | NEU: gepunkteter KI-Orb für AyriAI-Arbeit und den Ladescreen (Port von „thinking-orbs“ 0.3.2, MIT). 9 Zustände = Tätigkeit: working (Bahnen), searching (Globus mit Scan), solving (Bänder rasten ein), listening (Welle, Diktat), connecting (Sternbild), weaving (Zopf), composing (Band), breathing (Ring, „denkt nach“), shaping (Kreis → Dreieck → Quadrat). Größen 20 (inline) / 32 (kompakt) / 64 (Avatar), eigene Abstimmungen; `scale` vergrößert verlustfrei (Ladescreen 160 = 64 × 2,5). Tönung Tide, Tiefenstaffelung bleibt. Nur während einer laufenden KI-Anfrage, immer mit Statustext (außer Ladescreen/Diktat), max. 1 pro Ansicht; ersetzt dort `VelaSpinner`. Reduce Motion: festes Bild. Referenz: Tafel „05b · KI-Orb“ im Vela-Design-System. |
| `VelaMetal` | NEU (App: `VelaMetalBorder` + Shader `VelaMetal.metal`; eingesetzt als Chromatic-Rahmen der AyriAI-Zeile auf Heute – Pillenform (Radius 32, mind. 64 hoch, max. 2 Zeilen), fließt immer): flüssiges Metall nach metal-fx 2 (MIT) mit dem `liquidMetal`-Shader von Paper Shaders (Apache-2.0). Formen: Ring um Button (1 pt, Ausschnitt-Skala 1,6), Circle (2 pt, 1,3), Text (Metall in den Glyphen, Grundfarbe #E2E2E2) und Abzeichen (25 hoch, Metall-Fläche mit hellem Kern). Presets: Silber = Standard (Meilenstein, Rückblick), Gold = nur Bestleistung, Chromatic = nur AyriAI. `strength` 0,7, **kein Halo, keine Reflexion** (Vela kennt keinen Schein), max. 1 pro Screen, nie auf Navigation oder Daten. Reduce Motion: `paused`. Fallback ohne Metal/WebGL2: normales Vela-Element. Referenz: Tafel „05c · Metall“. |
| `VelaBotAvatar` | NEU: AyriAI als Avatar „Ghost“ (Port von bot-avatars, MIT): weißer, aufgeblasener Körper (#F4F2FA) mit dunklen Perlaugen, 3D-Kopf, der sich umschaut, blinzelt und alle ~8 s mit einer Drehung springt; `working` hüpft, `sleeping` schläft. Zeichenfläche 1,5 × Größe. Einsatz: Leerzustand des AyriAI-Blatts, mittig, 112 pt. Tippen = Hüpfer. Reduce Motion: Ruhepose. |
| `VelaBorderBeam` | NEU (App: `VelaBorderBeam(size:variant:strength:active:cornerRadius:)`): Lichtstrahl am Rand nach border-beam 1.4.1 (MIT), Größe „md“ portiert – Strich mit Farbflecken + weißem Glanzlicht, Innenschein an den Kanten, weicher Glanz; Kegel läuft in 1,96 s um, „colorful“ verschiebt den Farbton in 12 s um ±30°. Varianten colorful/mono/ocean/sunset, Stärke 0–1. Einsatz: Eingabefeld im AyriAI-Blatt (md, colorful, 0,7). 30 fps; Reduce Motion/Stromsparen/Hintergrund: festes Bild. |
| `VelaEmptyState` | Leere Skala (nur ink.4-Striche) + Titel + Erklärung + Secondary-Button. Keine Illustrationen. |
| `VelaErrorState` | Karte: „– –“ + Grund + Tertiary-Aktion. Vollbild: Icon in Kreis + Titel + „Daten sind sicher“ + Secondary. |
| `VelaLiveBar` | NEU: über der Tab Bar, solange ein Training läuft (Typ, Zeit, Puls, Tippen → Live). Ersetzt `StudioIslandView`. |

---

## 4. Datenvisualisierung (Referenz: `reference/Datenvisualisierung.html`)

Jedes Diagramm beantwortet eine Frage. Die Antwort steht als **Readout** (Zahl) darüber, das Diagramm ist der Beweis.

**Regeln**
- **Achsen:** max. 3 horizontale Rasterlinien auf runden Werten (data.grid), nur die Basis sichtbar (data.baseline), keine vertikalen Linien, keine Ticks. Scores immer 0–100, Belastung immer 0–21.
- **Beschriftung:** Y-Werte rechts in micro/tertiary ohne Einheit. 4–7 X-Labels, erstes links-, letztes rechtsbündig. Keine Legende bei einer Serie.
- **Farbe:** eine Serie = Farbe der Metrik. Vergangenes data.neutral, Ausgewähltes und Heute im Akzent. Max. 2 Serien. Der Vergleichszeitraum ist neutral.
- **Normalbereich:** persönliches Band (Mittel ± 1 SD über 60 Tage), Fläche 7 %, gestrichelte Kanten 30 %.
- **Datenlücken:** Linie unterbrochen, Lücke gestrichelt neutral, nie interpolieren. Fehlender Balken = Strich auf der Basis + Label („Ruhe“, „keine Daten“).
- **Interaktion (Scrubbing):** Finger auflegen und ziehen, rastet auf Punkte ein (Haptik selection), senkrechte Linie 1 pt Chalk 35 %, Punkt 5 pt Ring. **Kein schwebender Tooltip.** Der Readout darüber zeigt Datum, Wert, Zustand und Delta. Loslassen → nach 1,5 s zurück auf den aktuellen Wert. Prototyp: `reference/Screen-Erholung.html` (interaktiv auf dem Canvas).
- **Zeitraum:** Segmented Tag/Woche/Monat/Jahr (bei Schlaf: Nacht/…), Standard Woche, je Metrik gemerkt. Morph 360 ms, Y-Achse skaliert mit, Labels Crossfade.

| Zeitraum | Auflösung | Form | X-Labels | Readout |
|---|---|---|---|---|
| Tag | Rohwerte/5 min (Scores: Nacht-HRV) | Linie | 23 Uhr … 07 Uhr | Uhrzeit + Wert |
| Woche | 7 Tageswerte | Balken 32 pt, Radius 6 oben | Mo … So | „Heute“, „Gestern“, „Mi., 14. Okt.“ |
| Monat | 30 Tageswerte | Linie (Scores) / Balken 6 pt (Summen) | 4 Datumsmarken | Datum + Delta zu Ø 30 T |
| Jahr | 12 Monatsmittel | Linie mit Punkten | Nov. · Feb. · Mai · Aug. · Okt. | „Ø Okt. 2026 (bisher)“ |

**Bausteine**
| Baustein | Spezifikation |
|---|---|
| `VelaDial` (Skala) | 270°, Start 135°. Teilstriche: Score 240 → 60, 160 → 44, 40 → 28; Belastung 160 → 43 (0,5er), 40 → 22. Strich 24 % des Abstands, radiale Länge 16/12/7. Gefüllt in Metrikfarbe, leer ink.4. Wert in der Mitte, Öffnung unten bleibt frei. Bereichsziel = dünne Klammer (2 pt, 300er-Ton) außen. Implementierung: `Canvas` oder `Path` mit Dash-Pattern auf einem Arc, `trim` für die Füllung. |
| `VelaMeter` | lineare Teilstriche statt Balken (z. B. 30 Striche, Gap 4). Übererfüllung hängt Striche in tide.300 an. Kein Ring im Ring. |
| `VelaLineChart` | 1,75 pt, Catmull-Rom geglättet, keine Fläche, Punkt nur Heute (3) und Auswahl (5 Ring) |
| `VelaBarChart` | s. Tabelle; Zielbereich als Band in Metrikfarbe 8 % |
| `VelaZoneBar` | Liste: Zonennummer im Quadrat, Name, bpm-Bereich, Balken relativ zur längsten Zone, Minuten; höchste Zone oben. Kompakt: gestapelter Balken 10 pt. Live: nur aktuelle Zone farbig. |
| `VelaSparkline` | 120×32 (bzw. 56×16 in Listen), neutral (chalk.55), nur Endpunkt trägt Bedeutung |
| `VelaTrend` | Pfeil = Richtung, Farbe = Bewertung für genau diese Metrik; im Normalbereich neutral („± 0 · normal“). Bezug immer nennen („zu Ø 7 Tage“). |
| `VelaCalendarHeatmap` | 7 Spalten, Zellen 36, Radius 8; 4 Stufen Tide (900/800/600/400) + leer (Ruhe, kein Fehler); verpasst geplant = Ember-Rand; heute = Chalk-Ring |
| `VelaScaleStrip` | Linearer Teilstrich-Maßstab mit Markern (AyriAge vs. Kalenderalter, Bestzeit alt vs. neu, Prognose vs. Ziel); Strecke dazwischen in tide.600 |

**Barrierefreiheit:** Jedes Diagramm hat ein zusammenfassendes `accessibilityLabel` („HRV 30 Tage, 58–72 ms, steigend“) und einen `AXChartDescriptor` (Audio Graphs). Datenpunkte sind per VoiceOver einzeln erreichbar. Readouts skalieren mit Dynamic Type, die Chartfläche schrumpft zugunsten der Zahl.

---

## 5. Patterns (Referenz: `reference/Patterns.html`)

- **Metrik-Karte:** Label → Wert (display.s) → Kontext (caption). Optional Skala 40 oder Sparkline. Zustände: normal, auffällig (Ember-Punkt + Text), keine Daten („– –“ + Grund).
- **Jetzt-Slot (Heute):** genau eine Karte nach Priorität (`redesign-map.md` §2). Ersetzt NextUpStrip und alle Kontextkarten auf Heute.
- **Detailseite:** Header (Zurück, AyriAI, ⓘ) → title.l → Segmented → Readout → Diagramm → Abschnitte (Listen in Karten). Gilt für Schlaf, Erholung, Belastung, Stress, AyriAge, Vitalwerte, Gewicht, Schritte.
- **Live-Workout:** reines Schwarz, keine Tab Bar. Hierarchie fix: Phase (A) → Hauptwert display.live (B) → Begleitwert display.m (C) → Zone (D) → Gesamt (E) → Steuerung unten (Pause 80 mittig, Beenden nur Halten 800 ms, Sperren). Hauptwert je Phase: Intervall → Pace, Trab → Restzeit, Kraft → Wdh./Pause, Dauerlauf → Puls.
- **Satzpause:** Skala 240 leert sich im Sekundentakt, Restzeit in der Mitte, darunter „Als Nächstes“ + „+30 s“ + „Satz starten“. 10 s vor Ende Haptik light.
- **Ziel-Setup:** 3 Schritte + Vorschau, ein Entscheid pro Schritt, Fortschritt als Striche oben, AyriAI schlägt vor, Mensch entscheidet.
- **Meilenstein:** nur echte Leistungen (Bestzeit, Rekord, Ziel erreicht), max. 1/Tag. Choreografie: 0 ms Inhalt dimmt auf 40 % → 120 ms Zahl blendet ein und steigt 8 pt → 280–760 ms Skala-Striche leuchten nacheinander → 760 ms Haptik success → 900 ms fertig. Kein Konfetti, keine Abzeichen, kein Sound.
- **AyriAI:** global über Orbit-Knopf. Sheet groß mit Thema-Chip, Antwort ohne Blase (Fließtext), Quellen-Zeile mit Mini-Sparkline, Vorschlags-Chips, Eingabe mit Diktat. Laden: Tick-Spinner + „AyriAI denkt nach“, Text streamt mit Tide-Cursor ein.

---

## 6. Screens (Ziel-Designs)

| Screen | Referenz | Bemerkung |
|---|---|---|
| Heute | `Screen-Heute` | Fokus Skala → AyriAI-Zeile → Belastung/Schlaf → Jetzt-Slot → Tagesziele |
| Körper | `Screen-Koerper` | neuer Tab |
| Training | `Screen-Training` | |
| Ernährung | `Screen-Ernaehrung` | Fokus „noch übrig“, Erfassen-Leiste, Mahlzeiten |
| Tag | `Screen-Tag` | neuer Tab (vorher Planer-Sheet) |
| AyriAI | `Screen-AyriAI` | Sheet |
| Erholung | `Screen-Erholung` | interaktiv: Zeitraum + Scrubbing |
| Schlaf | `Screen-Schlaf` | |
| Belastung | `Screen-Belastung` | 0–21, Zielklammer, Trainingslast |
| AyriAge | `Screen-AyriAge` | |
| Wochenrückblick | `Screen-Wochenrueckblick` | |
| Morgen-Tour | `Screen-Morgen-Tour` | Ablauf |
| Cardio-Live | `Screen-Workout-Live` | |
| Kraft-Live | `Screen-Kraft-Live` | |
| Workout-Abschluss | `Screen-Abschluss` | inkl. Meilenstein |
| Zielplan | `Screen-Zielplan` | |
| Stress | `Screen-Stress` | Halbstunden-Abschnitte ab 06:00 in eigener Ember-Stufung (ruhig ink.4 → leicht ember.800 → mittel ember.600 → hoch ember.400), Training gestrichelt und nicht gewertet |
| Check-in | `Screen-Checkin` | Ablauf, eine Frage pro Screen, Auswahlkarten mit 5-Strich-Glyphe, „Weiter“ (kein Auto-Weiter) |
| Essen erfassen | `Screen-Erfassen` | Sheet: Suche (fokussiert), Barcode/Foto/Beschreiben/Schnell, Zuletzt + Markenprodukte, Ziel-Mahlzeit wählbar |
| Journal | `Screen-Journal` | Serie, Stimmung 14 Tage (neutral, heute Chalk), „Was deine Stimmung hebt“, Einträge |
| Einstellungen | `Screen-Einstellungen` | Sheet aus dem Profil-Knopf, gruppierte Listen; vollständige Gruppen laut inventory.md §5.1 |
| Gewicht | `Screen-Gewicht` | ersetzt GoalDetailView (Gewicht). Readout = Trendgewicht (geglättet), Waagewert daneben. Messungen als neutrale Punkte, Trend als Chalk-Linie, Ziel als gestrichelte Tide-Linie, Prognose gestrichelt bis zum Zieldatum. Ziel-Meter Start → Ziel, Tempo vs. Plan, Link zum Ernährungsziel. Zeiträume Woche/Monat/Quartal/Jahr (kein Tag). |
| Schritte | `Screen-Schritte` | ersetzt GoalDetailView (Schritte). Erreicht aus Heute → Tagesziele. Wochenbalken: Ziel erreicht = Tide, sonst neutral, heute Chalk; Ziel als gestrichelte Linie. Wochenende als „Richtwert“. Kennzahlen Ø, Ziel erreicht x/7, Distanz; Stundenverteilung heute. |

Screens ohne eigenes Design (Vitalwert-Detail, Routinen, Tag planen/abschließen, Abend-Intro, Onboarding, Wochenplanung, Workout-Liste/-Detail, Übung, Entwicklung, Vorlagen-Editor, Fasten, Ernährungs-Ziele/-Trends) werden aus Komponenten und Patterns abgeleitet. **Vor dem Bauen erst ein Layout als Text/ASCII vorschlagen.**

Beispieldaten in den Designs sind Platzhalter. Angezeigt werden immer die echten Werte der Calculators.

Zusätzlich liegen in `reference/` die animierten Boards `Komponente-KI-Orb`, `Komponente-Metall` und `Uebergaenge` (Vorschläge). Sie sind interaktiv und deshalb nicht als PNG enthalten. Bevor eins davon umgesetzt wird, bei mir nachfragen, ob es gilt.

---

## 7. Do & Don’t (Kurzfassung)

**Do:** semantische Tokens · ein Fokus pro Screen · Zustand dreifach codiert · Readout statt Tooltip · leere und Fehler-Zustände als vollwertige Designs · 44-pt-Targets · Dynamic Type · VoiceOver-Labels für jede Skala und jedes Diagramm.

**Don’t:** Verläufe, Glas, Blur, Glow · hochzählende Zahlen · Akzentfarbe als Button-Fläche · Rot/Grün für gut/schlecht · Karten in Karten · zwei Primary-Buttons · Emoji · Versalien-Überschriften · mehr als 2 Serien pro Chart · Kuchen-, 3D- und Dual-Achsen-Diagramme.
