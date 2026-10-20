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
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(VelaFont.bodyM).foregroundStyle(VelaColor.textTertiary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Schließen")
            }
            .padding(20)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 8) {
                        TextField("Übung suchen oder neu eintragen", text: $customName)
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).stroke(VelaColor.borderDefault, lineWidth: 0.75))

                        Button {
                            let trimmed = customName.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            onPick(trimmed)
                            dismiss()
                        } label: {
                            Text("Hinzufügen")
                                .font(VelaFont.label)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(VelaColor.dataBaseline, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                        }
                        .buttonStyle(VelaPlainPressStyle())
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
                                    .font(VelaFont.caption)
                                    .tracking(0.3)
                                    .foregroundStyle(VelaColor.textTertiary)

                                VStack(spacing: 6) {
                                    ForEach(available, id: \.self) { name in
                                        Button {
                                            onPick(name)
                                            dismiss()
                                        } label: {
                                            HStack {
                                                Text(name).font(VelaFont.labelRegular).foregroundStyle(VelaColor.textPrimary)
                                                Spacer()
                                                Image(systemName: "plus").font(VelaFont.caption).foregroundStyle(VelaColor.accentRecovery)
                                            }
                                            .padding(.horizontal, 14)
                                            .padding(.vertical, 12)
                                            .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                                            .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).stroke(VelaColor.dataBaseline, lineWidth: 1))
                                        }
                                        .buttonStyle(VelaPlainPressStyle())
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
        .background(VelaColor.bgBase)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(24)
    }
}
