import SwiftUI

/// "Kühlschrank"-Karte: Bestandsliste mit 3-stufigem Status (Voll/Wenig/Leer). Ein leerer Artikel bietet
/// zusätzlich "Auf Liste setzen" (zurück in die erste Einkaufsliste) oder "Löschen".
struct FridgeCard: View {
    @ObservedObject var store: BudgetStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Kühlschrank")
                .font(AppPalette.display(20, weight: .bold))
                .foregroundStyle(AppPalette.textPrimary)

            if store.fridge.isEmpty {
                Text("Noch keine Artikel im Kühlschrank erfasst.")
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textMuted)
            } else {
                VStack(spacing: 8) {
                    ForEach(store.fridge) { item in
                        FridgeRow(store: store, item: item)
                    }
                }
            }
        }
        // Ohne dieses .frame zieht sich die Karte im Leerzustand auf die Breite des Hinweistextes
        // zusammen (die Titel-Zeile allein erzwingt keine volle Breite, anders als z.B. bei
        // ShoppingListsCard, deren Header-HStack per Spacer immer auf volle Breite kommt) und wirkt
        // dadurch schmaler als die übrigen Karten.
        .frame(maxWidth: .infinity, alignment: .leading)
        .playfulCard()
    }
}

private struct FridgeRow: View {
    @ObservedObject var store: BudgetStore
    let item: FridgeItem

    private static let statuses: [FridgeStatus] = [.voll, .wenig, .leer]

    private func color(for status: FridgeStatus) -> Color {
        switch status {
        case .voll: return AppPalette.fillSuccess
        case .wenig: return AppPalette.gold
        case .leer: return AppPalette.accentCoral
        }
    }

    private func label(for status: FridgeStatus) -> String {
        switch status {
        case .voll: return "Voll"
        case .wenig: return "Wenig"
        case .leer: return "Leer"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Circle()
                    .fill(color(for: item.status))
                    .frame(width: 8, height: 8)
                Text(item.name)
                    .font(AppPalette.body(14))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                HStack(spacing: 3) {
                    ForEach(Self.statuses, id: \.self) { status in
                        Button {
                            store.setFridgeStatus(item, to: status)
                        } label: {
                            Text(label(for: status))
                                .font(AppPalette.body(10.5, weight: .semibold))
                                .foregroundStyle(item.status == status ? AppPalette.bgApp : AppPalette.textMuted)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(item.status == status ? color(for: status) : .clear, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(AppPalette.surface, in: Capsule())
            }

            if item.status == .leer {
                HStack(spacing: 8) {
                    Button {
                        store.requeueFridgeItem(item)
                    } label: {
                        Text("Auf Liste setzen")
                            .font(AppPalette.body(12, weight: .semibold))
                            .foregroundStyle(AppPalette.fillSuccess)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(AppPalette.fillSuccess, lineWidth: 1))
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.deleteFridgeItem(item)
                    } label: {
                        Text("Löschen")
                            .font(AppPalette.body(12, weight: .semibold))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(AppPalette.borderAccent, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 10)
                .overlay(alignment: .top) {
                    DashedDivider()
                }
            }
        }
        .padding(12)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
    }
}

#Preview {
    FridgeCard(store: BudgetStore())
        .padding()
        .background(AppPalette.bgApp)
}
