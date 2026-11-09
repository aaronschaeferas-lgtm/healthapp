# Wochenbalken

`DayStrip`, `WeekBars` und `KcalBars`: die Woche oben im Tab und die Kalorien je Tag gegen ihr Ziel.

- `DayStrip`: Mo–So mit Datum und Punkt (im Ziel `leaf`, darunter halbes `leaf`, darüber `copper`); heute in `leaf-light`, kommende Tage gesperrt. Tippen zeigt den Tag.
- `WeekBars`: ein Balken je Tag, die gestrichelte Linie ist 100 % des Tagesziels; heute gestreift, kommende Tage als flacher Strich.
- `KcalBars`: dasselbe für viele Tage, ab 15 schmal und mit Datum an den Enden.
- **Der Aufrufer liefert:** `days` bzw. `items` mit `state`, `eaten`, `goal` (aus `Nachtgold.nutrition.week`), bei `DayStrip` `value` und `onPick`.
