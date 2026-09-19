import SwiftUI

/// Zentrales Einstellungs-Sheet: oben das App-Design (siehe `ThemeStore`/`AppTheme`), dann die
/// Fitness-Ziele (Gewicht/Schlaf/Trainingseinheiten, siehe `FitnessGoalsStore` – werden hier bearbeitet,
/// nicht mehr direkt in der "Ziele"-Karte), zuletzt der Anthropic-API-Schlüssel für Kassenzettel-Scan
/// (Claude Vision, `ReceiptScanService`) und Fitness-Briefing (`FitnessBriefingService`). Der Schlüssel
/// wird im Schlüsselbund gespeichert (`APIKeySettingsStore`), Design/Ziele in UserDefaults.
struct APIKeySettingsSheet: View {
    @ObservedObject var settings: APIKeySettingsStore
    @ObservedObject var themeStore: ThemeStore
    @ObservedObject var goalsStore: FitnessGoalsStore
    @ObservedObject var nutritionGoalStore: NutritionGoalStore
    @ObservedObject var googleHealthAuth: GoogleHealthAuthManager
    @Environment(\.dismiss) private var dismiss
    @State private var draft: String = ""
    @State private var geminiDraft: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Text("Einstellungen")
                        .font(AppPalette.display(18, weight: .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(AppPalette.display(15, weight: .semibold))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    .buttonStyle(PlayfulPressStyle())
                }

                designSection

                DashedDivider()

                goalsSection

                DashedDivider()

                dataSourceSection

                DashedDivider()

                aiSection
            }
            .padding(24)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(AppPalette.bgApp.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            draft = settings.apiKey
            geminiDraft = settings.geminiApiKey
        }
    }

    private var designSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DESIGN")
                .font(AppPalette.body(11, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)

            VStack(spacing: 8) {
                ForEach(AppTheme.allCases) { theme in
                    Button {
                        guard themeStore.current != theme else { return }
                        withAnimation(.easeInOut(duration: 0.5)) {
                            themeStore.current = theme
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: theme.icon)
                                .font(AppPalette.body(15, weight: .semibold))
                                .foregroundStyle(themeStore.current == theme ? AppPalette.fillSuccess : AppPalette.textMuted)
                                .frame(width: 26)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(theme.label)
                                    .font(AppPalette.body(14, weight: .semibold))
                                    .foregroundStyle(AppPalette.textPrimary)
                                Text(theme.subtitle)
                                    .font(AppPalette.body(11.5))
                                    .foregroundStyle(AppPalette.textMuted)
                            }
                            Spacer()
                            if themeStore.current == theme {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(AppPalette.body(17))
                                    .foregroundStyle(AppPalette.fillSuccess)
                                    .transition(.playfulPop)
                            }
                        }
                        .padding(12)
                        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous)
                                .stroke(
                                    themeStore.current == theme ? AppPalette.fillSuccess : AppPalette.ink,
                                    lineWidth: themeStore.current == theme ? AppPalette.borderWidthItem : AppPalette.borderWidthThin
                                )
                        )
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }
        }
    }

    private var goalsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ZIELE")
                .font(AppPalette.body(11, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)

            VStack(spacing: 8) {
                GoalStepperRow(
                    icon: "scalemass",
                    label: "Zielgewicht",
                    valueText: "\(formatGoal(goalsStore.targetWeightKg)) kg",
                    color: AppPalette.fillSuccess,
                    onDecrement: { goalsStore.adjustTargetWeight(by: -0.5) },
                    onIncrement: { goalsStore.adjustTargetWeight(by: 0.5) }
                )
                GoalStepperRow(
                    icon: "moon.zzz",
                    label: "Ziel-Schlafdauer",
                    valueText: "\(formatGoal(goalsStore.targetSleepHours)) h",
                    color: AppPalette.accentBlue,
                    onDecrement: { goalsStore.adjustTargetSleep(by: -0.5) },
                    onIncrement: { goalsStore.adjustTargetSleep(by: 0.5) }
                )
                GoalStepperRow(
                    icon: "figure.strengthtraining.traditional",
                    label: "Workouts / Woche",
                    valueText: "\(goalsStore.targetWeeklyWorkouts)",
                    color: AppPalette.purple,
                    onDecrement: { goalsStore.adjustTargetWeeklyWorkouts(by: -1) },
                    onIncrement: { goalsStore.adjustTargetWeeklyWorkouts(by: 1) }
                )
                GoalStepperRow(
                    icon: "figure.walk",
                    label: "Schritteziel",
                    valueText: "\(goalsStore.targetSteps)",
                    color: AppPalette.accentBlue,
                    onDecrement: { goalsStore.adjustTargetSteps(by: -500) },
                    onIncrement: { goalsStore.adjustTargetSteps(by: 500) }
                )
                GoalStepperRow(
                    icon: "flame.fill",
                    label: "Kalorienziel",
                    valueText: "\(Int(nutritionGoalStore.calorieGoal)) kcal",
                    color: AppPalette.gold,
                    onDecrement: { nutritionGoalStore.adjustGoal(by: -50) },
                    onIncrement: { nutritionGoalStore.adjustGoal(by: 50) }
                )
            }
        }
    }

    private var dataSourceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DATENQUELLE")
                .font(AppPalette.body(11, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)

            Text("Google Health (läuft über deine Fitbit-/Wear-OS-Uhr) ist die Datenquelle für Schlaf, Herzfrequenz, Atemfrequenz, SpO₂, Hauttemperatur, Gewicht, VO2max und Workouts – direkt und mit geringerer Verzögerung als über Apple Health. Ohne Verbindung bleiben diese Werte leer. Nur konsumierte Kalorien (Ernährungskarte) kommen weiterhin aus Apple Health, da die Google Health API dafür keinen Lesezugriff anbietet.")
                .font(AppPalette.body(12.5))
                .foregroundStyle(AppPalette.textSecondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Image(systemName: googleHealthAuth.isConnected ? "checkmark.circle.fill" : "link.circle")
                    .font(AppPalette.body(17))
                    .foregroundStyle(googleHealthAuth.isConnected ? AppPalette.fillSuccess : AppPalette.textMuted)
                VStack(alignment: .leading, spacing: 2) {
                    Text(googleHealthAuth.isConnected ? "Google Health verbunden" : "Nicht verbunden")
                        .font(AppPalette.body(13.5, weight: .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("Google-Konto mit Fitbit-Verknüpfung")
                        .font(AppPalette.body(11.5))
                        .foregroundStyle(AppPalette.textMuted)
                }
                Spacer()
                Button {
                    if googleHealthAuth.isConnected {
                        googleHealthAuth.disconnect()
                    } else {
                        googleHealthAuth.startLogin()
                    }
                } label: {
                    Text(googleHealthAuth.isConnected ? "Trennen" : "Verbinden")
                        .font(AppPalette.body(12.5, weight: .semibold))
                        .foregroundStyle(googleHealthAuth.isConnected ? AppPalette.danger : AppPalette.accentBlue)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
            }
            .padding(12)
            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))

            if let errorMessage = googleHealthAuth.errorMessage {
                Text(errorMessage)
                    .font(AppPalette.body(12))
                    .foregroundStyle(AppPalette.danger)
            }
        }
    }

    private func formatGoal(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.1f", value)
    }

    private var aiSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("KI")
                .font(AppPalette.body(11, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)

            VStack(alignment: .leading, spacing: 10) {
                Text("Fitness-Coach")
                    .font(AppPalette.body(13.5, weight: .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text("Für das Fitness-Briefing wird ein kostenloser Google-AI-Studio-API-Schlüssel für Gemini benötigt (aistudio.google.com). Er wird ausschließlich lokal im Schlüsselbund dieses Geräts gespeichert.")
                    .font(AppPalette.body(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)

                SecureField("Gemini-API-Schlüssel", text: $geminiDraft)
                    .font(AppPalette.body(14))
                    .foregroundStyle(AppPalette.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Kassenzettel-Scan")
                    .font(AppPalette.body(13.5, weight: .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text("Für den Kassenzettel-Scan im Kühlschrank wird weiterhin ein Anthropic-API-Schlüssel benötigt (console.anthropic.com). Ebenfalls nur lokal im Schlüsselbund gespeichert.")
                    .font(AppPalette.body(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)

                SecureField("sk-ant-…", text: $draft)
                    .font(AppPalette.body(14))
                    .foregroundStyle(AppPalette.textPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 11)
                    .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            Button {
                settings.apiKey = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                settings.geminiApiKey = geminiDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                dismiss()
            } label: {
                Text("Speichern")
                    .font(AppPalette.body(14, weight: .semibold))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
        }
    }
}

/// Eine Zielzeile mit +/- Steppern – die einzige Stelle, an der sich Gewicht-/Schlaf-/Workout-Ziele
/// noch bearbeiten lassen (die "Ziele"-Karte selbst zeigt sie nur noch lesend, siehe `TrendCard`).
private struct GoalStepperRow: View {
    let icon: String
    let label: String
    let valueText: String
    let color: Color
    let onDecrement: () -> Void
    let onIncrement: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(AppPalette.body(14, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 22)
            Text(label)
                .font(AppPalette.body(13.5, weight: .medium))
                .foregroundStyle(AppPalette.textPrimary)
            Spacer()
            Button(action: onDecrement) { stepIcon("minus") }
                .buttonStyle(PlayfulPressStyle())
            Text(valueText)
                .font(AppPalette.body(13.5, weight: .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(minWidth: 54)
                .multilineTextAlignment(.center)
            Button(action: onIncrement) { stepIcon("plus") }
                .buttonStyle(PlayfulPressStyle())
        }
        .padding(12)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))
    }

    private func stepIcon(_ name: String) -> some View {
        Image(systemName: name)
            .font(AppPalette.body(10, weight: .bold))
            .foregroundStyle(AppPalette.textMuted)
            .frame(width: 24, height: 24)
            .background(AppPalette.surface, in: Circle())
            .overlay(Circle().stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthThin))
    }
}

#Preview {
    APIKeySettingsSheet(settings: APIKeySettingsStore(), themeStore: ThemeStore(), goalsStore: FitnessGoalsStore(), nutritionGoalStore: NutritionGoalStore(), googleHealthAuth: GoogleHealthAuthManager())
}
