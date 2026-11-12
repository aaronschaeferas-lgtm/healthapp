# Abläufe

Abläufe sind geführte Wege durch die App, die über einem Tab liegen: Morgen-Tour, App-Tour, Check-in, Wochenplan, Pause, Einstellungen und der AyriAI-Chat. Diese Seite beschreibt ihre gemeinsame Sprache und jeden Ablauf einzeln. Der Start der App (Auftakt) steht im Baustein „App-Start“.

Stand: **Morgen-Tour**, **AyriAI** und **Einstellungen** sind entworfen. App-Tour, Check-in, Wochenplan und Pause sind zurückgestellt.

## Gemeinsame Sprache

1. **Ein großer Satz führt.** Jede Ansicht eines Ablaufs beginnt mit einem Satz in Worten (`SayLine`, 34 pt, fett), ein Wort leuchtet im Ton. Der Satz sagt, was die Werte bedeuten; die Werte selbst stehen darunter in einer Karte. Dieselbe Sprache wie im Auftakt.
2. **Nichts läuft von selbst weiter.** Kein Zeitgeber, kein Fortschritt, der sich füllt. Weiter geht es nur mit dem goldenen Knopf unten. Die Striche oben zeigen den Ort, nicht die Zeit.
3. **Eine goldene Aktion je Ansicht,** immer unten: „Weiter“, am Ende die Aktion des Ablaufs.
4. **Fragen mit Wörtern, nie mit Zahlen.** Wie man sich fühlt, wählt man auf der Gefühls-Skala (`FeelScale`): eine Zeile aus Wörtern, eine Glas-Linse gleitet auf die Wahl. Mehrfachauswahl sind Chips.
5. **Antworten sind sofort gespeichert.** Schließen verliert nichts, deshalb fragt Schließen nicht nach.
6. **Jeder Blick hat seinen Ton.** Das Plasma des Ablaufs wechselt mit der Ansicht (Nacht `moon`, Körper `jade`, Kopf `dawn`, Training `copper`, AyriAI Gold).
7. **Ein Ablauf ist ein Fenster.** Er gleitet von unten über den Tab (wie das Trainingsfenster), Tab-Leiste und Schnellzugriff gehen weg. Oben links Zurück (ab dem zweiten Blick), in der Mitte die Striche, oben rechts Schließen – alle drei aus Glas.

## Morgen-Tour

`MorningTour({ open, data, answers, skipQuestions, onAnswers, onClose })`. Sechs Blicke auf den Morgen, etwa zwei Minuten. Sie zeigt die Nacht und den Körper, fragt nach dem Gefühl dazu und endet mit der Einschätzung von AyriAI.

### Wie man hineinkommt

- **Mitteilung neben „Heute“** (`HeadNote`, Symbol Sonnenaufgang, Ton `dawn`): steht morgens, solange die Tour heute nicht gesehen wurde. Antippen öffnet das Fenster.
- **Automatik** (abschaltbar in den Einstellungen): Beim ersten Öffnen am Morgen gleitet die Tour nach dem Auftakt von selbst herein.
- Später am Tag gibt es die Tour nicht mehr; die Fragen holt dann der Check-in nach.

### Die sechs Blicke

| Blick | Ton | Satz (Beispiel) | Karte | Frage |
|---|---|---|---|---|
| Nacht | `moon` | „Du hast **tief** geschlafen.“ | Schlafdauer groß, Phasenleiste, Tiefschlaf · Bedarf · Im Bett, Hinweis zur Bettzeit | „Wie erholt bist du aufgewacht?“ Mies · Unruhig · Okay · Gut · Tief; dazu Chips: Nachts aufgewacht, Schwer eingeschlafen, Zu früh wach |
| Körper | `jade` | „Dein Körper ist **erholt**.“ | Erholung groß mit Status, drei Bausteine (HRV, Ruhepuls, Schlaf), Zeile zu den Vitalwerten (Auffälliges in `alert-light`) | „Wie fühlt sich dein Körper an?“ Erschöpft · Müde · Okay · Gut · Top; dazu „Muskelkater?“ Keiner · Beine · Oberkörper · Rücken |
| Kopf | `dawn` | „Und wie geht es dir im **Kopf**?“ | keine | Stimmung: Gereizt · Gedrückt · Neutral · Gut · Super. Anspannung: Gar nicht · Etwas · Deutlich · Stark |
| Gestern | Gold | „War gestern etwas **anders**?“ | Chips in drei Gruppen: Konsum, Abend, Zustand | Mehrfachauswahl, nichts ist Pflicht |
| Heute | `copper` | „Heute ist Platz für **Intervalle**.“ | Ziel der Belastung groß, darunter Training, Termine, Wetter als Zeilen | keine |
| AyriAI | Gold | „Grünes Licht für **Intervalle**.“ | Einschätzung als Text, drei Punkte für den Tag, darunter „Das ist eingeflossen“ mit den Antworten und „Ändern“ | keine |

