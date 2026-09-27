import SwiftUI

/// Formular zum manuellen Eintragen einer Mahlzeiten-Position (siehe `FoodLogStore`/"Schnell
/// hinzufügen"-Karte in `GoalDetailView`, TrendCard.swift) – bewusst ein eigenes `.sheet` statt Teil der
/// Vollbild-Detailansicht, damit die Tastatur beim Ausfüllen nicht den ganzen `.fullScreenCover` verschiebt.
struct FoodEntrySheet: View {
    @ObservedObject var foodLogStore: FoodLogStore
    var defaultMealType: FoodEntry.MealType = .breakfast

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var kcalText = ""
    @State private var proteinText = ""
    @State private var carbsText = ""
    @State private var fatText = ""
    @State private var mealType: FoodEntry.MealType = .breakfast

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            && Double(kcalText.replacingOccurrences(of: ",", with: ".")) != nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text("Mahlzeit hinzufügen")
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

                mealTypePicker

                field("Name", text: $name, keyboard: .default)
                HStack(spacing: 10) {
                    field("Kalorien", text: $kcalText, keyboard: .decimalPad)
                    field("Protein (g)", text: $proteinText, keyboard: .decimalPad)
                }
                HStack(spacing: 10) {
                    field("Kohlenh. (g)", text: $carbsText, keyboard: .decimalPad)
                    field("Fett (g)", text: $fatText, keyboard: .decimalPad)
                }

                Button {
                    save()
                } label: {
                    Text("Speichern")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(AppPalette.fillSuccessGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
                .disabled(!canSave)
                .opacity(canSave ? 1 : 0.5)
            }
            .padding(24)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(AppPalette.bgApp.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear { mealType = defaultMealType }
    }

    private var mealTypePicker: some View {
        HStack(spacing: 6) {
            ForEach(FoodEntry.MealType.allCases) { type in
                Button { mealType = type } label: {
                    Text(type.shortLabel)
                        .font(.system(size: 12.5, weight: .medium, design: .rounded))
                        .foregroundStyle(type == mealType ? AppPalette.bgApp : AppPalette.textMuted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            type == mealType ? AnyShapeStyle(AppPalette.fillSuccess) : AnyShapeStyle(Color.white.opacity(0.05)),
                            in: Capsule()
                        )
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
    }

    private func field(_ label: String, text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .tracking(0.4)
                .foregroundStyle(AppPalette.textMuted)
            TextField("", text: text)
                .keyboardType(keyboard)
                .font(.system(size: 15, design: .rounded))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .frame(maxWidth: .infinity)
    }

    private func save() {
        let normalizedKcal = kcalText.replacingOccurrences(of: ",", with: ".")
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty, let kcal = Double(normalizedKcal) else { return }
        let protein = Double(proteinText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let carbs = Double(carbsText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let fat = Double(fatText.replacingOccurrences(of: ",", with: ".")) ?? 0
        foodLogStore.add(
            name: name.trimmingCharacters(in: .whitespaces), kcal: kcal, proteinG: protein, carbsG: carbs, fatG: fat, mealType: mealType
        )
        dismiss()
    }
}

#Preview {
    FoodEntrySheet(foodLogStore: FoodLogStore())
}
