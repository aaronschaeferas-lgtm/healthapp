# Tag

Der Tab „Tag“ im Nachtgold-System führt durch den Tag: morgens bis zur Tür, tagsüber von Termin zu Termin, abends bis ins Bett. Er zeigt immer nur die Tageszeit, die gerade dran ist, und darin den Schritt, der jetzt zählt. Überarbeitet am 8. November 2026. Dazu gehören die Seiten Termin, Kalender (mit Planer zum Verschieben) und Routinen und das Fenster „Neu“.

Durchspielbar ist der Tab auf der Seite **Tag** und im Prototyp über die Tab-Leiste. Antippe die Uhrzeit im Kopf, um den Tag zu simulieren (6:55, 8:05, 12:40, 17:54, 21:40). Jeder Screen hat eine eigene Vorschau in der Gruppe „Tag“.

## Struktur in fünf Sätzen

1. **Der Tab führt, statt aufzulisten.** Jede Tageszeit ist eine Folge von Schritten auf einer Linie. Offen ist nur der Schritt, der dran ist; ist er fertig, leuchtet sein Knoten in Jade, die Linie wächst und der nächste öffnet sich.
2. **Nur, was jetzt zählt.** Morgens: Erledigen, Einpacken, Losgehen und kurz, was heute im Kalender steht. Tagsüber: die Termine des Tages als Schritte, der nächste offen mit Weg, Mitbringen und Aktion, dazu Aufgaben. Abends: Tag abschließen, für morgen richten, vor dem Schlafen, Wecker. Andere Tage und der Monat liegen im Kalender.
3. **Der Tagesring gibt Gefühl und Orientierung.** Wie das Zifferblatt auf „Heute“: 270° vom Aufstehen bis ins Bett, die Striche leuchten bis jetzt im Ton ihrer Tageszeit (Apricot, Gold, Mond), die Marke mit Schein steht auf jetzt, Termine sind Punkte auf dem Ring. In der Mitte groß die eine Zeit, die gerade zählt: Losgehen, nächster Beginn oder ins Bett. Nach dem Wecker leuchtet der ganze Ring in Mond, Sterne erscheinen, „Gute Nacht“.
4. **Listen schreiben sich zum Teil selbst.** Zur Routine kommt, was der Tag verlangt: Laptop bei Bürotagen, Sportsachen bei Training, Bonusheft für den Zahnarzt, Regenjacke bei Regen; abends, was die Termine von morgen brauchen. Verschiebt man einen Termin, wandern seine Dinge mit.
5. **Planen heißt ziehen.** Im Kalender stehen drei Tage nebeneinander. Termine werden gehalten und gezogen (15-Minuten-Raster, auch auf einen anderen Tag), der untere Rand ändert die Dauer, alles mit „Rückgängig“.

## Funktionen

