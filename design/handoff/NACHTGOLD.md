# Übergabe: Nachtgold – neues Design für Vela Health

Stand: 9. November 2026 · Branch `redesign/nachtgold` (von `redesign/vela` abgezweigt) · App: SwiftUI, iOS 17+, nur Dark Mode, deutsche Oberfläche

Nachtgold ist das neue Design-System der App. Es wurde unabhängig vom bisherigen Vela-Design entworfen und ersetzt es. Alles liegt unter `design/nachtgold/`. **Die Funktionen bleiben, die echten Daten bleiben angebunden.** Neu sind Oberfläche, Struktur und einige Abläufe.

---

## 0. Auftrag

1. **Phase 0, Einschätzung:** Erst lesen, nichts umbauen. Danach `docs/nachtgold-phase0.md` schreiben, committen, pushen und **stoppen, bis der Nutzer OK sagt**. Siehe Abschnitt 4.
2. **Ab Phase 1, Umsetzung:** Nachtgold in Etappen in SwiftUI umsetzen, je Etappe ein oder mehrere Commits. Nach jeder Phase stoppen und auf OK warten, wie beim Vela-Overhaul.

Es gelten alle Regeln aus `CLAUDE.md` (Deutsch, kein Compiler, `scripts/check_braces.py`, xcodegen-Hinweis, Swift-Fallstricke), mit einer Ausnahme: **Gepusht wird auf `redesign/nachtgold`**, nicht auf den alten Branch. Keinen Pull Request anlegen.

---

## 1. Was in `design/nachtgold/` liegt

| Datei | Inhalt |
|---|---|
| `README.md` | Haltung, Ebenen, Farbe, Typografie, Abstände, Material und Glas, Ikonen, Sprache, Barrierefreiheit, Aufbau der Unterseiten. **Zuerst lesen.** |
| `tokens.json` | Alle Tokens: Farben, Töne je Bereich, Typo, Abstände, Radien, Schatten, Unschärfen, Bewegung. Daraus entstehen die Swift-Tokens. |
| `Bewegung.md` | Jede Bewegung mit Dauer, Kurve und Auslöser, Haptik, Regeln für „Bewegung reduzieren“. |
| `Training.md`, `Ernaehrung.md`, `Tag.md` | Struktur, Funktionen (wo was landet), Regeln, Übergänge, Rechnung und Zustände je Tab. `Training.md` enthält eine Liste, wo jede bisherige Trainingsfunktion landet. |
| `components/bundle.js`, `bundle.css` | **Referenz-Umsetzung** aller Komponenten (React + CSS). Nicht portieren, sondern lesen: Maße, Zustände, Logik und Animationen genau so nach SwiftUI übertragen. |
| `components/index.d.ts` | Alle Komponenten mit Props und Doku-Kommentaren, also die API-Übersicht. |
| `components/<Name>/preview.html` + `README.md` | Eine Vorschau je Screen oder Baustein mit Zuständen und Beschreibung. Der Kommentar in Zeile 1 nennt Gruppe und Untertitel. |
| `prototyp.html` | Durchspielbarer Prototyp der ganzen App. **So soll es sich anfühlen.** Werte sind Beispieldaten. |
| `design-system.json` | Metadaten, letzte Änderung |

**Anschauen:** Die Vorschauen lesen `components/bundle.js` und `bundle.css` relativ ein. Am einfachsten im Ordner `design/nachtgold` `python3 -m http.server` starten und `prototyp.html` oder `components/<Name>/preview.html` öffnen. Für Screenshots ist Playwright mit Chromium vorinstalliert, Viewport 390 × 844.

Online, nur für den Kontoinhaber: Design System https://claude.ai/artifact/Rg5WYw7YtuSBRHtVuwRRcD, Prototyp https://claude.ai/artifact/Q3m3NaovxuvAT5F3Via7jB. Maßgeblich ist der Stand in diesem Ordner.

---

## 2. Das Wichtigste in Kürze

