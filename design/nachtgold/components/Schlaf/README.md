# Schlaf

Die zweite Bereichsseite: zeigt, wie die Nacht war und warum der Schlafscore so ausfällt. Sie wächst aus der Schlaf-Karte der Startseite und kehrt dorthin zurück.

Die Vorschau öffnet die Seite nach dem Laden aus einer Schlaf-Karte; Zurück führt dorthin. Den echten Weg zeigt die Seite **Startseite**.

> **Annahme:** Die Zusammensetzung des Schlafscores (Bausteine und Gewichte) ist ein Platzhalter, bis die echte Rechnung aus der App vorliegt. Die Seite ist datengetrieben: Bausteine, Gewichte, Zonen und Texte kommen aus `data` und lassen sich ohne Gestaltungsänderung tauschen.

## Haltung

Eine Aussage je Bildschirm, Zahlen nur auf Nachfrage. Der erste Bildschirm hat eine harte Zahl (7:42 h), einen Satz, ein Bild der Nacht und darunter die Dauer jeder Phase – wie viel Tiefschlaf es war, will man ohne Antippen sehen. Alles Weitere steht in Worten da; Teilwerte, Gewichte, Punkte und Uhrzeiten erscheinen erst beim Antippen oder Abfahren.

## Was die Seite zeigt

1. **Die Nacht** (erster Bildschirm, allein): Datum, Titel, „7:42 h“ groß in `moon-light`, „Tief und ruhig geschlafen, nur später ins Bett als sonst.“, Kapsel „Score 86 · gut“. Unten die Nacht als Linie (`NightCurve`) von 23:12 bis 7:24, darunter die Phasenleiste und die vier Phasen mit ihrer Dauer: Tief 1:12 h, Kern 4:32 h, REM 1:58 h, Wach 0:30 h.
2. **Was den Wert ausmacht:** AyriAI-Satz, Zusammensetzung als Balken mit „Ø 80“, fünf Zeilen mit Urteil statt Zahl – Dauer „knapp unter Bedarf“, Tiefschlaf „mehr als üblich“, REM-Schlaf „mehr als üblich“, Effizienz „kaum wach“, Regelmäßigkeit „später als sonst“ in `copper-light`. Aufgeklappt: ein Satz, dann klein „Teilwert 92 · zählt 40 % · 36,8 Punkte“ und 30 Nächte mit Band „üblich“.
3. **Schlafenszeit:** „Meist gehst du um 22:44 ins Bett. Heute 28 Minuten später.“ und 14 Nächte als Zeilen.
4. **Letzte 30 Nächte:** „18 von 30 Nächten gut“, Balken in Zonenfarben, Linie bei „Ø 80“.
5. **So wird der Schlafscore berechnet** – geschlossen; darin ein Satz und sechs Regeln.
6. Fußzeile mit Quelle und Zeitpunkt.

## Beispielwerte (stimmen in sich)

Im Bett 23:12–7:24 (8:12 h), davon 30 min wach, also 7:42 h Schlaf und 94 % Effizienz. Phasen aus 22 Abschnitten, die genau aufgehen. Bausteine (angenommen): Dauer 40 % × 92 = 36,8 · Tiefschlaf 15 % × 88 = 13,2 · REM 15 % × 90 = 13,5 · Effizienz 15 % × 94 = 14,1 · Regelmäßigkeit 15 % × 56 = 8,4 → **86**, dieselbe Zahl wie auf der Startseite und im Erholungs-Baustein „Schlafleistung“. Ins Bett im Schnitt 22:44, heute 28 Minuten später.

## Bewegung

- Öffnen: Die Schlaf-Karte wächst zur Seite (Radius 26 → 0). Dabei fliegen „SCHLAF“ zum Titel, „7:42 h“ an seinen großen Platz, „Score 86“ in die Kapsel und die Phasenleiste der Karte an den unteren Rand des ersten Bildschirms. Das Plasma wird `moon` und ruhiger.
- Danach: Die Nachtlinie zeichnet sich von links, die Fläche darunter dunkelt nach, Satz und Legende blenden ein. Weiter unten bauen sich Balken und Zeilen auf, wenn die Seite steht – nicht beim Scrollen.
- Schließen: alles zurück in die Karte.
