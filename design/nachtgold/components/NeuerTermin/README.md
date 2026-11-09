# NeuerTermin

Das Fenster „Neu“ (`NewEntry`): Termin oder Aufgabe.

**Der Aufrufer liefert:** `data`, `kind`, `day` (vorgewählt), `initial` (zum Ändern), `onSave(kind, form)`, `onClose`.

- „Sag oder schreib es einfach“ mit Mikrofon: Der Satz tippt sich, dann füllen sich Titel, Tag, Beginn, Ende, Ort und Mitbringen nacheinander und leuchten kurz golden.
- Termin: Titel, Tag als Chips (Heute, Morgen, So 8. …), Beginn und Ende in 15-min-Schritten (Ende rückt mit), Ort, Mitbringen („landet morgens in der Packliste“), Erinnerung.
- Aufgabe: Titel, Tag; „Jeden Tag“ macht sie zu einem Teil der Morgen- oder Abendroutine.
- „Termin sichern“ in Gold, erst mit Titel aktiv. Danach springt der Tab auf den Tag des Termins, Bestätigung mit „Rückgängig“.
