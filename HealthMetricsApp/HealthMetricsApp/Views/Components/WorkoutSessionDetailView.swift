import SwiftUI

/// Read-only Detailansicht eines gespeicherten Krafttraining-Eintrags: pro Übung das eingetragene
/// Gewicht und die Wiederholungen. Wird von `DailyOverviewCard` beim Antippen eines
/// Krafttraining-Eintrags als Sheet geöffnet.
struct WorkoutSessionDetailView: View {
    let entry: WorkoutSessionEntry

    @Environment(\.dismiss) private var dismiss

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.category.label)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("Gespeichert um \(Self.timeFormatter.string(from: entry.date))")
                        .font(.system(size: 12))
                        .foregroundStyle(AppPalette.textMuted)
                }
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 14)

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(entry.exercises) { exercise in
                        HStack(spacing: 10) {
                            Text(exercise.name)
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(AppPalette.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            Text(weightText(exercise.weightKg))
                                .font(.system(size: 13))
                                .foregroundStyle(AppPalette.textSecondary)
                                .frame(width: 60, alignment: .trailing)

                            Text(repsText(exercise.reps))
                                .font(.system(size: 13))
                                .foregroundStyle(AppPalette.textSecondary)
                                .frame(width: 60, alignment: .trailing)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 14))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
        .background(AppPalette.surface)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
    }

    private func weightText(_ value: Double?) -> String {
        guard let value else { return "– kg" }
        return value.truncatingRemainder(dividingBy: 1) == 0
            ? "\(Int(value)) kg"
            : String(format: "%.1f kg", value)
    }

    private func repsText(_ value: Int?) -> String {
        guard let value else { return "– Wdh." }
        return "\(value) Wdh."
    }
}
