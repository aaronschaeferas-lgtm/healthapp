# FactorRow

Eine Zeile „Faktor · Wert“ mit dünnem Balken, der sich in der Tonfarbe füllt – die Bausteine im Detail-Blatt.

**Der Aufrufer liefert:** `name`, `value` (formatiert), `ratio` (0–1), `tone`. Im Blatt `active={open}` und `stagger` (260 ms + 80 ms je Zeile), damit sich die Balken beim Öffnen nacheinander füllen.

- Drei bis fünf Faktoren pro Blatt, wichtigster zuerst.
- Name in `ink-body`, Wert fett in `ink`.