- Im **Urlaub** (`skipQuestions`) entfallen alle Fragen und die Blicke Kopf und Gestern: vier Blicke.
- **Fehlen Daten** (keine Nacht aufgezeichnet), sagt das der Satz („Von heute Nacht gibt es keine Daten.“), die Karte entfällt, die Frage bleibt.
- Der Satz kommt aus den Daten, nach den Regeln des Auftakts: in Worten, ein betontes Wort, auch Schlechtes freundlich („Deine Nacht war kurz.“).

### AyriAI am Ende

- AyriAI beginnt zu schreiben, sobald der Blick „Heute“ erreicht ist. Auf dem letzten Blick ist die Einschätzung dann meist schon da. Die frühere Frage „Soll AyriAI einschätzen?“ entfällt.
- Solange sie schreibt: Der Orb pulsiert, der Satz heißt „Ich schaue mir **alles** an.“, darunter drei ruhige Punkte. Der goldene Knopf ist so lange gedimmt.
- Unten zwei Wege: **„In den Tag“** (Gold) schließt die Tour. **„Nachfragen“** (Glas) schließt sie und öffnet den AyriAI-Chat.
- Die Einschätzung liegt danach als erste Nachricht im Chat, der Orb oben rechts trägt den goldenen Punkt. Die Mitteilung neben „Heute“ verschwindet.

### Was entfällt

- Seiten, die von selbst weiterlaufen, und die Leiste, die sich dabei füllt.
- „Überspringen“ mit Rückfrage: Schließen genügt, die Antworten bleiben.
- Die Begrüßungsseite: Der Gruß steht klein über dem ersten Satz, begrüßt hat schon der Auftakt.
- Vitalwerte als eigene Seite: Sie stehen als Zeile beim Körper.
- „Tag planen“ und „Morgen vorbereiten“ am Ende: Das übernimmt der Tab „Tag“.

### Maße

- Fenster: Kopf 54 pt vom oberen Rand, Glas-Knöpfe 44 pt. Inhalt beginnt bei 122 pt, Rand 16 pt, Abstand 14 pt, unten 132 pt frei für den Knopf. Inhalt scrollt, wenn er nicht passt, und läuft oben und unten weich aus.
- Striche: 22 × 3 pt, der aktuelle 34 pt breit im Ton, erledigte in `ink-soft`.
- Karten: Material, Radius `radius-card`, innen 18 / 16 pt. Große Zahl 52 pt dünn.
- Gefühls-Skala: 52 pt hoch, Linse 44 pt, Wörter 12,5 pt halbfett.
- Knopf unten: 58 pt hoch, 34 pt über dem Rand.

## AyriAI

`AyriChat({ open, onClose, messages, suggestions, reply })`. AyriAI ist kein Blatt und keine eigene Seite, sondern eine Ebene über allem, im Stil von Siri. Sie öffnet über den Orb oben rechts, von jedem Tab aus.

### Was man sieht

- **Lichtrand.** Um den ganzen Schirm läuft ein Rand aus Licht in den Tönen des Orbs (Gold, Kupfer, Jade, Mond): eine feine Linie (2,5 pt) und dahinter ein weicher Schein. Die Farben wandern langsam im Kreis. Der Rand folgt den Ecken des Geräts.
- **Die Seite dahinter** bleibt stehen, wird dunkel (`rgba(12, 10, 8, .56)`) und unscharf (22 pt). Man sieht, wo man herkommt.
- **Oben** links klein „AyriAI“, rechts der Glas-Knopf zum Schließen, an der Stelle des Schnellzugriffs.
- **Unten das Eingabefeld** aus Glas (58 pt hoch, 30 pt über dem Rand) mit eigenem feinen Lichtrand: Orb, „Frag AyriAI“, rechts das Mikrofon. Sobald Text da ist, wird das Mikrofon zum goldenen Senden-Knopf.
- **Vorschläge** als Glas-Kapseln in einer Zeile über dem Feld, seitlich scrollbar. Sie verschwinden, sobald man tippt, spricht oder AyriAI arbeitet.
- **Der Verlauf** steht über dem Feld, das Neueste unten. Eine Frage steht groß und ohne Blase (24 pt, fett), darunter die Antwort als Karte auf Material mit kleinem Orb. Ältere Paare treten zurück (46 %).
- **Die Einschätzung des Tages** ist die erste Karte: kleine Zeile mit Uhrzeit, „Neu“ in Gold, Titel, Text, feiner Goldrand.

### Zustände

| Zustand | Lichtrand | Unten |
|---|---|---|
| Ruhig | Farben wandern langsam (9 s je Umlauf), Schein bei 70 % | Eingabefeld, Vorschläge |
| Hört zu | Schein breiter (30 pt) und atmet (0,9 s) | Sieben Balken schwingen, „Ich höre zu“, Mikrofon gefüllt; nochmal tippen bricht ab |
| Denkt nach | Farben wandern schnell (2,6 s), Schein voll | Orb im Feld pulsiert; im Verlauf die Kapsel „AyriAI denkt nach“ mit drei Punkten |
| Antwortet | Schein bei 85 %, beruhigt sich | Der Text der Antwort erscheint Wort für Wort |

