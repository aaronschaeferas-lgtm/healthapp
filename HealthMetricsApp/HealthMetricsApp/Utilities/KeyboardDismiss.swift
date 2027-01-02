import UIKit

/// Schließt die Bildschirmtastatur unabhängig davon, welches Textfeld gerade fokussiert ist –
/// zuverlässiger als pro-Feld `@FocusState`, v.a. wenn ein Button (z.B. ein "Fertig" auf der
/// Tastatur-Toolbar oder ein Bestätigen-Button) das jeweils aktive Feld gar nicht kennt, oder wenn
/// mehrere gleichartige Felder in einer Liste stehen (dort führte eine pro-Zeile-Toolbar sonst zu
/// mehrfach angezeigten, nicht mehr funktionierenden "Fertig"-Buttons – siehe `MonthlyBudgetCard`).
enum KeyboardDismiss {
    static func now() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}
