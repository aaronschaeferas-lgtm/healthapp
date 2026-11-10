# Ernährung

Der Bereich Ernährung im Nachtgold-System: Tab „Ernährung“, das Fenster zum Erfassen (Suche, Foto, Barcode, Sprechen, Schnell, eigene Gerichte) und drei Seiten (Mahlzeit, Nährwerte, Verlauf). Entworfen am 8. November 2026, ohne Vorlage. Der Umfang folgt dem, was man von einer Ernährungsseite in einer Fitness-App erwartet. Gestaltet ist alles nach Nachtgold und den Regeln für Unterseiten.

Durchspielbar ist der Bereich auf der Seite **Ernährung** und im Prototyp über die Tab-Leiste. Jeder Screen hat außerdem eine eigene Vorschau in der Gruppe „Ernährung“. Die Werte sind Beispiele, die Rechnung ist echt: Kalorien, Makros und Ziele ergeben sich aus den Einträgen.

## Struktur in fünf Sätzen

1. **Der Tab beantwortet eine Frage: Wie viel ist heute noch frei?** Der erste Bildschirm zeigt die Kalorien des Tages als eine große Zahl. Darunter stehen ein Satz, der Tagesbalken, die drei Makros und genau eine goldene Aktion: „Essen erfassen“.
2. **Erfasst wird an einer Stelle.** Das Fenster „Essen erfassen“ bündelt alle Wege. Die Mahlzeit ist nach Uhrzeit vorgewählt. Darin stehen Suche, vier Wege (Foto, Barcode, Sprechen, Schnell) und drei Listen (Zuletzt, Favoriten, Meine Gerichte). Das Plus an einer Mahlzeit öffnet dasselbe Fenster mit dieser Mahlzeit.
3. **Plus ist sofort, Tippen ist genau.** Das Plus an einem Lebensmittel nimmt die übliche Portion; ein zweites Tippen nimmt sie wieder heraus. Tippen auf die Zeile öffnet die Portion mit Einheit und Menge.
4. **Der Tag ist eine Liste von Mahlzeiten.** Jede Mahlzeit ist eine Zeile mit Uhrzeit, Inhalt und Kalorien. Sie zoomt zu ihrer Seite, dort ändert man Einträge, sichert die Mahlzeit als Gericht oder kopiert sie auf heute. Wasser, Woche und Gewicht folgen darunter, je eine Karte.
5. **Ziele kommen aus dem Körper und dem Training.** Das Tagesziel ist Grundumsatz plus Alltag plus oder minus Tempo. An Trainingstagen kommt die Hälfte des Trainingsverbrauchs dazu. Darum steht oben „die Intervalle um 18:00 sind eingerechnet“.

## Funktionen