### Regeln

- Der Lichtrand ist die einzige Dauerbewegung der App außer dem Plasma und dem Live-Puls. Er läuft nur, solange AyriAI offen ist.
- Kein Gold als Fläche außer dem Senden-Knopf: Er ist die eine goldene Aktion.
- Schließen: Glas-Knopf, Tipp auf die dunkle Fläche oder Esc. Der Verlauf bleibt erhalten.
- Öffnen nimmt den goldenen Punkt am Orb weg.
- Kommt AyriAI aus einem Ablauf („Nachfragen“ in der Morgen-Tour), steht dessen Einschätzung schon als erste Karte da.
- VoiceOver: Der Verlauf ist eine Live-Region; neue Antworten werden vorgelesen, der Lichtrand ist Dekoration.
- Bei „Bewegung reduzieren“ steht der Lichtrand, Antworten erscheinen auf einmal.

## Einstellungen

`Settings({ open, onClose, profile, values, onChange, onAction })`. Die Einstellungen öffnen über das Profilbild oben rechts als Fenster. Statt einer langen Liste gibt es eine Startseite und acht Bereiche.

### Startseite

1. **Profil-Karte:** Bild oder Initialen (56 pt), Name, „Profil und Körperdaten“.
2. **Pause:** eine eigene Zeile, weil sie alles andere betrifft. Läuft eine Pause, steht dort „Pause läuft · bis …“.
3. **Acht Bereiche** in zwei Karten. Jede Zeile zeigt Symbol im Ton, Namen und in der zweiten Zeile die **Kurzfassung der wichtigsten Werte** („4× Training · 10.000 Schritte“). So sieht man den Stand, ohne hineinzugehen.

| Bereich | Ton | Inhalt |
|---|---|---|
| Ziele | `copper` | Training pro Woche, Schritte am Tag, Zielgewicht (Stepper); Kalorien am Tag (führt zu Ernährung); Trainingsziele und Archiv |
| Schlaf | `moon` | Weckzeit automatisch oder fest; Grundbedarf (Stepper) |
| Tag und Abläufe | `dawn` | Morgen-Tour automatisch; Dankbarkeit abfragen; Wochenend-Modus |
| Training | `copper` | Trainingserkennung; Bildschirm an beim Training; Maximalpuls (Stepper) |
| Mitteilungen | Gold | Losgehen, Abend, Wochenplanung; Töne, Haptik |
| AyriAI und Kalender | Gold (Orb) | Kalender verbinden, Termintitel an AyriAI, Fokuszeiten eintragen; Schlüssel für Gemini und Claude |
| Datenquellen | `jade` | Google Health, Apple Health |
| Hilfe und Info | `moon` | App-Tour ansehen, Tipps und Erklärungen; Version, Hinweise zu Daten |

### Regeln

- **Jede Änderung gilt sofort.** Es gibt kein Speichern und keine goldene Aktion.
- **Eine Zeile, eine Sache.** Rechts steht genau eines: Wert mit Pfeil (führt weiter), Schalter oder Stepper. Verbundenes und Hinterlegtes steht in `jade-light`.
- **Erklärungen stehen unter der Karte,** nicht in der Zeile (`meta`, `ink-soft`), in ganzen Sätzen.
- **Das Plasma nimmt den Ton des Bereichs an,** ruhig (0,5) und langsam.
- **Bereich öffnen:** Die Seite kommt von rechts, Zurück oben links, Schließen oben rechts. `focus` springt direkt in einen Bereich, etwa aus „Wecker“ im Tab „Tag“ nach Schlaf.
- Zeilen 60 pt hoch, Symbolfeld 34 pt mit Radius 11, Trennlinie ab dem Text.

### Was sich gegenüber der App ändert

- Zwölf Gruppen auf einer Seite werden zu acht Bereichen mit eigener Seite.
- „Abend-Intro automatisch“ entfällt (der Tab „Tag“ führt abends selbst).
- „Allgemein → Bereiche anpassen“ entfällt: Die Seiten haben in Nachtgold einen festen Aufbau.
- Neu: Maximalpuls unter Training.

## Bausteine

- **Satz** (`SayLine`): großer Satz, Wörter kommen nacheinander, `accent` leuchtet im `tone`.
- **Gefühls-Skala** (`FeelScale`): drei bis fünf Wörter, Wert als Index. Antippen oder darüberziehen; links der Wahl füllt sich der Ton.
- **Frage-Karte** (`TourQuestion`): kleine Zeile, Frage, Skala, darunter beliebiger Inhalt (meist `TourChips`).
- **Chips** (`TourChips`): Mehrfachauswahl mit optionalem Titel.
- **Einstellungs-Zeile und -Karte** (`SetRow`, `SetGroup`): Symbol im Ton, Titel, zweite Zeile; rechts Wert, Schalter oder Stepper.
- **Mitteilung im Kopf** (`HeadNote`): Glas-Kapsel neben dem Titel eines Tabs, höchstens eine.