- **Ebenen:** Ganz hinten liegt ein lebendiges **Plasma** (Licht im Ton des Bereichs). Darüber kommt Inhalt auf **Material** (Karten, nie Glas). Darüber liegt alles Bedienbare als **Liquid Glass** (Tab-Leiste, Glas-Knöpfe, Live-Leiste). Dann Blätter, ganz vorn Detailseiten, die aus ihrer Zeile heranzoomen.
- **Farbe:** warmes Fast-Schwarz, Champagner-Gold als einzige Aktionsfarbe. **Eine goldene Aktion je Ansicht.** Töne je Bereich: Erholung `jade`, Training/Belastung `copper`, Schlaf und Abend `moon`, Ernährung `leaf`, Morgen `dawn`. `alert` nur für auffällige Messwerte.
- **Tabs:** Heute · Training · Ernährung · Tag. AyriAI ist kein Tab, sondern oben rechts (Orb) und auf „Heute“ als Zeile.
- **Ring oben in jedem Tab** (`TabDial`): ein 270°-Zifferblatt wie auf „Heute“.
  - Training: die Woche Mo–So, Einheiten als Punkte
  - Ernährung: die Kalorien, Mahlzeiten als Punkte
  - Tag: Aufstehen bis Bett, Termine als Punkte
- **Training:** „Diese Woche“ als Ring ganz oben, darunter „Heute“ zugeklappt zum Aufklappen (Form der Einheit, Schieber zum Starten). Darunter Ziel als Weg mit Meilensteinen und Bestwerte als Momente. „Training erkannt“ ist eine Mitteilung oben links. Live-Screens sind OLED-schwarz, beendet wird durch Halten.
- **Ernährung:** Kalorien-Ring, Makros, ein Ort zum Erfassen (Suche, Foto, Barcode, Sprache, nur kcal), Mahlzeiten-Seiten.
- **Tag:** führt durch die Tageszeit, die gerade dran ist.
  - Morgens: Erledigen → Einpacken → Losgehen
  - Tagsüber: die Termine als Schritte
  - Abends: Tag abschließen → richten → vor dem Schlafen → Wecker

  Offen ist nur der Schritt, der dran ist. Der **Kalender** hat einen Planer mit drei Tagen, in dem Termine gezogen werden (Zeit, Tag, Dauer).
- **Bewegung nur auf Handlung** (Öffnen zählt), nichts animiert beim Scrollen. „Bewegung reduzieren“ lässt alles stehen. Haptik ist in `Bewegung.md` beschrieben.

---

## 3. Bekannte Lücken und Punkte zur Einschätzung

- **Tab „Körper“:** Die App hat heute fünf Tabs (`RootTab`: home, body, training, food, day), Nachtgold hat vier. Erholung, Schlaf und Belastung sind in Nachtgold Unterseiten von „Heute“. Wo AyriAge, Vitalwerte, Gewicht und Rückblick landen, ist ein Vorschlag nötig.
- **Bisherige Abläufe:** Morgen-Tour, Tag planen, Tag abschließen (5 Schritte), Check-in und Wochenplan überschneiden sich mit dem neuen Tag-Tab, der selbst führt. Bitte vorschlagen, was aufgeht, bleibt oder entfällt.
- **Kalender:** Das Ziehen von Terminen ist im Prototyp nur mit der Maus getestet. In SwiftUI per Long-Press und Drag umsetzen. Zurückschreiben in EventKit klären (Rechte, wiederkehrende Termine).
- **Wege und Wetter:** Losgehen = Beginn − Weg − Puffer. Im Prototyp sind die Wege feste Minuten. Woher kommen sie echt (MapKit ETA)? Das Wetter kommt aus `PlannerContextService`.
- **Plasma und Liquid Glass:** Performance und Akku (Shader, 60 fps, Hintergrund), iOS 17 ohne echtes Liquid Glass, also einen Ersatz definieren.
- **Daten, die das Design zeigt, die App aber evtl. nicht hat**, bitte auflisten: zum Beispiel Bestwerte/e1RM-Momente, Form der Einheit aus dem Plan und Ernährungsziele je Trainingstag.
- **Bestehende Vela-Bausteine** (`Views/Components/Vela/`, `VelaTokens`): Was wiederverwenden, was ersetzen? Gibt es Altlasten, die stören (Kaskaden-Übergang, Metall-Rahmen, Orb)?

---

## 4. Phase 0: was `docs/nachtgold-phase0.md` enthalten soll

