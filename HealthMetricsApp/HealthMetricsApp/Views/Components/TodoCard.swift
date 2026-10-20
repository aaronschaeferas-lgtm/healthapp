import SwiftUI

/// "Top 3 heute": eine freie, kurze Tages-Prioritätenliste – an-/abhakbar, mit "+" zum Hinzufügen
/// neuer Punkte. Persistiert pro Kalendertag (siehe `TodoStore`), unabhängig vom Fitness-Tracking.
struct TodoCard: View {
    @ObservedObject var store: TodoStore
    @State private var isAdding = false
    @State private var newText = ""
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Top 3 heute")
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer()
                Button {
                    isAdding = true
                    fieldFocused = true
                } label: {
                    Image(systemName: "plus")
                        .font(VelaFont.bodyL)
                        .foregroundStyle(VelaColor.textTertiary)
                        .padding(6)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Aufgabe hinzufügen")
                .buttonStyle(VelaPlainPressStyle())
            }
            .padding(.bottom, 4)

            ForEach(store.items) { item in
                HStack(spacing: 12) {
                    Button {
                        withAnimation(.playfulQuick) {
                            store.toggle(item)
                        }
                    } label: {
                        ZStack {
                            Circle()
                                .strokeBorder(item.isDone ? VelaColor.actionPrimary : VelaColor.textTertiary, lineWidth: 1.5)
                                .background(Circle().fill(item.isDone ? VelaColor.actionPrimary : .clear))
                                .frame(width: 20, height: 20)
                            if item.isDone {
                                Image(systemName: "checkmark")
                                    .font(VelaFont.micro)
                                    .foregroundStyle(VelaColor.bgSurface)
                                    .transition(.playfulPop)
                            }
                        }
                    }
                    .accessibilityLabel(item.isDone ? "Als offen markieren" : "Als erledigt markieren")
                    .buttonStyle(VelaPlainPressStyle())

                    Text(item.text)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(item.isDone ? VelaColor.textTertiary : VelaColor.textPrimary)
                        .strikethrough(item.isDone)

                    Spacer()

                    Button {
                        store.delete(item)
                    } label: {
                        Image(systemName: "xmark")
                            .font(VelaFont.micro)
                            .foregroundStyle(VelaColor.textTertiary)
                            .frame(width: 22, height: 22)
                            .background(VelaColor.borderDefault, in: Circle())
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Aufgabe löschen")
                    .buttonStyle(VelaPlainPressStyle())
                }
                .padding(.vertical, 11)
                .overlay(alignment: .bottom) {
                    DashedDivider()
                }
            }

            if isAdding {
                HStack(spacing: 12) {
                    Circle()
                        .strokeBorder(VelaColor.textTertiary, lineWidth: 1.5)
                        .frame(width: 20, height: 20)

                    TextField("Neues To-Do", text: $newText)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                        .focused($fieldFocused)
                        .submitLabel(.done)
                        .onSubmit(commitNewItem)
                }
                .padding(.vertical, 11)
            }
        }
        .playfulCard()
        .onChange(of: fieldFocused) { _, isFocused in
            if !isFocused && isAdding { commitNewItem() }
        }
    }

    private func commitNewItem() {
        store.add(newText)
        newText = ""
        isAdding = false
    }
}

#Preview {
    TodoCard(store: TodoStore())
        .padding()
        .background(VelaColor.bgBase)
}
