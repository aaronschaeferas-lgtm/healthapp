import SwiftUI

/// Zentrales Einstellungs-Sheet: oben die Fitness-Ziele (Gewicht/Schlaf/Trainingseinheiten, siehe
/// `FitnessGoalsStore` – werden hier bearbeitet, nicht mehr direkt in der "Ziele"-Karte), die
/// Datenquelle und – nur solange noch keiner hinterlegt ist – der Gemini-API-Schlüssel für das
/// Fitness-Briefing (`FitnessBriefingService`). Nach dem einmaligen Speichern verschwindet der KI-Bereich.
/// Der Schlüssel liegt im Schlüsselbund (`APIKeySettingsStore`), Ziele in UserDefaults.
struct APIKeySettingsSheet: View {
    @ObservedObject var settings: APIKeySettingsStore
    @ObservedObject var goalsStore: FitnessGoalsStore
    @ObservedObject var nutritionGoalStore: NutritionGoalStore
    @ObservedObject var googleHealthAuth: GoogleHealthAuthManager
    @Environment(\.dismiss) private var dismiss
    @State private var geminiDraft: String = ""
    /// Vorname für die Begrüßung der Morgen-Tour ("Guten Morgen, …").
    @AppStorage("hm.userName") private var userName = ""
    /// Wochenplanung (Teil 10): Termintitel an AyriAI senden – Standard aus (nur belegte Zeiten).
    @AppStorage("hm.ai.sendEventTitles") private var sendEventTitles = false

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

                profileSection

                DashedDivider()

                goalsSection

                DashedDivider()

                dataSourceSection

                DashedDivider()

                privacySection

                if !settings.hasGeminiKey {
                    DashedDivider()

                    aiSection
                        .transition(.opacity)
                }
            }
            .padding(24)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(AppPalette.bgApp.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .animation(.premium(0.35), value: settings.hasGeminiKey)
    }

    private var profileSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("PROFIL")
                .font(AppPalette.body(11, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)
            HStack(spacing: 10) {
                Image(systemName: "person")
                    .font(AppPalette.body(14, weight: .semibold))
                    .foregroundStyle(AppPalette.lilac)
                    .frame(width: 22)
                TextField("Dein Vorname (für die Begrüßung)", text: $userName)
                    .font(AppPalette.body(14))
                    .foregroundStyle(AppPalette.textPrimary)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
            }
            .padding(12)
            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))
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

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DATENSCHUTZ")
                .font(AppPalette.body(11, weight: .semibold))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)
            Toggle(isOn: $sendEventTitles) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Termintitel an AyriAI senden")
                        .font(AppPalette.body(13.5, weight: .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("Für die Wochenplanung. Aus: AyriAI sieht nur, wann du belegt bist – nicht, was ansteht.")
                        .font(AppPalette.body(11.5))
                        .foregroundStyle(AppPalette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(AppPalette.fillSuccess)
            .padding(12)
            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))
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
                Text("Für das Fitness-Briefing wird ein kostenloser Google-AI-Studio-API-Schlüssel für Gemini benötigt (aistudio.google.com). Er wird ausschließlich lokal im Schlüsselbund dieses Geräts gespeichert – nach dem Speichern wird dieser Bereich ausgeblendet.")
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

            Button {
                settings.geminiApiKey = geminiDraft.trimmingCharacters(in: .whitespacesAndNewlines)
                geminiDraft = ""
            } label: {
                Text("Schlüssel speichern")
                    .font(AppPalette.body(14, weight: .semibold))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .disabled(geminiDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .opacity(geminiDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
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
    APIKeySettingsSheet(settings: APIKeySettingsStore(), goalsStore: FitnessGoalsStore(), nutritionGoalStore: NutritionGoalStore(), googleHealthAuth: GoogleHealthAuthManager())
}
