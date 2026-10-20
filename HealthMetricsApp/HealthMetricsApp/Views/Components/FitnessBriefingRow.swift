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
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(VelaColor.accentRecovery)
                        .frame(width: 20)
                    Text("Fitness-Briefing lesen")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                    Spacer()
                    if let timeLabel {
                        Text(timeLabel)
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textTertiary)
                    }
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(VelaColor.textTertiary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(VelaPlainPressStyle())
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
                    VelaOrb(state: .breathing, size: .inline, tint: VelaColor.accentRecovery)
                    Text("Dein Coach schaut sich deine Werte an…")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                }
            } else if let text = displayText {
                Text(text)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let generatedAt = store.generatedAt {
                    Text(Calendar.current.isDateInToday(generatedAt)
                         ? "Erstellt \(PremiumFormat.time(generatedAt)) von AyriAI"
                         : "Erstellt am \(Self.longFormatter.string(from: generatedAt)) von AyriAI")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                }
                HStack {
                    // Teil 12: Nachfragen zum Briefing in Frag AyriAI.
                    if let askAyri {
                        Button { askAyri(.briefing(text)) } label: {
                            HStack(spacing: 4) {
                                Text("Frag nach").font(VelaFont.label)
                                Image(systemName: "chevron.right").font(.caption2.weight(.bold))
                            }
                            .foregroundStyle(VelaColor.accentStrain)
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
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                generateButton(title: "Erstellen")
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.statusCritical)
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
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.accentRecovery)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background(VelaColor.accentRecovery.opacity(0.12), in: Capsule())
                .overlay(Capsule().strokeBorder(VelaColor.accentRecovery.opacity(0.25), lineWidth: 1))
        }
        .buttonStyle(VelaPlainPressStyle())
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
