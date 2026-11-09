# SleepPage

Der Inhalt der Unterseite „Schlaf“, fertig zusammengesetzt; öffnet sich in `ZoomTransition` aus der Schlaf-Karte der Startseite.

**Der Aufrufer liefert:** `data` mit `score`, `normal` (Schnitt der Scores, z. B. 80), `bed`, `segments`, `stages`, `kicker`, `lead`, `summary`, `parts` (mit `verdict`), `windows`, `history`, `historyLabels`, `explainLead`, `rules`, `foot`. Vollständiges Beispiel in `components/Schlaf/preview.html`, Struktur in `index.d.ts` (`SleepData`).

Aufbau:

1. **Erster Bildschirm, allein:** „Nacht auf Freitag, 6. November“, Titel „Schlaf“; groß die Schlafdauer „7:42 h“ in `moon-light`, ein Satz („Tief und ruhig geschlafen, nur später ins Bett als sonst.“), die Kapsel „Score 86 · gut“. Unten bündig `NightCurve`, `StageBar` und darunter die vier Phasen mit Dauer (Tief 1:12 h, Kern 4:32 h, REM 1:58 h, Wach 0:30 h) – sie sind die Antwort der Seite und stehen deshalb ohne Antippen da.
2. `ScoreBreakdown` „Was den Wert ausmacht“ im ruhigen Modus: je Baustein ein Urteil in Worten, Zahlen erst aufgeklappt.
3. `SleepWindows` „Schlafenszeit“ mit einem Satz.
4. `ScoreHistory` „Letzte 30 Nächte“, ruhig: „18 von 30 Nächten gut“.
5. `Disclosure` „So wird der Schlafscore berechnet“ (geschlossen).
6. Eine Fußzeile: „Apple Watch über Apple Health · ausgewertet heute um 7:31“.

Der erste Block füllt genau den Bildschirm (`ng-page-first`, Containerhöhe minus Kopf), damit der nächste Abschnitt nicht hereinragt. Die Nachtlinie nimmt sich die Höhe, die übrig bleibt: 300 px bei 844 hoch, 248 bei 760, mindestens 180; `curveHeight` legt sie fest.
