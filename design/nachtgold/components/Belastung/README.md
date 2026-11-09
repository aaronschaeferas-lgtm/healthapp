# Belastung

Die dritte Bereichsseite: zeigt, wie viel der Tag bisher verlangt hat, wo das im Verhältnis zum Ziel steht und woher es kommt. Sie wächst aus der Belastungs-Karte der Startseite und kehrt dorthin zurück.

Die Vorschau öffnet die Seite nach dem Laden aus einer Belastungs-Karte; Zurück führt dorthin. Den echten Weg zeigt die Seite **Startseite**.

## Was der Wert ist

- 0 bis 21, angelehnt an den WHOOP-Strain, **nur aus dem Puls** in Apple Health über den ganzen Tag (0–24 Uhr), aus Training und Alltag. Schritte, Kalorien und Distanz zählen nicht (`Calculators/StrainScoreCalculator.swift`, `HeartRateZoneCalculator.swift`).
- Pulszonen nach dem Maximalpuls (eigene Angabe, sonst 208 − 0,7 × Alter, ohne Alter 30 Jahre). Unter 50 % zählt nichts. Punkte je Minute: Zone 1 (50–60 %) 0,5 · Zone 2 1 · Zone 3 2 · Zone 4 3,5 · Zone 5 (ab 90 %) 5.
- Zwischen zwei Pulswerten zählt die Zeit in der Zone des ersten; Lücken über 15 Minuten zählen nicht. Summe = Tageslast.
- Belastung = 21 × (1 − e^(−0,0065 × Tageslast)). 21 wird praktisch nie erreicht; 45–60 Minuten moderates Training landen bei 10–12.
- Zielbereich nach Erholung: ab 67 → 12–15, 34–66 → 8–12, unter 34 → 0–8, ohne Erholung 8–12. Darüber zeigt die App „über Ziel“.
- Jedes Workout hat eine eigene Belastung nach derselben Formel, nur aus seiner Zeit.

## Haltung

Weil die Skala nicht linear ist, ist der **Zielbereich der Bezugspunkt** – nicht die 21. Er steht als gestricheltes Band überall dort, wo die Belastung gezeichnet ist. Zahlen nur, wo sie die Antwort sind: der Wert, die Minuten je Zone, die Belastung je Training. Puls, Punkte und Rechnung erscheinen auf Antippen.

## Was die Seite zeigt

1. **Der Tag** (erster Bildschirm, allein): Datum, Titel, „8,7“ groß in `copper-light`, „Noch unter deinem Ziel. Bei hoher Erholung verträgst du heute mehr.“, Kapsel „Ziel 12–15 · Erholung hoch“ (über dem Ziel: „· über Ziel“). Darunter `LoadDay`: die Belastung von 0 bis 24 Uhr, das Training hell hervorgehoben und benannt, ein Punkt bei jetzt, gepunktet der Rest des Tages, das Zielband.
2. **Zeit in den Pulszonen** (`LoadZones`): ein Satz, fünf Zeilen mit Minuten; aufgeklappt Puls in bpm, Anteil am Maximalpuls und Punkte. Darunter der Maximalpuls und „Maximalpuls anpassen“ – ein falscher Maximalpuls verschiebt alles.
3. **Training und Alltag** (`LoadSplit`): „Gut die Hälfte kam von der Radfahrt am Morgen.“, Anteil an der Tageslast als Balken (Training 55 %, Alltag 45 %), darunter jedes Workout mit Zeit, Zonenmischung und eigener Belastung.
4. **Letzte 30 Tage** (`LoadHistory`): „An 17 von 30 Tagen im Ziel“, Balken im Zielkorridor, der jeden Tag der Erholung folgt. Heute läuft noch und blendet oben aus.
5. **So wird die Belastung berechnet** – geschlossen; darin `LoadCurve` mit heute und sieben Regeln.
6. Fußzeile mit Quelle und Stand.

## Beispielwerte (stimmen in sich)

Bis 13:10: Zone 1 62 min, Zone 2 26, Zone 3 9, Zone 4 2, Zone 5 0 → Tageslast 31 + 26 + 18 + 7 = 82 → **8,7**, dieselbe Zahl wie auf der Startseite. Davon Radfahren 8:12–8:46 (6 / 17 / 9 / 2 / 0 min) → 45 → eigene Belastung 5,3; Anteil an der Tageslast 55 %. Erholung 78 → Ziel 12–15. Maximalpuls 187, geschätzt (30 Jahre). Die letzten 7 Tage sind die Balken der Karte.

## Bewegung

- Öffnen: Die Belastungs-Karte wächst zur Seite (Radius 26 → 0). „BELASTUNG“ fliegt zum Titel, „8,7“ an seinen großen Platz, „Ziel 12–15“ in die Kapsel; die Wochenbalken der Karte blenden aus. Das Plasma wird `copper` und ruhiger.
- Danach zeichnet sich die Tageskurve von links (1,8 s), die Fläche darunter füllt sich, das Training leuchtet auf, zuletzt erscheint der Punkt bei jetzt (Halo 3 s). Weiter unten wachsen die Zonenbalken, der Anteil Training und die 30 Tage, wenn die Seite steht – nicht beim Scrollen.
- Schließen: alles zurück in die Karte.

## Noch offen

„Maximalpuls anpassen“ ruft `onAdjustMaxHr` auf; die Einstellungsseite dahinter gibt es noch nicht.
