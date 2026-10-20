import SwiftUI

/// "Einkaufslisten"-Karte: mehrere editierbare Listen mit Positionen (Name/Menge). Ein Häkchen markiert
/// eine Position als eingekauft (wandert in den Kühlschrank), ein Kreuz entfernt sie ohne Kühlschrank-Eintrag.
struct ShoppingListsCard: View {
    @ObservedObject var store: BudgetStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Einkaufslisten")
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer()
                Button { store.addList() } label: {
                    Image(systemName: "plus")
                        .font(VelaFont.bodyL)
                        .foregroundStyle(VelaColor.textTertiary)
                        .padding(6)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Liste hinzufügen")
                .buttonStyle(VelaPlainPressStyle())
            }

            if store.lists.isEmpty {
                Text("Noch keine Einkaufsliste angelegt.")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textTertiary)
            } else {
                VStack(spacing: 16) {
                    ForEach(store.lists) { list in
                        ShoppingListRow(store: store, list: list)
                    }
                }
            }
        }
        .playfulCard()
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
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.textPrimary)

                Button { store.deleteList(list) } label: {
                    Image(systemName: "trash")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textTertiary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Liste löschen")
                .buttonStyle(VelaPlainPressStyle())
            }

            VStack(spacing: 6) {
                ForEach(list.items) { item in
                    HStack(spacing: 8) {
                        TextField("Artikel", text: Binding(
                            get: { item.name },
                            set: { store.updateItem(item, in: list, name: $0) }
                        ))
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textPrimary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(VelaColor.borderDefault, lineWidth: 0.75))

                        TextField("", value: Binding(
                            get: { item.qty },
                            set: { store.updateItem(item, in: list, qty: $0) }
                        ), format: .number)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.center)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textPrimary)
                        .frame(width: 38)
                        .padding(.vertical, 7)
                        .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(VelaColor.borderDefault, lineWidth: 0.75))

                        Button {
                            withAnimation(.playful) { store.markPurchased(item, in: list) }
                        } label: {
                            Image(systemName: "checkmark")
                                .font(VelaFont.caption)
                                .foregroundStyle(VelaColor.actionPrimary)
                                .frame(width: 26, height: 26)
                                .overlay(Circle().stroke(VelaColor.actionPrimary, lineWidth: 1.5))
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Als gekauft markieren")
                        .buttonStyle(VelaPlainPressStyle())

                        Button {
                            withAnimation(.playful) { store.removeItem(item, from: list) }
                        } label: {
                            Image(systemName: "xmark")
                                .font(VelaFont.caption)
                                .foregroundStyle(VelaColor.textTertiary)
                                .frame(width: 22, height: 22)
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Artikel entfernen")
                        .buttonStyle(VelaPlainPressStyle())
                    }
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }

            Button { store.addItem(to: list) } label: {
                Text("+ Artikel")
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.accentRecovery)
            }
            .buttonStyle(VelaPlainPressStyle())
        }
        .padding(14)
        .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).stroke(VelaColor.dataBaseline, lineWidth: 1))
    }
}

#Preview {
    ShoppingListsCard(store: BudgetStore())
        .padding()
        .background(VelaColor.bgBase)
}
