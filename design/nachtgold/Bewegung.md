# Bewegung

Bewegung ist das halbe System. Zwei Charaktere, nie vermischt: **Inhalt gleitet aus** (`ease-luxe`, kein Überschwingen), **Glas federt** (`ease-spring`, leichtes Überschwingen).

## App-Start (Auftakt)

Der Auftakt (`LaunchSequence`) spielt, bis die Daten da sind, meist 5–10 s. Er zeigt nie Fortschritt und wiederholt nichts: Jedes Bild kommt einmal, und am Ende wird er zur Startseite. Ablauf, Regie und Gründe stehen im Baustein „App-Start“.

- **Lichtpunkt** (0–1,5 s): Punkt erscheint (900 ms, federt auf 1,3 und zurück), ein Ring läuft von ihm bis zum Rand des Zifferblatts (1 s, `ease-luxe`), der gepunktete Ring wächst von 0,9 auf 1 (1 s), die Wortmarke zieht ihre Laufweite von 0,9 em auf 0,46 em zusammen (760 ms). Das Plasma blendet wie immer in 1,8 s ein.
- **Gruß** (1,5–2,6 s): Wortmarke hebt 10 pt ab und blendet aus (420 ms). Die Striche laufen im Uhrzeigersinn ein, je 11 ms versetzt. Der Gruß kommt Wort für Wort 16 pt von unten (760 ms, je 90 ms versetzt).
- **Wert:** Der Punkt auf dem Ring springt auf (620 ms, `ease-spring`), ein Ring läuft einmal von ihm weg (1,1 s). Die fünf Striche um ihn färben sich im Ton. Der alte Wert geht 12 pt nach oben weg (260 ms), der neue kommt 14 pt von unten (620 ms, 140 ms später). Das Plasma gleitet in den Ton.
- **Zeile unter dem Ring:** blendet mit „Lesen“ ein (600 ms); ein neuer Text kommt 6 pt von unten (520 ms).
- **Übergabe** (1,15 s): Gruß und Wert gehen 10 pt nach oben weg (320 ms). Striche und Ring des Auftakts blenden in 520 ms aus, das Zifferblatt der Startseite blendet an derselben Stelle in 520 ms ein und zündet wie beim Eintritt. Die Punkte verlöschen in dem Moment, in dem der Lauf der Striche sie erreicht (380 ms + 17 ms je Strich). Kopf, Karten und Tab-Leiste folgen dem normalen Eintritt.
- **Haptik:** je Wert `soft`, bei der Übergabe `success`.
- **Bewegung reduzieren:** nur Blenden (160 ms), kein Gleiten, kein Ring; Lichtpunkt und Gruß dauern zusammen 1 s.

## Eintritt einer Ansicht

- Das Plasma blendet in 1,8 s ein.
- Inhalte gleiten 22 px hoch und blenden ein, `dur-enter` mit `ease-luxe`, nacheinander im Abstand von `stagger` (Titel, AyriAI, Zifferblatt, Karten, …).
- Zifferblatt: Striche leuchten mit `stagger-tick` auf, die Zahl zählt in `dur-count` hoch (exponentielles Ausgleiten), dann erscheint der Leuchtpunkt.
- Balken, Phasen und Faktoren füllen sich in `dur-fill`, die Chart-Linie zeichnet sich in `dur-draw` mit `ease-travel`.
- Tab-Leiste und Glas-Knöpfe kommen zuletzt.
- Nach dem Eintritt fallen alle Verzögerungen weg, damit spätere Wechsel sofort reagieren.

## Berührung

- Karten und Zifferblatt sinken auf 0,975 (`dur-press`) und gleiten zurück.
- Glas wächst auf 1,06 und federt zurück (`dur-spring`, `ease-spring`); Play-Knöpfe sinken auf 0,9.
- Tab-Wechsel: Die Linse gleitet mit `ease-lens`, dehnt sich dabei kurz (1,16 × 1,1) und hellt auf (`lens-lit`). Zum Bereichswechsel selbst siehe „Bereich wechseln“ unten.
- Chart abfahren: Punkt, Haarlinie und Schild gleiten in 220 ms mit; nach dem Loslassen bleibt der Wert 1,1 s stehen.
- Das Plasma kippt unter dem Zeiger und glüht an der Berührungsstelle auf.

