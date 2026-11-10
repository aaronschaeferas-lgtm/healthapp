import SwiftUI

// Nachtgold · AyriAI (Nachtrag vom 10. November): keine AyriAI-Zeile mehr in den Tabs. Die Einschätzung des Tages ist
// die erste Nachricht im Chat; am Orb oben rechts zeigt ein goldener Punkt, dass etwas Neues da ist. Öffnen nimmt
// ihn weg. Solange der Chat offen ist, gleiten Tab-Leiste und Schnellzugriff weg und das Plasma wird ruhig.
extension DashboardView {
    /// Heutige Einschätzung, die im Chat noch nicht gesehen wurde.
    var ayriUnread: Bool {
        guard let date = fitnessBriefingStore.generatedAt, let text = fitnessBriefingStore.text, !text.isEmpty else {
            return false
        }
        return date.timeIntervalSince1970 > ayriSeenBriefing + 0.5
    }

    var quickAccessVisible: Bool {
        homeRevealed && !ageRevealActive && tabBarVisible && launch == .idle
    }

    var profileInitials: String {
        let name = userName.trimmingCharacters(in: .whitespaces)
        return name.isEmpty ? "Du" : VelaAvatar.initials(from: name)
    }

    /// Öffnet den Chat (optional mit Seiten-Kontext). Gibt es heute noch keine Einschätzung, holt AyriAI sie gleich.
    func openAyriChat(_ topic: AskTopic? = nil) {
        Feedback.ng(.light)
        ayriChatTopic = topic
        // „Neu“ bleibt an der Nachricht stehen, solange der Chat offen ist; der Punkt am Orb geht weg.
        ayriShowNewMark = ayriUnread
        markBriefingSeen()
        showingAyriChat = true
        if case .offer = ayriBriefingMessage.state { requestTodayBriefing() }
    }

    func closeAyriChat() {
        ayriChatTopic = nil
        ayriShowNewMark = false
        // Kam die Einschätzung, während der Chat offen war, ist sie jetzt gesehen.
        markBriefingSeen()
        showingAyriChat = false
    }

    private func markBriefingSeen() {
        if let date = fitnessBriefingStore.generatedAt {
            ayriSeenBriefing = max(ayriSeenBriefing, date.timeIntervalSince1970)
        }
    }

    /// Erste Nachricht im Chat.
    var ayriBriefingMessage: AyriBriefingMessage {
        let state: AyriBriefingMessage.State
        if todayBriefingLoading {
            state = .loading
        } else if let text = fitnessBriefingStore.text, !text.isEmpty {
            state = .briefing(text)
        } else if todayBriefingFailed {
            state = .failed
        } else {
            state = APIKeySettingsStore.hasAnyKey ? .offer : .setup
        }
        return AyriBriefingMessage(
            state: state,
            generatedAt: fitnessBriefingStore.generatedAt,
            isNew: ayriShowNewMark || ayriUnread,
            onGenerate: requestTodayBriefing,
            onSetup: {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { openSettings(.calendar) }
            }
        )
    }
}
