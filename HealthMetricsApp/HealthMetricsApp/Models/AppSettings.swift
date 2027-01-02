import Foundation

/// Zentrale Einstellungswerte (Teil 11), die bisher als Konstanten verteilt waren. Gespeichert in
/// UserDefaults unter `hm.settings.*` – Views binden sie per `@AppStorage(AppSettings.…Key)`, Berechnungen
/// (z.B. `SleepPlan`) lesen sie hier. Ziele bleiben im `FitnessGoalsStore`, Name/Geburtsdatum unter den
/// bisherigen Schlüsseln (`hm.userName`, `hm.birthDate`).
enum AppSettings {
    // Schlaf
    /// Feste Weckzeit in Minuten seit Mitternacht; −1 = automatisch (typische Aufwachzeit der letzten Nächte).
    static let wakeMinutesKey = "hm.settings.wakeMinutes"
    /// Grundbedarf Schlaf in Minuten (Standard 8 h).
    static let sleepNeedMinutesKey = "hm.settings.sleepNeedMinutes"
    // Profil
    /// Körpergröße in cm (0 = aus Apple Health).
    static let heightCmKey = "hm.settings.heightCm"
    static let userNameKey = "hm.userName"
    static let birthDateKey = "hm.birthDate"
    // Mitteilungen
    static let weekPlanReminderKey = "hm.settings.notifyWeekPlan"
    /// Teil 22: Angenommene Fokuszeiten aus "Tag planen" in den Kalender eintragen (Standard aus).
    static let focusToCalendarKey = "hm.settings.focusToCalendar"
    // Abläufe: automatisch zeigen (Standard an)
    static let autoMorningTourKey = "hm.settings.autoMorningTour"
    static let autoEveningIntroKey = "hm.settings.autoEveningIntro"
    /// Teil 22: "Wofür bist du dankbar?" beim Tag abschließen (Standard aus).
    static let closeGratefulKey = "hm.settings.closeGrateful"
    /// Teil 22: Wecker-Schalter in "Morgen vorbereiten" (zuletzt gewählt, Standard aus).
    static let wakeAlarmKey = "hm.settings.wakeAlarm"
    // Onboarding & "Startklar"
    static let onboardingDoneKey = "hm.onboardingDone"
    static let goalsSetKey = "hm.setup.goals"
    static let sleepSetKey = "hm.setup.sleep"

    static let defaultSleepNeedMinutes = 8 * 60

    /// Feste Weckzeit, falls gesetzt.
    static var wakeMinutes: Int? {
        let value = UserDefaults.standard.object(forKey: wakeMinutesKey) as? Int ?? -1
        return value >= 0 ? value : nil
    }

    static var sleepNeed: TimeInterval {
        let minutes = UserDefaults.standard.object(forKey: sleepNeedMinutesKey) as? Int ?? defaultSleepNeedMinutes
        return Double(minutes) * 60
    }

    static var autoMorningTour: Bool { UserDefaults.standard.object(forKey: autoMorningTourKey) as? Bool ?? true }
    static var autoEveningIntro: Bool { UserDefaults.standard.object(forKey: autoEveningIntroKey) as? Bool ?? true }
    static var closeGrateful: Bool { UserDefaults.standard.bool(forKey: closeGratefulKey) }

    static var heightCm: Double? {
        let value = UserDefaults.standard.double(forKey: heightCmKey)
        return value > 0 ? value : nil
    }

    static var birthDate: Date? {
        let value = UserDefaults.standard.double(forKey: birthDateKey)
        return value > 0 ? Date(timeIntervalSince1970: value) : nil
    }

    /// Onboarding fällig: noch nie gezeigt (oder per Startargument `-forceOnboarding` erzwungen).
    static var onboardingDue: Bool {
        ProcessInfo.processInfo.arguments.contains("-forceOnboarding")
            || !UserDefaults.standard.bool(forKey: onboardingDoneKey)
    }

    /// Manuelle Werte aus den Einstellungen ins Profil übernehmen (Grundbedarf, Größe, Geburtsdatum).
    static func apply(to profile: inout UserProfile) {
        profile.baselineSleepNeed = sleepNeed
        if let heightCm { profile.heightCm = heightCm }
        if let birthDate { profile.dateOfBirth = birthDate }
    }

    static var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String
        return build.map { "\(version) (\($0))" } ?? version
    }
}
