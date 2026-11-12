# App-Start (Auftakt)

Der Auftakt ist die Animation beim Start der App. `LaunchSequence({ ready, facts, moments, greeting, date, onTone, onReveal, onDone })` spielt, bis alle Daten geladen sind (meist 5–10 s). Er ist keine Ladeanzeige: Er ist die Startseite, die entsteht.

## Ablauf

1. **Lichtpunkt** (0–1,5 s): Auf dem Grund sitzt ein goldener Punkt, genau dort, wo später die Mitte des Zifferblatts liegt. Er öffnet sich zum gepunkteten Ring, das Plasma geht auf, die Wortmarke „VELA“ zieht sich in der Mitte zusammen.
2. **Gruß** (1,5–2,6 s): Die Wortmarke hebt ab. Die 61 Striche des Zifferblatts laufen einmal im Uhrzeigersinn ein, oben links erscheinen Datum und Gruß („Guten Abend, Aaron“), Wort für Wort.
3. **Lesen** (ab 2,6 s, bis die Daten da sind): Jede Quelle, die ankommt, setzt einen Punkt in ihrem Ton auf den Ring und zeigt ihren Wert groß in der Mitte („Schlaf 7:42 h · Score 86“). Das Plasma gleitet in den Ton des Werts. Unter dem Ring steht eine ruhige Zeile mit AyriAI-Orb, die sagt, was gerade passiert.
4. **Übergabe** (sobald `ready`): Gruß, Wert und Zeile gehen, die Punkte verlöschen der Reihe nach. Darunter liegt das Zifferblatt der Startseite deckungsgleich: Seine Striche zünden, die Erholung zählt hoch, „Heute“, Karten und Tab-Leiste kommen wie beim normalen Eintritt.

## Warum die Zeit nicht auffällt

- **Nichts läuft im Kreis.** Es gibt keine Schleife, keinen Spinner, keinen Balken. Jedes Bild kommt genau einmal. Wer nichts wiederkehren sieht, zählt nicht mit.
- **Kein Fortschritt, kein Rest.** Die Punkte sitzen verstreut auf dem Ring, nicht der Reihe nach. Man kann nicht ablesen, wie viele noch fehlen.
- **Alle ein bis zwei Sekunden gibt es etwas zu lesen,** und es ist etwas Eigenes: die eigene Nacht, der eigene Puls. Jeder Wert bleibt mindestens 1,15 s.
- **Jeder Wert wechselt die Farbe des ganzen Schirms** (Plasma im Ton des Werts). Das Auge bekommt jedes Mal eine neue Szene.
- **Lücken füllt die App selbst.** Kommt 1,7 s lang nichts Frisches, zeigt der Auftakt einen Moment aus lokalen Daten, die sofort da sind: Tage bis zum Ziel, Wochen in Folge, die nächste Einheit. Reichen auch die nicht, bleibt der letzte Wert stehen; lebendig bleiben Plasma und Orb.
- **Das Ende ist kein Ende.** Der Auftakt blendet nicht weg, er wird zur Startseite. Der Ring bleibt an seinem Platz.

## Regie

| Regel | Wert |
|---|---|
| Frühestes Ende | 2,6 s (Lichtpunkt und Gruß spielen immer aus) |
| Erster Wert | sofort, wenn „Lesen“ beginnt; ein Moment frühestens nach 0,5 s |
| Dauer je Wert | mindestens 1,15 s, dann der nächste, der schon da ist |
| Lücke bis zu einem Moment | 1,7 s ohne frischen Wert |
| Übergabe | sobald alles geladen ist und der gezeigte Wert 0,7 s steht; wartende Werte entfallen |
| Dauer der Übergabe | 1,15 s, danach wird der Auftakt entfernt |

Die Zeile unter dem Ring wechselt mit der Zahl der gezeigten Werte, nicht mit der Uhr: „Deine Nacht wird gelesen“ → „Vergleich mit deinen letzten 30 Tagen“ → „Deine Einschätzung entsteht“. Jede Zeile erscheint einmal.

## Was die App liefert

- `facts`: frisch geladene Werte in der Reihenfolge, in der sie ankommen (`label`, `value`, `unit`, `sub`, `tone`). Die Liste wächst während des Ladens.
- `moments`: zwei bis vier Einträge aus lokalen Daten, gleiche Form.
- `ready`: wahr, wenn alles geladen ist.
- `onTone` färbt das Plasma der Seite, `onReveal` blendet die Startseite ein, `onDone` entfernt den Auftakt.

Der Startbildschirm des Systems (vor dem ersten Frame) zeigt nur `ground` und den goldenen Punkt an derselben Stelle. So ist der Übergang vom System in den Auftakt nicht zu sehen.

## Regeln

- Der Auftakt liegt deckungsgleich über „Heute“: gleicher Kopf, Zifferblatt 280 pt an derselben Stelle. Die Startseite blendet ihr Zifferblatt nur ein (520 ms), sie lässt es nicht gleiten.
- Kein Gold als Fläche, keine Aktion: Während des Auftakts ist nichts zu tippen. Tab-Leiste und Schnellzugriff kommen erst mit der Übergabe.
- Haptik: je Wert ein leichter Tick, bei der Übergabe einmal „Erfolg“.
- VoiceOver liest einmal „Vela startet, deine Daten werden geladen“; die Werte liest danach die Startseite.
- Bei „Bewegung reduzieren“ steht alles; Gruß, Werte und Übergabe blenden nur (160 ms), Lichtpunkt und Gruß sind auf 1 s verkürzt.

Die Vorschau lädt 6 s lang Beispielwerte. Danach lässt sie sich mit 3, 6 oder 10 s neu starten.