1. Kurzer Überblick über die App, wie sie jetzt ist (Architektur, Tabs, wichtige Stores und Services).
2. **Gap-Analyse je Bereich:** Fundament (Tokens, Schrift, Plasma, Glas, Tab-Leiste), Heute (+ Erholung, Schlaf, Belastung), Training, Ernährung, Tag + Kalender, Detailseiten, Abläufe, AyriAI. Je Bereich: was existiert, was neu ist, was wegfällt und welche Daten fehlen.
3. **Ehrliche Einschätzung,** was am Design noch angepasst werden sollte: auf iOS schwierig, Performance, Barrierefreiheit (Kontraste, Dynamic Type, VoiceOver), Widersprüche in der Doku, Dinge, die mit echten Daten anders aussehen.
4. **Umsetzungsplan in Phasen**, jede für sich lauffähig, Vorschlag:
   1. Fundament
   2. Shell und Tab-Leiste
   3. Heute + Unterseiten
   4. Training
   5. Ernährung
   6. Tag + Kalender
   7. Abläufe und Feinschliff
5. **[ENTSCHEIDUNG]-Liste** mit Vorschlägen, die der Nutzer freigeben muss (mindestens zu den Punkten aus Abschnitt 3).

Danach committen, pushen und dem Nutzer kurz auf Deutsch zusammenfassen, was er entscheiden muss. **Dann stoppen.**

---

## 5. Nachträge am Design (10. November 2026)

Nach der Übergabe im Design-System geändert, in `design/nachtgold/` schon enthalten. Alles gehört zur **Shell (Phase 2)**:

1. **Kopf jedes Tabs weiter oben links** (`ng-trtab-head` in `bundle.css`):
   - Die kleine Zeile (Datum bzw. Woche) steht oben links auf Höhe des Schnellzugriffs, oben 58 pt Luft.
   - Direkt darunter steht der große Titel, 16 pt Abstand. Beide sind bündig am Seitenrand (16 pt, kein Extra-Einzug).
   - Rechts neben dem Titel ist ein Platz für genau eine Sache (`ng-trhead-aside`).
2. **Ernährung:** Die Tagesauswahl sitzt im Kopf rechts neben „Ernährung“ (`DayStrip compact`):
   - Sie zeigt so viele Tage, wie Platz haben, und ist seitlich scrollbar (Einrasten je Tag, weiche Kanten).
   - Der gewählte Tag rückt in die Mitte, auch wenn der Tab erst später sichtbar wird.
   - Die Wochenleiste unter dem Titel entfällt.
3. **Training:** „Training erkannt“ steht als Kapsel im Kopf rechts neben „Training“, nicht mehr frei oben links.
4. **AyriAI auf Heute:**
   - Die AyriAI-Zeile entfällt.
   - Die Einschätzung des Tages ist die erste Nachricht im AyriAI-Chat (`AyriChat`: Blatt mit Verlauf, Markierung „Neu“, Vorschlägen, Eingabe).
   - Am Orb oben rechts zeigt ein goldener Punkt, dass etwas Neues da ist (`AyriButton`). Öffnen nimmt ihn weg.
   - Solange der Chat offen ist, gleiten Tab-Leiste und Schnellzugriff weg.
5. **Bereichswechsel über die Tab-Leiste** (`TabStage`, Werte in `Bewegung.md` → „Bereich wechseln“):
   - Der alte Bereich gleitet 22 pt gegen die Richtung, sinkt auf 0,985 und blendet aus (300 ms).
   - Der neue kommt 34 pt aus der Richtung (560 ms, `ease-luxe`). Seine Blöcke steigen nacheinander 16 pt auf (je 55 ms).
   - Der Ring oben baut sich neu auf.
   - Das Plasma gleitet in den Ton des Bereichs.
   - Leisten eines Bereichs (laufendes Training) bleiben dabei in allen Tabs stehen.
   - Bei „Bewegung reduzieren“ wechselt der Bereich sofort.

Zum Ansehen: `prototyp.html` (Stand mit allen Nachträgen) und `components/Startseite/preview.html`.

---

## 6. Nachtrag am Design (12. November 2026): App-Start

Neu im Design-System und in `design/nachtgold/` enthalten. Gehört zu **Phase 7 (Abläufe und Feinschliff, dort „Splash“)** und ersetzt den bisherigen Splash samt „Karte wird Seite“ beim Start. (Ein erster Entwurf vom selben Tag mit Zifferblatt und Werten ist verworfen; es gilt nur dieser Stand.)

