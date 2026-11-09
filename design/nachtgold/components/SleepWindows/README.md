# SleepWindows

Zeigt Regelmäßigkeit: je Nacht eine Zeile mit dem Balken von „ins Bett“ bis „aufgestanden“, 14 Nächte untereinander, gestrichelte Linien beim Schnitt.

**Der Aufrufer liefert:** `nights` (je `label`, `bed`, `wake`, die letzte ist heute); optional `from` (22:00), `hours` (11), `title` („Schlafenszeit“) und `sentence`.

- Kopf: Titel, darunter ein Satz statt Zahlen: „Meist gehst du um 22:44 ins Bett. Heute 28 Minuten später.“ (unter 10 Minuten Abweichung: „Heute pünktlich.“).
- Heute in `moon` mit Schein, die anderen Nächte gedämpft. Beschriftet ist nur die Zeile „Heute“.
- Waagerecht, damit eine halbe Stunde gut sichtbar wird; Wochenenden fallen von selbst auf.
- Antippen oder Abfahren wählt eine Nacht und zeigt erst dann Tag und Zeiten oben rechts.
