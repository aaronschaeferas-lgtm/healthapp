# Mahlzeitzeilen

`MealRow` und `FoodRow`: eine Mahlzeit im Tab, ein Lebensmittel in Listen.

- `MealRow`: Symbol in `leaf` auf zartem Grund (leer: grau), Name mit Uhrzeit, Inhalt in einer Zeile („Haferflocken, Skyr und 2 weitere“), Kalorien, Glas-Plus. Tippen öffnet die Seite der Mahlzeit; Name und Kalorien tragen Zoom-Namen.
- `FoodRow`: Name mit Abzeichen („Gericht“, „Ungeprüft“), Portion, Kalorien, Plus. Hinzugefügt wird das Plus zum Haken auf `leaf`.
- **Der Aufrufer liefert:** bei `MealRow` `meal`, `items`, `total`, `time`, `db`, `onOpen`, `onAdd`; bei `FoodRow` `name`, `sub`, `kcal`, `recipe`, `verified`, `added`, `onOpen`, `onAdd`.
