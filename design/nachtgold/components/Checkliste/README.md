# Checkliste

`Checklist`, `CheckRow` und `RoutineProgress`: Gruppen zum Abhaken mit Fortschritt.

**Der Aufrufer liefert:** `groups` (Titel, Einträge mit `why`, `auto`), `isDone(id)`, `onToggle(id, done)`; bei `RoutineProgress` `done`, `total`, `doneText`.

- Haken: Kreis füllt sich in Jade und federt, der Haken zeichnet sich, ein Strich zieht durch den Text. Erledigtes gleitet ans Ende seiner Gruppe.
- Gruppenkopf mit „2 / 5“. Was die App ergänzt, trägt einen kleinen Blitz in `gold-light` und den Grund.
- Fortschritt im Ton der Tageszeit (`dawn`, Gold, `moon`), voll in Jade mit „Startklar“ bzw. „Bereit für die Nacht“.
