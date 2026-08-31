import SwiftUI

struct SleepDetailCard: View {
    let metrics: SleepMetrics

    private var durationFormatter: DateComponentsFormatter {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.hour, .minute]
        f.unitsStyle = .abbreviated
        return f
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Schlaf", systemImage: "bed.double.fill")
                .font(.headline)
                .foregroundStyle(.blue)

            RawMetricRow(label: "Schlafdauer", value: durationFormatter.string(from: metrics.timeAsleep) ?? "–")
            RawMetricRow(label: "Sleep Need", value: durationFormatter.string(from: metrics.sleepNeed) ?? "–")
            RawMetricRow(label: "Schlafdefizit", value: durationFormatter.string(from: metrics.sleepDebt) ?? "–")

            Divider()

            RawMetricRow(label: "Suffizienz", value: "\(Int(metrics.sleepSufficiencyScore))%")
            RawMetricRow(label: "Konsistenz", value: "\(Int(metrics.sleepConsistencyScore))%")
            RawMetricRow(label: "Effizienz", value: "\(Int(metrics.sleepEfficiency))%")
            RawMetricRow(label: "Qualität", value: "\(Int(metrics.sleepQualityScore))%")

            Divider()

            RawMetricRow(label: "REM-Anteil", value: "\(Int(metrics.remPercentage * 100))%")
            RawMetricRow(label: "Tiefschlaf-Anteil", value: "\(Int(metrics.deepPercentage * 100))%")
            RawMetricRow(label: "Wachphasen", value: durationFormatter.string(from: metrics.awakeDuration) ?? "–")
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
