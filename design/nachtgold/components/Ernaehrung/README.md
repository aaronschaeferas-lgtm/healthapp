# Ernährung

Der Tab „Ernährung“, durchspielbar: Kalorien des Tages, Makros, Mahlzeiten, Wasser, Woche, Gewicht, dazu das Fenster zum Erfassen und die Seiten Mahlzeit, Nährwerte und Verlauf. Alles steckt in `NutritionArea`; Funktionen, Rechnung und Regeln stehen in **Ernaehrung.md**.

**Der Aufrufer liefert:** `data` (`NutritionData`, Beispiel `NUTRI` in der Vorschau), `visible`, `onState` (`windowOpen`, `pageOpen` – dann Tab-Leiste und Glas ausblenden), `onScroll` (für das Plasma). `initial` öffnet für Vorschauen direkt ein Fenster.

- Der Bereich hält das Protokoll selbst: Einträge, Wasser, Ziele, Gewicht, Favoriten, eigene Gerichte. In der App kommt das aus dem Speicher; die Rechnung (`Nachtgold.nutrition`) bleibt dieselbe.
- Plasma `leaf` mit 0,6; Kopf, Woche, Kalorien als Ring mit Kapseln, Karte mit Makros und der einen goldenen Aktion, Mahlzeiten, Wasser, Woche, Gewicht, Fußzeile.
- Seiten zoomen aus ihrer Zeile (`ZoomTransition`), Fenster-Bildschirme wechseln mit `WinStage` (aus der Kachel, seitlich, Erkennung setzt sich).
- Nach jedem Hinzufügen aus Foto, Sprechen und Schnell, nach Entfernen, Kopieren und Leeren: Bestätigung mit „Rückgängig“.
