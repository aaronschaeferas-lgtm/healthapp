# Barcode

Barcode scannen (`CameraView mode="barcode"`): breiter Rahmen, Scanlinie in `leaf-light`, „Nummer eingeben“.

**Der Aufrufer liefert:** `mode`, `onFound`, `onManual`, `onBack`, `auto` (Prototyp: nach 1,8 s erkannt; in dieser Vorschau aus, Rahmen antippen).

- Erkannt: doppelt kurze Haptik, weiter zur Portion (`FoodDetail`), die sich wie ein Ergebnis aufbaut.
- Unbekannte Codes führen in der App zu „Lebensmittel anlegen“ (noch nicht gestaltet, siehe **Ernaehrung.md**).
