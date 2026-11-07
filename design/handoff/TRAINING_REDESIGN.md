# Übergabe: Redesign Trainingsbereich (Vela Health)

Stand: 7. November 2026 · Branch `redesign/vela` · App: SwiftUI, iOS 17+, nur Dark Mode, deutsche Oberfläche

Dieses Dokument enthält alles, was für ein komplettes Redesign des Trainingsbereichs nötig ist:
- Auftrag und Rahmen
- verbindliche Design-Regeln
- jede bestehende Funktion mit Zuständen und Texten
- verfügbare Daten
- bekannte Schwächen
- Lieferumfang

**Wichtig:** Die Funktion bleibt gleich. Das Redesign betrifft Oberfläche, Struktur und Abläufe, nicht die Berechnungen.

---

## 0. Auftrag

Den Trainingsbereich komplett neu gestalten. Dazu gehören:
1. der Tab „Training“
2. „Training starten“ mit der Auswahl der Trainingsart
3. die Cardio-Einrichtung vor dem Start und der Countdown
4. Cardio-Live und Kraft-Live
5. der Abschluss nach dem Training
6. Ziele: anlegen, Plan wird erstellt, Plan übernehmen, Zieldetail, nach der Ziel-Einheit, Event-Tag, Ergebnis
7. der Verlauf: alle Workouts, Workout-Detail, Übungsdetail, Trainingsentwicklung, Vorlagen
8. erkannte Trainings und das Nachtragen

**Lieferung (Vorschlag):**
- je Screen ein Ziel-Design mit allen Zuständen (leer, laden, Fehler, Sonderfälle aus diesem Dokument)
- eine kurze Begründung der Struktur
- eine Liste, welche bestehende Funktion wo landet (wie `design/vela/redesign-map.md` §5)

**Grenzen:**
- Keine Funktion darf ersatzlos wegfallen, ohne dass das ausdrücklich als Vorschlag markiert ist.
- Neue Funktionen nur als markierte Vorschläge.
- Es gibt keine Beispieldaten-Pflicht. Angezeigt werden später immer die echten Werte.

---

## 1. Verbindlicher Rahmen: Vela Design System

Die vollständige Spezifikation steht in `design/vela/DESIGN.md`. Die Tokens stehen in `design/vela/tokens.json` und `design/vela/VelaTokens.swift`. Die bisherigen Ziel-Screens liegen in `design/vela/png/` (Quellcode in `design/vela/reference/*.html`):

| Screen | PNG |
|---|---|
| Training | `Screen-Training.png` |
| Cardio-Live | `Screen-Workout-Live.png` |
| Kraft-Live | `Screen-Kraft-Live.png` |
| Abschluss | `Screen-Abschluss.png` |
| Zielplan | `Screen-Zielplan.png` |
| Belastung | `Screen-Belastung.png` |

Komponenten, Datenvisualisierung und Patterns: `Komponenten-Basis.png`, `Komponenten-Inhalt.png`, `Datenvisualisierung.png`, `Patterns.png`.

