# ScoreComposition

Zeigt, woraus ein Score besteht: Die Punkte jedes Bausteins stapeln sich in seiner Tonfarbe, Abzüge beißen schraffiert in `alert` vom Ende ab, eine helle Marke steht auf dem Ergebnis.

**Der Aufrufer liefert:** `parts` (je `key`, `label`, `tone`, `points`), `deductions` (je `key`, `label`, `points` negativ), `total`, optional `normal` (70) und `focus` (key eines Bausteins, der hervorgehoben wird; die anderen gehen auf 28 %).

- Spur 14 px aus `range-groove`, Bausteine mit 1,5 px Luft dazwischen, Skala darunter mit 0, „Normal 70“ und 100.
- Ablauf: Bausteine wachsen nacheinander (170 ms Versatz), dann erscheint die Marke auf der Summe (83), dann beißt der Abzug zu und die Marke federt auf das Ergebnis (78, `ease-spring`). So sieht man, was der Abzug gekostet hat.
- Meist innerhalb von `ScoreBreakdown`; dort hebt das Aufklappen einer Zeile ihren Abschnitt hervor.
- Ein Baustein kann statt `tone` eine eigene `color` tragen (beim Schlaf die Phasenfarben); `normalLabel` ersetzt „Normal“, z. B. „Ø 80“.
- `quiet` lässt 0 und 100 unter dem Balken weg; es bleiben nur Ergebnis und Normal-Marke.
