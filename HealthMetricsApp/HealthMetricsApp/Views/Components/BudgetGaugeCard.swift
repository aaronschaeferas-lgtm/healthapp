import SwiftUI

/// "Einkaufsbudget"-Karte: `BudgetGaugeView` (Verbrauchsanzeige für die laufende Woche) plus editierbares
/// Monatsbudget – wird für die Anzeige/Gauge über `BudgetStore.weeklyBudget` auf die Woche umgerechnet,
/// da monatliche Eingabe für den Nutzer natürlicher ist, die Ausgabenübersicht aber wöchentlich bleiben soll.
struct BudgetGaugeCard: View {
    @ObservedObject var store: BudgetStore
    @ObservedObject var syncStore: HouseholdSyncStore
    @State private var budgetText: String = ""
    @FocusState private var budgetFieldFocused: Bool
    @State private var showingResetConfirmation = false
    @State private var showingHouseholdSync = false

    private static let currencyFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    private func eur(_ value: Double) -> String {
        (Self.currencyFormatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)) + " €"
    }

    private var remainingColor: Color {
        store.remaining >= 0 ? VelaColor.actionPrimary : VelaColor.accentStrain
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Diese Woche")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textTertiary)
                    Text("Einkaufsbudget")
                        .font(VelaFont.titleM)
                        .foregroundStyle(VelaColor.textPrimary)
                }
                Spacer()
                Button {
                    showingHouseholdSync = true
                } label: {
                    Image(systemName: syncStore.isEnabled ? "person.2.fill" : "person.2")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textTertiary)
                        .padding(6)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Haushalt teilen")
                .buttonStyle(VelaPlainPressStyle())
                Button {
                    showingResetConfirmation = true
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textTertiary)
                        .padding(6)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Budget zurücksetzen")
                .buttonStyle(VelaPlainPressStyle())
            }

            if syncStore.isEnabled {
                syncStatusText
                    .font(VelaFont.caption)
                    .padding(.top, 2)
            }

            BudgetGaugeView(fraction: store.spentFraction)
                .frame(height: 130)
                .frame(maxWidth: 260)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

            HStack(alignment: .lastTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(eur(store.spent))
                        .font(VelaFont.titleM)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text("AUSGEGEBEN")
                        .font(VelaFont.caption)
                        .tracking(0.3)
                        .foregroundStyle(VelaColor.textTertiary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    Text(store.remaining >= 0 ? "\(eur(store.remaining)) übrig" : "\(eur(-store.remaining)) über Budget")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(remainingColor)
                    HStack(spacing: 6) {
                        Text("Budget/Monat")
                            .font(VelaFont.caption)
                            .foregroundStyle(VelaColor.textTertiary)
                        TextField("", text: $budgetText)
                            .keyboardType(.decimalPad)
                            .focused($budgetFieldFocused)
                            .multilineTextAlignment(.center)
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textPrimary)
                            .padding(.vertical, 5)
                            .frame(width: 70)
                            .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(VelaColor.borderDefault, lineWidth: 1))
                        // .decimalPad hat keine Zeilenschalt-/Fertig-Taste – die "Fertig"-Taste dafür sitzt
                        // zentral EINMAL in DashboardView (siehe dort): mehrere eigene `.toolbar(.keyboard)`
                        // auf verschiedenen Karten verschmelzen in SwiftUI zu mehrfach angezeigten, dabei
                        // nicht mehr zuverlässig funktionierenden Buttons, sobald mehr als eine Karte
                        // gleichzeitig im Bildschirm eingehängt ist.
                    }
                }
            }
            .padding(.top, 4)
        }
        .playfulCard()
        .onAppear { budgetText = plain(store.monthlyBudget) }
        .onChange(of: budgetFieldFocused) { _, isFocused in
            if !isFocused { commitBudget() }
        }
        .confirmationDialog(
            "Ausgaben zurücksetzen?",
            isPresented: $showingResetConfirmation,
            titleVisibility: .visible
        ) {
            Button("Zurücksetzen", role: .destructive) {
                store.resetSpending()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Alle bisher erfassten Ausgaben dieser Woche werden gelöscht. Das Monatsbudget bleibt unverändert.")
        }
        .sheet(isPresented: $showingHouseholdSync) {
            HouseholdSyncSheet(syncStore: syncStore, budgetStore: store)
        }
    }

    private static let syncDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEE, HH:mm"
        return formatter
    }()

    @ViewBuilder
    private var syncStatusText: some View {
        if syncStore.isSyncing {
            Text("Synchronisiert…")
                .foregroundStyle(VelaColor.textTertiary)
        } else if let error = syncStore.lastSyncError {
            Text("Sync fehlgeschlagen: \(error)")
                .foregroundStyle(VelaColor.accentStrain)
        } else if let date = syncStore.lastSyncDate {
            Text("Haushalt · zuletzt synchronisiert \(Self.syncDateFormatter.string(from: date))")
                .foregroundStyle(VelaColor.textTertiary)
        } else {
            Text("Haushalt · noch nicht synchronisiert")
                .foregroundStyle(VelaColor.textTertiary)
        }
    }

    private func commitBudget() {
        let normalized = budgetText.replacingOccurrences(of: ",", with: ".")
        if let value = Double(normalized) {
            store.setMonthlyBudget(value)
        }
        budgetText = plain(store.monthlyBudget)
    }

    private func plain(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.2f", value)
    }
}

#Preview {
    BudgetGaugeCard(store: BudgetStore(), syncStore: HouseholdSyncStore())
        .padding()
        .background(VelaColor.bgBase)
}
