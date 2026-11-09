# Lebensmittel

Die Portion eines Lebensmittels oder Gerichts (`FoodDetail`).

**Der Aufrufer liefert:** `db`, `entry` (`{ food }` oder `{ recipe }`), `mode` (`add` oder `edit`), `initial` (`{ n, u }`), `mealLabel`, `fav` und `onFav`, `onSave`, `onRemove`, `onBack`.

- Kopf mit Name und Stern (Favorit, `leaf-light` wenn gesetzt), darunter die Kalorien als `numeral-l`, die gleiten, wenn sich die Menge ändert.
- Einheit als Chips (Gramm, Becher · 150 g …); beim Wechsel bleibt die Menge in Gramm etwa gleich. Menge mit Stepper (Gramm in 5er/10er-Schritten, Einheiten in halben), Halten wiederholt.
- Makros als `MacroSplit`; Gerichte zeigen ihre Zutaten je Portion; „Nährwerte je 100 g“ klappt auf, mit „Werte geprüft“ oder „nicht geprüft“.
- Unten in Gold „Zu Abendessen hinzufügen“, beim Ändern „Entfernen“ (Text, `alert-light`) und „Sichern“.
