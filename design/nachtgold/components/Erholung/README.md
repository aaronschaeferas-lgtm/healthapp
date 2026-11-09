# Erholung

Die erste Bereichsseite: erklärt den Erholungswert so, dass man versteht, warum er heute so ist. Sie wächst aus dem Zifferblatt der Startseite und kehrt dorthin zurück.

Die Vorschau öffnet die Seite nach dem Laden aus einem Zifferblatt; Zurück führt dorthin, Antippen öffnet erneut. Den echten Weg von der Startseite zeigt die Seite **Startseite**.

## Was der Wert ist

- 0 bis 100, jeden Morgen neu aus der letzten Nacht gegen die eigenen letzten 30 Tage (`Calculators/RecoveryScoreCalculator.swift`).
- Bausteine: HRV 50 %, Schlafleistung 30 %, Ruhepuls 20 %. HRV und Ruhepuls gegen die persönliche Basis (Mittel und Streuung der letzten 30 Tage, HRV logarithmisch, Streuung nach unten begrenzt), über eine S-Kurve auf 0–100: üblich 70, eine Streuung besser 86, eine schlechter 46, zwei schlechter 24.
- Abzüge nur bei deutlichen Warnzeichen: Atemfrequenz mehr als 1,5 /min über Schnitt bis −8, Hauttemperatur mehr als 0,5 °C neben Schnitt bis −8, Blutsauerstoff unter 92 % bis −10.
- Basis ab 5 Vortagen; fehlt ein Baustein, wird neu gewichtet; fehlt alles: 50.
- Zonen: ab 67 Hoch, 34–66 Mittel, unter 34 Niedrig.

## Was die Seite zeigt

Eine Aussage je Bildschirm, Zahlen nur auf Nachfrage.

1. **Der Wert** (erster Bildschirm, allein): Datum, Titel, Zifferblatt mit Zone im Auge („Hoch“) und Delta zu den letzten 7 Tagen, darunter ein Satz, was das heute heißt. Unten die Zonen-Skala mit „Normal 70“. Wichtigste Botschaft: 70 heißt „wie immer“, ab 85 ein wirklich guter Tag.
2. **Was den Wert ausmacht:** AyriAI-Satz, Zusammensetzung als Balken, je Baustein eine Zeile mit Urteil in Worten (HRV „etwas besser als üblich“, Ruhepuls „deutlich besser als üblich“, Schlafleistung „gut geschlafen“), der Abzug als eigene Zeile „Atemfrequenz erhöht −5“, darunter „Ohne Abzug: Hauttemperatur, Blutsauerstoff“. Aufgeklappt: ein Satz, klein „Teilwert 80 · zählt 50 % · 40,0 Punkte“ und 30 Nächte mit Band „üblich“.
3. **Letzte 30 Tage:** „22 von 30 Tagen hoch“, Balken in Zonenfarben; Datum und Wert erst beim Abfahren.
4. **So wird der Erholungswert berechnet** – geschlossen; darin die S-Kurve mit den Tageswerten und sechs Regeln, auch zu Google Health.
5. Fußzeile mit Quelle, Basis und Zeitpunkt.

## Beispielwerte (stimmen in sich)

HRV 71 ms gegen Basis 62 ms ± 24 % → Teilwert 80 → 40,0 Punkte. Ruhepuls 48 gegen 50 ± 2 → 86 → 17,2. Schlaf 86 → 25,8. Summe 83, Atemfrequenz +1,9 über Schnitt 13,9 → −5. Ergebnis 78 – dieselbe Zahl wie auf der Startseite.

## Bewegung

- Öffnen: Das Zifferblatt ist Quelle und Ziel. Ein vereister Kreis wächst aus ihm auf den ganzen Bildschirm, das Zifferblatt fliegt dabei an seinen Platz oben (252 statt 280 px), das Label im Auge blendet von „Erholung“ zu „Hoch“, das Plasma wird jade und ruhiger. Danach blendet der Satz ein, der Punkt der Zonen-Skala gleitet auf den Wert; weiter unten bauen sich Balken (Bausteine nacheinander, dann der Abzug) und Verlauf auf. Die Kurve zeichnet sich erst, wenn die Erklärung aufgeklappt wird.
- Schließen: Kreis und Zifferblatt kehren an ihren Platz auf der Startseite zurück.

## Vorlage für weitere Bereiche

Schlaf und Belastung folgen demselben Muster: erster Bildschirm mit einer harten Zahl, einem Satz und einem Bild; dann was den Wert erklärt, der Verlauf, `Disclosure` mit der Rechnung, eine Fußzeile.
