# Nachtgold Phase 5 – Testliste (Ernährung)

Vorher im Ordner `HealthMetricsApp` `xcodegen generate` ausführen (neu: `WaterStore.swift`, `NGNutritionParts.swift`,
`NGNutritionPages.swift`; gelöscht: `NutritionTrendsView.swift`), dann in Xcode bauen. Apple Health fragt einmal neu
nach Wasser (Schreiben).

## Tab Ernährung
- [ ] Kopf „Heute, 11. Nov.“ + „Ernährung“, Tagesauswahl rechts mit Punkten (im Ziel / darunter / darüber); Tippen auf die kleine Zeile → zurück zu heute.
- [ ] Ring in leaf: Striche bis zum Gegessenen, Mahlzeiten als Punkte, „kcal noch frei“; über dem Ziel kupfern „kcal über dem Ziel“; vergangene Tage „kcal gegessen“.
- [ ] Kapseln „Ziel 2.550“ (zoomt in die Ziele) und „1.313 gegessen“ (nur heute); Pause „Urlaub“ → „Nur protokolliert“.
- [ ] Karte: Satz („Bis zum Ziel von … – Intervalle um 18:00 ist eingerechnet.“ bzw. Urteil des Tages), drei Makros (über 110 % kupfern), goldenes „Essen erfassen“ / „Essen nachtragen“.
- [ ] Mahlzeiten: Symbol, Name, Uhrzeit, Inhalt, kcal, Glas-Plus; leere Zeile „Noch nichts erfasst“; lange drücken: hinzufügen, wie gestern, sichern, kopieren, alle löschen (mit Rückgängig).
- [ ] Wasser: Tippen füllt das nächste Glas, Tippen auf das letzte volle leert es; „1,5 von 2,5 l“; Eintrag erscheint in Apple Health.
- [ ] Fasten-Zeile nur mit aktivem Fastenplan (Starten/Beenden, Tippen öffnet die Einstellungen).
- [ ] Diese Woche: Balken Mo–So gegen das Tagesziel (heute gestreift, über kupfern, darunter blass), „Im Ziel an … · Ø …“, „Verlauf“.
- [ ] Gewicht: „−0,4 kg in 30 Tagen“, Wert, Plus → Fenster „Gewicht“; Tippen auf die Zeile → Gewicht-Seite. Auf Heute steht kein Gewicht mehr.
- [ ] Erneutes Tippen auf den Tab → heute, nach oben.

## Seiten
- [ ] Mahlzeit (zoomt aus der Zeile): kcal, „… g Eiweiß · … % vom Tagesziel“, Makro-Anteile, Einträge (Tippen = Portion, lange drücken = verschieben/entfernen), „Hinzufügen“, „Als Gericht sichern“ (ab 2 Einträgen), „Auf heute kopieren“ (vergangene Tage), „… leeren“ mit Rückfrage.
- [ ] Nährwerte (zoomt aus den Makros): Eiweiß groß, Makros mit Kalorienanteil, Ballaststoffe/Zucker/gesättigte Fette/Salz/Wasser gegen Richtwerte, „So entstehen deine Ziele“, „Ziele ändern“.
- [ ] Verlauf (zoomt aus „Diese Woche“): 1 W / 4 W / 3 M, Ø kcal, Balken (bei vielen Tagen schmal mit Anfang/Ende), Makros im Schnitt, Gewicht mit Kurve und „Eintragen“, Wasser, Dein Verbrauch, größte Kalorienquellen.
- [ ] Gewicht eintragen: Heute/Gestern, ±0,1 kg (Halten wiederholt), „Eintragen“ → Apple Health, Gewicht-Zeile aktualisiert sich.

## Essen erfassen
- [ ] Fenster mit Leaf-Plasma: Tag, Mahlzeit nach Uhrzeit vorgewählt, Suche, vier Kacheln, Zuletzt (6 + „Alle zeigen“), Favoriten, Meine Gerichte (+ gesicherte Mahlzeiten, „Neu“), „… wie gestern“.
- [ ] Plus → Haken (leaf), zweites Tippen nimmt den Eintrag wieder heraus; Leiste „n Einträge in … · kcal“ + „Fertig“.
- [ ] Schließen (auch Wischen) → Meldung mit „Rückgängig“ (4,6 s) im Tab bzw. auf der Mahlzeit-Seite; Rückgängig entfernt alles aus dem Fenster.
- [ ] Suche: Beschreibung → „Mit AyriAI erfassen“; eigene/Grundnahrungsmittel, Markenprodukte (Open Food Facts), „Nichts gefunden“, „Eigenes Lebensmittel anlegen“, „Gericht anlegen“.
- [ ] Portion: Name + Stern, kcal mit Menge und „danach … frei“, Einheit-Chips, Menge ±/Halten/Eintippen, Makro-Anteile, Nährwerte je 100 g mit Quelle; „Zu … hinzufügen“; Bearbeiten: Mahlzeit, „Entfernen“, „Sichern“.

## Wege
- [ ] Foto: Bild mit Pillen, Orb nur während der Erkennung, kcal groß, Zeilen mit ±/Eintippen/✕, „prüfen“ + Hinweis, „Etwas fehlt“, „Zu … hinzufügen“.
- [ ] Sprechen: Text schreiben oder diktieren (Orb hört zu), „Erkennen“ → Ergebnis wie beim Foto.
- [ ] Barcode: Glas-Knöpfe, Treffer leaf, „Nummer eingeben“ schlägt Ziffern nach; unbekannt → Tabelle fotografieren / Produkt anlegen.
- [ ] Schnell: kcal groß (±10, Eintippen), Makros ±5 g, Name; Bearbeiten mit Mahlzeit, Entfernen, Sichern.
- [ ] Gericht anlegen: Name, Zutaten (Suche/Scan, ✕), Portionen, Werte je Portion, „Gericht sichern“; Bearbeiten/Löschen über lange drücken in „Meine Gerichte“.

## Ziele
- [ ] Abnehmen/Halten/Aufbauen, kcal groß, Satz „Am Ruhetag. An Trainingstagen bis …“, Tempo (mit Ankunft und Warnung), „Training einrechnen“.
- [ ] Trainingstag im übernommenen Wochenplan: Ziel + Hälfte des geplanten Verbrauchs (statt pauschal +250), Ruhetage etwas weniger.
- [ ] „So wird gerechnet“ aufklappbar (Grundumsatz, Alltag, Training, Defizit, Ruhetag, Hinweise).
- [ ] Makros: Vorlagen Ausgewogen/Sportlich/Eiweißreich/Low Carb setzen die Werte (5-g-Raster); „Eigene“ mit g/kg-Steppern; Anteile-Leiste.
- [ ] Wasser am Tag 1–5 l in 0,25-l-Schritten (Gläser im Tab passen sich an).
- [ ] Automatik (Smarte Anpassung, Trainingskalorien gutschreiben), Intervallfasten einrichten, Mahlzeiten bearbeiten/hinzufügen.