**Was es ist:** Der **Auftakt** (`LaunchSequence` in `bundle.js`, Styles `ng-launch…` in `bundle.css`) spielt beim Start, bis alle Daten geladen sind (meist 5–10 s). Vorgaben des Nutzers:

- **Die verstrichene Zeit darf nicht auffallen.**
- **Keine Kreise oder Ringe, keine angezeigten Zahlen.**
- **Schwung im Apple-Stil.**

**Zuerst lesen:** `design/nachtgold/components/AppStart/README.md` (was man sieht, Regie, Regeln für die Sätze) und `Bewegung.md` → „App-Start (Auftakt)“ (Bahn, Tempo, alle Dauern). Ansehen: `prototyp.html` (spielt ihn beim Öffnen; unter dem Gerät neu starten mit 3, 6 oder 10 s) und `components/AppStart/preview.html`.

**Was man sieht:**

1. **Lichtband:** Ein Band aus Licht zieht in weiten Bögen durch den Schirm, dreht sich wie Seide und läuft hinten aus. Seine Bahn wiederholt sich nicht.
2. **Große Sätze** (46 pt, fett, links, oberes Drittel), jeder einmal: erst der Gruß mit Namen, dann je geladener Quelle ein Satz in Worten („Deine Nacht war ruhig.“). Ein Wort leuchtet im Ton.
3. **Schwung:** Mit jedem Satz beschleunigt das Band kurz und wechselt die Farbe, das Plasma gleitet in denselben Ton.
4. **Übergabe** (1 s): Ein Lichtstreif fegt schräg über den Schirm, der Satz fliegt mit hinaus, die Startseite spielt ihren normalen Eintritt.

**Regeln für die Umsetzung:**

- **Keine Schleife, kein Fortschritt.** Kein Spinner, kein Balken, nichts, was sich füllt. Die Bahn des Bands besteht aus vier Schwingungen mit Verhältnissen, die nicht aufgehen (Werte in `Bewegung.md`).
- **Band in SwiftUI:** `Canvas` in einer `TimelineView(.animation)` oder Metal. Die Referenz ist die Funktion im zweiten `useEffect` von `LaunchSequence` (Kopf, Bandlänge nach Weg, Breite, Verlauf, Schein). Additiv zeichnen (`.plusLighter`).
- **Die Regie ist elastisch** (Tabelle „Regie“ im Baustein):
  - Gruß nach 0,7 s, frühestes Ende nach 2,2 s
  - je Satz mindestens 1,5 s
  - nach 2,1 s ohne frischen Satz ein Satz aus lokalen Daten
  - Übergabe, sobald alles geladen ist und der gezeigte Satz 0,9 s steht
- **Sätze statt Werte.** Die App meldet jede Quelle, sobald sie fertig ist, und bildet daraus einen Satz in Worten. Dafür braucht es je Quelle eine kleine Zuordnung von Wert zu Satz, zum Beispiel für Schlaf: ruhig, kurz, unruhig. Regeln stehen im Baustein unter „Sätze schreiben“ (keine Zahlen, keine Einheiten, keine Namen von Messwerten, höchstens etwa 32 Zeichen, ein betontes Wort).
- **Lokale Sätze sind sofort da:** Ziel rückt näher, Serie, nächste Einheit oder nächster Termin. Zwei bis vier Stück, aus den vorhandenen Stores, ebenfalls ohne Zahlen.
- **Startbildschirm des Systems:** nur `ground`. Das Band kommt von links unten herein.
- **Startseite:** wird erst bei der Übergabe aufgebaut und spielt ihren normalen Eintritt. Tab-Leiste und Schnellzugriff kommen erst dann.
- **Haptik:** je Satz `soft`, bei der Übergabe `success`.
- **VoiceOver:** liest jeden Satz, das Band ist Dekoration.
- **Bewegung reduzieren:** Band steht als ruhiger Bogen (45 %), Sätze wechseln ohne Flug, kein Lichtstreif.

