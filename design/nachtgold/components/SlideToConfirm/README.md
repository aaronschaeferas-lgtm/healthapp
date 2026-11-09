# SlideToConfirm

Schieber zum Bestätigen, wie „Zum Entsperren schieben“: ein goldener Knopf in einer eingelassenen Rille, den man ans andere Ende zieht. Startet das Training, ohne dass ein versehentlicher Tipp etwas auslöst.

**Der Aufrufer liefert:** `side` (`start`: Knopf links, nach rechts schieben; `end`: Knopf rechts, nach links schieben), `label`, `icon` und `endIcon` (Standard `play` und `stop`), `ariaLabel` und `onConfirm`. Optional `onProgress(0–1)`, um etwa das Plasma mitzuführen, und `threshold` (Standard 0,86).

- Rille aus `range-groove` mit Innenschatten, 60 px hoch; Knopf 52 px in `gold` mit `shadow-gold`, Icon in `on-gold`. Der Knopf ist die eine goldene Fläche der Ansicht.
- Text in 15/600 `ink-muted` mit einem Lichtlauf in `ink` (2,8 s), der in Schieberichtung wandert. Beim Ziehen blendet er aus und weicht 26 px mit.
- Ziehen: Der Knopf folgt dem Finger 1:1 und wächst auf 1,06, hinter ihm füllt sich eine goldene Spur. Ab 86 % oder bei schnellem Wurf über die Hälfte rastet er ein: Die Rille leuchtet kurz golden, nach 260 ms kommt `onConfirm`. Sonst federt er zurück (`ease-spring`).
- Nach dem Einrasten liegt der Knopf schon am anderen Ende. Wechselt der Aufrufer `side`, wird daraus ohne Sprung der Gegenschieber (Play blendet in Stop über, der Text wird „Zum Beenden schieben“).
- Antippen startet nichts: Der Knopf stupst 26 px in Schieberichtung und federt zurück.
- Tastatur und Screenreader: Der Knopf ist ein Button mit `ariaLabel`; Enter oder Leertaste bestätigt direkt.
- In der App beim Einrasten eine mittlere Haptik, beim Bestätigen eine Erfolgs-Haptik.
