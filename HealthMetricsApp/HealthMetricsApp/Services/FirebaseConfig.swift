import Foundation

/// Zugangsdaten für das Firebase-Projekt, das den Haushalts-Sync (siehe `CloudSyncService`) trägt.
/// Beide Werte findest du in der Firebase-Konsole (console.firebase.google.com) unter
/// Projekteinstellungen (Zahnrad-Symbol oben links) → Reiter "Allgemein":
/// - `projectID`: Feld "Projekt-ID" (kleingeschrieben, mit Bindestrichen, z.B. "healthapp-haushalt-a1b2c")
/// - `webAPIKey`: Feld "Web API-Key" (beginnt meist mit "AIzaSy…")
///
/// Der Web-API-Key ist laut Firebase kein Geheimnis, das man verstecken müsste – er identifiziert nur
/// das Projekt, die eigentliche Absicherung passiert über die Firestore-Sicherheitsregeln (siehe
/// Setup-Anleitung). Deshalb steht er hier als einfache Konstante statt im Schlüsselbund.
enum FirebaseConfig {
    static let projectID = "healthapp-haushalt"
    static let webAPIKey = "AIzaSyAR6dEJ6PwIBgXP7JR8aJAjG2sV9ES9vvo"

    static var isConfigured: Bool {
        !projectID.isEmpty && !webAPIKey.isEmpty
            && projectID != "DEINE-PROJEKT-ID" && webAPIKey != "DEIN-WEB-API-KEY"
    }
}
