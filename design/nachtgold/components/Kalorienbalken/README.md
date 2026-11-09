# Kalorienbalken

`EnergyBar`: was heute gegessen ist, nach Makros gestapelt; das Ende der Leiste ist das Ziel.

**Der Aufrufer liefert:** `totals`, `goal`, optional `delay`.

- Segmente in `macro-protein`, `macro-carbs`, `macro-fat` nach Kalorienanteil, 2 px Fuge.
- Über dem Ziel wird die Leiste auf den Überschuss gestaucht, das Ziel ist ein Strich in `ink`, der Überschuss kupfern gestreift.
- Wächst beim Öffnen von links (1 s) und gleitet bei jeder Änderung auf die neue Länge (700 ms).
