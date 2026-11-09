# RangeIndicator

Zeigt auf einen Blick, wo ein Wert im persönlichen Normalbereich liegt: dunkle Rille als Skala, helle Spur als Normalbereich, Punkt als Wert.

**Der Aufrufer liefert:** `value`, den Normalbereich `low`/`high` und die Skala `min`/`max`. Optional `decimals` oder `format`, `unit` und `name` fürs aria-label, `size="l"` mit `labels` für die Detailseite.

- Rille `range-groove` mit leichter Innenkante, Normalbereich `range-normal`, Punkt `ink` mit Ring in `ground`.
- Liegt der Wert außerhalb, wird der Punkt `alert` und pulsiert mit einem Halo. Das Wort („erhöht“, „niedrig“) steht immer daneben in `alert-light`, Farbe allein reicht nie.
- Eintritt: Die Spur wächst aus ihrer Mitte (900 ms), der Punkt springt auf (`ease-spring`) und gleitet von der Mitte des Bereichs zu seinem Wert (1,1 s, `ease-luxe`). In Listen versetzt um 70 ms je Zeile (`stagger`).
- Größe `s` (6 px) in Listenzeilen, `l` (8 px, Grenzwerte darunter) auf der Detailseite. Die Skala so wählen, dass der Normalbereich etwa das mittlere Drittel einnimmt.
