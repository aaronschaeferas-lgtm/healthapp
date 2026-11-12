# AyriAI

AyriAI als fertige Referenz: `AyriChat` legt sich als Ebene über die Seite, im Stil von Siri. Ein Lichtrand läuft um den Schirm, unten liegt das Eingabefeld aus Glas, darüber stehen Fragen groß und Antworten als Karten.

- Öffnen über den Orb oben rechts (`AyriButton`), Schließen über den Glas-Knopf, einen Tipp auf die dunkle Fläche oder Esc.
- `messages` ist der Verlauf zum Start; die Einschätzung des Tages trägt `isNew`.
- `suggestions` sind die Vorschläge über dem Feld. `reply(frage)` liefert im Prototyp die Antwort, `heard` den Satz, den „Sprechen“ versteht.
- Der Lichtrand zeigt den Zustand: ruhig, hört zu, denkt nach, antwortet.

In der Vorschau: einen Vorschlag antippen, selbst tippen oder das Mikrofon antippen.

Aufbau, Zustände und Regeln stehen auf der Seite **Abläufe**.
