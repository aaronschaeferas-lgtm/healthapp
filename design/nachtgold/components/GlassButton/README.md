# GlassButton

Ein runder, schwebender Glas-Knopf für eine einzelne Funktion – Suchen, Hinzufügen, Kalender.

**Der Aufrufer liefert:** `label` (Pflicht, wird zum `aria-label`), `icon` oder eigenen Inhalt als `children`, `onPress`, `size` (48 Standard, 64 neben der Tab-Leiste).

- Nur auf der Funktionsebene über dem Inhalt, nie in einer Karte und nie auf anderem Glas.
- Drückt auf 1,06 und federt mit `ease-spring` zurück.
- Untereinander mindestens `space-s` Abstand; gehören zwei Knöpfe zusammen, eine `GlassGroup` nehmen.
