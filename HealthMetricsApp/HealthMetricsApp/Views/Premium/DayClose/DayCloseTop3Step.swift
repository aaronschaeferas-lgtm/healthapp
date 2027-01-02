import SwiftUI

/// Teil 22 · Kopf eines Schritts von "Tag abschließen" (wie die Textfragen des Tagesrückblicks): Label in der
/// Akzentfarbe, Titel 32 pt, Untertitel.
struct DayCloseHeader: View {
    let label: String
    let color: Color
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PremiumLabel(text: label, color: color, size: 11)
            Text(title)
                .font(AppPalette.headline(26, .bold))
                .pulseHeadline(26)
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
            Text(subtitle)
                .font(AppPalette.font(15))
                .lineSpacing(2)
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Teil 22 · "Tag abschließen" Schritt 2 – Top 3: Erledigte grün und durchgestrichen ("erledigt"), offene mit
/// "Auf morgen" (oben im Stapel von "Tag planen"), "Datum" und "Streichen". Unten ein goldener Hinweis mit
/// Tages- und Wochenbilanz. Änderungen gelten sofort, "Rückgängig" holt die Aufgabe zurück.
struct DayCloseTop3Step: View {
    @ObservedObject var planner: PlannerStore
    let day: Date
    let label: String
    let onContinue: () -> Void

    enum Outcome: Equatable {
        case moved(date: Date, position: Int)
        case dropped
    }

    struct Row: Identifiable {
        let task: PlannerTask
        /// Platz am Tag (für "Rückgängig").
        let index: Int
        var outcome: Outcome?
        var id: UUID { task.id }
    }

    /// Stand beim Öffnen des Schritts (gleich im ersten Bild, ohne leeren Zwischenzustand).
    @State private var rows: [Row]
    @State private var dating: PlannerTask?

    init(planner: PlannerStore, day: Date, label: String, onContinue: @escaping () -> Void) {
        self.planner = planner
        self.day = day
        self.label = label
        self.onContinue = onContinue
        _rows = State(initialValue: planner.state(for: day).top3.enumerated().map { Row(task: $0.element, index: $0.offset) })
    }

