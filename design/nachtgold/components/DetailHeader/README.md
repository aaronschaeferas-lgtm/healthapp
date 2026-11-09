# DetailHeader

Der Kopf einer künftigen Detailseite für einen Messwert: Titel, große Zahl, Status, Bereichsbalken mit Grenzen und Verlauf.

**Der Aufrufer liefert:** dasselbe `item` wie in der `VitalsCard`, dazu `kicker` („Vitalwerte · letzte Nacht“) und optional `note` (AyriAI-Satz). Was darunter folgt, kommt als `children`.

- Titel `title-large`, Zahl `numeral-l` (außerhalb des Bereichs `alert-light`), Einheit 17/500 `ink-muted`, Status als Kapsel auf `fill-soft` mit Tonpunkt.
- Bereichsbalken in Größe `l` mit Grenzwerten, Graph in voller Breite im selben Seitenverhältnis wie in der Liste (0,3), sofort fertig gezeichnet.
- Titel, Zahl, Einheit, Status, Zeitraum, Normalbereich, Balken und Graph tragen `data-zoom` – sie sind die Partner der Zeile und fliegen beim Öffnen von dort hierher. Kicker und Notiz blenden als `.ng-zoom-in` nach.
- Platzhalter: Die eigentliche Detailseite ist noch nicht gestaltet. Dieser Kopf bleibt, darunter kommt ihr Inhalt.
