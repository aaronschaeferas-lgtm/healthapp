# App-Start (Auftakt)

Der Auftakt ist die Animation beim Start der App. `LaunchSequence({ ready, facts, moments, greeting, name, onTone, onReveal, onDone })` spielt, bis alle Daten geladen sind (meist 5–10 s). Er ist keine Ladeanzeige: keine Werte, keine Ringe, kein Fortschritt.

## Was man sieht

- **Ein Lichtband mit Schwung.** Ein Band aus Licht zieht in weiten Bögen durch den Schirm, wie ein Pinselstrich in der Luft. Es dreht sich dabei wie Seide (mal breit, mal schmal), läuft vorn hell und hinten weich aus und verlässt immer wieder den Rand. Seine Bahn wiederholt sich nicht.
- **Große Sätze, jeder einmal.** Links oben im Schirm steht ein Satz in großer, fetter Schrift (46 pt), ein Wort leuchtet im Ton. Zuerst der Gruß („Guten Abend, Aaron.“), dann je geladener Quelle ein Satz **in Worten**: „Deine Nacht war ruhig.“, „Dein Körper ist erholt.“, „Heute ist Platz für mehr.“
- **Jeder Satz gibt Schwung.** Mit einem neuen Satz beschleunigt das Band kurz und wechselt die Farbe. Das Plasma dahinter gleitet in denselben Ton.
- **Wortmarke** „VELA“ klein unten in der Mitte, sonst nichts.
- **Übergabe:** Das Band holt ein letztes Mal Schwung, ein Lichtstreif fegt schräg über den Schirm, der Satz fliegt mit hinaus. Darunter baut sich die Startseite mit ihrem normalen Eintritt auf.

## Warum die Zeit nicht auffällt

- **Nichts läuft im Kreis.** Es gibt keine Schleife, keinen Spinner, keinen Balken. Die Bahn des Bands setzt sich aus vier Schwingungen zusammen, die nie gleichzeitig von vorn beginnen. Wer nichts wiederkehren sieht, zählt nicht mit.
- **Kein Fortschritt, kein Rest.** Nichts auf dem Schirm füllt sich oder wird weniger.
- **Tempo wechselt.** Das Band bummelt nie gleichmäßig: Es holt mit jedem Satz Schwung und läuft dann aus. Gleichmäßige Bewegung macht Warten spürbar, wechselnde nicht.
- **Alle anderthalb bis zwei Sekunden ein neuer Satz,** und er handelt von einem selbst. Lesen füllt die Zeit.
- **Jeder Satz wechselt die Farbe des ganzen Schirms.** Das Auge bekommt jedes Mal eine neue Szene.
- **Lücken füllt die App selbst.** Kommt 2,1 s lang nichts Frisches, zeigt der Auftakt einen Satz aus lokalen Daten, die sofort da sind: „Der Stadtlauf rückt näher.“, „Du bleibst dran, Woche für Woche.“ Reichen auch die nicht, bleibt der letzte Satz stehen; das Band zieht weiter.
- **Das Ende hat Wucht.** Der Lichtstreif der Übergabe ist der schnellste Moment. Was in Erinnerung bleibt, ist der Schwung, nicht das Warten.

## Regie

| Regel | Wert |
|---|---|
| Gruß | nach 0,7 s, steht mindestens 1,5 s |
| Frühestes Ende | 2,2 s |
| Dauer je Satz | mindestens 1,5 s, dann der nächste, der schon da ist |
| Lücke bis zu einem lokalen Satz | 2,1 s ohne frischen Satz |
| Übergabe | sobald alles geladen ist und der gezeigte Satz 0,9 s steht; wartende Sätze entfallen |
| Dauer der Übergabe | 1 s, danach wird der Auftakt entfernt |

## Sätze schreiben

- Ein Satz, ein Gedanke, mit Punkt. Höchstens etwa 32 Zeichen, damit er in zwei Zeilen passt.
- **Keine Zahlen, keine Einheiten, keine Namen von Messwerten** (nicht „HRV“, nicht „Score“). Der Satz sagt, was der Wert bedeutet.
- Du-Form, ruhig, ohne Ausrufezeichen. Auch Schlechtes freundlich: „Deine Nacht war kurz.“, „Heute lieber locker.“
- Genau ein betontes Wort (`accent`), das trägt: „ruhig“, „erholt“, „mehr“.
- Ton nach Bereich: Schlaf `moon`, Erholung `jade`, Belastung und Training `copper`, Ernährung `leaf`, Morgen `dawn`. Auffälliges bleibt in seinem Bereichston; `alert` kommt im Auftakt nicht vor.

## Was die App liefert

- `facts`: je frisch geladener Quelle ein Satz (`key`, `text`, `accent`, `tone`), in der Reihenfolge des Ankommens. Die Liste wächst während des Ladens.
- `moments`: zwei bis vier Sätze aus lokalen Daten, gleiche Form.
- `greeting` und `name`: Gruß nach Tageszeit, der Name leuchtet in Gold.
- `ready`: wahr, wenn alles geladen ist.
- `onTone` färbt das Plasma der Seite, `onReveal` blendet die Startseite ein, `onDone` entfernt den Auftakt.

Der Startbildschirm des Systems (vor dem ersten Frame) zeigt nur `ground`. Das Band kommt von links unten herein, es gibt also nichts, was dort schon stehen müsste.

## Regeln

- Keine Kreise, keine Ringe, keine Zahlen, keine Karten. Nur Plasma, Band, ein Satz und die Wortmarke.
- Während des Auftakts ist nichts zu tippen. Tab-Leiste und Schnellzugriff kommen erst mit der Übergabe.
- Das Band darf hinter dem Satz durchlaufen; der Satz bleibt lesbar (weiß, fett, weicher Schatten).
- Plasma im Auftakt auf 0,6 gedimmt, damit das Band das Hellste ist.
- Haptik: je Satz ein leichter Tick, bei der Übergabe einmal „Erfolg“.
- VoiceOver liest jeden Satz (`aria-live`), das Band ist Dekoration.
- Bei „Bewegung reduzieren“ steht das Band als ruhiger Bogen (45 %), die Sätze wechseln ohne Flug, die Übergabe ist ein Schnitt in den normalen Eintritt der Startseite.

Die Vorschau lädt 6 s lang Beispielsätze. Danach lässt sie sich mit 3, 6 oder 10 s neu starten.
