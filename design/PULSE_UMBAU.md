# Pulse-Umbau – Konzept (Etappe 0)

Vorlage: Artifact „Pulse Design System“ (Übersicht, Farben, Typografie, Grundlagen, Komponenten, Regeln,
Beispiel-Screen „Heute“). Entscheidung: **A – direkt umbauen**, alte Oberfläche bleibt über Git erreichbar.
Funktion bleibt gleich: geändert werden nur Views und Design-Werte – Stores, Services, KI-Logik nicht.

Mit **[ENTSCHEIDUNG]** markierte Punkte bitte bestätigen oder ändern; ohne Rückmeldung gilt mein Vorschlag.

---

## 1. Grundwerte (Tokens)

### Flächen
| Rolle | Pulse | bisher |
|---|---|---|
| Hintergrund jedes Screens | Verlauf 180° `#283339 → #101518` | `#08080B` + farbiges Glühen (`ScreenGlow`) |
| Surface 1 (Karten, Listen) | `#182025` | `#14141C` |
| Surface 2 (Inputs, gedrückt, innere Kacheln) | `#222C32` | `#1C1C26` |
| Linie | Weiß 8–10 % (1 px) | Weiß 7,5 % |
| Schatten | **keine** – Tiefe nur über hellere Fläche + Linie | Schatten bei `playfulCard` |

### Text
Primär Weiß 100 % · Sekundär 64 % · Tertiär 50 % (Achsen, Einheiten) · Linie 10 %.

### Farbe = Bedeutung
| Bedeutung | Farbe | bisher |
|---|---|---|
| Aktion, Highlight, positiv, Schlafbedarf | Teal `#00F19F` (Text darauf schwarz) | Mint `#5CF0C0` |
| Erholung hoch 67–100 % | `#16EC06` | Mint |
| Erholung mittel 34–66 % | `#FFDE00` | Gold |
| Erholung niedrig 0–33 % | `#FF0026` | Rot/Coral |
| Erholung neutral (HRV-Verlauf u. ä.) | `#67AEE6` | Mint |
| Belastung, Aktivität, Training | `#0093E7` | Coral `#FDB27E` |
| Schlaf | `#7BA1BB` | Hellblau `#8FD4FF` |

**Regel:** Hauptscores nie umfärben. Erholung nur in den drei Bandfarben (Wert entscheidet), Belastung immer
Blau, Schlaf immer Schlaf-Blau. Datenfarben nie als große Flächen oder Deko.

### Was Pulse nicht abdeckt – mein Vorschlag
- **Stress** (bisher Lila): **[ENTSCHEIDUNG]** Vorschlag: gedämpftes Lila `#A58BD9` bleibt als einzige
  Zusatz-Datenfarbe (Stress und REM). Alternative: Stress in Weiß/neutral.
- **AyriAge** (bisher Champagner): Zahl in Weiß, Akzent Teal nur für „jünger als …“ (positiv).
- **Puls-Zonen 1–5** (bisher fünf Pastelltöne): **[ENTSCHEIDUNG]** Vorschlag: Z1 Weiß 40 % · Z2 `#67AEE6` ·
  Z3 `#0093E7` · Z4 `#FFDE00` · Z5 `#FF0026` – kalt = locker, warm = hart, sofort lesbar.
- **Trainingsarten** (Laufen, Rad, Kraft … bisher je eigene Farbe): alle in Belastungsblau, Unterscheidung
  über Icon und Name.
- **Ernährung** (Kalorien, Eiweiß, Kohlenhydrate, Fett): **[ENTSCHEIDUNG]** Vorschlag: Kalorien-Ring Teal
  (Fortschritt = positiv), Makros als weiße Balken in drei Deckkraft-Stufen mit Beschriftung – keine eigenen
  Makro-Farben. Alternative: drei gedämpfte Makro-Töne nur innerhalb der Ernährung.
- **Planer-Phasen** (Morgen/Tag/Abend/Nacht, bisher Gold/Coral/Lila): neutral mit Icon; Nacht nutzt
  Schlaf-Blau (inhaltlich Schlaf).
- **Warnung/Fehler** (Hinweise, Löschen): `#FF0026`, sparsam.

### Typografie
- **Montserrat** für Wörter (Gewichte 500/600/700/800), **Barlow** für Zahlen (500/600/700). Beide Google
  Fonts (OFL), werden wie Manrope über `UIAppFonts` eingebunden → `project.yml` ändert sich →
  **`xcodegen generate`**. Manrope fliegt danach raus.
