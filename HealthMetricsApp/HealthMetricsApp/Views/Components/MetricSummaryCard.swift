import SwiftUI

/// Erste Karte im Fitness-Tab: 1:1 aus dem Mockup übernommen – oben das Fitness-Briefing (auf Wunsch in
/// DERSELBEN Karte statt einer eigenen), darunter die drei Ring-Buttons (Schlaf/Erholung/Belastung,
/// jeweils leicht rotiert), darunter die einzeln auf-/zuklappbaren Detail-Panels in Metrik-Farbe.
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

            detailPanel(isExpanded: sleepExpanded, background: AppPalette.detailSleepBg) {
                SleepExpandedDetail(metrics: sleepMetrics)
            }
            detailPanel(isExpanded: recoveryExpanded, background: AppPalette.detailRecoveryBg) {
                RecoveryExpandedDetail(metrics: recoveryMetrics)
            }
            detailPanel(isExpanded: strainExpanded, background: AppPalette.detailStrainBg) {
                StrainExpandedDetail(metrics: strainMetrics)
            }
        }
        .playfulCard()
    }

    @ViewBuilder
    private func ringButton(
        title: String, color: Color, rotation: Double,
        progress: Double, valueText: String, isExpanded: Binding<Bool>
    ) -> some View {
        Button {
            withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.4)) {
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
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func detailPanel<Content: View>(isExpanded: Bool, background: Color, @ViewBuilder content: () -> Content) -> some View {
        if isExpanded {
            content()
                .padding(14)
                .background(background, in: RoundedRectangle(cornerRadius: AppPalette.radiusInner, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusInner, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
                .padding(.top, 14)
                .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }
}

#Preview {
    MetricSummaryCard(
        sleepMetrics: nil, recoveryMetrics: nil, strainMetrics: nil,
        briefingTodayStrain: nil, briefingYesterdayStrain: nil,
        briefingRecentRecovery: [], briefingRecentStrain: [],
        briefingStore: FitnessBriefingStore(), apiKeySettings: APIKeySettingsStore()
    )
    .padding()
    .background(AppPalette.bgApp)
}
