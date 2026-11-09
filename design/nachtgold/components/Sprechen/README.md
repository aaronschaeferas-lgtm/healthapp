# Sprechen

Sagen oder schreiben, was es gab (`TextLog`); AyriAI macht daraus Einträge.

**Der Aufrufer liefert:** `sample` (Prototyp: wird beim Tippen aufs Mikrofon eingetippt), `onRecognize`, `onBack`.

- Ein Textfeld, darunter der Mikrofon-Knopf; während des Zuhörens in `leaf`, das Symbol pulsiert sanft.
- „Erkennen“ in Gold, ab vier Zeichen; danach setzt sich das Ergebnis (`AiResult`).
