# Countdown

`Countdown({ onDone })` – 3 · 2 · 1 · Los auf OLED-Schwarz.

- Jede Ziffer kommt groß und dünn herein. Ein Kranz aus 60 Teilstrichen verliert je Sekunde ein Drittel.
- Bei „Los“ füllt ein Kupferkreis den Schirm (520 ms) und geht ins Live über.
- Haptik je Sekunde kurz, bei „Los“ kräftig. Tippen irgendwo („Tippen zum Überspringen“) startet sofort.
- Bei „Bewegung reduzieren“ geht es ohne Kreis direkt ins Live.

Die Vorschau läuft in einer Schleife.

Davor öffnet sich der Countdown als schwarzer Kreis aus dem Startknopf (620 ms). Nach „Los“ blendet Live über das Kupfer.
