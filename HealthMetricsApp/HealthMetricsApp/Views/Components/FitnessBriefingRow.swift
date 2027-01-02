import SwiftUI

/// "Fitness-Briefing lesen" – die aufklappbare Zeile am Ende der Tagesform-Karte (Premium-Update, Briefing
/// 4.1). Lässt per Gemini (Google AI Studio, `FitnessBriefingService`) einen kurzen, persönlichen
/// Rückblick + Empfehlung aus den aktuellen Werten erstellen. Ist der heutige Morgen-Check-in erledigt,
/// steht ein Satz aus den Antworten davor, und der Coach bekommt die Antworten mit in den Prompt. Der
/// Gemini-API-Schlüssel wird zentral über die Einstellungen verwaltet (`AppSettingsView`).
struct FitnessBriefingRow: View {
    let sleep: SleepMetrics?
    let recovery: RecoveryMetrics?
    /// Belastung des heutigen (laufenden) Kalendertags.
    let todayStrain: StrainMetrics?
    /// Belastung des letzten VOLLSTÄNDIGEN Tages (gestern).
    let yesterdayStrain: StrainMetrics?
    let recentRecovery: [RecoveryMetrics]
    let recentStrain: [StrainMetrics]
    /// Heutiger Check-in (nur wenn schon erledigt).
    let checkIn: CheckInEntry?
    @ObservedObject var store: FitnessBriefingStore
    @ObservedObject var apiKeySettings: APIKeySettingsStore

    @State private var isGenerating = false
    @State private var errorMessage: String?
    @State private var isExpanded = false
    @Environment(\.askAyri) private var askAyri

    private static let longFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, HH:mm 'Uhr'"
        return formatter
    }()

    private var timeLabel: String? {
        guard let generatedAt = store.generatedAt else { return nil }
        if Calendar.current.isDateInToday(generatedAt) { return PremiumFormat.time(generatedAt) }
        return PremiumFormat.weekdayShort(generatedAt) + " " + PremiumFormat.time(generatedAt)
    }

    private var displayText: String? {
        guard let text = store.text else { return nil }
        guard let checkIn, let sentence = CheckInText.briefingSentence(for: checkIn) else { return text }
        return sentence + "\n\n" + text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                withAnimation(.premium(0.45)) { isExpanded.toggle() }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "sparkle")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppPalette.accentBlue)
                        .frame(width: 20)
                    Text("Fitness-Briefing lesen")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer()
                    if let timeLabel {
                        Text(timeLabel)
                            .font(AppPalette.font(13))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(PlayfulPressStyle(scale: 0.98))
            .accessibilityLabel(isExpanded ? "Fitness-Briefing zuklappen" : "Fitness-Briefing lesen")

            if isExpanded {
                expandedContent
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    @ViewBuilder
    private var expandedContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if isGenerating {
                HStack(spacing: 10) {
                    ProgressView().tint(AppPalette.accentBlue)
                    Text("Dein Coach schaut sich deine Werte an…")
                        .font(AppPalette.font(13.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            } else if let text = displayText {
                Text(text)
                    .font(AppPalette.font(14.5))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let generatedAt = store.generatedAt {
                    Text(Calendar.current.isDateInToday(generatedAt)
                         ? "Erstellt \(PremiumFormat.time(generatedAt)) von AyriAI"
                         : "Erstellt am \(Self.longFormatter.string(from: generatedAt)) von AyriAI")
                        .font(AppPalette.font(11.5))
                        .foregroundStyle(AppPalette.textMuted)
                }
                HStack {
                    // Teil 12: Nachfragen zum Briefing in Frag AyriAI.
                    if let askAyri {
                        Button { askAyri(.briefing(text)) } label: {
                            HStack(spacing: 4) {
                                Text("Frag nach").font(AppPalette.font(13, .bold))
                                Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                            }
                            .foregroundStyle(AppPalette.lilac)
                            .frame(minHeight: 32)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                    generateButton(title: "Neu erstellen")
                }
            } else {
                Text("Lass dir von deinem KI-Coach ein kurzes Briefing zu Schlaf, Erholung und Belastung erstellen – mit Empfehlung für heute.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                generateButton(title: "Erstellen")
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.accentRed)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.leading, 32)
    }

    private func generateButton(title: String) -> some View {
        Button {
            generate()
        } label: {
            Text(title)
                .font(AppPalette.font(12.5, .bold))
                .foregroundStyle(AppPalette.accentBlue)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background(AppPalette.accentBlue.opacity(0.12), in: Capsule())
                .overlay(Capsule().strokeBorder(AppPalette.accentBlue.opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
        .disabled(isGenerating)
    }

    private func generate() {
        isGenerating = true
        errorMessage = nil
        Task {
            do {
                let text = try await FitnessBriefingService.generateForNow(
                    sleep: sleep,
                    recovery: recovery,
                    todayStrain: todayStrain,
                    yesterdayStrain: yesterdayStrain,
                    recentRecovery: recentRecovery,
                    recentStrain: recentStrain,
                    checkIn: checkIn,
                    apiKey: apiKeySettings.geminiApiKey
                )
                store.save(text)
                withAnimation(.premium(0.45)) {
                    isExpanded = true
                    isGenerating = false
                }
            } catch {
                isGenerating = false
                errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
    }
}
