# Mahlzeit

Die Seite einer Mahlzeit (`MealPage`), zoomt aus ihrer Zeile im Tab.

**Der Aufrufer liefert:** `db`, `day` und `mealModel` (aus `Nachtgold.nutrition.model`), `onItem`, `onAdd`, `onRecipe`, `onCopy`, `onClear`; `bare` in der Zoom-Seite (ohne eigenen Zurück-Knopf).

- Kopf: Tag und Uhrzeit, Name der Mahlzeit (fliegt aus der Zeile), Kalorien als `numeral-xl` (fliegen ebenfalls), „43 g Eiweiß · 28 % vom Tagesziel“.
- Makros als `MacroSplit`, Einträge als Zeilen – Tippen öffnet die Portion zum Ändern oder Entfernen.
- „Hinzufügen“ in Gold. Darunter „Als Gericht sichern“ (ab zwei Lebensmitteln), „Auf heute kopieren“ (vergangene Tage) und „… leeren“ mit Rückfrage.