| Bereich | Funktion | Wo |
|---|---|---|
| Tag | Kalorien frei bzw. über dem Ziel; an vergangenen Tagen „gegessen“ mit Urteil | `NutritionTab`, Karte oben |
| | Kalorien als Ring wie auf „Heute“: Striche in `leaf` bis zum Gegessenen (über dem Ziel `copper`), Mahlzeiten als Punkte an ihrer Summe, groß „noch frei“; darunter Kapseln „Ziel 2.550“ (öffnet Ziele) und „gegessen“ | `TabDial` |
| | Eiweiß, Kohlenhydrate, Fett gegen das Ziel; über 110 % kupfern | `MacroTrio` → Seite Nährwerte |
| | Tagesauswahl im Kopf rechts neben „Ernährung“: so viele Tage, wie Platz haben, seitlich scrollbar, der gewählte Tag rückt in die Mitte; Punkt je Tag (im Ziel, darunter, darüber), Nachtragen für vergangene Tage | `DayStrip compact` |
| | Makros und „Essen erfassen“ in der Karte unter dem Ring; keine AyriAI-Zeile im Tab | `MacroTrio` |
| Mahlzeiten | Frühstück, Mittag, Snack, Abend mit Uhrzeit, Inhalt, Kalorien, Plus | `MealRow` |
| | Seite je Mahlzeit: Kalorien, Anteil am Tag, Makros, Einträge ändern oder entfernen | `MealPage` |
| | Als Gericht sichern, auf heute kopieren (vergangene Tage), leeren mit Rückfrage | `MealPage` |
| Erfassen | Mahlzeit wählen, Suche über Lebensmittel und eigene Gerichte, geprüfte Werte zuerst | `LogWindow` |
| | Zuletzt, Favoriten, Meine Gerichte; Plus = übliche Portion, zweites Tippen = zurück | `LogWindow`, `FoodRow` |
| | Portion: Einheit (Gramm, Becher, Stück …), Menge mit Halten, Kalorien, Makros, Nährwerte je 100 g, Favorit | `FoodDetail` |
| | Foto: AyriAI erkennt Bestandteile mit Mengen; Unsicheres ist markiert („prüfen“) | `CameraView`, `AiResult` |
| | Barcode: scannen oder Nummer eingeben, weiter zur Portion | `CameraView` → `FoodDetail` |
| | Sprechen oder schreiben: „Zwei Eier und ein Vollkornbrot …“ wird zu Einträgen | `TextLog` → `AiResult` |
| | Schnell: nur Kalorien, Makros freiwillig, mit Namen | `QuickAdd` |
| | Eigenes Gericht: Zutaten in Gramm, Portionen, Werte je Portion | `RecipeForm` |
| | Nach dem Hinzufügen: Bestätigung mit „Rückgängig“ (4,6 s) | Toast in `NutritionArea` |
| Wasser | Ein Glas je 250 ml, Tippen füllt das nächste, das letzte volle leert sich wieder | `WaterGlasses` |
| Nährwerte | Eiweiß als Zahl, Makros mit Anteil an den Kalorien, Ballaststoffe, Zucker, gesättigte Fette, Salz, Wasser gegen Richtwerte | `NutrientsPage`, `MacroRows` |
| Verlauf | 1 Woche, 4 Wochen, 3 Monate: Ø Kalorien, Tage im Ziel, Balken je Tag, Makros im Schnitt, Gewicht, Wasser | `HistoryPage`, `KcalBars` |
| Gewicht | Zeile im Tab mit Veränderung über 30 Tage; eintragen auf 0,1 kg, heute oder gestern | `WeightForm` |
| Ziele | Abnehmen, Halten, Aufbauen; Tempo; Training einrechnen; Makro-Verteilung (Ausgewogen, Sportlich, Eiweißreich, Low Carb, Eigene); Wasser; Rechnung aufklappbar | `GoalsForm` |

## Regeln für Ernährungs-Screens

- **Ton `leaf`:** Ernährung hat ihren eigenen Ton, ein helles Olivgrün (`leaf`, Text `leaf-light`, Plasma `plasma-leaf`). Er trägt Symbole, Balken im Ziel, Gläser und den Punkt „im Ziel“. Die Makros sind drei Stufen desselben Tons: `macro-protein` (hell), `macro-carbs`, `macro-fat` (dunkel). So bleiben sie eine Familie und konkurrieren nicht mit den Messgrößen der Startseite.
- **Über dem Ziel ist `copper`, nie `alert`.** Ein Tag über dem Ziel ist warm markiert (Zahl, gestreifter Überschuss, Punkt, Balken), aber kein Fehler. `alert` bleibt für Löschen und Entfernen.
- **Eine Aktion in Gold je Ansicht:** „Essen erfassen“ bzw. „Essen nachtragen“, „Zu Abendessen hinzufügen“, „Fertig“, „Hinzufügen“ (Mahlzeit), „Gericht sichern“, „Ziele sichern“, „Eintragen“. Alles andere sind Glas-Plus, Textknöpfe und Chips.
- **Kopf und Zahl sind kompakt:** Kicker, Titel, die eine Zahl, ein Satz. Danach folgt direkt der Inhalt; kein Bildschirm wird aufgefüllt.
- **Zahlen auf Nachfrage:** Der Tab zeigt Kalorien und drei Makros. Ballaststoffe, Zucker, Salz und Nährwerte je 100 g stehen eine Ebene tiefer (Seite Nährwerte, „Nährwerte je 100 g“ aufklappbar).
- **Keine Bildunterschriften:** Wochenbalken haben ein Label für Screenreader; die gestrichelte Linie ist das Ziel des Tages. Quelle und Basis stehen in der Fußzeile.
- **Texte:** Du-Form, keine Ausrufezeichen, Mahlzeiten mit ihrem Namen („Zu Abendessen hinzufügen“). Einheiten kleben an ihrer Zahl, Mengen als „½“, „1,5“.
- **Haptik:** Hinzufügen kurz (12 ms), mehrere auf einmal als Doppel. Glas trinken leicht, Gewicht und Menge je Schritt sehr leicht. Barcode erkannt doppelt kurz, Auslöser einmal mittel.

