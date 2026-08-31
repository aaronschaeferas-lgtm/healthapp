import SwiftUI

struct StrainDetailCard: View {
    let metrics: StrainMetrics

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Belastung", systemImage: "flame.fill")
                .font(.headline)
                .foregroundStyle(.red)

            RawMetricRow(label: "Ø Herzfrequenz", value: metrics.averageHeartRate.map { "\(Int($0)) bpm" } ?? "–")
            RawMetricRow(label: "Max. Herzfrequenz", value: metrics.maxHeartRate.map { "\(Int($0)) bpm" } ?? "–")
            RawMetricRow(label: "Aktive Kalorien", value: metrics.activeEnergyBurned.map { "\(Int($0)) kcal" } ?? "–")
            RawMetricRow(label: "Distanz", value: metrics.totalDistance.map { String(format: "%.2f km", $0 / 1000) } ?? "–")

            if metrics.zoneDurations.contains(where: { $0.duration > 0 }) {
                Divider()
                ForEach(metrics.zoneDurations, id: \.zone) { zoneDuration in
                    RawMetricRow(label: "Zone \(zoneDuration.zone.rawValue)", value: "\(Int(zoneDuration.duration / 60)) min")
                }
            }

            if !metrics.workouts.isEmpty {
                Divider()
                ForEach(metrics.workouts) { workout in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(workout.activityName)
                            .font(.subheadline.bold())
                        RawMetricRow(label: "Strain-Beitrag", value: String(format: "%.1f", workout.strainContribution))
                        RawMetricRow(label: "Dauer", value: "\(Int(workout.endDate.timeIntervalSince(workout.startDate) / 60)) min")
                    }
                    .padding(.top, 4)
                }
            }
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
