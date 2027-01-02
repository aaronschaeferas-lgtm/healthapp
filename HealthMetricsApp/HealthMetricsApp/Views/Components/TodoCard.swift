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
                    .font(AppPalette.display(20, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button {
                    isAdding = true
                    fieldFocused = true
                } label: {
                    Image(systemName: "plus")
                        .font(AppPalette.body(17, weight: .medium))
                        .foregroundStyle(AppPalette.textMuted)
                        .padding(6)
                }
                .buttonStyle(PlayfulPressStyle())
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
                                .strokeBorder(item.isDone ? AppPalette.fillSuccess : AppPalette.textMuted, lineWidth: 1.5)
                                .background(Circle().fill(item.isDone ? AppPalette.fillSuccess : .clear))
                                .frame(width: 20, height: 20)
                            if item.isDone {
                                Image(systemName: "checkmark")
                                    .font(AppPalette.display(10, weight: .bold))
                                    .foregroundStyle(AppPalette.surface)
                                    .transition(.playfulPop)
                            }
                        }
                    }
                    .buttonStyle(PlayfulPressStyle())

                    Text(item.text)
                        .font(AppPalette.body(15))
                        .foregroundStyle(item.isDone ? AppPalette.textMuted : AppPalette.textPrimary)
                        .strikethrough(item.isDone)

                    Spacer()

                    Button {
                        store.delete(item)
                    } label: {
                        Image(systemName: "xmark")
                            .font(AppPalette.display(10, weight: .bold))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(width: 22, height: 22)
                            .background(AppPalette.fillControl, in: Circle())
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
                .padding(.vertical, 11)
                .overlay(alignment: .bottom) {
                    DashedDivider()
                }
            }

            if isAdding {
                HStack(spacing: 12) {
                    Circle()
                        .strokeBorder(AppPalette.textMuted, lineWidth: 1.5)
                        .frame(width: 20, height: 20)

                    TextField("Neues To-Do", text: $newText)
                        .font(AppPalette.body(15))
                        .foregroundStyle(AppPalette.textPrimary)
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
        .background(AppPalette.bgApp)
}
