# Nachtgold · Phase 7a/7b – Testliste (Auftakt + Morgen-Tour)

Vorher: `cd HealthMetricsApp && xcodegen generate` (neue Ordner `Views/Launch`, `Views/Tour`; alte Tour- und
Splash-Dateien gelöscht).

## Auftakt (App-Start)

1. Kaltstart: Schirm bleibt dunkel, das Lichtband kommt mit Schwung von links unten herein. Unten mittig „VELA“: blendet
   nach etwa 0,4 s ein, die Buchstaben rücken zusammen.
2. Nach etwa 0,7 s kommt der Gruß Wort für Wort („Guten Morgen, Aaron.“), der Vorname leuchtet golden. Ohne Namen nur
   „Guten Morgen.“
3. Danach kommt je geladener Quelle ein Satz, mindestens 1,5 s je Satz: Schlaf (Mond-Ton), Erholung (Jade), Belastung
   (Kupfer), gegebenenfalls Ernährung („Gestern hast du gut gegessen.“, Grün). In keinem Satz stehen Zahlen.
4. Mit jedem Satz beschleunigt das Band kurz, wechselt in etwa 0,6 s die Farbe, und das Plasma dahinter gleitet in
   denselben Ton. Der alte Satz fliegt nach rechts oben weg; pro Satz kommt ein leichter Tick.
5. Bei langsamem Laden (z. B. Flugmodus kurz an): Nach 2,1 s ohne neuen Satz kommen lokale Sätze (Ziel rückt näher,
   heutiges Training, freier Kalender, „Du bleibst dran …“). Danach bleibt der letzte Satz stehen und das Band zieht weiter.
6. Übergabe: Sobald alles geladen ist und der Satz 0,9 s steht (der Gruß 1,5 s), fegt ein Lichtstreif schräg über den
   Schirm. Der Satz fliegt mit, das Band blendet aus, „Erfolg“-Haptik. Darunter baut sich Heute auf, das Plasma gleitet
   in den Erholungston. Tab-Leiste und Schnellzugriff erscheinen erst danach.
7. Während des Auftakts lässt sich nichts antippen.
8. Spätestens nach 15 s wird übergeben, auch wenn noch geladen wird.
9. Nach mehr als 30 Minuten im Hintergrund: Beim Zurückkehren spielt der Auftakt erneut.
10. Bedienungshilfen → Bewegung reduzieren: Das Band steht als ruhiger Bogen, die Sätze wechseln ohne Flug, und es gibt
    keinen Lichtstreif.
11. VoiceOver liest jeden Satz vor.

## Morgen-Tour

12. Erster Start des Tages vor 14 Uhr mit Schlaf- oder Erholungswerten: Nach dem Auftakt gleitet das Tour-Fenster von
    unten herein. Ohne solche Werte startet die Tour nicht von selbst, die Mitteilung „Morgen-Tour“ auf Heute bleibt.
13. Kopf: Zurück (Glas, erst ab dem 2. Blick), Striche in der Mitte (der aktuelle ist länger und im Ton gefärbt,
    erledigte hell) und rechts Schließen. Schließen geht ohne Rückfrage.
14. Nacht (Mond): Gruß klein, großer Satz Wort für Wort, Karte mit Dauer, Phasenleiste, Tiefschlaf/Bedarf/Im Bett und
    Hinweis zur Bettzeit. Darunter die Frage „Wie erholt bist du aufgewacht?“ mit Skala und Chips.
15. Gefühls-Skala: Antippen oder waagrecht darüberziehen. Die Linse gleitet auf die Wahl, links davon füllt sich der Ton.
    Senkrechtes Wischen über der Skala scrollt die Seite.
16. Körper (Jade): Erholung groß, Status mit Abstand zum Schnitt, Faktoren HRV/Ruhepuls/Schlaf (die Balken füllen sich),
    Zeile zu den Vitalwerten (ein auffälliger Wert in Rot). Frage + „Muskelkater?“; „Keiner“ schließt die anderen aus.
17. Kopf (Morgenrot): Stimmung und Anspannung.
18. Gestern (Gold): Konsum/Abend/Zustand als Chips, darunter der passende Satz.
19. Heute (Kupfer): Satz mit dem Training des Tages, Belastungsziel groß, Zeilen für Training, Termine und Wetter.
    Ab hier schreibt AyriAI im Hintergrund.
20. AyriAI (Gold): Solange AyriAI schreibt, pulsiert das Zeichen, der Satz lautet „Ich schaue mir alles an.“, drei Punkte
    erscheinen, und beide Knöpfe sind gedimmt. Danach: kurzer Titel mit betontem Wort, Text, drei Hinweise,
    „Das ist eingeflossen“ als Chips und „Ändern“ (springt zur Nacht).
21. „In den Tag“: Das Fenster gleitet nach unten, Heute ist oben, und der goldene Punkt am Orb oben rechts zeigt die neue
    Einschätzung. Die Tour kommt heute nicht wieder.
22. „Nachfragen“: Das Fenster schließt, kurz danach öffnet der Chat mit der Einschätzung als erster Nachricht.
23. Ohne KI-Schlüssel steht am Ende ein lokaler Titel mit einem Hinweis auf die Einstellungen und den Hinweisen. Bei einem
    Fehler kommt „Noch einmal versuchen“, „In den Tag“ geht trotzdem.
24. Antworten werden sofort gespeichert: Tour mitten drin schließen und wieder öffnen (Mitteilung) – die Antworten sind
    noch da. Wer nach der Einschätzung eine Antwort ändert, bekommt beim nächsten „Heute“ eine neue Einschätzung.
25. Urlaub (Pause mit Tour-Effekt, nicht Wochenende): vier Blicke ohne Fragen.
26. Fehlen Daten: „Von heute Nacht gibt es keine Daten.“ bzw. „Für deine Erholung fehlen noch Daten.“; die jeweilige
    Karte fehlt.
27. Bewegung reduzieren: Karten und Wörter stehen sofort; das Fenster blendet statt zu gleiten.

## Zoom mit gemeinsamen Elementen (7e)

28. Heute → Erholung: Das Zifferblatt fliegt aus seiner Lage an seinen Platz auf der Seite (es wird nicht ausgeblendet). Der
    Ausschnitt wächst als Kreis. Zurück-Knopf, Datum, Satz und Zonen-Skala gleiten danach gestaffelt hoch.
29. Heute → Schlaf: „Schlaf“ wird zum Titel, die Dauer zur großen Zahl, „h“ zur großen Einheit, „Score …“ zur Kapsel – alles
    ohne Sprung. Die Phasenleiste der Karte blendet in 150 ms aus, Satz und Nachtlinie kommen gestaffelt.
30. Heute → Belastung: Label → Titel, Wert → große Zahl, „Ziel …“ → Kapsel; Tageskurve kommt danach.
31. Schließen (Zurück oder Wischen): Der Inhalt blendet zuerst aus, die Teile fliegen zurück in die Karte. Erst wenn sie dort
    angekommen sind, steht die Karte wieder vollständig da – ohne Doppelbild.
32. Schnell öffnen und schließen hintereinander: Keine Karte bleibt leer.
33. Ohne Werte (z. B. keine Schlafdaten): Die Seite öffnet wie bisher ohne fliegende Teile.
34. Bewegung reduzieren: nur Überblenden, keine fliegenden Teile.
