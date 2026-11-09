# Abschluss

`WorkoutSummary` – nach jedem Training. Oben stehen eine Zahl, ein Satz und drei Werte, direkt darunter folgt der Rest – ohne leeren Raum dazwischen.

1. Zeitraum, Badges (Bestwert, Ziel erreicht), der Hauptwert groß (Distanz, Zeit oder Volumen), ein Satz, drei Werte. Bei Cardio draußen die Route.
2. **Kennzahlen** (`KeyStats`), **Zeit in Zonen** ab 60 s, **Splits**, **Puls je Runde** (HIIT), Kraft je Übung.
3. **AyriAI** (`AiNote`) mit Skeleton, bis der Satz da ist.
4. **Dein Eindruck**: `RpeScale` 1–10 mit Wort, Notiz, „Zählt zum Wochenziel“.
5. Ab 400 kcal der Ernährungshinweis. **Werte korrigieren** eingeklappt.
6. Unten: Verwerfen (Textknopf, mit Rückfrage) und **Training sichern** in Gold.

Unter 60 s fragt die App „Verwerfen?“ mit „Trotzdem sichern“ (`ConfirmDialog`) – erst, wenn der Abschluss steht.

Nach dem Halten tritt Live zurück und der Abschluss baut sich von oben nach unten auf, der Hauptwert zählt hoch.
