# RecoveryDial

Das Zifferblatt für die eine Hero-Zahl einer Ansicht: 61 Striche über 270°, die bis zum Wert nacheinander in der Tonfarbe aufleuchten, darin die dünne Zahl.

Striche: 9 × 1,9 px, jeder fünfte 15 × 2,8 px (bei 280 px Größe, skaliert mit `size`).

**Der Aufrufer liefert:** `value` und `max` (Standard 100), `label`, optional `delta` („▲ 8 über Ø 7 Tage“) und `onPress`, das das Detail-Blatt öffnet. `size` skaliert alles (Standard 280).

- Direkt auf dem Plasma, ohne Karte; darunter optional eine `StatusPill`.
- Beim Erscheinen: Striche mit 17 ms Versatz, Zahl zählt in 1,4 s hoch, ein Leuchtpunkt markiert den Wert, der Lünettenring dreht sich in 140 s einmal.
- Nur eine pro Ansicht. Für Nebenwerte `MetricCard` nehmen.
- `zoom="dial"` macht das Zifferblatt zur Quelle (Startseite) bzw. zum Ziel (Erholungsseite) des Zoom-Übergangs; `instant` zeigt es sofort fertig ohne Aufleuchten und Hochzählen (Ziel des Übergangs). `onPress` bekommt das Klick-Ereignis, `event.currentTarget` ist die Quelle.
- Im Auge steht auf der Startseite „Erholung“, auf der Erholungsseite die Zone („Hoch“).
