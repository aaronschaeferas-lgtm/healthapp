import SwiftUI

/// "Fitness-Briefing": lässt per Claude (`FitnessBriefingService`) einen kurzen, persönlichen Rückblick
/// + Empfehlung aus den aktuellen Schlaf-/Erholungs-/Belastungswerten erstellen – vom Prinzip her wie
/// der Kassenzettel-Scan im Budget-Bereich, nur textbasiert statt mit Foto. Nutzt denselben
/// Anthropic-API-Schlüssel (`APIKeySettingsStore`), daher dasselbe Zahnrad-Symbol.
struct FitnessBriefingCard: View {
    let sleep: SleepMetrics?
    let recovery: RecoveryMetrics?
    /// Belastung des heutigen (laufenden) Kalendertags.
    let todayStrain: StrainMetrics?
    /// Belastung des letzten VOLLSTÄNDIGEN Tages (gestern).
    let yesterdayStrain: StrainMetrics?
    let recentRecovery: [RecoveryMetrics]
    let recentStrain: [StrainMetrics]
    @ObservedObject var store: FitnessBriefingStore
    @ObservedObject var apiKeySettings: APIKeySettingsStore

    @State private var isGenerating = false
    @State private var errorMessage: String?
    @State private var showingSettings = false

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, HH:mm 'Uhr'"
        return formatter
    }()

    /// Ab 17 Uhr gilt ein Abruf als "abends" – dann interessiert eher der bisherige heutige Tag als
    /// Basis (samt Empfehlung für den Feierabend), davor der gestrige, vollständig abgeschlossene Tag
    /// (samt Empfehlung für heute). Gleiche Schwelle wie die "Guten Abend"-Begrüßung im Dashboard.
    private var isEvening: Bool {
        Calendar.current.component(.hour, from: Date()) >= 17
    }

    private var reviewStrain: StrainMetrics? {
        isEvening ? todayStrain : (yesterdayStrain ?? todayStrain)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Fitness-Briefing")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button { showingSettings = true } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 15))
                        .foregroundStyle(AppPalette.textMuted)
                        .padding(6)
                }
                .buttonStyle(.plain)
                Button {
                    generate()
                } label: {
                    Text(isGenerating ? "Wird erstellt…" : (store.text == nil ? "✨ Erstellen" : "🔄 Aktualisieren"))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(AppPalette.accentBlue)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isGenerating)
            }

            if isGenerating {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(AppPalette.accentBlue)
                    Text("Dein Coach schaut sich deine Werte an…")
                        .font(.system(size: 13))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
            } else if let text = store.text {
                Text(text)
                    .font(.system(size: 14))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let generatedAt = store.generatedAt {
                    Text("Erstellt am \(Self.timeFormatter.string(from: generatedAt))")
                        .font(.system(size: 11))
                        .foregroundStyle(AppPalette.textMuted)
                }
            } else {
                Text("Lass dir von deinem KI-Coach ein kurzes Briefing zu Schlaf, Erholung und Belastung erstellen – mit Empfehlung für heute.")
                    .font(.system(size: 13))
                    .foregroundStyle(AppPalette.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.system(size: 12.5))
                    .foregroundStyle(Color(hex: "#B33F3F"))
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .sheet(isPresented: $showingSettings) {
            APIKeySettingsSheet(settings: apiKeySettings)
        }
    }

    private func generate() {
        isGenerating = true
        errorMessage = nil
        Task {
            do {
                let text = try await FitnessBriefingService.generateBriefing(
                    sleep: sleep,
                    recovery: recovery,
                    reviewStrain: reviewStrain,
                    isEvening: isEvening,
                    recentRecovery: recentRecovery,
                    recentStrain: recentStrain,
                    apiKey: apiKeySettings.apiKey
                )
                store.save(text)
                isGenerating = false
            } catch {
                isGenerating = false
                errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
    }
}

#Preview {
    FitnessBriefingCard(
        sleep: nil,
        recovery: nil,
        todayStrain: nil,
        yesterdayStrain: nil,
        recentRecovery: [],
        recentStrain: [],
        store: FitnessBriefingStore(),
        apiKeySettings: APIKeySettingsStore()
    )
    .padding()
    .background(AppPalette.bgApp)
}