| Bereich | Funktion | Wo |
|---|---|---|
| Kopf | Gruß nach Tageszeit („Guten Morgen“, „Dein Tag“, „Guten Abend“, „Gute Nacht“), Datum, Uhrzeit | `DayTab` |
| Tagesring | Striche bis jetzt im Ton der Tageszeit, Termine als Punkte (vergangen gefüllt, der nächste mit goldenem Rand, Training `copper`), darunter Kapseln mit dem Anlass und dem Wetter; keine AyriAI-Zeile im Tab | `DayDial` |
| | Die eine Zeit: morgens Losgehen (Beginn − Weg − Puffer), tagsüber Losgehen bzw. Beginn bzw. „läuft bis“, abends ins Bett, nach dem Wecker die Weckzeit | `DayTab` |
| Morgens | ① Erledigen (Routine mit Bedingungen) ② Einpacken (immer dabei plus aus Terminen, Training, Wetter) ③ Losgehen | `DaySteps`, `CheckRow` |
| | „Weiter, Rest später“ schließt einen Schritt mit offenen Dingen (gestrichelter Knoten in `copper`) | `DaySteps` |
| | „Losgehen“ fragt nach, wenn noch etwas offen ist; danach Tagsüber mit „unterwegs“ | `DayArea` |
| | Heute im Kalender: Zeit, Art, Titel | `AgendaCard` |
| Tagsüber | Termine als Schritte; vergangene in Jade, der laufende mit Verlauf und „Danach …“, der nächste offen mit Weg, Losgehen, Mitbringen (Stand aus der Packliste) und einer Aktion | `DaySteps` |
| | Eine Aktion je Art: Route starten, Beitreten, Training öffnen | goldener Knopf im Schritt |
| | Aufgaben mit Frist, schnell hinzufügen | `TaskList` |
| Abends | ① Tag abschließen: drei Ringe „Termine, Training, Aufgaben“, offene Aufgaben erledigen oder „Auf Sa“ verschieben | `DayDone` |
| | ② Für Samstag richten (mit Wetter und erstem Termin von morgen) ③ Vor dem Schlafen ④ Schlafen gehen: Wecker stellen, danach Stepper in 15 min | `DaySteps` |
| Termine | Termin-Seite: Zeit, Ort mit Skizze und Weg, Mitbringen, Notiz, Dabei, Erinnerung, Bearbeiten, Löschen mit Rückgängig | `EventPage`, `PlaceMap` |
| Kalender | **Planen:** drei Tage, Stunden 7–24, Termine ziehen (Zeit und Tag), Dauer am unteren Rand, Überschneidungen nebeneinander mit `copper`-Rand, Jetzt-Linie | `Planner` |
| | **Monat:** Punkte je Tag, darunter der gewählte Tag; „Planen“ springt in den Planer ab diesem Tag | `CalendarPage` |
| Neu | Termin oder Aufgabe; „Sag oder schreib es einfach“ füllt die Felder | `NewEntry` |
| Routinen | Aufstehen, Puffer, Ins Bett, Wecker; Listen bearbeiten; was die App ergänzt | `RoutinesPage`, `EditList` |

## Regeln für Tag-Screens

- **Führen statt zeigen:** Pro Tageszeit eine Karte mit Schritten. Offen ist genau ein Schritt; die anderen sind eine Zeile mit Stand („3/5“, „in 55 min“). Wer einen anderen Schritt antippt, sieht hinein, ohne die Führung zu verlieren.
- **Nur die Phase von jetzt:** Keine Wochenleiste, kein Umschalter für Tageszeiten im Tab. Die Tageszeit folgt der Uhr und dem Losgehen.
- **Tageszeit als Licht:** Plasma, Ring, Knoten des aktuellen Schritts und Schein der Karte tragen den Ton der Phase (`dawn`, Gold, `moon`).
- **Erledigt ist Jade:** Haken, Knoten, Linie, Ringe, „unterwegs“, Wecker gestellt. Knapp ist `copper`, nie `alert`.
- **Eine Aktion in Gold je Ansicht,** immer im offenen Schritt: Losgehen, Route/Beitreten/Training öffnen, Wecker stellen. Der Ring hat keine Knöpfe.
- **Überschriften benennen:** „Bevor du losgehst“, „Termine heute“, „Bis zur Nacht“, „Heute“.
- **Texte:** Du-Form, kurz, kein Ausrufezeichen. Begründungen sagen, wofür („für Zahnarzt um 15:00“).

## Übergänge

- **Ansicht öffnen:** Wie auf „Heute“ leuchten die Striche nacheinander bis jetzt auf (je 17 ms), dann erscheinen Marke und Punkte. Abends nach dem Wecker leuchten die Sterne nacheinander auf.
- **Schritt fertig:** Der Knoten füllt sich in Jade und federt, der Haken zeichnet sich, ein Ring in Jade läuft nach außen (1,3 s). Die Linie zum nächsten Knoten wächst (700 ms), der Schritt klappt zu und der nächste auf (520 ms). Ist die ganze Phase fertig, leuchtet die Karte oben einmal.
- **Phase wechseln** (Losgehen, Uhrzeit): Gruß blendet über, die große Zeit tauscht, der Ring baut sich im neuen Ton neu auf, die Schritte gleiten aus der Richtung der Tageszeit herein, das Plasma wechselt den Ton.
- **Abhaken:** wie bisher – Kreis in Jade, Haken, Strich, Erledigtes gleitet ans Ende.
- **Termin ziehen:** Halten hebt den Termin an (1,03, goldener Rand, Schatten); er rastet in 15-Minuten-Schritten mit leichter Haptik, die Zielspalte hellt auf, die Uhrzeit läuft mit. Am Rand scrollt die Seite mit. Loslassen setzt ihn ab, die Bestätigung kommt mit „Rückgängig“.
- **Bewegung reduzieren:** Alles steht sofort, Inhalte tauschen ohne Gleiten.

