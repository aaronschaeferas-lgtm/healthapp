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
        store.remaining >= 0 ? AppPalette.fillSuccess : Color(hex: "#B33F3F")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Diese Woche")
                        .font(.system(size: 13))
                        .foregroundStyle(AppPalette.textMuted)
                    Text("Einkaufsbudget")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
                Spacer()
                Button {
                    showingHouseholdSync = true
                } label: {
                    Image(systemName: syncStore.isEnabled ? "person.2.fill" : "person.2")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppPalette.textMuted)
                        .padding(6)
                }
                .buttonStyle(.plain)
                Button {
                    showingResetConfirmation = true
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppPalette.textMuted)
                        .padding(6)
                }
                .buttonStyle(.plain)
            }

            if syncStore.isEnabled {
                syncStatusText
                    .font(.system(size: 11))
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
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("AUSGEGEBEN")
                        .font(.system(size: 11))
                        .tracking(0.3)
                        .foregroundStyle(AppPalette.textMuted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    Text(store.remaining >= 0 ? "\(eur(store.remaining)) übrig" : "\(eur(-store.remaining)) über Budget")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(remainingColor)
                    HStack(spacing: 6) {
                        Text("Budget/Monat")
                            .font(.system(size: 11))
                            .foregroundStyle(AppPalette.textMuted)
                        TextField("", text: $budgetText)
                            .keyboardType(.decimalPad)
                            .focused($budgetFieldFocused)
                            .multilineTextAlignment(.center)
                            .font(.system(size: 12.5))
                            .foregroundStyle(AppPalette.textPrimary)
                            .padding(.vertical, 5)
                            .frame(width: 70)
                            .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(AppPalette.borderAccent, lineWidth: 1))
                            // .decimalPad hat keine Zeilenschalt-/Fertig-Taste – ohne diese Toolbar
                            // lässt sich das Tastaturfeld nicht verlassen und die Eingabe nie bestätigen.
                            .toolbar {
                                ToolbarItemGroup(placement: .keyboard) {
                                    Spacer()
                                    Button("Fertig") { budgetFieldFocused = false }
                                }
                            }
                    }
                }
            }
            .padding(.top, 4)
        }
        .padding(24)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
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
                .foregroundStyle(AppPalette.textMuted)
        } else if let error = syncStore.lastSyncError {
            Text("Sync fehlgeschlagen: \(error)")
                .foregroundStyle(Color(hex: "#B33F3F"))
        } else if let date = syncStore.lastSyncDate {
            Text("Haushalt · zuletzt synchronisiert \(Self.syncDateFormatter.string(from: date))")
                .foregroundStyle(AppPalette.textMuted)
        } else {
            Text("Haushalt · noch nicht synchronisiert")
                .foregroundStyle(AppPalette.textMuted)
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
        .background(AppPalette.bgApp)
}