## Bereich wechseln (Tab-Leiste)

Gesteuert von `TabStage`, die jeden Bereich in einer eigenen Ebene hält. Richtung = Reihenfolge der Tabs (nach rechts: +1, nach links: −1).

- **Alter Bereich:** gleitet 22 px gegen die Richtung, sinkt auf 0,985 und blendet aus – 300 ms, `cubic-bezier(.4, 0, 1, 1)`. Danach wird er unsichtbar und nimmt keine Berührung mehr an.
- **Neuer Bereich:** kommt 34 px aus der Richtung und blendet ein – 560 ms, `ease-luxe`. Gleichzeitig steigen seine Blöcke 16 px auf und blenden ein (640 ms, `ease-luxe`), Kopf zuerst, dann je Block 55 ms später (bis 330 ms).
- **Ring:** Der Ring oben im Bereich baut sich neu auf – die Striche leuchten nacheinander (je 17 ms), dann Marke und Punkte.
- **Plasma:** gleitet in den Ton des Bereichs (Kupfer, Grün, Ton der Tageszeit, auf „Heute“ der Erholungston), ohne Sprung.
- **Linse** der Tab-Leiste gleitet wie oben; Haptik leicht.
- Alter und neuer Bereich überlappen sich etwa 300 ms – es gibt keinen leeren Moment.
- **Bewegung reduzieren:** sofortiger Wechsel, kein Gleiten, keine Kaskade; das Plasma wechselt den Ton trotzdem weich.

## Kontext

- **Scrollen:** Großer Titel klappt in die Leiste ein, die Scroll-Kante blendet ein, das Plasma dimmt auf bis 50 % und neigt sich leicht.
- **Blatt öffnen** (kurze Details ohne eigene Seite): Blatt gleitet in `dur-sheet` herein; die Inhaltsebene weicht auf 0,93 zurück und rundet sich; das Plasma nimmt den Ton der Messgröße an, wird ruhiger (0,55) und gedimmt; Tab- und Live-Leiste gleiten weg.
- **Training läuft:** Plasma wird kupfern, fließt schneller (2,3) und pulsiert im Herzschlag; die Live-Leiste gleitet über die Tab-Leiste; Fortschritt und Ring laufen linear.

## Schieben zum Starten

- Ein Training startet nur per Schieber, wie beim Entsperren. In Ruhe wandert ein Lichtlauf durch den Text (2,8 s, in Schieberichtung).
- Der Knopf folgt dem Finger ohne Verzögerung und wächst auf 1,06; eine goldene Spur füllt sich hinter ihm, der Text blendet aus und weicht mit.
- Auf der Startseite heizt sich das Plasma mit: Es wird mit dem Weg heller (bis +35 %), schneller und kupferner – das Training kündigt sich an, bevor es läuft.
- Einrasten ab 86 % (oder schneller Wurf über die Hälfte): Rille leuchtet kurz golden, nach 260 ms startet das Training, Play blendet in Stop über. Loslassen davor: Knopf federt mit `ease-spring` zurück.
- Antippen stupst den Knopf 26 px an und federt zurück – zeigt die Richtung, startet nichts.

## Aufklappen

- Eine Listenzeile öffnet sich über `grid-template-rows` von 0fr auf 1fr in `dur-expand` mit `ease-luxe`; immer nur eine Zeile ist offen, die vorige schließt gleichzeitig.
- Mit dem Öffnen: Zeilengrund `row-open`, Haarlinien daneben verschwinden, der Wert rückt 44 px zur Seite, das i federt nach 150 ms aus 0,55 herein.
- Der Graph zeichnet sich bei jedem Öffnen neu (1,15 s, `ease-travel`); Band und Fläche blenden mit.
- Beim Schließen blendet der Inhalt aus, während die Zeile zuklappt; erst danach wird der Graph entfernt.
- Drücken: Zeile sinkt auf 0,985 und hellt auf `fill-faint` auf.

