# FotoErkennung

Was AyriAI erkannt hat (`AiResult`), nach Foto oder Sprechen.

**Der Aufrufer liefert:** `db`, `source` (`photo` oder `text`), `title` bzw. `input`, `items` (mit `sure`), `onChange`, `onRemove`, `onAdd`, `onBack`.

- Kopf: Vorschaubild und Name des Gerichts bzw. der gesagte Satz in Anführungszeichen.
- Bis zur Erkennung (1,3 s) ein ruhiger Platzhalter statt der Zahl, dann zählen die Kalorien hoch.
- Je Bestandteil Name, Portion, kcal, Stepper und Entfernen. Geschätztes trägt „prüfen“ in `copper`; die Notiz von AyriAI nennt es beim Namen. Ändern setzt es auf sicher.
- Eine goldene Aktion für alles zusammen; danach schließt das Fenster mit Bestätigung und „Rückgängig“.