**Bitte einschätzen:** Welche Quellen meldet die App heute einzeln, welche nur gesammelt? Was dauert beim Start wirklich am längsten (HealthKit, KI-Einschätzung)? Die KI-Einschätzung soll den Auftakt nicht aufhalten; sie darf nach der Übergabe nachkommen (goldener Punkt am Orb).

---

## 7. Nachträge am Design: Abläufe (ab 12. November 2026)

Die Abläufe aus Phase 7 werden einzeln neu entworfen: Morgen-Tour, App-Tour/Onboarding, Check-in, Wochenplan, Pause-Blatt, Einstellungen, AyriAI-Chat. Gemeinsame Sprache und jeder fertige Ablauf stehen in **`design/nachtgold/Ablaeufe.md`**; dieser Abschnitt wächst mit. **Für jeden Ablauf gilt der Entwurf dort, nicht eine bloße Umfärbung des alten Screens.**

**Stand (13. November):** Morgen-Tour (7.1), AyriAI (7.2) und Einstellungen (7.3) sind entworfen und können gebaut werden. App-Tour/Onboarding, Check-in, Wochenplan und Pause-Blatt hat der Nutzer zurückgestellt: Dort vorerst nur Farben und Flächen angleichen, nichts neu erfinden.

### 7.1 Morgen-Tour

**Zuerst lesen:** `Ablaeufe.md` (gemeinsame Sprache, Tabelle der sechs Blicke, Maße), `Bewegung.md` → „Abläufe“. Ansehen: `prototyp.html` (Mitteilung „Morgen-Tour“ neben „Heute“) und `components/MorgenTour/preview.html`. Referenz im Code: `MorningTour`, `FeelScale`, `SayLine`, `TourQuestion`, `TourChips`, `HeadNote` in `bundle.js`, Styles `ng-tour…`, `ng-feel…`, `ng-say…`.

**Was sich gegenüber der App ändert** (`Views/Premium/MorningTour/*`):

- **Sechs Blicke statt acht Seiten:** Nacht, Körper, Kopf, Gestern, Heute, AyriAI.
  - Die Begrüßungsseite entfällt (Gruß klein über dem ersten Satz).
  - Vitalwerte sind keine eigene Seite mehr, sondern eine Zeile beim Körper.
  - Die Stimmungsfrage hat ihren eigenen Blick „Kopf“ (vorher bei den Vitalwerten).
  - Die Seite „Soll AyriAI einschätzen?“ entfällt.
- **Nichts läuft von selbst weiter.** Kein Zeitgeber, keine Leiste, die sich füllt, keine Tipp-Zonen. Weiter nur über den goldenen Knopf, Zurück oben links, Schließen oben rechts ohne Rückfrage.
- **Jeder Blick beginnt mit einem Satz in Worten** (`line`, `accent`). Die Sätze kommen aus denselben Zuordnungen wie im Auftakt (§6); `MorningTourData` braucht dafür je Blick Satz und betontes Wort.
- **Fragen über die Gefühls-Skala** statt Karten mit Wort-Knöpfen. Wörter und Chips bleiben die aus `CheckInOptions`; gespeichert wird wie bisher in `CheckInEntry` (`source: "tour"`). Achtung Index: Die Skala zählt ab 0, `CheckInEntry` für Schlaf, Körper und Stimmung ab 1.
- **AyriAI startet von selbst,** sobald der Blick „Heute“ erreicht ist (`generate`). Am Ende „In den Tag“ (Gold) oder „Nachfragen“ (Glas, öffnet den AyriAI-Chat). Die Einschätzung liegt danach als erste Nachricht im Chat, der Orb trägt den Punkt.
- **Entfällt am Ende:** „Tag planen“, „Morgen vorbereiten“, Stand der Morgenroutine (macht der Tab „Tag“).
- **Einstieg:** Mitteilungs-Kapsel neben „Heute“ (`HeadNote`, gibt es als `todayNoteAside` schon) und die abschaltbare Automatik am Morgen nach dem Auftakt.
- **Urlaub** (`skipsQuestions`): ohne Fragen und ohne die Blicke Kopf und Gestern.

**Bitte einschätzen:** Reicht die Zeit von „Heute“ bis zum letzten Blick für die KI-Antwort, oder soll sie schon mit dem Öffnen der Tour starten und beim Ändern von Antworten neu laufen?

### 7.2 AyriAI im Stil von Siri