## Zoom zur Detailseite

Der wichtigste Übergang: Er soll sich anfühlen, als würde man die Zeile selbst groß ziehen.

| Zeit | Öffnen (`dur-zoom` 620 ms, `ease-zoom`) |
| --- | --- |
| 0 ms | Zeile verschwindet, an ihrer Stelle liegt die Seite im Zeilenrechteck (Radius 20) |
| 0–100 ms | gemeinsame Elemente blenden in ihre Zielform über, der Rest der Zeile bis 150 ms aus |
| 0–620 ms | Ausschnitt wächst auf den Bildschirm, Titel, Zahl, Einheit, Status, Balken und Graph fliegen an ihre Plätze; Startseite sinkt auf 0,95 und rundet sich |
| 0–420 ms | Unschärfe `blur-zoom` und Grund `zoom-page` werden stufenlos stärker – die Startseite vereist, das Plasma glüht durch |
| 170 ms + 45 ms je Element | Zurück-Knopf, Kicker, Notiz und Inhalt gleiten 14 px hoch und blenden ein (500 ms) |

- **Schließen** (`dur-unzoom` 540 ms): Inhalt der Seite blendet in 140 ms aus, gemeinsame Elemente fliegen zurück, Unschärfe löst sich ab 150 ms, die Zeile blendet ab 200 ms wieder ein. Die Lage der Zeile wird beim Schließen neu gemessen.
- **Wischen:** Die Seite hängt am Finger, schrumpft bis 0,7 und rundet sich auf 42; die Startseite kommt näher (0,95 → 0,97). Loslassen ab 20 % Weg oder schnell → Schließen aus genau dieser Lage; sonst federt sie in 440 ms zurück.
- Das Plasma wechselt mit dem Öffnen in den Ton des Werts und wird ruhiger (0,55); Tab-Leiste und Glas-Knöpfe gehen weg und kommen beim Schließen zurück.

### Aus dem Zifferblatt (Bereichsseiten)

- Ist die Quelle selbst das geteilte Element (das Zifferblatt), wächst die Seite als **vereister Kreis** aus ihm: Der Ausschnitt beginnt rund (Radius = halbe Größe) und öffnet sich zum ganzen Bildschirm, während das Zifferblatt an seinen Platz oben fliegt (280 → 252 px) und das Label im Auge überblendet („Erholung“ → „Hoch“).
- Das Plasma nimmt den Ton des Bereichs an (Erholung `plasma-jade`), wird ruhiger und etwas heller.
- Nach der Ankunft baut sich die Seite auf: Satz unter dem Zifferblatt, Zonen-Skala (Punkt gleitet auf den Wert), Zusammensetzung (Bausteine nacheinander, dann beißt der Abzug zu und die Marke federt auf das Ergebnis), Verlauf (Balken wachsen). Die Kurve der Rechnung zeichnet sich erst, wenn ihre Erklärung aufgeklappt wird.
- Lange Seiten scrollen; der Titel blendet ab 46 px in die Leiste ein. Schließen über Zurück, Esc oder vom linken Rand wischen; nach unten wischen nur ganz oben.

### Aus einer Karte (Schlaf, Belastung)

