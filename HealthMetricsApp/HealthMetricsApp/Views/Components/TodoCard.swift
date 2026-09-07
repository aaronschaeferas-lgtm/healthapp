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
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button {
                    isAdding = true
                    fieldFocused = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(AppPalette.textMuted)
                        .padding(6)
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 4)

            ForEach(store.items) { item in
                HStack(spacing: 12) {
                    Button {
                        withAnimation(.easeOut(duration: 0.2)) {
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
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(AppPalette.surface)
                            }
                        }
                    }
                    .buttonStyle(.plain)

                    Text(item.text)
                        .font(.system(size: 15))
                        .foregroundStyle(item.isDone ? AppPalette.textMuted : AppPalette.textPrimary)
                        .strikethrough(item.isDone)

                    Spacer()

                    Button {
                        store.delete(item)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(width: 22, height: 22)
                            .background(AppPalette.fillControl, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 11)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(AppPalette.border).frame(height: 0.5)
                }
            }

            if isAdding {
                HStack(spacing: 12) {
                    Circle()
                        .strokeBorder(AppPalette.textMuted, lineWidth: 1.5)
                        .frame(width: 20, height: 20)

                    TextField("Neues To-Do", text: $newText)
                        .font(.system(size: 15))
                        .foregroundStyle(AppPalette.textPrimary)
                        .focused($fieldFocused)
                        .submitLabel(.done)
                        .onSubmit(commitNewItem)
                }
                .padding(.vertical, 11)
            }
        }
        .padding(24)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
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
