# Termin

Die Seite eines Termins (`EventPage` mit `PlaceMap`), zoomt aus seiner Zeile; der Titel fliegt mit.

**Der Aufrufer liefert:** `data`, `ev`, `now`, `isDone` und `onToggle` (dieselben Haken wie in der Packliste), `onAction` (`route`, `join`, `copy`), `onTraining`, `onEdit`, `onDelete`, `onRemind`; `bare` in der Zoom-Seite.

- Kopf: Tag und Art, Titel, Beginn groß mit „bis 18:50 · in 6 min“ (laufend in Jade).
- Ort als ruhige Skizze mit Weg als Strichlinie und „6 min Weg · losgehen 17:44“; online statt Karte „Link kopieren“.
- Mitbringen, Notiz, Dabei (Initialen), Erinnerung (Keine, 10 min, 30 min, 1 h).
- Eine Aktion in Gold je Art: Route starten, Beitreten, Training öffnen. Darunter Bearbeiten und Löschen (mit Rückfrage und „Rückgängig“).