    static let gold = AppPalette.gold

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    DayCloseHeader(
                        label: label, color: Self.gold, title: "Deine Top 3",
                        subtitle: rows.isEmpty ? "Heute standen keine Top 3 an." : "Was offen ist, kommt weiter – oder fällt weg."
                    )
                    if rows.isEmpty {
                        emptyCard.padding(.top, 26)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(rows) { row in
                                rowCard(row)
                            }
                        }
                        .padding(.top, 26)
                        if let hint {
                            hintCard(hint).padding(.top, 16)
                        }
                    }
                }
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)

            IntroPrimaryButton(title: "Weiter", action: onContinue)
                .padding(.top, 10)
        }
        .sheet(item: $dating) { task in
            DayCloseDateSheet(title: task.title, from: day) { date in
                guard let row = rows.first(where: { $0.id == task.id }) else { return }
                move(row, to: date)
            }
        }
    }

    // MARK: Zeilen

    private func rowCard(_ row: Row) -> some View {
        let crossed = row.task.done || row.outcome == .dropped
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                marker(row)
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.task.title)
                        .font(AppPalette.font(16.5, .bold))
                        .strikethrough(crossed, color: AppPalette.textMuted)
                        .foregroundStyle(crossed ? AppPalette.textSecondary : AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let status = status(row) {
                        Text(status.text)
                            .font(AppPalette.font(12.5, .bold))
                            .foregroundStyle(status.color)
                            .transition(.opacity)
                    }
                }
                Spacer(minLength: 8)
                if row.outcome != nil {
                    Button {
                        withAnimation(.premium(0.3)) { undo(row) }
                    } label: {
                        Text("Rückgängig")
                            .font(AppPalette.font(12.5, .bold))
                            .foregroundStyle(AppPalette.textSecondary)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.vertical, -10)
                }
            }
            if !row.task.done, row.outcome == nil {
                HStack(spacing: 8) {
                    actionButton("Auf morgen", icon: "arrow.turn.down.right", color: AppPalette.accentBlue) {
                        withAnimation(.premium(0.3)) { moveToTomorrow(row) }
                    }
                    actionButton("Datum", icon: "calendar", color: AppPalette.textPrimary) {
                        dating = row.task
                    }
                    actionButton("Streichen", icon: "xmark", color: AppPalette.textSecondary) {
                        withAnimation(.premium(0.3)) { drop(row) }
                    }
                }
                .padding(.leading, 40)
                .transition(.opacity)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(row.task.done ? 0.035 : 0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
                .strokeBorder(row.task.done ? AppPalette.fillSuccess.opacity(0.25) : Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func marker(_ row: Row) -> some View {
        if row.task.done {
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(AppPalette.bgApp)
                .frame(width: 28, height: 28)
                .background(AppPalette.fillSuccess, in: Circle())
        } else {
            Text("\(row.index + 1)")
                .font(AppPalette.font(13, .bold))
                .foregroundStyle(row.outcome == nil ? Self.gold : AppPalette.textMuted)
                .frame(width: 28, height: 28)
                .overlay(Circle().strokeBorder((row.outcome == nil ? Self.gold : AppPalette.textMuted).opacity(0.6), lineWidth: 1.5))
        }
    }

    private func status(_ row: Row) -> (text: String, color: Color)? {
        if row.task.done {
            if let doneAt = row.task.doneAt {
                return (text: "erledigt · \(PremiumFormat.time(doneAt))", color: AppPalette.fillSuccess)
            }
            return (text: "erledigt", color: AppPalette.fillSuccess)
        }
        switch row.outcome {
        case .moved(let date, let position):
            return (text: "→ \(Self.dayText(date, from: day)) · Top \(position)", color: AppPalette.accentBlue)
        case .dropped:
            return (text: "gestrichen", color: AppPalette.textMuted)
        case nil:
            return nil
        }
    }

    /// "Morgen", "Übermorgen", "Fr, 17. Okt".
    static func dayText(_ date: Date, from day: Date) -> String {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: day), to: calendar.startOfDay(for: date)).day ?? 0
        if days == 1 { return "Morgen" }
        if days == 2 { return "Übermorgen" }
        return "\(PremiumFormat.weekdayShort(date)), \(PremiumFormat.dayMonth(date))"
    }

    private func actionButton(_ title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 11, weight: .bold))
                Text(title).font(AppPalette.font(12.5, .bold)).lineLimit(1)
            }
            .foregroundStyle(color)
            .padding(.horizontal, 11)
            .frame(height: 34)
            .background(Color.white.opacity(0.07), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle())
    }

    private var emptyCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "sun.max")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Self.gold)
                .frame(width: 40, height: 40)
                .background(Self.gold.opacity(0.14), in: Circle())
            Text("Morgen früh wählst du sie in „Tag planen“ – dein Vorhaben steht dann schon oben.")
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
    }

    private func hintCard(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sparkle")
                .font(.system(size: 13, weight: .bold))
                .padding(.top, 2)
            Text(text)
                .font(AppPalette.font(14, .semibold))
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Self.gold)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Self.gold.opacity(0.1), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Self.gold.opacity(0.28), lineWidth: 1))
    }

    // MARK: Bilanz

    /// "2 von 3 geschafft – die beiden wichtigsten. Diese Woche schon 9 von 12."
    private var hint: String? {
        let total = rows.count
        guard total > 0 else { return nil }
        let done = rows.filter { $0.task.done }.count
        var text: String
        if done == total {
            text = total == 1 ? "Geschafft – stark." : "Alle \(total) geschafft – stark."
        } else if done == 0 {
            text = "Heute ist keine fertig geworden – morgen ist ein neuer Anlauf."
        } else {
            text = "\(done) von \(total) geschafft"
            let leading = rows.prefix(while: { $0.task.done }).count
            if leading == done, done == 2 {
                text += " – die beiden wichtigsten."
            } else if leading == done, done == 1 {
                text += " – die wichtigste."
            } else if leading >= 1 {
                text += ", die wichtigste inklusive."
            } else {
                text += "."
            }
        }
        let week = weekCounts
        if week.total > total {
            text += " Diese Woche schon \(week.done) von \(week.total)."
        }
        return text
    }

    /// Montag bis heute (heute mit dem Stand beim Öffnen des Schritts).
    private var weekCounts: (done: Int, total: Int) {
        let calendar = Calendar.current
        var done = rows.filter { $0.task.done }.count
        var total = rows.count
        let start = calendar.startOfDay(for: day)
        var cursor = WeekPlan.weekStart(of: day)
        while cursor < start {
            let tasks = planner.state(for: cursor).top3
            done += tasks.filter(\.done).count
            total += tasks.count
            guard let next = calendar.date(byAdding: .day, value: 1, to: cursor) else { break }
            cursor = next
        }
        return (done: done, total: total)
    }

    // MARK: Aktionen

    private func setOutcome(_ id: UUID, _ outcome: Outcome?) {
        guard let index = rows.firstIndex(where: { $0.id == id }) else { return }
        rows[index].outcome = outcome
    }

    private func moveToTomorrow(_ row: Row) {
        let calendar = Calendar.current
        guard let target = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: day)) else { return }
        move(row, to: target)
    }

    private func move(_ row: Row, to target: Date) {
        let position = planner.postponeTask(row.task, from: day, to: target)
        setOutcome(row.id, .moved(date: target, position: position))
        Feedback.play(.tick)
    }

    private func drop(_ row: Row) {
        planner.removeTask(row.task.id, on: day)
        setOutcome(row.id, .dropped)
        Feedback.play(.tick)
    }

    private func undo(_ row: Row) {
        if case .moved(let date, _) = row.outcome {
            planner.update(date) { state in
                if let index = state.top3.firstIndex(where: { $0.title == row.task.title && $0.fromYesterday && !$0.done }) {
                    state.top3.remove(at: index)
                }
            }
        }
        planner.update(day) { state in
            guard !state.top3.contains(where: { $0.id == row.task.id }) else { return }
            state.top3.insert(row.task, at: min(row.index, state.top3.count))
        }
        setOutcome(row.id, nil)
    }
}

