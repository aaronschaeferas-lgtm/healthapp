import SwiftUI

struct RecoveryDetailCard: View {
    let metrics: RecoveryMetrics

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Erholung", systemImage: "bolt.heart.fill")
                .font(.headline)
                .foregroundStyle(.green)

            RawMetricRow(label: "HRV", value: metrics.hrv.map { "\(Int($0)) ms" } ?? "–")
            RawMetricRow(label: "HRV-Baseline (30 Tage)", value: metrics.hrvBaselineMean.map { "\(Int($0)) ms" } ?? "–")

            Divider()

            RawMetricRow(label: "Ruheherzfrequenz", value: metrics.restingHeartRate.map { "\(Int($0)) bpm" } ?? "–")
            RawMetricRow(label: "RHR-Baseline", value: metrics.rhrBaselineMean.map { "\(Int($0)) bpm" } ?? "–")

            Divider()

            RawMetricRow(label: "Atemfrequenz", value: metrics.respiratoryRate.map { String(format: "%.1f /min", $0) } ?? "–")
            RawMetricRow(label: "Hauttemperatur", value: metrics.skinTemperature.map { String(format: "%.1f °C", $0) } ?? "–")
            RawMetricRow(label: "SpO₂", value: metrics.bloodOxygen.map { "\(Int($0))%" } ?? "–")

            Divider()

            RawMetricRow(label: "Schlaf-Score (Vornacht)", value: metrics.sleepPerformanceScore.map { "\(Int($0))%" } ?? "–")
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
