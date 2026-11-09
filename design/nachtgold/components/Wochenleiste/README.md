# Wochenleiste

`WeekScroller`: zwei Wochen zum Wischen, eine ganze Woche im Bild.

**Der Aufrufer liefert:** `days`, `value`, `today`, `counts` (Termine je Tag), `onPick`.

- Kürzel, Datum und bis zu drei Punkte je Tag. Heute in `gold-light`, gewählt auf `fill-soft`, vergangene Tage gedämpft.
- Zwischen den Wochen etwas Luft. Beim Wählen scrollt die Leiste weich zur Woche des Tages.