**Kernregeln (Kurzfassung):**
- **Haltung:** ein Fokus pro Screen. Zahlen führen (leicht, 200–300, tabellarische Ziffern). Ruhe statt Effekte.
- **Farbe ist Information.** Die Oberfläche ist monochrom (Ink/Chalk).
  - **Ember** = Belastung, Herzfrequenz, Stress.
  - **Tide** = Erholung, Schlaf, HRV.
  - Interaktion ist neutral (Chalk). Primäraktion = Chalk-Fläche mit Ink-Text.
  - Critical (#F06A5E) nur für Systemfehler und destruktive Aktionen.
- **Belastung 0–21** ist kein Gut-Schlecht-Wert. Sie steht immer in Ember, wird nur relativ zum Tagesziel bewertet und mit einer Nachkommastelle gezeigt.
- **Scores 0–100** werden dreifach codiert (Farbe + 1/2/3-Strich-Glyphe + Wort): niedrig 0–33, mittel 34–66, hoch 67–100.
- **Reines Schwarz nur im Live-Workout** (OLED).
- **Schrift:** Geist mit Dynamic Type. Keine Versalien-Überschriften, höchstens ein `display.xl` pro Screen. Die Einheit hat etwa 30 % der Zahlgröße, Kontext steht unter der Zahl.
- **Raster:** 4-pt-Basis, Seitenrand 20, Gutter 12, Touch-Target mindestens 44 pt.
- **Radien:** xs 4 · sm 8 · md 12 · lg 14 · xl 22 · 2xl 30 · full, immer `.continuous`.
- **Ebenen:** base → surface (Karte) → raised (Inputs, Pressed) → overlay (Sheets). Haarlinie statt Schatten. Keine Karten in Karten.
- **Verboten:** Verläufe, Glas, Blur, Glow, hochzählende Zahlen, Emoji, Rot/Grün für gut/schlecht, zwei Primary-Buttons, Kuchen- oder Dual-Achsen-Diagramme, mehr als 2 Serien pro Chart.
- **Bewegung:** kurz und gedämpft (`VelaMotion`).
  - Tab-Wechsel = Kaskade.
  - Karte öffnet Seite wie der App-Start (Karte wächst zur Seite).
  - Ausnahmen vom Pulsier-Verbot: Live-Puls-Punkt im echten Takt und der KI-Orb, solange die KI arbeitet.
- **Haptik:**
  - Satz fertig = rigid
  - Intervall- oder Phasenwechsel = 2 × medium, auch bei gesperrtem Gerät
  - Halten zum Beenden = steigend 800 ms → rigid
  - Meilenstein = success
  - höchstens eine Haptik pro 300 ms
- **Tonalität:** Du-Form, sachlich-warm, keine Ausrufezeichen, keine Fitness-Floskeln.
- **Bausteine, die es schon gibt** (`Views/Components/Vela/`):
  - `VelaDial` (270°-Skala aus Teilstrichen, ersetzt alle Ringe)
  - Buttons, Chips, Segmented, Stepper
  - Karte, Liste, Sheet, Toast
  - Meter, Sparkline, Zonenbalken, Heatmap, Linien- und Balkendiagramm mit Scrubbing und Readout
  - Tab Bar, `VelaLiveBar`, `VelaOrb` (KI-Orb), `VelaMetalBorder`, `VelaBorderBeam`
- **Shell:** Tabs Heute · Körper · Training · Ernährung · Tag. Jeder Tab hat einen Header mit AyriAI- und Profil-Knopf. Läuft ein Training, liegt eine Live-Leiste über der Tab Bar.

---

## 2. Architektur, soweit sie das Design betrifft

- **Tab „Training“** (`Views/Training/TrainingTabView.swift`): Unterseiten öffnen dort lokal als Vollbild oder Sheet (Workouts, Entwicklung, Zielplan, Workout-Detail).
- **Trainingsfenster** (`TrainingWindow.swift`): Das eigentliche Training läuft in einem eigenen Fenster über der App und lässt sich von überall öffnen. Darin wechseln die Screens:

  `picker → setup(type) → countdown → live → goalReview → summary`, außerdem `log` (Nachtragen).

  Das Fenster lässt sich minimieren. Das Training läuft weiter, die Live-Leiste führt zurück.
- **Es läuft immer höchstens ein Training.** Jeder Start öffnet sonst das laufende.
- **Der Zustand ist gesichert.** Nach einem App-Neustart läuft das Training weiter, mit dem Hinweis „Training wiederhergestellt“.
- **Datenquellen:**
  - eigene Workouts lokal
  - importierte Workouts aus Apple Health
  - Puls von einem Bluetooth-Brustgurt oder einer Uhr, sonst aus Apple Health
  - GPS, Schrittzähler und Barometer
- **KI (AyriAI):** Zielplan, Einordnung im Abschluss und Nachtragen per Text. Für alles gibt es einen regelbasierten Ersatz, wenn keine KI erreichbar ist.

**Einstiege von außen (bleiben erhalten):**
- **Heute, Jetzt-Slot** (eine Karte nach Priorität):
  - „Training erkannt“ mit Übernehmen/Verwerfen
  - „Läuft gerade“ mit Fortsetzen
  - „Heute geplant“ mit Start
- **Heute, Tagesziel** „Training diese Woche x/y“ → Tab Training.
- **Mitteilungen:**
  - Trainings-Erinnerung mit Vorlage
  - erkanntes Training
  - Ziel öffnen / Anpassung nötig
  - Event-Tag
  - Studio angekommen
- **AyriAI-Chat:** kann ein Ziel anlegen (Satz → Vorbelegung) und einen Nachtrag-Entwurf öffnen.
- **Tab-Symbol:** zeigt einen Punkt, solange ein erkanntes Training offen ist.
- **Live-Leiste** (minimiert): Typ, Zeit, Puls, Pausiert. Tippen → Live. Wischen → ausblenden. Stattdessen kann die Studio-Leiste „Im Studio angekommen“ erscheinen, mit Start/Andere.

---

## 3. Tab „Training“: heutiger Inhalt (von oben nach unten)

**1. Kopf**
- „Training“, darunter „Woche 45 · 2 von 4 Einheiten“.
- Bei pausiertem Ziel: „… · Ziel pausiert“. Das Wochenziel wird bei Krankheit oder Urlaub anteilig gekürzt.
- Knopf „Neues Ziel“.

**2. Ziel-Zeilen**
- **Ohne Ziel:** gestrichelte Zeile „Ziel setzen – Lauf-Event oder Kraft-Ziel – AyriAI plant bis dahin“.
- **Mit Ziel** (höchstens ein Lauf-Ziel plus ein Kraft- oder eigenes Ziel), je eine Karte mit:
  - Event · Datum, Titel („10 km unter 55:00“), Countdown in Tagen („Heute“)
  - Phasenleiste: Aufbau · Entwicklung · Spezifisch · Tapering, Breite nach Wochen, aktuelle Phase teilweise gefüllt
  - „Woche 3 · Entwicklung“, Prognose-Label und Wert
  - Tippen → Zieldetail
- **Nach „Plan übernehmen“** gibt es eine Ankunfts-Animation. Danach kommt eventuell die Frage „Ziel-Läufe zählen zum Wochenziel“ mit den Optionen „Wochenziel auf N anheben“ / „Kraft auf n× reduzieren“ / „Später“.

**3. Heute-Karte** (der erste zutreffende Zustand gilt)
1. **Training läuft:**
   - Puls-Punkt, „Läuft gerade“ bzw. „Pausiert“, Titel
   - „Fortsetzen · 23:41“
2. **Krank-Pause:**
   - „Erholung geht vor – Heute kein Training geplant – gute Besserung.“
   - „Trotzdem trainieren“
3. **Geplant laut Wochenplan:**
   - **Ziel-Einheit:**
     - „Heute laut Plan · Woche 3“, Titel, „18:00 · ca. 50 min · {Detail} · Schlüssel-Einheit“, ⓘ-Begriffserklärung
     - Primärknopf je Art: „Intervalle starten“ / „Tempolauf starten“ / „Testlauf starten“ / „Ziel-Lauf starten“ / „Starten“
     - Bei Erholung unter 50 % kommt „Tauschen“ dazu: heute locker, die Schlüssel-Einheit morgen.
     - Sonst „Anderes“.
     - Optional die Zeile „Danach · {Vorlage}“.
   - **Vorlagen-Einheit:** „Heute laut Plan“, Name, Startzeit, Übungen, Dauer, „Starten“ / „Anderes“.
4. **Freier Tag:**
   - Mit Vorlagen: die zuletzt genutzte Vorlage mit „Starten“ / „Anderes“.
   - Ohne Vorlagen: „Bereit für heute? – Kraft aus einer Vorlage oder Cardio mit Live-Puls.“ mit „Training starten“.

Bei bekannter Erholung steht in jeder Heute-Karte ein Satz:
- ab 67: „Erholung hoch (X %), die Intensität passt.“
- ab 34: „Erholung mittel … hör auf deinen Körper.“
- darunter: „Erholung niedrig … heute lieber locker.“

**4. Erkannt** (nur wenn offen)
- „Training erkannt · gestern“ mit „18:02 · 45 min · Fitnessstudio · +1 weitere“, Badge „Neu“.
- Tippen → Sheet „Training übernehmen“ (§10).

**5. Diese Woche**
- 7 Tage Mo–So mit den Zuständen: erledigt ✓, verpasst ×, geplant, heute, Ziel-Einheit (Punkt), frei.
- Zeile darunter, z. B. „Mo Kraft ✓ · Di Push verpasst · heute Intervalle · Sa Lange Runde“.
- „Planen“ → Wochenplanung (eigener Ablauf, nicht Teil dieses Redesigns, aber verlinkt).

**6. Vorlagen**
- Horizontale Kacheln mit Name und „N Übungen“ bzw. Typ. Tippen startet.
- „Bearbeiten“ zum Löschen. Die Rückfrage lautet „Bisherige Workouts bleiben erhalten.“
- Kachel „Neue Vorlage“.

**7. Zuletzt**
- Die 3 letzten Workouts: Icon, Titel, „Mo, 18:02 · 5,2 km · Ø 151 bpm“, Dauer.
- Links „Alle“ und „Entwicklung“.
- Leer: „Noch keine Workouts – Starte oben dein erstes Training.“

---

## 4. „Training starten“ (Auswahl, `TrainingFlowView`)

1. **Kopf:** Datum und Uhrzeit, „Training starten“, Schließen.
2. **Status-Pillen:**
   - Puls: „Puls verbunden · 74“ / „verbindet …“ / „getrennt – verbinde neu …“ / „nicht verbunden“. Tippen → Sheet „Puls verbinden“.
   - GPS: „GPS bereit“ / „schwach“ / „sucht …“ / „Standort aus“.
   - Puls und GPS wärmen schon beim Öffnen vor.
3. **Plan-Karte** (wenn heute geplant):
   - „Laut Wochenplan · heute“ mit AyriAI-Tag, Vorlage, Übungen und Dauer
   - ein Regel-Satz („Erholung 72 % – grünes Licht für schwere Sätze. Beim Bankdrücken lagst du zuletzt bei 80 kg × 8.“)
   - Knopf „Push starten“
4. **Krafttraining:**
   - Raster der Vorlagen (Name, Übungen, zuletzt genutzt) plus „Frei – Übungen unterwegs hinzufügen“.
   - „Vorlagen bearbeiten“ öffnet eine Liste mit Löschen und Neu.
5. **Cardio:** 7 Kacheln: Laufen, Radfahren, Gehen, Schwimmen, HIIT, Mobility, Sonstiges, mit Untertiteln wie „Draußen · Laufband“.
6. **Wiederholen:** die letzte Cardio-Einheit mit denselben Einstellungen, z. B. „Laufen draußen · 5 km – Mo · 5,0 km · Ø 5:40 /km“. Startet direkt in den Countdown.
7. **Nachtragen** → §10.

**Workout-Typen:** Kraft, Laufen, Rad, Schwimmen, HIIT, Mobility (Yoga), Gehen, Sonstiges. Gruppen: Kraft / Cardio / Mobility. Heute haben alle dieselbe Farbe (Ember).

---

## 5. Cardio: Einrichtung, Countdown, Live

### 5.1 Einrichtung (`CardioSetupView`)

- **Kopf:** Zurück, Typ, Puls-Pille.
- **Ziel-Banner** (bei Ziel-Einheit): „Ziel-Einheit · 5 × 1.000 m“, Vorgabe-Pace, Zone, „danach 4 × 20 s Steigerungen (je 60 s locker)“, „Pace-Plan mit Ansage je km“, ⓘ.
- **Modus:** Draußen / Laufband (Laufen, Gehen) oder Draußen / Indoor (Rad).
- **Karte** (draußen): Positionspunkt, GPS-Genauigkeit „±4 m“.
- **Je nach Typ:** Name (Sonstiges), Becken 25/50 m (Schwimmen).
- **Ziel** (Arten je Typ):

  | Art | Einstellung |
  |---|---|
  | Offen | keine |
  | Distanz | ±0,5 km bzw. 5 km beim Rad, „bei Ø 5:44 /km ca. 29 Min.“ |
  | Zeit | ±5 min |
  | Pace | ±5 s, Haptik bei deutlich langsamer |
  | Zone | 1–5 mit bpm-Bereich |
  | Intervalle | Arbeit s, Pause s, Runden, „insgesamt 7:40“ |
  | Bahnen | Anzahl |

- **Optionen:**
  - Ansagen: aus / jeder km / alle 5 Min.
  - Zonen-Hinweis: Haptik beim Verlassen
  - Auto-Pause: nur draußen
- **Unten:** großer Start-Knopf und Statuszeile „Puls 74 · GPS bereit“.
- Die Einstellungen werden je Typ gemerkt.

### 5.2 Countdown

- 3 · 2 · 1 mit leerlaufendem Ring und je einer leichten Haptik. „Tippen zum Überspringen“.
- Bei „Los“ startet die Aufzeichnung.
- Übergang: Kreis in Typfarbe füllt den Bildschirm. Entfällt bei Reduce Motion.

### 5.3 Cardio-Live (`CardioLiveView`, OLED-Schwarz)

- **Kopf:**
  - Minimieren, „Laufen · draußen“
  - Statuspunkt: Tide = alles gut, Ember = Problem; Text „GPS · ±4 m · Puls verbunden“ / „Puls getrennt“ / „ohne Puls“
  - Seitenanzeige, Sperr-Knopf
- **Hinweiszeile:** „Puls getrennt – verbinde neu …“, „Training wiederhergestellt“.
- **Seite 1 · Übersicht:** Der Hauptwert ist riesig (112 pt) und richtet sich nach dem Ziel:

  | Ziel | Hauptwert |
  |---|---|
  | Distanz | km mit Fortschritt zum Ziel |
  | Zeit | aktive Zeit mit Fortschritt |
  | Zone | bpm mit „✓ Im Zielbereich“ / „↑ Etwas schneller“ / „↓ Etwas ruhiger“ |
  | Intervalle | „▲ Runde 3 von 8 · Belastung“ / „▼ · Pause“ (Ziel: „Schnell“ / „Trab“), Rundensegmente, Restzeit der Phase, Pace-Check „✓ Runde 3 · 5:12 /km · passt“ / „! zu langsam“ |
  | Steigerungen | „Gleich: Steigerung 1/4“ → „▲ Steigerung 2/4“ → „▼ Locker · dann 3/4“ → „geschafft“, mit Coaching-Satz |
  | Bahnen | große Tippfläche „+1“ |

  Darunter:
  - **Puls:** schlagendes Herz, bpm, „Zone 3 · Aerob“, Zonenbalken, „Ø 142 · max 168“, Linie der letzten 5 Minuten.
  - **Kacheln je Typ:**
    - Laufen: Gesamtzeit, Pace aktuell, Ø Pace, kcal, Höhe, Kadenz
    - Rad: km/h, Ø km/h, Höhe
    - Gehen: Pace, Schritte
    - Schwimmen: Pace /100 m
    - HIIT: Spitze je Runde, Ø Puls, kcal
  - **Letzter Split:** „Km 3 · 5:41 · Ø 151 bpm · noch 2,00 km“.
- **Seite 2 · Puls & Zonen:** bpm groß, Zone, Zeit je Zone (Z1–Z5), Pulsverlauf.
- **Seite 3 · Karte:**
  - Route nach Pulszone eingefärbt.
  - Leer: „Die Route erscheint, sobald du dich bewegst.“
  - Laufband: Schätzung aus dem Schrittzähler. Indoor: „Drinnen gibt es keine Route.“
  - Splits mit „Schnellster“-Badge. Vor dem ersten Kilometer: „Splits erscheinen nach dem ersten Kilometer.“
- **Steuerung unten:**
  - links „Runde“ (Schwimmen: „Bahn +“)
  - Mitte Pause/Weiter
  - rechts „Halten“ zum Beenden (0,8 s, Ring füllt sich, steigende Haptik)
- **Überlagerungen:**
  - **Pausiert / Auto-Pause:** aktive Zeit, „Fortsetzen“, „Halten zum Beenden“.
  - **Split-Toast** oben für 4 s.
  - **Sperre:** blockiert alles, 1 s halten zum Entsperren.
- **Ereignisse im Hintergrund:**
  - **Split:** Toast und Haptik. Ansage „Kilometer 3. Pace 5 Minuten 44. Puls 151.“, mit Pace-Plan-Vergleich.
  - **Alle 5 Min.:** Ansage.
  - **Auto-Pause:** unter 1 km/h für 5 s, weiter ab 3 km/h.
  - **Zonen-Hinweis:** mehr als 20 s außerhalb → Haptik.
  - **Intervall-Wechsel:** „Los.“ / „Pause.“ mit 2 × medium.
  - **Ziel erreicht:** „Ziel erreicht.“
  - **Puls verloren:** Banner und Haptik.
  - **Vergessenes Training:** 15 Minuten ohne Bewegung → Mitteilung „Training noch aktiv?“ mit „Beenden um HH:MM“.
  - Der Bildschirm bleibt an. Die deutsche Stimme senkt andere Audio-Wiedergabe ab.

---

## 6. Kraft-Live (`StrengthLiveView`)

- **Ablauf:** keine Einrichtung, kein Countdown, startet sofort. Es gibt kein Pausieren, keine Sperre und kein Halten.
- **Kopf:** Minimieren, Titel, „23:41 · 5 von 15 Sätzen“, Puls-Punkt im echten Takt.
- **Übungs-Segmente:** erledigt Chalk, aktuell anteilig Ember.
- **Aktuelle Übung:**
  - „Übung 2 von 5 · Satz 2 von 3“, Name, ⋯-Menü
  - „Letztes Mal 3 × 8 · 80 kg“ bzw. „Noch keine Referenz“
  - **Satz-Tabelle** (Satz · kg · Wdh.):
    - erledigt ✓, Tippen macht rückgängig
    - der aktuelle Satz hat Stepper: kg ±2,5, Wdh. ±1, Halten wiederholt, Tippen öffnet die Eingabe; bei Körpergewicht „Zusatz kg“
    - kommende Sätze zeigen grau die Referenzwerte
    - „+ Satz“
  - Leer: „Los geht's – Füge deine erste Übung hinzu.“ Alles erledigt: „Geschafft – Alle Sätze erledigt.“
- **Puls:**
  - bpm, Zone, „Spitze letzter Satz 156“, Linie mit Sätzen als Felder
  - „Puls fällt in Pausen im Schnitt um 24 bpm · Volumen 4.250 kg · 312 kcal“
  - Ohne Puls: „Kein Puls verbunden – tippen zum Verbinden“
- **Übungsliste:**
  - erledigt: „3 Sätze · 80 kg · 24 Wdh. · Bestwert“, aufklappbar
  - offen: „geplant 3 × 8 · 80 kg“
  - Menü: Jetzt machen / Nach oben / Nach unten / Entfernen
  - „+ Übung“ → Picker mit Suche und Freitext, gruppiert nach Vorlage. Einen Übungskatalog gibt es nicht.
- **Dock unten:**
  - **normal:** „✓ Satz fertig · Pause 1:30“, dazu „+ Satz“, „+ Übung“, Stopp
  - **Pausenleiste:** „Pause 1:12“, „Puls 156 → 121 · ✓ erholt“, Fortschrittsbalken, „+30 s“, „Überspringen“
  - **Pause vorbei:** grüner Balken „Pause vorbei – nächster Satz“
  - **Neuer Bestwert:** Der kg-Wert leuchtet kurz in Tide.
- **Bei Ziel-Einheit:** Sätze vorbelegt (Topsatz und Back-off, Testtag 50/70/85/95 % + Versuch).
- **Live Activity und Dynamic Island:**
  - Name, Zeit, Pause-Countdown oder bpm
  - Detail z. B. „Latzug · Satz 2 von 3“, „Runde 3/8 · Arbeit“, „Steigerung 2/4 · zügig“

---

## 7. Abschluss (`WorkoutSummaryView`) und nach der Ziel-Einheit

**Nach der Ziel-Einheit (`GoalReviewView`, kommt vor dem Abschluss):**
- Kopf: „Für dein Ziel – Schlüssel-Einheit geschafft.“, Untertitel „4 × 1.000 m · Ø 5:12 /km · Ziel war 5:15“.
- Prognose alt → neu mit Differenz („−18 s · Ziel 55:00 rückt näher“).
- Plan-Fortschritt Woche x von n mit den Einheiten der Woche.
- AyriAI-Satz: Intervall-Analyse, nächste Einheit, Phasenwechsel.
- „Weiter zur Zusammenfassung“.

**Abschluss, von oben nach unten:**
1. **Hero:**
   - „Abgeschlossen · 18:02–18:47“, eventuell „Neuer Bestwert · …“ / „Ziel erreicht“
   - Hauptwert: km, sonst Volumen kg, sonst Zeit
   - Satz: „Starker Lauf.“ / „Lockere Einheit.“ …
   - Badges: „Schnellste 5 km seit Juli“, „Längster Lauf bisher“, „Bestwert: Latzug 65 kg“
2. **Kennzahlen-Raster** (je nach Daten): Dauer, Volumen, Sätze, Wdh., Distanz, Ø Pace/Tempo, Pace /100 m, Bahnen, Ø/Max Puls, kcal, Höhe, Kadenz, Schritte, „Erholung −23 bpm/min“ (gemessen 65 s nach dem Ende).
3. **Route** nach Pulszone eingefärbt.
4. **Zeit in Zonen** (ab 60 s Puls).
5. **Splits** mit Pace, Puls und Höhe.
6. **HIIT:** Puls je Runde.
7. **Kraft:** „Puls & Sätze“ und die Übungen als „80 × 8 · 80 × 8“ mit Bestwert-Badge.
8. **Ernährungshinweis** ab 400 kcal: „Heute 650 kcal verbrannt – Protein-Ziel im Blick: noch 40 g offen.“
9. **Korrekturen:** Laufband-Distanz, Rad km/Watt, Schwimmbahnen.
10. **AyriAI-Einordnung:** Skeleton beim Laden, sonst Regeltext.
11. **RPE 1–10** („Sehr leicht“ … „Maximal“), Notiz.
12. **„Zählt zum Wochenziel“:** „Danach 3 von 4 Einheiten“ / „Pause · zählt nicht gegen ein Ziel“.
13. **„Training verwerfen“** mit Rückfrage, Docked-Knopf „Training sichern“.

Unter 60 s fragt die App „Verwerfen?“ mit der Option „Trotzdem sichern“.

---

## 8. Ziele (`Views/Training/Goal/*`)

**Arten:**
- **Lauf-Event:** Distanz + Zielzeit
- **Kraft-Ziel:** Übung + Gewicht × Wdh.
- **Eigenes:** z. B. 10 Klimmzüge

Gleichzeitig aktiv sein können höchstens ein Lauf-Ziel und ein Kraft- oder eigenes Ziel.

### 8.1 Anlegen (`GoalFormView`)

- **Kopf:** „Neues Ziel – Ein Ziel mit Datum – AyriAI plant jede Woche darauf hin.“
- **Art:** 3 Kacheln.
- **Lauf:**
  - Distanz-Chips 5 km / 10 km / Halb / Marathon / Eigene (1–100 km)
  - Stepper „Zielzeit unter“ in 30-s-Schritten mit „Pace m:ss /km“; Vorschlag etwa 5 % schneller als die Schätzung
  - Lauftage Mo–So, mindestens 2, Standard Di/Do/So, mit „Kraft bleibt Mo · Mi“
- **Kraft:**
  - Übungs-Chips: meist trainiert, Vorlagen, Standards, „Andere …“
  - kg ±2,5, Wdh. 1–12 mit „entspricht ca. X kg 1RM“
- **Eigenes:** Titel, Ziel 1–999, „Heute schaffe ich“.
- **Datum & Name** (Sheet):
  - Kalender 14–365 Tage, Standard ein Sonntag in etwa 9 Wochen
  - Name optional („Stadtlauf“)
  - „In Kalender eintragen“
- **AyriAI-Einschätzung** (regelbasiert):
  - Pille „Gut machbar“ / „Ambitioniert · machbar“ / „Sehr ambitioniert“
  - ohne Daten: „Testlauf zuerst“ / „Schätzung folgt“ / „Startwert fehlt“
  - Kacheln „Heute möglich · Ziel · Nötig“ und ein Satz
  - bei „sehr ambitioniert“: Knöpfe „Später: So, 13. Dez“ / „Zielzeit 57:00“
- **Unten:**
  - eventuell „Ersetzt dein Ziel „…“ – es wandert ins Archiv.“
  - „Plan erstellen“, deaktiviert bis gültig

### 8.2 Plan wird erstellt (`GoalPlanLoadingView`)

- „AyriAI plant · Dein Weg zum Stadtlauf“.
- Animierter Weg von „Heute 57:00“ (bzw. „Test in W1“) zur Flagge „So, 6. Dez · 55:00“, mit Wochenpunkten in Phasenfarben und Testwochen als Ring.
- **4 Status-Zeilen** (Spinner → Haken), z. B. beim Lauf:
  1. „Form aus deinen letzten Läufen“
  2. „9 Wochen in 4 Phasen“
  3. „Schlüssel-Einheiten gesetzt“
  4. „Kraft-Tage berücksichtigt“
- Mindestens 2,8 s, nach 6 s „Abbrechen“.
- Es gibt keinen Fehlerzustand: Ohne KI kommt ein Regelplan mit dem Hinweis „Nach festen Regeln erstellt – AyriAI war gerade nicht erreichbar.“

### 8.3 Plan / Zieldetail (`GoalPlanView`, ein Screen für zwei Modi)

- **Titel:** „Dein Plan · Stadtlauf · So., 22. November“, Zieltitel, Untertitel („9 Wochen · 3 Läufe pro Woche · Kraft läuft weiter“).
- **Kennzahlen:** Noch N Tage · Ziel · Prognose (bzw. 1RM / Heute) mit Maßstab Ziel ↔ jetzt.
- **Kraft im Detail:**
  - „Geschätztes 1RM“ mit Chart (du / Plan / Entlastungswoche)
  - Kacheln Status ± kg, Woche c/n, Noch X kg (≈ kg/Woche)
  - „Nächste Bankdrücken-Einheit · Mo“ mit Sätzen und Rollen: Topsatz +1,25 kg / halten / Back-off
- **Nur im Detail:**
  - „Verlauf der Prognose“ mit Status: Vorne / Im Plan / Knapp / Hinter Plan / Pausiert / Testlauf zuerst
  - eigenes Ziel: „Stand eintragen“
  - **„AyriAI schlägt vor“** (nach 2 Wochen hinter Plan):
    - „Späteres Datum“
    - „Leichtere Zielzeit“
    - „Eine Woche mehr Umfang“
- **„Plan · N Wochen“:** Balken je Woche nach Umfang, mit den Markierungen Ziel, Test, leichter, Peak, aktuelle Woche.
- **„Diese Woche · Phase“:**
  - Einheiten mit Tag, Titel, Detail, ⓘ
  - Status verpasst / heute / Schlüssel / Ziel / ✓
- **Meilensteine:** „Woche 4 · Testlauf 5 km → unter 26:30“ … Event.
- **AyriAI-Notiz**, „Ziel entfernen“ mit Rückfrage.
- **Übernehmen-Modus:**
  - Docked „Plan übernehmen“, danach Konfetti
  - dann die Szene „Dein Wochenplan · W1“: Einheiten fliegen in die Tage, „Plan steht. – Erster Lauf Dienstag · Kraft bleibt Mo, Mi.“
  - Danach landet man im Tab Training (Ankunfts-Animation, §3).

**Plan-Inhalt (Daten):**
- Wochen mit Phase, Umfang (km / kg / Wert), „leichter“ und Einheiten.
- **Einheit:** Wochentag, Art (easy / interval / tempo / long / test / race / strength), Titel, Detail, Schlüssel ja/nein, km.
- **Meilensteine:** Woche, Art, Titel, Zielwert.
- **Leitplanken:**
  - höchstens 2 Schlüssel-Einheiten pro Woche
  - Umfang höchstens +10 % pro Woche
  - spätestens jede 4. Woche leichter
  - Tapering −40 %
  - Kraft höchstens +2,5 kg pro Woche

### 8.4 Event-Tag und Ergebnis (Karten auf Heute)

- **Event-Tag:**
  - „Heute ist Event-Tag · Start 9:00“
  - Kacheln Erholung, Prognose, Wetter
  - Lauf: Pace-Plan in Abschnitten („1–2 · 3–5 …“). Kraft: Aufwärmschema.
  - „Lauf mit Pace-Plan starten“ / „Testtag starten“
  - Mitteilung morgens um 7 Uhr.
- **Ergebnis** (automatisch erkannt):
  - Pokal Gold „Ziel erreicht“ / Silber „Knapp verpasst“, Endwert groß
  - „Stadtlauf · 10 km · Ø 5:27 /km · 0:29 unter Ziel“
  - Kacheln „Vor N Wochen“, „Verbessert“, „Bestzeit“
  - „Nächstes Ziel setzen“, danach eine Erholungswoche
- **Abgelaufen** (2 Tage ohne Ergebnis): Das Ziel wird still archiviert.
- **Einstellungen → Ziele:** Aktiv / Erreicht / Beendet (Archiv, löschbar).

**Zum Redesign:** Ein Teil dieser Karten liegt heute auf Heute (`GoalHomeCard` ist im Moment nicht eingebunden). Es ist eine Gestaltungsfrage, was im Tab Training sichtbar sein soll.

---

## 9. Verlauf, Vorlagen, Entwicklung

### 9.1 Alle Workouts (`WorkoutsView`)

- **Woche:**
  - Wochenziel-Ring „X von Y Einheiten“, „Serie: N aktive Wochen“, Tagespunkte Mo–So
  - Kacheln Einheiten / Trainingszeit / Ø Intensität (RPE)
  - Link „Trainingsentwicklung“
- **Vorlagen:** Karussell (Typ, Name, Übungen, „Zuletzt: …“) plus „Neue Vorlage“ und „Training starten“.
- **Verlauf:**
  - Filter Alle / Kraft / Cardio / Mobility
  - Zeilen mit Icon, Titel, „Import“-Badge, „Di, 18:02 · 5,2 km · Ø 151 bpm“, Dauer
  - langes Drücken → Löschen
  - **Achtung:** Gerendert wird nur die aktuelle Woche. Der Code für ältere Wochen ist da, aber tot. Ein echter Verlauf fehlt also.

### 9.2 Workout-Detail (`WorkoutDetailView`)

Abschnitte werden nur mit Daten gezeigt.

1. **Überblick:**
   - Zeit, Quelle: Importiert / Nachgetragen / Automatisch erkannt / Live erfasst / Manuell
   - Hauptwert, 4 Kästen: Dauer, kcal, Ø und Max bpm
2. **Puls:**
   - Chart mit Satz-Spannen
   - Kraft: Ø Spitze je Satz, Ø Abfall in Pausen, aktive Satzzeit
   - Cardio: Zeit in Zone 4–5, Erholung nach 1 min, tiefster Puls
3. **Zonen Z5 → Z1.**
4. **Sätze & Gewichte:**
   - je Übung: Delta zum letzten Mal, e1RM, Tabelle (Satz / Last / Puls max / Pause), PR
   - übernommene Werte „Tippen zum Bestätigen“
5. **Route.**
6. **Kilometer-Splits**, Kadenz, Höhe, vs. letzter Lauf.
7. **Trainingseffekt** aerob/anaerob 0–5.
8. **Einordnung** (Text).
9. **Einstellungen:** Zählt zum Wochenziel, RPE, Notiz, „Puls neu laden“ (Nachtrag), Löschen.

### 9.3 Trainingsentwicklung (`TrainingDevelopmentView`)

- **Zeitraum:** 4 W / 3 M / 6 M / 1 J.
- **Trends** (2 × 2 gegen die Vorperiode, mit Sparkline): Einheiten, Trainingszeit, Kraftzuwachs (Ø e1RM), Ø Dauer.
- **Einheiten pro Woche:**
  - gestapelte Balken Kraft / Cardio / Mobility, Ziel gestrichelt, Scrubbing
  - Satz („Das Wochenziel hast du in X von Y Wochen erreicht …“)
- **Kraft:**
  - Kacheln Bestwerte / Steigend / Stagniert, Gruppen nach Vorlage
  - Übungs-Karte mit e1RM / Top-Satz / Volumen, Chart mit PR-Punkten, Bester Satz, Letzte Einheit, „Nächstes Mal“
  - Übungsliste mit Status Bestwert / Stagniert / Rückläufig / neu
  - „Neue Bestwerte“
- **Herzfrequenzzonen** aller Workouts mit Puls.

### 9.4 Übung (`ExerciseDetailView`)

- **e1RM-Hero** mit Delta, „in N Einheiten seit … · M Bestwerte“.
- **Chart** e1RM / Top-Satz / Volumen / Wdh. mit Prognose 4 Wochen.
- **„Nächstes Mal“:** „57,5 kg × 9–10“ mit Erklärung, „In Vorlage übernehmen“.
- **Wiederholungs-Maxima** 1/3/5/8/10/12.
- **Bestleistungen.**
- **Verlauf** je Einheit mit Satz-Chips.
- **Notiz** und „Frag AyriAI“.

### 9.5 Vorlagen

- Es gibt nur „Neue Vorlage“: Name, Typ, Übungen als Freitext je Zeile, dazu Löschen.
- **Bearbeiten einer bestehenden Vorlage und Sortieren gibt es nicht.**
- Standard-Vorlagen: Push, Pull, Beine + Bauch.

---

## 10. Erkannt und Nachtragen

**Erkannt** (automatisch aus Bewegung, Puls, Orten und Wochenplan, Punktwert 0–100):
- **Karte** (heute auf Heute):
  - „Training erkannt · Gestern 18:02–18:47 · 45 Min.“
  - Pulskurve oder Signal-Chips
  - „Was war es?“ mit Typ-Chips
  - „Übernehmen“ / „Kein Training“
- **Sheet „Training übernehmen“:**
  - Art mit „Vorschlag: Kraft · 82 %“
  - Zeitraum per zwei Griffen kürzen, mindestens 5 Minuten
  - „Vorhandene Daten“: Puls, Kalorien, Ort, Distanz
  - optional „Vorlage „Push“ übernehmen“
  - „Weiter zum Abschluss“
- **Live-Erkennung:** Mitteilung „Sieht nach Laufen aus – Soll ich aufzeichnen? Die ersten Minuten werden übernommen.“
  - Ab Punktwert 90 kann die Aufzeichnung automatisch starten, wenn das eingestellt ist.
  - Beim Ankommen im Studio erscheint die Studio-Leiste, beim Verlassen fragt die App „Training beenden?“.
- **Einstellungen „Trainingserkennung“:**
  - an/aus, „Nur fragen“ / „Automatisch starten“
  - was erkannt wird, welche Signale genutzt werden
  - Meine Orte (Karte, Radius 50–300 m)
  - Ausnahmen

**Nachtragen** (`TrainingLogView`):
- „Erzähl AyriAI, was du wann gemacht hast“: Text oder Diktat → „Erkennen“, z. B. „Gestern 18:00 bis 19:10 Push, Bankdrücken 3×8 mit 80 kg“.
- **Formular:** Typ, Name, Beginn/Ende, Distanz, Übungen (aus Vorlage oder leer), RPE, Notiz.
- **Puls-Karte:**
  - „Suche Pulswerte …“ / „Keine Pulswerte für diesen Zeitraum“
  - „Ø 128 · max 161 bpm · 412 Werte aus Google Health“ mit Linie
- „Training eintragen“.

---

## 11. Verfügbare Daten (zum Gestalten)

| Objekt | Felder |
|---|---|
| Workout (`WorkoutSessionEntry`) | Typ, Start/Ende, Name, Dauer, aktive Sekunden, RPE 1–10, Notiz, zählt zum Wochenziel, Quelle (App / Import / manuell / erkannt), Distanz, Ø/Max Puls, kcal, Höhenmeter, Kadenz, Schritte, Bahnen, Modus (Laufband …), Puls-Erholung, Watt, Bestleistungen 1/5/10 km, Übungen |
| Übung / Satz | Name, Sätze: kg, Wdh., erledigt, Zeitpunkt, Spitzenpuls, geschätzt (übernommen) |
| Aufzeichnung (`WorkoutTrack`) | Puls-Punkte, Route mit Puls je Punkt, Splits (m, s, Ø bpm, Höhe), Pausen, Runden |
| Zusammenfassung | Zonenzeiten, Ø Pace/Tempo, Pace /100 m, schnellster Split, negativer Split, Rundenspitzen, Ziel erreicht, Rekorde, Regeltext |
| Übungs-Analyse | e1RM (Epley), Top-Satz, Volumen, PR je Einheit, Status (Bestwert / steigend / stagniert / rückläufig / neu), Prognose +28 Tage, Vorschlag „Nächstes Mal“ (doppelte Progression), Ziel je Übung, Notiz |
| Woche | Wochenziel 1–14 (Standard 4, bei Pause anteilig), erledigt, Serie aktiver Wochen, Wochenplan mit Status je Einheit (geplant / erledigt / verpasst / verschoben) |
| Ziel | siehe §8: Art, Datum, Event-Name, Zielwert, Startwert, Prognose-Verlauf, Status zur Ideallinie, Plan (Wochen, Phasen, Einheiten, Meilensteine), Intervall-Marken (Pace × bpm), Ergebnis |
| Puls-Zonen | Z1 50–60 % · Z2 60–70 % · Z3 70–80 % · Z4 80–90 % · Z5 ab 90 % des Maximalpulses (eigene Angabe oder 208 − 0,7 × Alter); Namen Regeneration · Grundlage · Aerob · Schwelle · Maximal |
| Belastung | Tag 0–21 aus Zonenminuten (Gewichte 0,5 / 1 / 2 / 3,5 / 5, Sättigungskurve); Anteil je Workout; Tagesziel nach Erholung: ab 67 → 12–15, 34–66 → 8–12, darunter 0–8 |
| Erholung | 0–100 (HRV 50 %, Ruhepuls 20 %, Schlaf 30 % gegen die eigenen 30 Tage; normaler Tag ≈ 70) |
| Sensoren | Pulsgurt-Status (sucht / verbindet / verbunden / nicht gefunden / Bluetooth aus / kein Zugriff), GPS (aus / wartet / bereit ≤ 20 m / schwach / verweigert, Genauigkeit), Schrittzähler, Barometer |

---

## 12. Bekannte Schwächen und Chancen (Ist-Zustand)

1. **Kein echter Verlauf.** „Alle Workouts“ zeigt nur die aktuelle Woche.
2. **Vorlagen** lassen sich nicht bearbeiten oder sortieren. Übungen sind Freitext, es gibt keinen Katalog. Die Muskelgruppen werden nur geraten.
3. **Wochenziel doppelt und uneinheitlich:** Die Wochenansicht in „Alle Workouts“ und die Entwicklung ignorieren eine Pause, der Tab berücksichtigt sie.
4. **„Training starten“ ist an drei Stellen verteilt:** Heute-Karte, Vorlagen-Kacheln und Auswahl-Screen, mit überlappenden Inhalten (Plan-Karte, Vorlagen doppelt).
5. **Ziel-Elemente sind verstreut:** Ziel-Zeile im Tab, Zieldetail, Event- und Ergebnis-Karten auf Heute, `GoalHomeCard` ungenutzt.
6. **Kraft-Live** hat keine Pause und keine Sperre. Beenden geht über das Stopp-Symbol mit Rückfrage. Cardio beendet man durch Halten.
7. **Nicht mehr eingebundene Altlasten:** `TrainingAvatarCard` mit „Rang“ (Beta … Sigma). Im Workout-Detail stecken noch Hintergrund-Leuchten nach Typ, das widerspricht Vela.
8. **Einheitliche Typfarbe** (alles Ember). Eine Unterscheidung wäre nur über Icons und Text möglich, denn Farbe ist in Vela Information.
9. **Viel Information im Abschluss:** bis zu 15 Kennzahlen, mehrere Charts, Korrekturen, RPE, Notiz und Toggle auf einem Screen.

---

## 13. Regeln für die Umsetzung danach (zur Info)

- Berechnungen, Stores und Services bleiben unverändert. Höchstens kommen lesende Hilfsfunktionen dazu.
- Gespeicherte Daten müssen lesbar bleiben (neue Felder optional).
- Alle Texte auf Deutsch in Du-Form, Zahlen deutsch formatiert (5,62 km · 4:08 /km · echtes Minus).
- Leere und Fehler-Zustände sind vollwertige Designs. VoiceOver-Labels für jede Skala und jedes Diagramm.
- Reduce Motion: Bewegung wird zu einem 160-ms-Crossfade.
- Umgesetzt wird in SwiftUI, Screen für Screen. Vor dem Bauen kommt je Screen ein Layout als Text oder Skizze zur Abnahme.

---

## 14. Mitgeben (Dateien)

- dieses Dokument
- `design/vela/DESIGN.md`, `design/vela/tokens.json`
- `design/vela/redesign-map.md` (§5 Training)
- `design/vela/png/`: Screen-Training, Screen-Workout-Live, Screen-Kraft-Live, Screen-Abschluss, Screen-Zielplan, Screen-Belastung, Komponenten-Basis, Komponenten-Inhalt, Datenvisualisierung, Patterns, Farbe, Typografie
- optional die passenden `design/vela/reference/*.html` (dort stehen die exakten Maße)