## Übergänge

- **Fenster öffnen:** „Essen erfassen“ und das Plus an einer Mahlzeit öffnen das Fenster von unten (520 ms). Tab-Leiste und Glas-Knöpfe gehen weg, das Plasma bleibt `leaf`.
- **Aus der Kachel:** Foto, Barcode, Sprechen, Schnell und ein Lebensmittel wachsen aus ihrer Kachel oder Zeile; der Name fliegt in den Kopf. Zurück schrumpft der Bildschirm wieder hinein, die Liste steht, wo man sie verlassen hat.
- **Erkennung setzt sich:** Nach dem Auslösen tritt die Kamera zurück, das Ergebnis baut sich auf. Zuerst steht ein ruhiger Platzhalter, nach 1,3 s zählen die Kalorien hoch. Barcode → Portion genauso.
- **Seitlich:** Wo es keine Kachel mehr gibt (Ergebnis → Erfassen), schiebt sich der Bildschirm seitlich.
- **Seiten zoomen aus ihrer Zeile:** Mahlzeit (Name und Kalorien fliegen), Nährwerte (aus den drei Makros, die Namen fliegen in die Zeilen), Verlauf (aus „Diese Woche“).
- **Zahlen gleiten:** Nach jedem Eintrag, jedem Tageswechsel und jeder Zieländerung gleitet die Kalorienzahl vom alten zum neuen Wert (900 ms). Balken und Makroleisten wachsen mit.
- **Bestätigung:** Die Zeile mit „Rückgängig“ steigt über der Tab-Leiste auf (520 ms). Ist ein Fenster oder eine Seite offen, sitzt sie unten.
- **Bewegung reduzieren:** Zahlen stehen sofort, die Scanlinie steht, Bildschirme wechseln ohne Übergang.

## Rechnung

- **Kalorien und Makros** je Eintrag: Werte je 100 g × Gramm der Portion. Gerichte rechnen über ihre Zutaten geteilt durch die Portionen.
- **Tagesziel:** Grundumsatz (2.040) + Alltag aus den Schritten (210) = 2.250 am Ruhetag. Abnehmen zieht Tempo × 1.000 kcal ab (0,5 kg → −500), Aufbauen legt es drauf. An Trainingstagen kommt mit „Training einrechnen“ die Hälfte des geplanten Verbrauchs dazu (Intervalle +300, lange Runde +450).
- **Makroziele** nach Verteilung, gerundet auf 5 g. Sportlich: 2 g Eiweiß je kg, 30 % Fett, Rest Kohlenhydrate. Eiweißreich: 2,4 g je kg. Low Carb: 100 g Kohlenhydrate. Ausgewogen: 20 / 50 / 30 %.
- **Urteil eines Tages:** im Ziel bei 90–110 %, darunter oder darüber sonst. Der laufende Tag hat kein Urteil und zählt im Verlauf nicht mit.
- **Richtwerte:** Ballaststoffe mindestens 30 g, Zucker höchstens 50 g, Salz höchstens 6 g, gesättigte Fette höchstens 10 % der Kalorien.

