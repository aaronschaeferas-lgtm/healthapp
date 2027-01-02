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

    /// Verifiziert direkt aus dem offiziellen Discovery-Dokument der Google Health API
    /// (`https://health.googleapis.com/$discovery/rest?version=v4`), nicht geraten. Deckt alle Metriken
    /// ab, die diese App über die API bezieht (Schlaf, Herzfrequenz, Atemfrequenz, SpO2, Hauttemperatur,
    /// Gewicht, VO2max, Aktivität/Workouts, Profil-Alter). Es gibt bewusst KEINEN Ernährungs-Lese-Scope
    /// in der API (nur `nutrition.writeonly` existiert) – konsumierte Kalorien bleiben deshalb über
    /// Apple Health (`HealthKitManager.fetchDietaryEnergy`).
    static let scopes = [
        "https://www.googleapis.com/auth/googlehealth.activity_and_fitness.readonly",
        "https://www.googleapis.com/auth/googlehealth.sleep.readonly",
        "https://www.googleapis.com/auth/googlehealth.health_metrics_and_measurements.readonly",
        "https://www.googleapis.com/auth/googlehealth.profile.readonly",
    ]

    static let authorizationEndpoint = "https://accounts.google.com/o/oauth2/v2/auth"
    static let tokenEndpoint = "https://oauth2.googleapis.com/token"
    static let apiBaseURL = "https://health.googleapis.com/v4"

    static var isConfigured: Bool {
        !clientID.isEmpty && !clientID.hasPrefix("DEINE-")
    }
}
