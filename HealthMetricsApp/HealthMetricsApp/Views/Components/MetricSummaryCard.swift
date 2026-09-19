import SwiftUI

/// Erste Karte im Fitness-Tab: oben das Fitness-Briefing (auf Wunsch in DERSELBEN Karte statt einer
/// eigenen), darunter die Ring-Übersicht – "Verspielt": drei einzelne Ring-Buttons (Schlaf/Erholung/
/// Belastung, jeweils leicht rotiert), "Liquid Glass": ein konzentrischer Dreifach-Ring nach der
/// hochgeladenen Vorlage (App-Liquid-Glass-Design.png) mit einer aus Schlaf+Erholung gemittelten
/// Gesamt-Kennzahl in der Mitte und drei antippbaren Kacheln darunter. Beide Varianten steuern
/// dieselben drei Detail-Panels darunter. Ganz unten (auf Wunsch in DERSELBEN Karte statt einer
/// eigenen, gleiches Prinzip wie das Fitness-Briefing oben) der "Ziele"-Inhalt (siehe `TrendCard`).
struct MetricSummaryCard: View {
    let sleepMetrics: SleepMetrics?
    let recoveryMetrics: RecoveryMetrics?
    let strainMetrics: StrainMetrics?

    // Für das eingebettete Fitness-Briefing (siehe FitnessBriefingCard).
    let briefingTodayStrain: StrainMetrics?
    let briefingYesterdayStrain: StrainMetrics?
    let briefingRecentRecovery: [RecoveryMetrics]
    let briefingRecentStrain: [StrainMetrics]
    @ObservedObject var briefingStore: FitnessBriefingStore
    @ObservedObject var apiKeySettings: APIKeySettingsStore

    // Für den eingebetteten "Ziele"-Inhalt (siehe TrendCard).
    let recoveryHistory: [RecoveryMetrics]
    let sleepHistory: [SleepMetrics]
    let weeklyWorkoutsDone: Int
    @ObservedObject var goalsStore: FitnessGoalsStore
    @ObservedObject var nutritionGoalStore: NutritionGoalStore
    let onSaveWeight: (Double) async -> Void

    @State private var sleepExpanded = false
    @State private var recoveryExpanded = false
    @State private var strainExpanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            FitnessBriefingCard(
                sleep: sleepMetrics,
                recovery: recoveryMetrics,
                todayStrain: briefingTodayStrain,
                yesterdayStrain: briefingYesterdayStrain,
                recentRecovery: briefingRecentRecovery,
                recentStrain: briefingRecentStrain,
                store: briefingStore,
                apiKeySettings: apiKeySettings
            )
            .padding(.bottom, 18)

            if AppPalette.theme == .liquidGlass {
                LiquidGlassHeroRings(
                    sleepScore: sleepMetrics?.sleepPerformanceScore,
                    recoveryScore: recoveryMetrics?.recoveryScore,
                    strainScore: strainMetrics?.strainScore,
                    sleepExpanded: $sleepExpanded,
                    recoveryExpanded: $recoveryExpanded,
                    strainExpanded: $strainExpanded
                )
            } else {
                HStack(spacing: 10) {
                    ringButton(
                        title: "Schlaf", color: AppPalette.blue, rotation: -2,
                        progress: (sleepMetrics?.sleepPerformanceScore ?? 0) / 100,
                        valueText: "\(Int((sleepMetrics?.sleepPerformanceScore ?? 0).rounded())) %",
                        isExpanded: $sleepExpanded
                    )
                    ringButton(
                        title: "Erholung", color: AppPalette.teal, rotation: 1.5,
                        progress: (recoveryMetrics?.recoveryScore ?? 0) / 100,
                        valueText: "\(Int((recoveryMetrics?.recoveryScore ?? 0).rounded())) %",
                        isExpanded: $recoveryExpanded
                    )
                    ringButton(
                        title: "Belastung", color: AppPalette.coral, rotation: -1,
                        progress: (strainMetrics?.strainScore ?? 0) / 21,
                        valueText: String(format: "%.0f", strainMetrics?.strainScore ?? 0),
                        isExpanded: $strainExpanded
                    )
                }
            }

