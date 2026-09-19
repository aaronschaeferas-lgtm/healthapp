import SwiftUI

/// "Fitness-Briefing": lässt per Gemini (Google AI Studio, `FitnessBriefingService`) einen kurzen,
/// persönlichen Rückblick + Empfehlung aus den aktuellen Schlaf-/Erholungs-/Belastungswerten erstellen –
/// vom Prinzip her wie der Kassenzettel-Scan im Budget-Bereich (der weiterhin Claude nutzt), nur
/// textbasiert statt mit Foto. Der Gemini-API-Schlüssel wird zentral über das Zahnrad oben im
/// Dashboard-Header verwaltet (siehe `DashboardView`/`APIKeySettingsSheet`).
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
    // Startet eingeklappt bei jedem App-Start (auch wenn schon ein Briefing vorliegt) – danach frei
    // ein-/ausklappbar. Nach dem (Neu-)Erstellen klappt es sich automatisch auf, siehe generate().
    @State private var isExpanded = false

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
                Button {
                    guard store.text != nil && !isGenerating else { return }
                    withAnimation(.playful) {
                        isExpanded.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text("Fitness-Briefing")
                            .font(AppPalette.display(20, weight: .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        if store.text != nil && !isGenerating {
                            Image(systemName: "chevron.down")
                                .font(AppPalette.display(15, weight: .semibold))
                                .foregroundStyle(AppPalette.textMuted)
                                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlayfulPressStyle())

                Spacer()

                Button {
                    generate()
                } label: {
                    Text(isGenerating ? "Wird erstellt…" : (store.text == nil ? "✨ Erstellen" : "Aktualisieren"))
                        .font(AppPalette.body(12.5, weight: .semibold))
                        .foregroundStyle(AppPalette.accentBlue)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
                .disabled(isGenerating)
            }

            if isGenerating {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(AppPalette.accentBlue)
                    Text("Dein Coach schaut sich deine Werte an…")
                        .font(AppPalette.body(13))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
            } else if let text = store.text, isExpanded {
                Text(text)
                    .font(AppPalette.body(14))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineSpacing(4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let generatedAt = store.generatedAt {
                    Text("Erstellt am \(Self.timeFormatter.string(from: generatedAt))")
                        .font(AppPalette.body(11))
                        .foregroundStyle(AppPalette.textMuted)
                }
            } else if store.text == nil {
                Text("Lass dir von deinem KI-Coach ein kurzes Briefing zu Schlaf, Erholung und Belastung erstellen – mit Empfehlung für heute.")
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(AppPalette.body(12.5))
                    .foregroundStyle(AppPalette.danger)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
                    apiKey: apiKeySettings.geminiApiKey
                )
                store.save(text)
                isExpanded = true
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
