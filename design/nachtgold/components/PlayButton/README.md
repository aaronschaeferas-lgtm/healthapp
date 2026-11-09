# PlayButton

Der goldene Kreis-Knopf für die Hauptaktion: startet ein Training und wird währenddessen zum Stopp-Knopf.

**Der Aufrufer liefert:** `onPress`, `playing` und optional `label` (sonst „Training starten“ / „Training beenden“). Größe 56, klein 44.

- Genau einmal pro Ansicht; `gold` ist sonst keine Flächenfarbe.
- Icon in `on-gold`; drückt auf 0,9 und federt mit `ease-spring` zurück.
- Für Start und Stopp eines Trainings nimmt die `SessionCard` den `SlideToConfirm`; der PlayButton bleibt für Abspielen ohne Folgen (z. B. eine Atemübung anhören).