            detailPanel(isExpanded: sleepExpanded, background: AppPalette.detailSleepBg) {
                SleepExpandedDetail(metrics: sleepMetrics)
            }
            detailPanel(isExpanded: recoveryExpanded, background: AppPalette.detailRecoveryBg) {
                RecoveryExpandedDetail(metrics: recoveryMetrics)
            }
            detailPanel(isExpanded: strainExpanded, background: AppPalette.detailStrainBg) {
                StrainExpandedDetail(metrics: strainMetrics)
            }

            DashedDivider()
                .padding(.top, 18)
                .padding(.bottom, 18)

            TrendCard(
                recoveryHistory: recoveryHistory,
                sleepHistory: sleepHistory,
                weeklyWorkoutsDone: weeklyWorkoutsDone,
                todaySteps: strainMetrics?.steps,
                todayCalories: strainMetrics?.dietaryEnergyConsumed,
                goalsStore: goalsStore,
                nutritionGoalStore: nutritionGoalStore,
                onSaveWeight: onSaveWeight
            )
        }
        .playfulCard()
    }

    @ViewBuilder
    private func ringButton(
        title: String, color: Color, rotation: Double,
        progress: Double, valueText: String, isExpanded: Binding<Bool>
    ) -> some View {
        Button {
            withAnimation(.playful) {
                isExpanded.wrappedValue.toggle()
            }
        } label: {
            VStack(spacing: 4) {
                MetricProgressRing(progress: progress, displayValue: "", color: color, diameter: 46, rimWidth: 6)
                Text(valueText)
                    .font(AppPalette.display(15, weight: .heavy))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(title)
                    .font(AppPalette.body(10.5, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
                Image(systemName: "chevron.down")
                    .font(AppPalette.body(11))
                    .foregroundStyle(AppPalette.textMuted)
                    .rotationEffect(.degrees(isExpanded.wrappedValue ? 180 : 0))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusInner, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusInner, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthCard))
            .playfulShadow()
            .rotationEffect(.degrees(rotation))
        }
        .buttonStyle(PlayfulPressStyle())
    }

    @ViewBuilder
    private func detailPanel<Content: View>(isExpanded: Bool, background: Color, @ViewBuilder content: () -> Content) -> some View {
        if isExpanded {
            content()
                .padding(14)
                .background(background, in: RoundedRectangle(cornerRadius: AppPalette.radiusInner, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusInner, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
                .padding(.top, 14)
                .transition(.playfulExpand)
        }
    }
}

/// Liquid-Glass-Ersatz für die drei einzelnen Ring-Buttons: ein konzentrischer Dreifach-Ring
/// (Erholung außen/Schlaf mitte/Belastung innen – exakt die Reihenfolge & Radienverhältnisse aus den
/// SVG-Kreisen der Vorlage, r=88/70/52) mit einer aus Schlaf+Erholung gemittelten Gesamt-Kennzahl groß
/// in der Mitte (bewusst eine simple Zahl, keine eigene Formel), darunter drei Kacheln, die weiterhin
/// dieselben Detail-Panels wie die Verspielt-Variante auf-/zuklappen.
private struct LiquidGlassHeroRings: View {
    let sleepScore: Double?
    let recoveryScore: Double?
    let strainScore: Double?
    @Binding var sleepExpanded: Bool
    @Binding var recoveryExpanded: Bool
    @Binding var strainExpanded: Bool

    /// Mittelwert aus Schlaf- und Erholungs-Score (beide 0-100) – fehlt einer der beiden, wird nur der
    /// andere gezeigt statt gar keiner Zahl.
    private var overallRating: Int? {
        let values = [sleepScore, recoveryScore].compactMap { $0 }
        guard !values.isEmpty else { return nil }
        return Int((values.reduce(0, +) / Double(values.count)).rounded())
    }

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                ConcentricRing(progress: (recoveryScore ?? 0) / 100, color: AppPalette.fillSuccess, diameter: 200, lineWidth: 13)
                ConcentricRing(progress: (sleepScore ?? 0) / 100, color: AppPalette.accentBlue, diameter: 160, lineWidth: 11)
                ConcentricRing(progress: (strainScore ?? 0) / 21, color: AppPalette.accentCoral, diameter: 120, lineWidth: 9)

                VStack(spacing: 3) {
                    Text("HEUTE")
                        .font(AppPalette.body(11, weight: .bold))
                        .tracking(1.6)
                        .foregroundStyle(AppPalette.textMuted)
                    Text(overallRating.map { "\($0)" } ?? "–")
                        .font(AppPalette.display(46, weight: .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
            }
            .frame(width: 200, height: 200)
            .padding(.vertical, 6)

            HStack(spacing: 10) {
                heroTile(label: "SCHLAF", value: sleepScore.map { "\(Int($0.rounded())) %" } ?? "–", color: AppPalette.accentBlue, isExpanded: $sleepExpanded)
                heroTile(label: "BELASTUNG", value: strainScore.map { String(format: "%.1f", $0) } ?? "–", color: AppPalette.accentCoral, isExpanded: $strainExpanded)
                heroTile(label: "ERHOLUNG", value: recoveryScore.map { "\(Int($0.rounded())) %" } ?? "–", color: AppPalette.fillSuccess, isExpanded: $recoveryExpanded)
            }
        }
    }

    private func heroTile(label: String, value: String, color: Color, isExpanded: Binding<Bool>) -> some View {
        Button {
            withAnimation(.playful) {
                isExpanded.wrappedValue.toggle()
            }
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(label)
                    .font(AppPalette.body(9.5, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(color)
                Text(value)
                    .font(AppPalette.display(17, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .environment(\.colorScheme, .dark)
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white.opacity(0.05)))
            }
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Color.white.opacity(0.14), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
    }
}

/// Ein einzelner Ring des konzentrischen Dreifach-Rings: heller Track + animierter Fortschrittsbogen,
/// dieselbe `.trim()`-Technik wie `MetricProgressRing`, nur ohne zentrierten Text (der sitzt einmal
/// gemeinsam in der Mitte aller drei Ringe, siehe `LiquidGlassHeroRings`).
private struct ConcentricRing: View {
    let progress: Double
    let color: Color
    let diameter: CGFloat
    let lineWidth: CGFloat

    @State private var animatedProgress: Double = 0

    private var clampedProgress: Double { Statistics.clamp(progress, 0, 1) }

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.08), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: animatedProgress)
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: diameter, height: diameter)
        .onAppear {
            withAnimation(.easeOut(duration: 1.0)) {
                animatedProgress = clampedProgress
            }
        }
        .onChange(of: progress) { _, newValue in
            withAnimation(.easeOut(duration: 0.8)) {
                animatedProgress = Statistics.clamp(newValue, 0, 1)
            }
        }
    }
}

#Preview {
    MetricSummaryCard(
        sleepMetrics: nil, recoveryMetrics: nil, strainMetrics: nil,
        briefingTodayStrain: nil, briefingYesterdayStrain: nil,
        briefingRecentRecovery: [], briefingRecentStrain: [],
        briefingStore: FitnessBriefingStore(), apiKeySettings: APIKeySettingsStore(),
        recoveryHistory: [], sleepHistory: [], weeklyWorkoutsDone: 2, goalsStore: FitnessGoalsStore(),
        nutritionGoalStore: NutritionGoalStore(),
        onSaveWeight: { _ in }
    )
    .padding()
    .background(AppPalette.bgApp)
}