Ersetzt das AyriAI-Blatt (`AskAyriView`, in Phase 2 nur teilweise umgestellt). **Zuerst lesen:** `Ablaeufe.md` → „AyriAI“ (was man sieht, Tabelle der Zustände, Regeln), `Bewegung.md` → „AyriAI“. Ansehen: `prototyp.html` (Orb oben rechts) und `components/AyriAI/preview.html`. Referenz: `AyriChat` in `bundle.js`, Styles `ng-ayri…`.

- **Kein Blatt mehr.** AyriAI ist eine Ebene über allem: Die Seite dahinter bleibt stehen, wird dunkel und unscharf.
- **Lichtrand um den ganzen Schirm** in den Tönen des Orbs, feine Linie plus weicher Schein, folgt den Ecken des Geräts.
  - In SwiftUI: `AngularGradient` als Strich eines `RoundedRectangle` (Eckradius des Displays, `.continuous`), darüber dieselbe Form mit `blur`; die Drehung über den Startwinkel in einer `TimelineView`.
  - Ab iOS 26 prüfen, ob sich der Rand mit dem Glas des Eingabefelds verträgt.
- **Zustände** ruhig, hört zu, denkt nach, antwortet: Der Lichtrand zeigt sie (Tempo und Stärke laut Tabelle). „Hört zu“ hängt am vorhandenen Diktat.
- **Eingabefeld aus Glas unten** mit eigenem feinen Lichtrand (ersetzt `VelaBorderBeam`): Orb, Text, Mikrofon; mit Text wird das Mikrofon zum goldenen Senden-Knopf. Über der Tastatur mitführen.
- **Verlauf:** Frage groß ohne Blase, Antwort als Material-Karte, ältere Paare treten zurück. Antworttext erscheint Wort für Wort (passt zu `streamJSON`).
- **Einschätzung des Tages** bleibt die erste Karte mit „Neu“.
- **Entfällt:** der Avatar `VelaBotAvatar` im Leerzustand, Blasen, das Blatt mit Griff.

### 7.3 Einstellungen

Ersetzt `AppSettingsView` (eine lange Seite mit zwölf Gruppen). **Zuerst lesen:** `Ablaeufe.md` → „Einstellungen“ (Startseite, Tabelle der acht Bereiche, Regeln, was sich ändert), `Bewegung.md` → „Einstellungen“. Ansehen: `prototyp.html` (Profilbild oben rechts) und `components/Einstellungen/preview.html`. Referenz: `Settings`, `SetGroup`, `SetRow` in `bundle.js`, Styles `ng-pref…`.

- **Startseite:** Profil-Karte, Pause-Zeile, acht Bereiche in zwei Karten. Jede Bereichs-Zeile zeigt in der zweiten Zeile die Kurzfassung der Werte (Texte wie in `PAGES[…].sum`).
- **Jeder Bereich ist eine eigene Seite** im selben Fenster (von rechts herein, Zurück oben links). Der bisherige `focus` (`goals`, `sleep`, `calendar`) springt direkt in Ziele, Schlaf bzw. AyriAI und Kalender.
- **Zuordnung der alten Gruppen:**
  - Ziele → Ziele (dazu Trainingsziele/Archiv aus „Training“)
  - Schlaf → Schlaf
  - Abläufe + Tag abschließen + Wochenend-Modus → Tag und Abläufe
  - Training → Training (dazu „Bildschirm an beim Training“ und neu Maximalpuls)
  - Mitteilungen → Mitteilungen („Los-Check“ heißt „Losgehen“, „Abendroutine“ heißt „Abend“)
  - Kalender & AyriAI → AyriAI und Kalender
  - Datenquelle → Datenquellen
  - Hilfe → Hilfe und Info
- **Entfällt:** „Abend-Intro automatisch“ und „Allgemein → Bereiche anpassen“. Bitte melden, falls „Bereiche anpassen“ noch gebraucht wird (AyriAge, Körperdaten).
- **Neu: Maximalpuls** unter Training. Der Wert fehlt bisher in der App (in Phase 3 als offen notiert); er speist die fünf Zonen.
- Pause, Profil, Schlüssel-Eingabe und Weckzeit-Wahl bleiben eigene Blätter mit ihrem bisherigen Inhalt, nur in Nachtgold-Flächen.

