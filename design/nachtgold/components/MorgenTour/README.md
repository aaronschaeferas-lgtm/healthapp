# Morgen-Tour

Die Morgen-Tour als fertige Referenz: `MorningTour` zeigt in sechs Blicken Nacht, Körper, Kopf, Gestern, Heute und die Einschätzung von AyriAI. Jeder Blick beginnt mit einem großen Satz, darunter steht eine Karte mit den Werten und, wo es passt, eine Frage.

- Nichts läuft von selbst weiter. Der goldene Knopf unten führt zum nächsten Blick, oben links geht es zurück, oben rechts wird geschlossen.
- Antworten meldet `onAnswers` bei jeder Änderung. `onClose(completed, answers, action)` meldet, ob die Tour zu Ende gesehen wurde; `action` ist `'ask'`, wenn „Nachfragen“ gewählt wurde.
- `skipQuestions` (Urlaub) lässt die Fragen und die Blicke Kopf und Gestern weg.
- Die App liefert in `data` die Sätze (`line`, `accent`) und die Werte der Karten; die Wörter der Skalen und Chips sind fest.

In der Vorschau: Antworten wählen, bis zum Ende gehen, mit „Urlaub“ die kurze Fassung ansehen.

Ablauf, Regeln und Maße stehen auf der Seite **Abläufe**.