- Überschriften in **Versalien mit +10 % Laufweite**: H1 40/48 · H2 28/36 · H3 20/28 · Label 13/20 (+15 %,
  64 % Weiß).
- Fließtext Montserrat Semibold: 18 / 16 / 14 / 12.
- Zahlen Barlow Bold: Score 96 · 56 · 32 · 20; Einheit kleiner in 56 % Weiß („7:42 h“).
- Zahl mitten im Satz übernimmt den Textstil.

### Raum & Form
- Abstände im 4er-Raster: 4 · 8 · 12 · 16 · 24 · 32 · 48 · 64. Seitenrand 20 px (bisher 16).
- Radien: 8 Inputs/kleine Kacheln · 16 Karten · 24 Sheets/Modals · Pill für Knöpfe und Chips
  (bisher 28/20/18).
- Touch-Ziele ≥ 44 × 44 px. **Höchstens ein primärer (Teal-)Knopf pro Screen.**
- Ton: ruhig, keine Ausrufezeichen, kein „Gib alles!“. Datenquelle sichtbar („Daten von Apple Health“).

---

## 2. Technischer Weg

1. **`AppPalette` behält ihre Namen**, bekommt aber die Pulse-Werte. Damit übernehmen die rund 4.000 Stellen,
   die sie nutzen, sofort den neuen Look (z. B. `accentCoral` = Belastung → Blau, `accentBlue` = Schlaf →
   `#7BA1BB`, `fillSuccess` → Teal, `gold` → `#FFDE00`).
2. **Schrift:** `AppPalette.font(size, weight)` liefert Montserrat; neu `AppPalette.number(size, weight)` für
   Barlow. Übergang: Größen ab 34 pt gehen automatisch an Barlow Bold (das sind fast immer Zahlen); Ausnahmen
   korrigiere ich je Bildschirm.
3. **Bausteine** in `Views/Components/Pulse/`: `PulseBackground`, `PulseCard`, `PulseButton`
   (primär/sekundär/Text/deaktiviert), `PulseChip`, `PulseSegment` (Tag/Woche/Monat), `ScoreRing`,
   `PulseListRow`, `SectionLabel`, `PulseHeader`, `PulseTabBar`, `BandBar` (Erholungsskala),
   `StatTile` (Wert + Einheit + Ø-Vergleich).
4. **Bestehende Helfer umstellen:** `ScreenGlow` (34 Stellen) zeichnet den Pulse-Verlauf ohne Glühen,
   `playfulCard` (81) wird Surface 1 + Linie ohne Schatten, `subTile` wird Surface 2 mit Radius 8.
5. Danach **Bildschirm für Bildschirm**: Anordnung neu, Restfarben und Einzelwerte bereinigen
   (rund 1.500 Stellen mit eigener Transparenz).
6. **Widgets/Live-Aktivität** teilen `AppPalette` und bekommen die Farben automatisch; Schriften bleiben dort
   System (wie bisher).

---

## 3. Bildschirme – Anordnung (Spielraum genutzt)

### Rahmen
- **Tab-Leiste:** dunkle Fläche mit Linie oben, Icon + Versal-Label, aktiv Teal, inaktiv 50 % Weiß.
  Tabs bleiben **Heute · Training · Ernährung**.
- **Kopf jeder Seite:** H1 in Versalien („HEUTE“), darunter Datum (Sekundär), rechts runde Icon-Knöpfe
  (Planer, AyriAI, Einstellungen).
- **AyriAI-Orb** (`AuroraOrb`, 21 Stellen): **[ENTSCHEIDUNG]** Vorschlag: ersetzt durch einen ruhigen
  Teal-Ring, der beim Denken langsam pulsiert – passt zu „keine Deko“. Alternative: Orb bleibt, nur
  entfärbt.

### Heute
Wie im Pulse-Beispiel: **Die Zahl zuerst.**
1. Kopf „HEUTE“ + Datum.
2. **Held: Erholungs-Ring** groß (Bandfarbe), darunter Band-Wort („HOCH“) und ein Satz von AyriAI.
3. Drei **Kacheln**: Belastung (Blau) · Schlaf (Schlaf-Blau) · HRV (neutral) – tippen öffnet die Detailseite.
4. **Leiste „Als Nächstes“** direkt unter den Kacheln, als flache Zeile mit einem Teal-Knopf.
5. Darunter die Bereiche (Ziele, Vitalzeichen, AyriAge, Mein Ziel, Dein Tag, Training) als Karten mit
   Versal-Label. **[ENTSCHEIDUNG]** Vorschlag: **eine durchgehende Scroll-Seite** statt des seitlichen
   Bereichs-Wechslers mit Leiste (`FocusStackView`); Reihenfolge und Ein-/Ausblenden über „Anpassen“ bleiben.
   Alternative: Bereichs-Wechsler bleibt, nur neu gezeichnet.
