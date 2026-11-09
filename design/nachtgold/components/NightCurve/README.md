# NightCurve

Die Nacht als eine einzige Linie: oben wach, darunter REM, Kern und unten Tiefschlaf. Je tiefer der Schlaf, desto dunkler das Blau unter der Linie. Ersetzt Schlafuhr und Hypnogramm.

**Der Aufrufer liefert:** `bed` („23:12“) und `segments` (Phasen in Reihenfolge als `[phase, Minuten]`, Phase `wach`, `kern`, `tief`, `rem`); optional `height` (250, auf der Seite 290) und `zoom`.

- Vier Bahnen mit Namen links (`Wach`, `REM`, `Kern`, `Tief`) und Haarlinien. Die Linie springt mit runden Ecken zwischen den Bahnen; ihr Verlauf geht von `stage-awake` oben bis zu tiefem Blau unten, mit leichtem Schein.
- Beschriftet sind nur Einschlafen und Aufstehen („23:12“, „7:24“). Keine Dauern, keine Zyklenzahl: Wer mehr wissen will, fährt die Linie ab.
- Abfahren zeigt eine senkrechte Haarlinie und oben „2:14 · Tiefschlaf“; die Bahn der Phase wird hell. Nach dem Loslassen 1,2 s stehen.
- Eintritt: Die Linie zeichnet sich in 1,8 s von links (`ease-travel`), die Fläche blendet nach.
- Darunter steht auf der Seite die `StageBar` mit den Anteilen und die vier Phasen mit Dauer.