/// "Datum": Tag wählen, auf den die Aufgabe wandert (ab morgen, bis 8 Wochen).
struct DayCloseDateSheet: View {
    let title: String
    let from: Date
    let onPick: (Date) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var date: Date

    init(title: String, from: Date, onPick: @escaping (Date) -> Void) {
        self.title = title
        self.from = from
        self.onPick = onPick
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: from)
        _date = State(initialValue: calendar.date(byAdding: .day, value: 2, to: start) ?? start)
    }

    private var range: ClosedRange<Date> {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: from)
        let first = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        let last = calendar.date(byAdding: .day, value: 56, to: start) ?? first
        return first...last
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Verschieben auf …")
                .font(AppPalette.font(13, .bold))
                .foregroundStyle(AppPalette.textSecondary)
            Text(title)
                .font(AppPalette.font(20, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(2)
            DatePicker("", selection: $date, in: range, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .tint(AppPalette.accentBlue)
                .environment(\.locale, Locale(identifier: "de_DE"))
            IntroPrimaryButton(title: "Auf \(DayCloseTop3Step.dayText(date, from: from)) legen") {
                onPick(Calendar.current.startOfDay(for: date))
                dismiss()
            }
        }
        .padding(20)
        .presentationDetents([.large])
        .presentationBackground(Color(hex: "14141E"))
        .preferredColorScheme(.dark)
    }
}
