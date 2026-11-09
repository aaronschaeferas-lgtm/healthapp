# GerichtAnlegen

Eigenes Gericht (`RecipeForm`): Name, Zutaten in Gramm, Portionen, Werte je Portion.

**Der Aufrufer liefert:** `db`, `initial` (z. B. aus einer Mahlzeit: Zutaten in Gramm, 1 Portion), `onSave`, `onBack`.

- Zutaten mit Stepper (10 g) und Entfernen; „Zutat hinzufügen“ sucht inline.
- Unten Kalorien je Portion als `metric-l` mit Gramm und `MacroSplit`.
- „Gericht sichern“ in Gold, sobald ein Name da ist. Aus dem Erfassen geht es zurück in die Liste, das Gericht steht dann unter „Meine Gerichte“.