6. Schlafbedarf heute Nacht als Teal-Zeile am Abend (wie im Beispiel).

### Detailseiten Erholung / Schlaf / Belastung / Stress
Ring oder große Zahl oben, Segment „Tag · Woche · Monat · 6 Monate“, Diagramm in der Datenfarbe,
darunter Stat-Kacheln mit „Ø 30 Tage“ und Listenzeilen (Schlafphasen als gestapelter Balken).

### Training
1. **Held: „Heute laut Plan“** – Einheit als H2, Details, ⓘ, genau ein Teal-Knopf („TRAINING STARTEN“).
2. Wochenstreifen (Mo–So) mit blauen Punkten für erledigt.
3. Ziel-Karte (Countdown, Prognose als Barlow-Zahl).
4. Verlauf als Listenzeilen (Icon · Name · Dauer/Ø Puls · Belastung rechts in Blau).
- **Cardio-Live:** Hauptwert Barlow 96 in Weiß, Intervalle/Steigerungen als großer Ring-Timer in Blau,
  Pausen in Schlaf-Blau; Kacheln Surface 1; „Beenden“ halten bleibt.
- **Kraft-Live:** Satzliste als Zeilen, aktueller Satz Surface 2 mit Teal-Rand, Pausentimer als Ring.
- Setup, Ziel-Assistent, Zusammenfassung: gleicher Aufbau, ein primärer Knopf unten.

### Ernährung
1. **Held: Kalorien-Ring** (übrig / Ziel), darunter drei Makro-Balken.
2. Mahlzeiten als Listenzeilen, „Erfassen“ als einziger Teal-Knopf (Kamera, Barcode, Text darin).
3. Fasten als Ring-Karte, Trends als eigene Seite mit Segment.

### Planer-Sheet
Sheet mit Radius 24 auf Surface 1, Phasen als Versal-Labels, Top 3 als Checkzeilen (Haken Teal),
Termine als Zeitleiste in 50 % Weiß.

### Abläufe (Tag planen, Tag abschließen, Morgen-Tour, Check-in, Wochenplan, Onboarding)
Vollbild mit Verlauf, oben Fortschritt in Segmenten (Teal), Schritt-Titel H2 in Versalien, Inhalt zentriert,
unten genau ein Teal-Knopf „WEITER“, zurück als Textknopf. Antwort-Optionen als Pill-Chips.

### Einstellungen
Gruppierte Listenzeilen auf Surface 1, Abschnitts-Labels in Versalien, Schalter in Teal.

### Splash
„VELA“ in Montserrat ExtraBold, Versalien, weite Laufweite, darunter ein Ring, der sich beim Laden füllt.

---

## 4. Etappen

| # | Inhalt | xcodegen |
|---|---|---|
| 1 | Schriften, `AppPalette`-Werte, Bausteine, `ScreenGlow`/`playfulCard`/`subTile` umgestellt, Tab-Leiste | ja |
| 2 | Heute + Kopf + Leiste „Als Nächstes“ + Detailseiten Erholung/Schlaf/Belastung/Stress | evtl. |
| 3 | Training-Tab, Ziel-Seiten, Setup, Zusammenfassung | – |
| 4 | Cardio-Live, Kraft-Live, Studio-Insel, Puls-Zonen | – |
| 5 | Ernährung komplett | – |
| 6 | Planer-Sheet, Wochenplan | – |
| 7 | Tag planen, Tag abschließen, Morgen-Tour, Abend-Intro, Check-in | – |
| 8 | AyriAI (Chat, Orb), AyriAge, Einstellungen, Onboarding, Splash, Rest-Aufräumen | ja (Manrope raus) |

Nach jeder Etappe: Klammer-Check, Commit, Push – du baust und testest in Xcode.

## 5. Hinweis

Pulse ist laut eigener Beschreibung aus den WHOOP-Markenrichtlinien abgeleitet, die Farbwerte stammen von dort.
Für die private App kein Thema; vor einer Veröffentlichung im App Store Farbwerte leicht abwandeln.
