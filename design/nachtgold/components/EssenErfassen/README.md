# EssenErfassen

Das Fenster „Essen erfassen“ (`LogWindow`): eine Stelle für alle Wege, Essen einzutragen.

**Der Aufrufer liefert:** `db`, `meal` und `onMeal`, `recent` (Stand beim Öffnen, damit die Liste beim Hinzufügen nicht springt), `added` (in dieser Sitzung hinzugefügt) sowie `onOpen`, `onQuickAdd`, `onMethod`, `onNewRecipe`, `onDone`, `onClose`.

- Mahlzeit als Segmente, vorgewählt nach Uhrzeit (`until` je Mahlzeit), an vergangenen Tagen die erste leere.
- Suche über Lebensmittel und eigene Gerichte; geprüfte Werte zuerst. Ohne Treffer: „Gericht anlegen“.
- Vier Kacheln: Foto, Barcode, Sprechen, Schnell – jede wächst zu ihrem Bildschirm.
- Zuletzt, Favoriten, Meine Gerichte (mit „Neu“). Plus nimmt die übliche Portion und wird zum Haken; noch einmal tippen nimmt sie heraus. Unten zählt eine Leiste mit („2 Einträge in Abendessen · 253 kcal“) und „Fertig“ in Gold.
