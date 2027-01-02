import SwiftUI

/// "+ Übung"-Auswahl: bekannte Übungen aus den Krafttraining-Vorlagen, gruppiert und durchsuchbar, plus freie Eingabe.
struct ExercisePickerSheet: View {
    @ObservedObject var store: TrainingAvatarStore
    let alreadyAdded: Set<String>
    let onPick: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var customName = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Übung hinzufügen")
                    .font(AppPalette.display(18, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(AppPalette.display(16, weight: .semibold)).foregroundStyle(AppPalette.textMuted)
                }
            }
            .padding(20)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 8) {
                        TextField("Übung suchen oder neu eintragen", text: $customName)
                            .font(AppPalette.body(14))
                            .foregroundStyle(AppPalette.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).stroke(AppPalette.border, lineWidth: AppPalette.borderWidthThin))

                        Button {
                            let trimmed = customName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            onPick(trimmed)
                            dismiss()
                        } label: {
                            Text("Hinzufügen")
                                .font(AppPalette.body(13, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(AppPalette.ink, in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                        }
                        .buttonStyle(PlayfulPressStyle())
                        .disabled(customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    ForEach(store.templates.filter(\.type.isStrength)) { template in
                        let query = customName.trimmingCharacters(in: .whitespacesAndNewlines)
                        let available = template.exerciseNames.filter {
                            !alreadyAdded.contains($0) && (query.isEmpty || $0.localizedCaseInsensitiveContains(query))
                        }
                        if !available.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                Text(template.name.uppercased())
                                    .font(AppPalette.body(11, weight: .semibold))
                                    .tracking(0.3)
                                    .foregroundStyle(AppPalette.textMuted)

                                VStack(spacing: 6) {
                                    ForEach(available, id: \.self) { name in
                                        Button {
                                            onPick(name)
                                            dismiss()
                                        } label: {
                                            HStack {
                                                Text(name).font(AppPalette.body(14)).foregroundStyle(AppPalette.textPrimary)
                                                Spacer()
                                                Image(systemName: "plus").font(AppPalette.body(12, weight: .semibold)).foregroundStyle(AppPalette.accentBlue)
                                            }
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 12)
                                            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                                            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
                                        }
                                        .buttonStyle(PlayfulPressStyle())
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
        .background(AppPalette.bgApp)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
    }
}
