# TabBar

Die schwebende Glas-Tab-Leiste: vier Bereiche, eine Linse gleitet zum gewählten Tab, dehnt sich dabei kurz und hellt auf.

**Der Aufrufer liefert:** `tabs` (Standard: Heute, Training, Ernährung, Tag; „Körper“ gibt es nicht mehr – die Vitalwerte stehen auf Heute), `value` und `onChange` oder nur `defaultValue`.

- Unten, `space-l` seitlich und `space-3xl` vom Rand, 64 px hoch.
- Aktiver Tab: Icon und Label in `gold-light`, Linse `lens` → beim Gleiten `lens-lit`.
- Gleitet bei offenem Blatt nach unten weg (130 px) und beim Öffnen der Ansicht von unten herein.
- `dots`: Indizes der Tabs, die einen kleinen Punkt in `gold` tragen, z. B. `[1]` (Training), solange im Training ein erkanntes Training auf Bestätigung wartet.