## Screens und Zustände

| Screen | Vorschau | Komponente | Zustände |
|---|---|---|---|
| Tab Ernährung | **Ernährung** (Seiten) | `NutritionTab`, `NutritionArea` | heute frei, heute über dem Ziel, vergangener Tag im Ziel/darunter/darüber, leerer Tag, kommende Tage gesperrt |
| Essen erfassen | **EssenErfassen** | `LogWindow` | vier Mahlzeiten, Suche mit und ohne Treffer, hinzugefügt (Haken, Leiste mit Summe) |
| Portion | **Lebensmittel** | `FoodDetail` | hinzufügen, ändern (Entfernen, Sichern), Gericht mit Portionen, ungeprüft, Favorit |
| Foto | **Kamera** | `CameraView` | Auslösen |
| Barcode | **Barcode** | `CameraView` | Scannen, Nummer eingeben |
| Erkannt | **FotoErkennung** | `AiResult` | wird erkannt, Bestandteile, „prüfen“, alles entfernt |
| Sprechen | **Sprechen** | `TextLog` | leer, hört zu, Text |
| Schnell | **SchnellErfassen** | `QuickAdd` | hinzufügen, ändern |
| Neues Gericht | **GerichtAnlegen** | `RecipeForm` | leer, aus einer Mahlzeit, Zutat suchen |
| Mahlzeit | **Mahlzeit** | `MealPage` | heute, vergangen (kopieren), leer |
| Nährwerte | **Naehrwerte** | `NutrientsPage` | Ziel offen, erreicht, Grenze überschritten |
| Verlauf | **ErnaehrungVerlauf** | `HistoryPage` | 1 W, 4 W, 3 M |
| Ziele | **ErnaehrungZiele** | `GoalsForm` | Abnehmen, Halten, Aufbauen; Eigene Makros |
| Gewicht | **GewichtEintragen** | `WeightForm` | heute, gestern |

Bausteine: **Kalorienbalken** (`EnergyBar`), **Makros** (`MacroTrio`, `MacroSplit`), **Mahlzeitzeilen** (`MealRow`, `FoodRow`), **Wasser** (`WaterGlasses`), **Wochenbalken** (`DayStrip`, `WeekBars`, `KcalBars`). Rechnen: `Nachtgold.nutrition` (`db`, `sum`, `model`, `week`, `history`, `dayGoal`, `targets`).

## Daten

Das Format steht in `index.d.ts` (`NutritionData`). Lebensmittel tragen Werte je 100 g, Portionseinheiten in Gramm und eine vorbelegte Portion. Einträge verweisen auf ein Lebensmittel (`food`) oder ein Gericht (`'r:' + id`) und sind Anzahl × Einheit. Schnell Erfasstes trägt seine Werte selbst (`quick`). Die Woche kennt ihr Tagesziel ohne Training (2.250) und den Zuschlag an Trainingstagen. Die Beispielwoche passt zur Startseite: Freitag, 6. November, 17:54, Intervalle um 18:00.

## Bewusst nicht enthalten

- **Fasten-Timer, Mahlzeitenplanung, Einkaufsliste, Restaurantsuche:** eigene Abläufe, nicht Teil dieses Entwurfs.
- **Vitamine und Mineralstoffe:** Die Datenbank liefert sie selten verlässlich. Die Seite Nährwerte endet bei Salz und Wasser.
- **Unbekannter Barcode:** In der App führt er zu „Lebensmittel anlegen“ (Name, Werte je 100 g, Portion). Gestaltet ist bisher nur der Weg über einen bekannten Code.
- **Abgleich mit Apple Health:** Kalorien und Makros könnten dorthin geschrieben, Gewicht und Verbrauch von dort gelesen werden. Der Prototyp tut so, als sei das verbunden.
- **Kamera und Mikrofon:** Im Prototyp ersetzt ein ruhiges Bild die Kamera, und das Diktat tippt einen Beispielsatz.
