# RecoveryPage

Der Inhalt der Unterseite „Erholung“, fertig zusammengesetzt; wird in `ZoomTransition` aus dem Zifferblatt der Startseite geöffnet.

**Der Aufrufer liefert:** `data` mit `score`, `normal`, `kicker`, `delta`, `lead`, `summary`, `parts` (mit `verdict`), `deductions`, `checks`, `history`, `historyLabels`, `curveMarkers`, `rules`, `foot`. Die Struktur steht in `index.d.ts` (`RecoveryData`) und vollständig als Beispiel in `components/Erholung/preview.html`.

Aufbau von oben nach unten:

1. **Erster Bildschirm, allein:** Datum, Titel „Erholung“; mittig `RecoveryDial` (gleiche Zahl wie auf der Startseite, im Auge die Zone „Hoch“) und ein Satz („Besser erholt als an einem normalen Tag. Heute verträgst du hohe Intensität.“); unten `ZoneScale` mit „Normal 70“.
2. `ScoreBreakdown` „Was den Wert ausmacht“ im ruhigen Modus – der Kern der Seite.
3. `ScoreHistory` „Letzte 30 Tage“, ruhig: „22 von 30 Tagen hoch“.
4. `Disclosure` „So wird der Erholungswert berechnet“ (geschlossen) mit `ScoreCurve` und sechs Regeln.
5. Eine Fußzeile: „Apple Health · Basis aus 28 von 30 Nächten · berechnet heute um 6:42“.

Die Seite scrollt selbst (`data-zoom-scroll`); am oberen Rand blendet der Titel in die Leiste ein. Schließen über Zurück, Esc oder vom linken Rand wischen.
