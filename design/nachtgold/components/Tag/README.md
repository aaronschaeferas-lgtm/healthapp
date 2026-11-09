# Tag

Der Tab „Tag“, durchspielbar. Er führt durch die Tageszeit, die gerade dran ist: Gruß, Tagesring mit der einen Zeit und den Terminen als Punkten, Schritte der Phase, dazu morgens „Heute“, tagsüber Aufgaben; unten Kalender und Routinen. Alles steckt in `DayArea`; Funktionen, Rechnung und Regeln stehen in **Tag.md**.

**Der Aufrufer liefert:** `data` (`DayData`, Beispiel `TAG` in der Vorschau), `visible`, `onState` (`windowOpen`, `pageOpen`, `tone` fürs Plasma), `onScroll`, `onTraining` (wechselt auf den Tab Training), `simulate` (Uhrzeit im Kopf antippbar, nur Prototyp). `initial` startet Vorschauen mit Uhrzeit, Tageszeit oder Fenster.

- Die Tageszeit folgt der Uhr und dem Losgehen; es gibt keinen Umschalter. Das Plasma folgt (`dawn`, Gold, `moon`).
- Der Bereich hält Haken, Schritte („Weiter, Rest später“, „Tag abschließen“), Termine, Aufgaben und Routinen selbst; die Rechnung (`Nachtgold.day`) bleibt in der App dieselbe.
- Nach Losgehen, Wecker, verschobenen, neuen und gelöschten Terminen und verschobenen Aufgaben: Bestätigung, wo sinnvoll mit „Rückgängig“.