## Rechnung

- **Losgehen** = Beginn des ersten Termins außer Haus − Weg − Puffer (10 min). Ohne solchen Termin zählt Aufstehen.
- **Tageszeit:** Morgens bis Losgehen (ohne Termin: zwei Stunden nach dem Aufstehen) oder bis „Losgehen“ gedrückt ist. Tagsüber bis 19:30 bzw. 30 min nach dem letzten Termin, der vor 20 Uhr beginnt. Danach Abends.
- **Ergänzte Einträge:** Laptop bei Arbeitsterminen vor Ort, Sportsachen bei Training ab 11 Uhr, „Mitbringen“ aus jedem Termin, Regenjacke bei Regen. Abends: „Richten“ aus Terminen von morgen, Laufsachen bei Training am Morgen.
- **Ins Bett und Wecker** kommen aus den Routinen, passend zum Schlafziel. Die Schlafdauer ist Wecker − Bettzeit.

## Screens und Zustände

| Screen | Vorschau | Komponente | Zustände |
|---|---|---|---|
| Tab Tag | **Tag** (Seiten) | `DayArea`, `DayTab` | Morgens, Tagsüber, Abends, Nacht; Uhrzeit simuliert |
| Morgens | **TagMorgens** | `DayTab` | Erledigen offen, Einpacken offen, startklar, losgegangen, ohne Termin außer Haus |
| Tagsüber | **TagTagsueber** | `DayTab` | Termin läuft, nächster mit Losgehen, knapp, unterwegs, Feierabend |
| Abends | **TagAbends** | `DayTab` | Tag abschließen, richten, vor dem Schlafen, Wecker gestellt („Gute Nacht“) |
| Termin | **Termin** | `EventPage` | vor Ort, online, ganztägig, läuft, vergangen |
| Kalender | **Kalender** | `CalendarPage`, `Planner` | Planen (ziehen, Dauer, Tastatur), Monat |
| Routinen | **Routinen** | `RoutinesPage` | Morgens, Abends |
| Neu | **NeuerTermin** | `NewEntry` | Termin, Aufgabe, jeden Tag, ändern, gesprochen |

Bausteine: **Tagesring** (`DayDial` aus `TabDial`), **Schritte** (`DaySteps`), **Checkliste** (`Checklist`, `CheckRow`, `RoutineProgress`), **Tagesablauf** (`DayTimeline`, im Monat), **Wochenleiste** (`WeekScroller`), `AgendaCard`, `DayDone`. Rechnen: `Nachtgold.day` (`leave`, `phase`, `morning`, `evening`, `isDone`, `clock`).

## Bewusst nicht enthalten

- **Echte Kalender-Anbindung, Einladungen, wiederkehrende Termine:** Der Prototyp hält zwei Wochen Beispieltermine. Wiederholungen und Zusagen gehören zur Anbindung an Apple Kalender.
- **Wegzeiten live:** Wege sind feste Minuten je Termin. In der App kämen sie aus Apple Karten mit Verkehr.
- **Erinnerungen als Mitteilung:** Die Wahl ist da, das Auslösen übernimmt das System.
- **Uhrzeit simulieren** gibt es nur im Prototyp. In der App ist die Uhrzeit echt.
- **Vergangene Tage im Tab:** Der Tab gehört dem heutigen Tag. Was war und was kommt, steht im Kalender.