- Die Karte selbst wächst zur Seite (Radius 26 → 0). Nur was auf beiden Seiten steht, fliegt: Label → Titel, Wert → große Schlafdauer, „Score 86“ → Kapsel, Phasenleiste → unter die Nachtlinie.
- Alles andere kommt erst danach: Die Nachtlinie zeichnet sich von links nach rechts (1,8 s, `ease-travel`), die Fläche darunter dunkelt nach, Satz und Legende blenden ein.
- Belastung genauso: „8,7“ an seinen großen Platz, „Ziel 12–15“ in die Kapsel, die Wochenbalken der Karte blenden aus. Danach zeichnet sich die Tageskurve, das Training leuchtet auf, zuletzt der Punkt bei jetzt; das Plasma wird `plasma-copper`.
- Regel: Neue Inhalte erscheinen nie verkleinert im wachsenden Ausschnitt, sondern erst, wenn er steht.
- Text fliegt gleichmäßig skaliert (keine Verzerrung), Balken und Graph dürfen sich strecken. Kurze Überblendung (100–150 ms), damit nichts doppelt zu sehen ist.

## Trainingsbereich

Jeder Wechsel hat einen Ort: Was man antippt, wird zur nächsten Ansicht. Der bisherige Bildschirm bleibt stehen, bis der neue angekommen ist.

### Seiten über dem Tab

- **Zoom aus der Zeile:** Alle Workouts (aus der Karte „Zuletzt“), ein Workout (aus seiner Zeile), eine Übung (aus ihrer Satzzeile oder der Liste in „Entwicklung“), Entwicklung (aus ihrem Link), Vorlagen (aus dem Vorlagen-Abschnitt) und der Zielplan (aus der Zielkarte) wachsen per `ZoomTransition` aus dem Element, das man angetippt hat. Der Titel fliegt an seinen Platz als großer Titel („Push“ aus der Zeile wird „Push“ über der Seite), die Ansicht dahinter weicht auf 0,95 zurück und vereist.
- **Seiten stapeln sich:** Aus einem Workout in eine Übung zoomt die nächste Seite aus der Zeile der vorigen; Zurück, Esc oder vom linken Rand wischen schließt immer nur die oberste.
- **Aufbau nach dem Ankommen:** Die ersten Blöcke gleiten gestaffelt 14 px hoch (ab 170 ms, 45 ms Abstand). Danach zeichnen sich Pulslinien (1,1 s, `ease-travel`), Zonenbalken füllen sich von links (je 60 ms versetzt), Wochen- und Planbalken wachsen von unten (je 32 ms), die Route wischt von links nach rechts (1,3 s). Das passiert einmal beim Öffnen, nie beim Scrollen.
- Tab-Leiste und Glas-Knöpfe gleiten weg, solange eine Seite offen ist.

### Trainingsfenster

