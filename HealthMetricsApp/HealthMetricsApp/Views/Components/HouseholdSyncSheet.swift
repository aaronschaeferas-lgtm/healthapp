import SwiftUI

/// Einstellungs-Sheet für den gemeinsamen "Haushalts-Code" (siehe `CloudSyncService`). Wer denselben
/// Code einträgt, sieht dieselben Budget-&-Einkauf-Daten – der Sync selbst läuft über den
/// Aktualisieren-Button im Dashboard, hier lässt sich nur der Code setzen und der letzte Sync-Status
/// einsehen (plus ein manueller Sync-Button zum sofortigen Testen nach dem Eintragen).
struct HouseholdSyncSheet: View {
    @ObservedObject var syncStore: HouseholdSyncStore
    @ObservedObject var budgetStore: BudgetStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: String = ""

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEE, HH:mm"
        return formatter
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Haushalt teilen")
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textTertiary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Schließen")
                .buttonStyle(VelaPlainPressStyle())
            }

            Text("Wer denselben Code einträgt, sieht dieselben Einkaufslisten, den Kühlschrank und das Budget. Der Code ist kein Passwort – frei wählbar, aber am besten nicht erratbar (z.B. \"Schaefer-Muenchen-42\").")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            TextField("Haushalts-Code", text: $draft)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            statusRow

            Button {
                syncStore.householdCode = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                Task { await syncStore.sync(with: budgetStore) }
            } label: {
                HStack(spacing: 8) {
                    if syncStore.isSyncing {
                        ProgressView().tint(VelaColor.bgBase)
                    }
                    Text(syncStore.isSyncing ? "Synchronisiert…" : "Speichern & jetzt synchronisieren")
                        .font(VelaFont.label)
                }
                .foregroundStyle(VelaColor.bgBase)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(VelaColor.actionPrimary, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(VelaPlainPressStyle())
            .disabled(syncStore.isSyncing || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(VelaColor.bgBase.ignoresSafeArea())
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .onAppear { draft = syncStore.householdCode }
    }

    @ViewBuilder
    private var statusRow: some View {
        if let lastSyncError = syncStore.lastSyncError {
            Text(lastSyncError)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.accentStrain)
        } else if let lastSyncDate = syncStore.lastSyncDate {
            Text("Zuletzt synchronisiert: \(Self.dateFormatter.string(from: lastSyncDate))")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textTertiary)
        } else if syncStore.isEnabled {
            Text("Noch nicht synchronisiert.")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textTertiary)
        }
    }
}

#Preview {
    HouseholdSyncSheet(syncStore: HouseholdSyncStore(), budgetStore: BudgetStore())
}
