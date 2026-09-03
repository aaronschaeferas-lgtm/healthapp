import SwiftUI
import UIKit

/// Bottom-Sheet zum Eintragen der Übungen einer Trainingseinheit (Push/Pull/Beine+Bauch) – Cardio hat
/// keine Übungsliste und bleibt beim direkten Toggle in `TrainingAvatarCard`. Gewicht/Wiederholungen
/// sind je Übung optional; "Speichern" markiert die Einheit als erledigt und legt einen
/// Historien-Eintrag an (siehe `TrainingAvatarStore.logSession`).
struct WorkoutSheetView: View {
    let category: WorkoutCategory
    let onSave: ([ExerciseEntry]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var entries: [ExerciseInputState]

    init(category: WorkoutCategory, onSave: @escaping ([ExerciseEntry]) -> Void) {
        self.category = category
        self.onSave = onSave
        _entries = State(initialValue: (category.exercises ?? []).map { ExerciseInputState(name: $0) })
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(category.label)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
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
                    ForEach($entries) { $entry in
                        ExerciseRowInput(name: entry.name, weightText: $entry.weightText, repsText: $entry.repsText)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 4)
            }

            Button {
                onSave(entries.map { $0.asExerciseEntry() })
                dismiss()
            } label: {
                Text("Speichern")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppPalette.surface)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(20)
        }
        .background(AppPalette.surface)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
    }
}

private struct ExerciseInputState: Identifiable {
    let id = UUID()
    let name: String
    var weightText: String = ""
    var repsText: String = ""

    func asExerciseEntry() -> ExerciseEntry {
        let normalizedWeight = weightText.replacingOccurrences(of: ",", with: ".")
        return ExerciseEntry(name: name, weightKg: Double(normalizedWeight), reps: Int(repsText))
    }
}

private struct ExerciseRowInput: View {
    let name: String
    @Binding var weightText: String
    @Binding var repsText: String

    var body: some View {
        HStack(spacing: 10) {
            Text(name)
                .font(.system(size: 13.5, weight: .medium))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            numberField(label: "KG", text: $weightText, keyboard: .decimalPad)
            numberField(label: "WDH.", text: $repsText, keyboard: .numberPad)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder
    private func numberField(label: String, text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        VStack(spacing: 3) {
            Text(label)
                .font(.system(size: 10))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)
            TextField("", text: text)
                .keyboardType(keyboard)
                .multilineTextAlignment(.center)
                .font(.system(size: 14))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: 50)
                .padding(.vertical, 6)
                .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(AppPalette.borderAccent, lineWidth: 1))
        }
    }
}