- **Öffnen:** Das Fenster gleitet von unten herein (520 ms, `ease-luxe`). Tab-Leiste und Glas-Knöpfe gehen weg, das Plasma dahinter wird `copper` (0,42) und pulsiert, sobald ein Puls da ist.
- **Aus der Kachel:** In „Training starten“ wächst der nächste Bildschirm aus der Kachel, die man antippt (560 ms, `ease-zoom`): Laufen → Einrichtung, Push → Kraft-Live, Nachtragen → Nachtragen. Der Name der Kachel fliegt in den Kopf, die Auswahl tritt auf 0,94 zurück und blendet aus. Zurück schrumpft der Bildschirm in genau diese Kachel (520 ms), die Auswahl steht wieder an der Stelle, an der man sie verlassen hat.
- **Seitlich:** Ohne Kachel schiebt sich der nächste Bildschirm von rechts herein, der vorige weicht um ein Viertel nach links und dunkelt ab (520 ms): Ziel-Einheit geschafft → Abschluss, Training übernehmen → Abschluss.
- **Start:** Aus dem Startknopf öffnet sich ein schwarzer Kreis über den ganzen Schirm (620 ms, `ease-travel`), darin steht schon die erste Ziffer des Countdowns.
- **Countdown:** Ziffern kommen dünn herein, ein Kranz aus Teilstrichen läuft leer, bei „Los“ füllt ein Kupferkreis den Schirm (520 ms). Live blendet darüber ein und setzt sich von 1,04 auf 1 (520 ms).
- **Live:** OLED-schwarz. Bewegt sich nur, was echt ist: Herz und Puls-Punkt im Takt der bpm, Fortschritt linear, die Arbeitsphase wechselt die Farbe nach `copper-light`. Pause dimmt den Hauptwert, ein Split-Toast steht 4 s.
- **Beenden:** Nach dem Halten tritt Live zurück (auf 0,92, 380 ms) und der Abschluss baut sich auf: Kopf, Zahl, Satz und Werte gleiten nacheinander 26 px hoch (70 ms Abstand), der Hauptwert zählt hoch (950 ms), der Sichern-Knopf kommt zuletzt von unten. Eine Rückfrage („Verwerfen?“) erscheint erst, wenn der Abschluss steht.
- **Sichern:** Das Fenster gleitet nach unten weg (420 ms), das neue Workout erscheint oben in „Zuletzt“ und leuchtet einmal golden.
- **Ziel anlegen:** Formular → Plan wird erstellt → Plan blenden ineinander und steigen 16 px.
- **Minimieren:** Das Fenster gleitet nach unten weg (480 ms), die Live-Leiste erscheint über der Tab-Leiste – auf jedem Tab. Tippen öffnet das Fenster wieder.
- **Halten zum Beenden:** Ein Ring füllt sich in 0,8 s in Gold, die Haptik steigt an und endet rigid. Der Finger darf dabei etwas wandern; erst 36 px vom Startpunkt bricht das Halten ab. Entsperren genauso, 1 s.
- **Haptik:** Satz fertig kräftig; Intervall- oder Phasenwechsel 2 × mittel (auch gesperrt); Bestwert Erfolg; Split kurz doppelt; Countdown je Sekunde kurz.
- **Bewegung reduzieren:** Bildschirme wechseln ohne Übergang, Seiten blenden nur über, Linien und Balken stehen sofort fertig, kein Konfetti.

### Training: Ausdruck

- **Form der Einheit:** Die Balken steigen beim Öffnen von unten (760 ms, je Balken 26 ms später). Beim Schieben leuchten die Belastungen nacheinander auf (Deckkraft 0,62 → 1, Kupferschein), der Kupferschein der Bühne wird heller (0,4 → 1).
- **Wochenring:** wie das Zifferblatt auf „Heute“ – die Striche leuchten nacheinander bis heute (je 17 ms), dann Marke und Punkte der Einheiten.
- **Weg zum Ziel:** Der gegangene Teil wächst (1,4 s, `ease-luxe`), danach erscheint der goldene Punkt „du bist hier“.
- **Moment:** Ein Lichtschein läuft einmal schräg über die Karte (1,8 s, nach 0,5 s). Im Abschluss steigen die Momente auf (760 ms), und die große Zahl glänzt einmal golden (2,4 s).
- **Heute aufklappen:** Der Pfeil dreht sich (420 ms, Feder), der Inhalt öffnet sich (560 ms, `ease-luxe`) und blendet nach 140 ms ein, die Zahl wächst von 34 auf 58 px, ein Kupferschein erscheint hinter der Einheit. Danach gleitet die Seite so weit, dass der Schieber über der Tab-Leiste steht. Zuklappen kehrt es um.
- **Mitteilung:** Die Kapsel „Training erkannt“ fällt beim Öffnen des Tabs leicht von oben ein (640 ms, Feder, nach 380 ms).

### Ernährung

