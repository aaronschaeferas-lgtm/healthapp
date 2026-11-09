# LoadZones

Erklärt die Belastung am besten: wie viele Minuten in welcher Pulszone lagen.

**Der Aufrufer liefert:** `minutes` (fünf Werte, Zone 1 bis 5), `maxHr`; optional `estimated` (Maximalpuls geschätzt), `lead` (ein Satz), `onAdjust`, `adjustLabel`, `title`.

- Kopf: Titel „Zeit in den Pulszonen“ und ein Satz, der Zone 4 und 5 nennt („In Zone 4 warst du 2 Minuten, in Zone 5 gar nicht.“).
- Fünf Zeilen: „Zone 3 · Aerob“ (Namen wie im Training: Regeneration, Grundlage, Aerob, Schwelle, Maximal), rechts die Minuten. Darunter ein Balken im Verhältnis zur längsten Zone; die Farbe wird von Zone 1 bis 5 kräftiger (`copper` mit 30 / 50 / 74 %, dann `copper`, dann `copper-light` mit Schein).
- Antippen klappt eine Zeile auf: „131–150 bpm, 70–80 % deines Maximalpulses. Jede Minute zählt 2 Punkte, heute 18 von 82.“
- Unten: „Die Zonen kommen aus deinem Maximalpuls von 187, geschätzt aus deinem Alter.“ und der Textknopf „Maximalpuls anpassen“ in `gold-light`. Ein zu hoch geschätzter Maximalpuls macht die Belastung systematisch zu niedrig.
