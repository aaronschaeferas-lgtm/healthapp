import SwiftUI

/// "Einkaufslisten"-Karte: mehrere editierbare Listen mit Positionen (Name/Menge). Ein Häkchen markiert
/// eine Position als eingekauft (wandert in den Kühlschrank), ein Kreuz entfernt sie ohne Kühlschrank-Eintrag.
struct ShoppingListsCard: View {
    @ObservedObject var store: BudgetStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Einkaufslisten")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button { store.addList() } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(AppPalette.textMuted)
                        .padding(6)
                }
                .buttonStyle(.plain)
            }

            if store.lists.isEmpty {
                Text("Noch keine Einkaufsliste angelegt.")
                    .font(.system(size: 13))
                    .foregroundStyle(AppPalette.textMuted)
            } else {
                VStack(spacing: 16) {
                    ForEach(store.lists) { list in
                        ShoppingListRow(store: store, list: list)
                    }
                }
            }
        }
        .padding(24)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
    }
}

private struct ShoppingListRow: View {
    @ObservedObject var store: BudgetStore
    let list: ShoppingList

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                TextField("Listenname", text: Binding(
                    get: { list.name },
                    set: { store.renameList(list, to: $0) }
                ))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AppPalette.textPrimary)

                Button { store.deleteList(list) } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 13))
                        .foregroundStyle(AppPalette.textMuted)
                }
                .buttonStyle(.plain)
            }

            VStack(spacing: 6) {
                ForEach(list.items) { item in
                    HStack(spacing: 8) {
                        TextField("Artikel", text: Binding(
                            get: { item.name },
                            set: { store.updateItem(item, in: list, name: $0) }
                        ))
                        .font(.system(size: 13))
                        .foregroundStyle(AppPalette.textPrimary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                        TextField("", value: Binding(
                            get: { item.qty },
                            set: { store.updateItem(item, in: list, qty: $0) }
                        ), format: .number)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .font(.system(size: 13))
                        .foregroundStyle(AppPalette.textPrimary)
                        .frame(width: 38)
                        .padding(.vertical, 7)
                        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                        Button { store.markPurchased(item, in: list) } label: {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(AppPalette.fillSuccess)
                                .frame(width: 26, height: 26)
                                .overlay(Circle().stroke(AppPalette.fillSuccess, lineWidth: 1.5))
                        }
                        .buttonStyle(.plain)

                        Button { store.removeItem(item, from: list) } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppPalette.textMuted)
                                .frame(width: 22, height: 22)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Button { store.addItem(to: list) } label: {
                Text("+ Artikel")
                    .font(.system(size: 11.5))
                    .foregroundStyle(AppPalette.accentBlue)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
    }
}

#Preview {
    ShoppingListsCard(store: BudgetStore())
        .padding()
        .background(AppPalette.bgApp)
}