- **Fenster „Essen erfassen“:** gleitet von unten herein wie das Trainingsfenster (520 ms); das Plasma bleibt `leaf` (0,6).
- **Aus der Kachel:** Foto, Barcode, Sprechen, Schnell und jedes Lebensmittel wachsen aus ihrer Kachel oder Zeile (560 ms), der Name fliegt in den Kopf; zurück schrumpft der Bildschirm wieder hinein.
- **Erkennung:** Nach dem Auslösen (der Auslöser sinkt auf 0,84) tritt die Kamera auf 0,92 zurück, das Ergebnis setzt sich mit gestaffelten Blöcken. Bis zur Erkennung steht ein ruhiger Platzhalter, danach zählen die Kalorien hoch (700 ms). Die Scanlinie im Barcode-Rahmen gleitet in 1,5 s auf und ab, sonst bewegt sich in der Kamera nichts.
- **Hinzufügen:** Das Plus wird zum Haken in `leaf` (Haken springt einmal auf, 420 ms), die Leiste unten zählt mit. Schließt das Fenster, gleitet die Kalorienzahl im Tab vom alten zum neuen Wert (900 ms), Tagesbalken und Makroleisten wachsen mit (700 ms). Eine Bestätigung mit „Rückgängig“ steigt über der Tab-Leiste auf (520 ms) und geht nach 4,6 s.
- **Seiten:** Mahlzeit, Nährwerte und Verlauf zoomen aus ihrer Zeile bzw. Karte wie die Trainingsseiten; Mahlzeitname und Kalorien fliegen in Titel und Zahl, die Makronamen in die Zeilen der Seite Nährwerte.
- **Tag wechseln:** Die Zahl gleitet zum Wert des gewählten Tags, Balken passen ihre Länge an; nichts blendet aus.
- **Wasser:** Ein Glas füllt sich von unten (520 ms), das nächste leere ist gestrichelt.

### Tag

- **Tagesring:** Striche leuchten nacheinander bis jetzt (je 17 ms) im Ton ihrer Tageszeit, danach Marke und Termine. Neue Tageszeit: der Ring baut sich neu auf. Nach dem Wecker leuchten die Sterne nacheinander auf (je 110 ms). Ist eine Phase fertig, läuft ein Schein in Jade um den Ring (1,4 s).
- **Schritt fertig:** Knoten in Jade, federt (0,6 → 1,14 → 1, 480 ms), Haken zeichnet sich (380 ms), Ring nach außen (1,3 s). Die Linie wächst (700 ms, nach 120 ms), der Schritt klappt zu, der nächste auf (520 ms), der Inhalt blendet nach 140 ms ein. Haptik doppelt kurz; ist die Phase fertig, leuchtet die Karte oben und die Haptik ist länger.
- **Tageszeit wechselt:** Gruß blendet über (420 ms), die große Zeit tauscht an Ort und Stelle, die Schritte gleiten aus der Richtung der Tageszeit (480 ms), das Plasma wechselt den Ton.
- **Abhaken:** Kreis füllt sich in Jade und federt (460 ms), Haken (360 ms), Strich (380 ms); die Zeile gleitet ans Ende (FLIP, 460 ms).
- **Termin ziehen (Planer):** Maus nach 4 px, Finger nach 260 ms Halten. Der Termin hebt sich (1,03, goldener Rand, Schatten), rastet in 15 min mit leichter Haptik, folgt mit 90 ms; Zielspalte und Tageskopf hellen auf. Am oberen und unteren Rand scrollt die Seite mit. Loslassen setzt ab, Haptik doppelt.
- **Neu per Sprechen:** Felder füllen sich im Abstand von 140 ms und leuchten kurz golden auf.
- **Wecker stellen:** Goldener Knopf und bestätigte Zeile tauschen an Ort und Stelle; der Gruß wird „Gute Nacht“.
- **Uhrzeit (nur Prototyp):** Das Feld springt aus dem Kopf (380 ms, 0,96 → 1).

## Nie

- Nichts bewegt sich nur, weil gescrollt wird, außer Titel, Kante und Plasma.
- Kein Hüpfen von Inhalt, kein Kippen von Karten, kein Glanz, der über Flächen wischt. Einzige Ausnahme ist der Lichtlauf im Text eines Schiebers.
- Keine Ladeschleifen als Deko. Auch der Start der App hat keine: Der Auftakt zeigt Inhalte, nie Fortschritt.
- Kein Seitenwechsel ohne räumlichen Bezug: Eine Detailseite kommt immer aus dem Element, das sie geöffnet hat.
- Bei „Bewegung reduzieren“ steht alles in seinem fertigen Zustand.
