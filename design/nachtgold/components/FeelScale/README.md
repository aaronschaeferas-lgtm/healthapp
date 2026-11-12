# Gefühls-Skala

`FeelScale({ options, value, onChange, tone })` fragt ein Gefühl mit Wörtern ab, nie mit Zahlen.

- Drei bis fünf Wörter in einer Zeile, von schlecht nach gut. `value` ist der Index der Wahl oder `null`.
- Ohne Wahl sind alle Wörter gedämpft. Mit der Wahl erscheint eine Glas-Linse auf dem Wort, links davon füllt sich die Zeile im `tone`.
- Antippen wählt, mit dem Finger darüberziehen wählt laufend; jede Änderung gibt einen leichten Tick.
- Die Wörter sind kurz (höchstens neun Zeichen bei fünf Stück).

`TourQuestion` setzt eine kleine Zeile und die Frage darüber und nimmt darunter Chips auf (`TourChips`). Die Vorschau zeigt beide.
