# Heute-Karte

`TodayCard` – die Karte oben im Tab. Der erste zutreffende Zustand gilt:

1. **Läuft gerade** – „Fortsetzen“.
2. **Krank gemeldet** – nur der Hinweis, kein Start.
3. **Heute erledigt** (**Vorschlag**) – was gemacht wurde, „Noch etwas trainieren“.
4. **Ziel-Einheit** – Titel aus dem Plan, Vorgabe, Erholungssatz, Schieber „Zum Starten schieben“; bei Erholung unter 50 „Tauschen“.
5. **Vorlage** – geplante Vorlage, Schieber.
6. **Freier Tag** mit Vorlagen (Vorschlag) bzw. ohne („Bereit für heute“, „Training starten“).

Immer: „Anderes Training“ und, wenn geplant, „Danach · Vorlage“. Event-Tag und Ergebnis nehmen den Platz der Karte ein (siehe **ZielKarten**).

Seit dem 8. November gibt `TodayCard` die Zustände Plan, Vorlage und Vorschlag an `TodayStage` weiter: Name und große Zahl, die Form der Einheit (`SessionShape`, glüht beim Schieben), Start, Dauer und Pace, Bereitschaft, Schieber.

Im Tab steht Heute seit der Überarbeitung zugeklappt in „Diese Woche“ (`WeekCard` mit `TodayFold`); `TodayStage` bleibt die offene Bühne für andere Stellen. Laufend, krank, erledigt und Event-Tag zeigt weiter `TodayCard` als eigene Karte.
