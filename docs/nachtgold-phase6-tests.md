# Nachtgold Phase 6 – Testliste (Tag + Kalender)

Vorher im Ordner `HealthMetricsApp` `xcodegen generate` ausführen (neu: `Models/DayFlow.swift`,
`Services/TravelTimes.swift`, `Views/Day/NGDayParts.swift`, `NGDayTab.swift`, `NGDayPages.swift`,
`NGCalendarPage.swift`), dann in Xcode bauen. Erinnerungen-App und Standort werden beim ersten Bedarf erfragt.

## Tageszeit und Ring
- [ ] Kopf „Mi, 11. Nov · 8:05“ und Gruß „Guten Morgen“ / „Dein Tag“ / „Guten Abend“ / „Gute Nacht“.
- [ ] Morgens bis Losgehen (Beginn − Weg − 10 min Puffer) bzw. bis „Losgehen“ gedrückt; ohne Termin außer Haus 2 h nach dem Aufstehen.
- [ ] Tagsüber bis 19:30 bzw. 30 min nach dem letzten Termin, der vor 20 Uhr beginnt; danach abends; Wecker gestellt → Nacht.
- [ ] Online-Termine (Teams/Zoom/Meet-Link) zählen nicht für Losgehen.
- [ ] Ring: Aufstehen links, Bett rechts, Striche bis jetzt in dawn/gold/moon, Termine als Punkte (vergangen gefüllt, nächster golden, Training kupfern), Mitte die eine Zeit; nach dem Wecker Mond mit Sternen.
- [ ] Kapseln unter dem Ring: Anlass („Zahnarzt um 15:00“) und Wetter; Plasma folgt der Tageszeit.

## Morgens
- [ ] Erledigen (Standardliste bzw. eigene, Ergänzungen morgens), Einpacken (immer dabei + Regeln mit Begründung und Blitz).
- [ ] Haken in Jade, Erledigtes rutscht nach unten; „Weiter, Rest später“ → gestrichelter Kupfer-Knoten.
- [ ] Offen ist nur der Schritt, der dran ist; andere antippen zeigt hinein.
- [ ] „Losgehen“ (bzw. „Tag beginnen“) mit Rückfrage, wenn noch etwas offen ist; danach tagsüber „unterwegs“.
- [ ] „Heute“: Termine des Tages, Tippen öffnet die Termin-Seite (zoomt aus der Zeile).

## Tagsüber
- [ ] Termine als Schritte: vergangen in Jade, laufend mit Verlauf und „Danach …“, nächster offen mit Weg, Losgehen (knapp kupfern), Mitbringen-Kapseln (eingepackt in Jade).
- [ ] Goldene Aktion: Route starten (Apple Karten, Verkehrsmittel), Beitreten (Link), Training öffnen; „Details“ öffnet den Termin.
- [ ] Ganztägiges als Kapseln oben; „Feierabend“ als letzter Schritt; „+“ öffnet „Neu“.
- [ ] Wege aus Apple Karten (Termin mit Adresse, Standort erlaubt), sonst feste Wegzeit.
- [ ] Aufgaben: mit Erinnerungen-Zugriff Liste „Vela“ (offen, ohne Frist, heute erledigt), hinzufügen, abhaken, Frist knapp kupfern; ohne Zugriff in der App, „Mit Erinnerungen abgleichen“.

## Abends
- [ ] Tag abschließen: drei Ringe, offene Aufgaben „Erledigt“/„Morgen“, aufklappbar Stimmung, ein Satz, Dankbarkeit, Kopf leeren (ablegen, morgen, entfernen), „Tag abschließen“.
- [ ] Für morgen richten (Wetter morgen, Regeln aus Terminen von morgen, Laufsachen bei Training vor 11 Uhr), Vor dem Schlafen (Abendroutine + Ergänzungen abends).
- [ ] Schlafen gehen: „Wecker stellen · 6:45“ (AlarmKit bzw. Mitteilung), danach Wecker mit ±15 min, „Gute Nacht“.

## Seiten
- [ ] Termin: Zeit groß, Ort mit Karte + Weg/Losgehen bzw. Online mit „Link kopieren“, Mitbringen, Notiz, Dabei, Erinnerung (Keine/10/30/60), Aktion, Bearbeiten, Löschen → Meldung mit „Rückgängig“; fremde Einladungen nur lesbar.
- [ ] Neu: Termin/Aufgabe, Freitext oder Diktat füllt die Felder, Tag-Chips, Beginn/Ende in 15 min, Ort, Erinnerung; Aufgabe „Jeden Tag“ → Routine; wiederkehrende Termine fragen „Nur dieser / Alle folgenden“.
- [ ] Routinen: Morgens (Puffer, Wegzeit, Unterwegs, Erinnerung zum Losgehen, Listen bearbeiten, lange drücken = sortieren), Abends (Ins Bett mit Vorschlag, Wecker-Hinweis, Vor dem Schlafen, Erinnerungen, Ergänzungen).
- [ ] Kalender – Planen: drei Tage 7–24 Uhr, ‹ ›, Jetzt-Linie, halten + ziehen (15-min-Raster, Haptik, anderer Tag), unterer Rand = Dauer, Überschneidungen nebeneinander mit Kupferrand, Meldung mit Rückgängig; Training aus dem Plan und Einladungen lassen sich nicht ziehen.
- [ ] Kalender – Monat: Punkte je Tag, Tag wählen, Liste darunter, „Planen“ springt ab diesem Tag; „+“ legt einen Termin an.
- [ ] Journal weiter über den Verweis im Tab erreichbar.
