# Cardio-Live

`CardioLive` – das laufende Cardio-Training. OLED-Schwarz, Glas nur für die Steuerung.

## Aufbau

- Kopf: Minimieren, Titel, Statuspunkt mit Text („Läuft“, „Pausiert“, „Auto-Pause“), drei Seitenpunkte, Sperre.
- **Seite 1**: der Hauptwert je Ziel, 104 px dünn – Restdistanz, Restzeit, Zone, bei Intervallen die Restmeter der Runde mit Rundensegmenten und Pace-Check („4:02 · im Plan“), Bahnen. Darunter Puls mit schlagendem Herz, Zone und `ZoneMeter`, Linie der letzten 5 min (`Spark`), Kacheln je Art, letzter Split.
- **Seite 2**: Puls & Zonen (`ZoneTimes`), Ø und max.
- **Seite 3**: Karte (`RouteMap`) und Splits (`SplitList`), beide mit Leerzustand.
- Dock: Runde/Bahn +, Pause/Weiter, `HoldButton` „Halten zum Beenden“ (0,8 s, Gold).

## Zustände

Pausiert und Auto-Pause dimmen den Hauptwert und zeigen „Weiter“ groß. Gesperrt verdeckt das Dock, Entsperren durch 1 s Halten. Split-Toast 4 s. Puls getrennt bzw. ohne Puls: die Pulszeile wird ein Hinweis.

Haptik: Intervall- oder Phasenwechsel 2 × mittel, auch gesperrt; Split kurz doppelt.
