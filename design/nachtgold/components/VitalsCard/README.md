# VitalsCard

Die Vitalwerte der letzten Nacht als ruhige Liste: je Zeile Name, Wert und Bereichsbalken; Antippen klappt den Verlauf auf, das i öffnet die Detailseite.

**Der Aufrufer liefert:** `items` (siehe `VitalItem` in `index.d.ts`: `key`, `label`, `value`, `unit`, `low`/`high`, `min`/`max`, `tone`, `series`, `labels`, optional `average`, `decimals`, `signed`, `period`), `meta` („Letzte Nacht“) und `onInfo(key, zeile)`. Die Zeile ist das Quell-Element für `ZoomTransition`.

- Kopf: `section-title` „Vitalwerte“, darunter die gezählte Zeile „5 von 6 im Normalbereich“ in `ink-muted`.
- Zeilen: Name in 15/600, Wert in `vital-value`, Einheit in `meta`. Werte stehen in `ink`; nur ein Wert außerhalb wird `alert-light` und bekommt sein Wort („erhöht“). Keine Tonfarben in der geschlossenen Liste – so springt der eine auffällige Wert ins Auge.
- Haarlinien `hairline-strong` trennen die Zeilen und verschwinden neben einer offenen Zeile.
- **Aufklappen:** immer nur eine Zeile offen. Die Zeile bekommt `row-open` als Grund (Radius 20, konzentrisch in der Karte), klappt in `dur-expand` auf, der Wert rückt 44 px nach links und das i federt herein (`ease-spring`, 150 ms später). Der Graph zeichnet sich bei jedem Öffnen neu (1,15 s) mit Normalbereich-Band und Ø-Linie; Teile außerhalb des Bereichs werden `alert-light`.
- Abfahren des Graphen spiegelt Wert und Tag in die Zeile, wie früher in der HRV-Karte.
- Ton des Graphen je Messgröße: Atmung und Blutsauerstoff `moon`, Ruhepuls `jade`, HRV `gold`, VO₂max und Hauttemperatur `copper`.
