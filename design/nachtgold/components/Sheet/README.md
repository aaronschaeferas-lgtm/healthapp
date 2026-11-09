# Sheet

Das Detail-Blatt aus Glas: gleitet von unten herein, der Inhalt dahinter weicht zurück, nach unten wischen oder Escape schließt. Für kurze Details ohne eigene Seite; die großen Bereiche (Erholung, Schlaf, Belastung) haben inzwischen Bereichsseiten.

**Der Aufrufer liefert:** `open`, `onClose`, `label`, `tone`, optional `value` und `unit` (groß in `numeral-l`), `note` (AyriAI-Satz) und als `children` meist drei bis fünf `FactorRow`. Der Eltern-Container braucht `position: relative` und `overflow: hidden`.

**Was der Aufrufer dazu bewegt** (gleiches Timing, `dur-sheet`, `ease-luxe`):
- Inhaltsebene: `transform: translateY(14px) scale(.93)`, `border-radius: 40px`.
- Plasma: Ton der Messgröße, `speed={0.55}`, `opacity={0.7}`.
- Tab-Leiste und Live-Leiste gleiten nach unten weg.

- Schließt ab 120 px Zug oder bei schnellem Wischen; darüber federt es zurück, nach oben gibt es nur gedämpft nach.
- Ein Blatt zur Zeit.
