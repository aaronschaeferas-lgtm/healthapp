# Nachtgold Phase 3 – Testliste (Heute + Unterseiten)

Vorher: im Ordner `HealthMetricsApp` `xcodegen generate` ausführen (neue und gelöschte Dateien), dann in Xcode bauen.

## Heute
- [ ] Reihenfolge: Zifferblatt Erholung → Belastung/Schlaf → Kalorien/Schritte → Vitalwerte → AyriAge/Gewicht → Trainingskarte.
- [ ] Zifferblatt zeigt Erholung mit Abstand zu gestern; ohne Wert ein ruhiger Leerzustand.
- [ ] Kalorien-Karte: Balken je Stunde (aktive Energie). Schritte-Karte: Kurve gegen das Ziel.
- [ ] Vitalwerte: Zeile aufklappen zeigt Bereichsbalken; nur ungünstige Abweichungen sind markiert; Tippen auf „Details“ öffnet die Vitalwert-Seite.
- [ ] AyriAge-Zeile: Wert + „x Jahre jünger/älter“; ohne Geburtsdatum „Geburtsdatum fehlt noch“. Tippen → AyriAge-Seite wächst aus der Zeile.
- [ ] Gewicht-Zeile: letzter Wert + Ziel; Tippen → Gewicht-Seite.
- [ ] Trainingskarte: geplant (Schieber), läuft, Ergebnis, Event-Tag, frei; krank → keine Karte.
- [ ] Mitteilungs-Kapsel oben links (Pause, Training erkannt, Check-in, Morgen-Tour, Woche planen, Rückblick) – höchstens eine.
- [ ] Langes Drücken auf den Kopf: Wochenrückblick, Frühere Wochen, Morgen-Tour, Pause/krank/Wochenende.

## Erholung (Zifferblatt antippen)
- [ ] Wächst als Kreis aus dem Zifferblatt; erster Bildschirm füllt das Display.
- [ ] Zonen-Skala, Zusammensetzung HRV/Ruhepuls/Schlaf mit Abzügen, 30 Tage, Rechnung aufklappbar.
- [ ] Werte stimmen mit dem Zifferblatt überein.

## Schlaf (Schlaf-Karte)
- [ ] Dauer groß, Nachtkurve abfahrbar, Phasenleiste und vier Phasen.
- [ ] Vier Bausteine (45/20/15/20 %), Schlafenszeiten 14 Nächte, 30 Nächte, Rechnung.

## Belastung (Belastungs-Karte)
- [ ] Wert groß in Kupfer, Satz passt zu Ziel/Erholung, Kapsel „Ziel … · Erholung …“.
- [ ] Tageskurve: Zielband, Trainings hell mit Namen, Punkt bei jetzt, Rest gepunktet; Abfahren zeigt „8:40 · 4,9“.
- [ ] Endwert der Kurve ≈ Belastung oben (kleine Abweichungen durch Rundung möglich).
- [ ] Anspannung: Streifen ab 6 Uhr, Legende; „Details“ schiebt die Stress-Seite von rechts herein.
- [ ] Pulszonen: Minuten plausibel, Zeile aufklappen zeigt bpm-Bereich und Punkte.
- [ ] Training und Alltag (nur mit Workout): Anteil und Zeile je Workout.
- [ ] Letzte 30 Tage: Korridor je Tag, „An X von 30 Tagen im Ziel“, heute oben ausgeblendet.
- [ ] Rechnung aufklappen: Sättigungskurve mit Punkt „Heute“, abfahrbar.
- [ ] Ohne Pulswerte: Hinweistext statt Kurve.

## Übrige Seiten (Kopf mit Glas-Knöpfen, Plasma sichtbar)
- [ ] Vitalwert-Seiten, Stress, AyriAge, Wochenrückblick, Frühere Wochen, Gewicht (+ eintragen), Schritte (Ziel).
- [ ] Zurück-Knopf und Wischen schließen; ⓘ/AyriAI/„+“/„Ziel“ funktionieren.
- [ ] Ernährung „Schnell erfassen“ und Ziel-Plan im Training haben ebenfalls den neuen Kopf.

## Allgemein
- [ ] Bewegung reduzieren: keine Halos, Kurven stehen sofort.
- [ ] VoiceOver: Karten und Zeilen lesen Wert + Kontext vor.
