# ZoomTransition

Der Übergang von einer Zeile zur Detailseite: Die Zeile wächst zur Seite, ihre Inhalte fliegen an ihre neuen Plätze, die Startseite weicht zurück und vereist.

**Der Aufrufer liefert:** `open`, `sourceRef` (die Zeile, aus `VitalsCard.onInfo`), `behindRef` (die Inhaltsebene, die zurückweichen soll), `onClose` und die Seite als `children`. Optional `onPhase(phase)` für Plasma, Tab-Leiste und Glas-Knöpfe, `label` für Screenreader.

- **Gemeinsame Elemente:** Alles mit gleichem `data-zoom` in Quelle und Seite fliegt auf einer Linie von hier nach dort und blendet dabei über (`data-zoom-mode="text"` skaliert gleichmäßig, damit Schrift nicht verzerrt). Der Rest der Quelle blendet in 150 ms aus, `.ng-zoom-in`-Elemente der Seite gleiten 14 px hoch und blenden im Abstand von 45 ms ein.
- **Öffnen** (`dur-zoom`, `ease-zoom`): Ausschnitt wächst vom Zeilenrechteck (Radius 20) auf den ganzen Bildschirm, Inhalt skaliert von Zeilenbreite auf 1. Darunter wird Unschärfe `blur-zoom` und `zoom-page` stufenlos stärker; die Startseite sinkt auf 0,95 und rundet sich auf 44.
- **Schließen** (`dur-unzoom`): Alles läuft zurück in die Zeile, die Lage wird neu gemessen.
- **Wischen:** Nach unten ziehen (oder vom linken Rand nach rechts) löst die Seite als Karte: Sie schrumpft bis 0,7, rundet sich auf 42 und folgt dem Finger. Ab 20 % Weg oder 0,45 px/ms schließt sie aus der aktuellen Lage, sonst federt sie zurück (440 ms, `ease-luxe`).
- Zurück-Knopf aus Glas oben links, Esc schließt, der Fokus springt auf Zurück und danach wieder auf das i.
- Bei „Bewegung reduzieren“ nur Überblenden; bei „Transparenz reduzieren“ deckender Grund.
- In SwiftUI entspricht das `.navigationTransition(.zoom(sourceID:in:))` mit `.matchedTransitionSource(id:in:)` an der Zeile; die fliegenden Einzelelemente dazu per `matchedGeometryEffect`.
- **Quelle selbst geteilt:** Trägt die Quelle selbst `data-zoom` (z. B. das Zifferblatt), fliegt sie als Ganzes; ein runder Rand (50 %) wird als Kreis übernommen – die Seite wächst dann als vereister Kreis aus ihr heraus.
- **Lange Seiten:** `scroll` nimmt den Innenabstand weg, die Seite bringt ihren eigenen Scrollbereich mit `data-zoom-scroll` mit. Mit `title` blendet beim Scrollen der Titel in die Leiste ein, darunter die Scroll-Kante. Nach unten wischen schließt nur am oberen Rand; vom linken Rand wischen geht immer.
