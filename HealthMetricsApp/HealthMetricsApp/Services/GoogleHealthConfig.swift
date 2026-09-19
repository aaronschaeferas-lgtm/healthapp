import Foundation

/// Zugangsdaten für die Google Health API (`health.googleapis.com/v4`) – Ersatz-/Ergänzungs-Datenquelle
/// zu Apple Health mit geringerer Sync-Verzögerung, da sie direkt von den Fitbit-Servern liest statt
/// über den Umweg Fitbit-App → Apple Health → HealthKit-Sync.
///
/// `clientID`/`urlScheme` stammen aus der Google Cloud Console (siehe `GoogleHealthAuthManager` für den
/// Login-Ablauf). Es handelt sich um einen OAuth-Client vom Typ "iOS" – dafür vergibt Google KEIN
/// Client-Secret (PKCE übernimmt die Absicherung stattdessen, siehe `GoogleHealthAuthManager`).
enum GoogleHealthConfig {
    static let clientID = "646052528535-8k43corcaev58c2ups9bdren1rkrj1g6.apps.googleusercontent.com"

    /// Muss als URL-Schema unter Info.plist / URL Types eingetragen sein (siehe `project.yml`) UND
    /// exakt der "iOS-URL-Schema"-Angabe aus der Google Cloud Console entsprechen.
    static let urlScheme = "com.googleusercontent.apps.646052528535-8k43corcaev58c2ups9bdren1rkrj1g6"

    /// Redirect-URI für den OAuth-Ablauf – muss beim Schema mit `urlScheme` übereinstimmen, der Pfad
    /// danach ist frei wählbar (Google validiert bei iOS-Clients nur das Schema, nicht den Pfad).
    static let redirectURI = "\(urlScheme):/oauth2redirect"

    /// Bestätigte Scopes (aus dem offiziellen Google-Codelab zur Health API). Bewusst NUR der
    /// verifizierte Scope – weitere Kategorien (Herzfrequenz in Ruhe, Schlaf, Gewicht, VO2max) haben
    /// vermutlich eigene Scope-Namen nach demselben Muster
    /// `https://www.googleapis.com/auth/googlehealth.<kategorie>.readonly`, die aber noch nicht bestätigt
    /// sind. Liste in der Google Cloud Console unter "APIs & Dienste" → "OAuth-Zustimmungsbildschirm" →
    /// "Datenzugriff" → "Bereiche hinzufügen oder entfernen" → nach "Google Health API" filtern, dort
    /// stehen alle verfügbaren Scopes für dieses Projekt.
    static let scopes = [
        "https://www.googleapis.com/auth/googlehealth.activity_and_fitness.readonly",
    ]

    static let authorizationEndpoint = "https://accounts.google.com/o/oauth2/v2/auth"
    static let tokenEndpoint = "https://oauth2.googleapis.com/token"
    static let apiBaseURL = "https://health.googleapis.com/v4"

    static var isConfigured: Bool {
        !clientID.isEmpty && !clientID.hasPrefix("DEINE-")
    }
}
