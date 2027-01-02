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

            Text("Wer denselben Code einträgt, sieht dieselben Einkaufslisten, den Kühlschrank und das Budget. Der Code ist kein Passwort – frei wählbar, aber am besten nicht erratbar (z.B. \"Schaefer-Muenchen-42\").")
                .font(AppPalette.body(12.5))
                .foregroundStyle(AppPalette.textSecondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)

            TextField("Haushalts-Code", text: $draft)
                .font(AppPalette.body(14))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.horizontal, 12)
                .padding(.vertical, 11)
                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

            statusRow

            Button {
                syncStore.householdCode = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                Task { await syncStore.sync(with: budgetStore) }
            } label: {
                HStack(spacing: 8) {
                    if syncStore.isSyncing {
                        ProgressView().tint(AppPalette.bgApp)
                    }
                    Text(syncStore.isSyncing ? "Synchronisiert…" : "Speichern & jetzt synchronisieren")
                        .font(AppPalette.body(14, weight: .semibold))
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .disabled(syncStore.isSyncing || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(AppPalette.bgApp.ignoresSafeArea())
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .onAppear { draft = syncStore.householdCode }
    }

    @ViewBuilder
    private var statusRow: some View {
        if let lastSyncError = syncStore.lastSyncError {
            Text(lastSyncError)
                .font(AppPalette.body(12.5))
                .foregroundStyle(AppPalette.danger)
        } else if let lastSyncDate = syncStore.lastSyncDate {
            Text("Zuletzt synchronisiert: \(Self.dateFormatter.string(from: lastSyncDate))")
                .font(AppPalette.body(12.5))
                .foregroundStyle(AppPalette.textMuted)
        } else if syncStore.isEnabled {
            Text("Noch nicht synchronisiert.")
                .font(AppPalette.body(12.5))
                .foregroundStyle(AppPalette.textMuted)
        }
    }
}

#Preview {
    HouseholdSyncSheet(syncStore: HouseholdSyncStore(), budgetStore: BudgetStore())
}
