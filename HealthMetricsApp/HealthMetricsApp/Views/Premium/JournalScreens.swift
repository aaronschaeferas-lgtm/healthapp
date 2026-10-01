import SwiftUI

/// Farben der Stimmung 1–5: rot, gold, dann Champagner mit steigender Deckkraft.
enum MoodStyle {
    static let words = ["Schwer", "Mäßig", "Okay", "Gut", "Super"]

    static func color(_ mood: Int?) -> Color {
        switch mood ?? 0 {
        case 1: return AppPalette.accentRed
        case 2: return AppPalette.gold
        case 3: return AppPalette.age.opacity(0.45)
        case 4: return AppPalette.age.opacity(0.72)
        case 5: return AppPalette.age
        default: return Color.white.opacity(0.04)
        }
    }

    static func word(_ mood: Int?) -> String {
        guard let mood, (1...5).contains(mood) else { return "–" }
        return words[mood - 1]
    }
}

/// Hilfen für Journal-Tags: Trainings des Tages und Check-in-Tags vom Morgen danach.
struct JournalTagSource {
    let workoutRows: [WorkoutDisplayEntry]
    let checkIns: [CheckInEntry]

    func tags(for date: Date, state: PlannerDayState) -> [String] {
        let calendar = Calendar.current
        var tags = workoutRows.filter { calendar.isDate($0.date, inSameDayAs: date) }.map(\.type.label)
        if let next = calendar.date(byAdding: .day, value: 1, to: date),
           let checkIn = checkIns.first(where: { $0.day == CheckInDay.key(next) }) {
            tags += checkIn.yesterday
        }
        let grateful = state.grateful.trimmed
        if !grateful.isEmpty {
            let short = grateful.split(separator: " ").prefix(2).joined(separator: " ")
            tags.append("Dankbar: " + short.trimmingCharacters(in: CharacterSet(charactersIn: ".,!")))
        }
        var seen = Set<String>()
        return tags.filter { seen.insert($0).inserted }
    }
}

// MARK: - Journal

struct JournalScreen: View {
    @ObservedObject var planner: PlannerStore
    @ObservedObject var dataStore: HealthKitDataStore
    let tagSource: JournalTagSource
    let onOpenEntry: (String) -> Void
    let onClose: () -> Void

    @State private var month = Calendar.current.startOfDay(for: Date())
    @State private var searching = false
    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private static let monthTitle: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "LLLL yyyy"
        return formatter
    }()

    var body: some View {
        PremiumFocusScaffold(glow: .review, onClose: onClose) {
            VStack(spacing: 12) {
                header
                if searching {
                    searchField
                }
            }
        } sections: {
            let color = AppPalette.age
            if query.trimmed.isEmpty {
                FocusSection("Kalender", color: color) {
                    MonthCalendarCard(planner: planner, month: $month, onOpenEntry: onOpenEntry).fadeUp(0)
                }
                FocusSection("Stimmung", color: color) { moodTrendCard.fadeUp(1) }
            }
            FocusSection("Einträge", color: color) { entriesSection.fadeUp(2) }
        }
    }

    private var header: some View {
        ZStack {
            VStack(spacing: 3) {
                PremiumLabel(text: Self.monthTitle.string(from: month), size: 10)
                Text("Journal")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
            }
            HStack {
                IconCircleButton(systemImage: "chevron.left", accessibilityLabel: "Zurück", action: onClose)
                Spacer()
                IconCircleButton(systemImage: searching ? "xmark" : "magnifyingglass", accessibilityLabel: "Suche") {
                    withAnimation(.premium(0.35)) {
                        searching.toggle()
                        if !searching { query = "" }
                    }
                    searchFocused = searching
                }
            }
        }
        .frame(minHeight: 48)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(AppPalette.textMuted)
            TextField("Einträge und Tags durchsuchen", text: $query)
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textPrimary)
                .focused($searchFocused)
                .submitLabel(.search)
        }
        .padding(.horizontal, 16)
        .frame(height: 50)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    // MARK: Stimmung & Erholung

    private struct WeekPoint {
        let start: Date
        let mood: Double?
        let recovery: Double?
    }

    private var weekPoints: [WeekPoint] {
        let calendar = DateHelpers.mondayFirstCalendar
        guard let currentWeek = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        return (0..<12).reversed().compactMap { offset -> WeekPoint? in
            guard let start = calendar.date(byAdding: .weekOfYear, value: -offset, to: currentWeek),
                  let end = calendar.date(byAdding: .day, value: 7, to: start) else { return nil }
            let moods = planner.journalDays.filter { $0.date >= start && $0.date < end }.compactMap { $0.state.mood }.map(Double.init)
            let recoveries = dataStore.recoveryHistory.filter { $0.date >= start && $0.date < end }.map(\.recoveryScore)
            return WeekPoint(
                start: start,
                mood: moods.isEmpty ? nil : Statistics.mean(moods),
                recovery: recoveries.isEmpty ? nil : Statistics.mean(recoveries)
            )
        }
    }

    private var moodInsight: String {
        let calendar = Calendar.current
        let entries = planner.journalDays.filter { $0.state.mood != nil }
        guard entries.count >= 6 else {
            return "Nach ein paar Wochen Tagesrückblick siehst du hier, was deine Stimmung hebt – z.B. Training oder genug Schlaf."
        }
        let trainingDays = Set(tagSource.workoutRows.map { calendar.startOfDay(for: $0.date) })
        let withTraining = entries.filter { trainingDays.contains(calendar.startOfDay(for: $0.date)) }.compactMap { $0.state.mood }.map(Double.init)
        let without = entries.filter { !trainingDays.contains(calendar.startOfDay(for: $0.date)) }.compactMap { $0.state.mood }.map(Double.init)
        var parts: [String] = []
        if withTraining.count >= 3, without.count >= 3 {
            let diff = Statistics.mean(withTraining) - Statistics.mean(without)
            if abs(diff) >= 0.2 {
                parts.append("An Trainingstagen bewertest du deinen Tag im Schnitt **\(PremiumFormat.fix(abs(diff))) Punkte \(diff > 0 ? "besser" : "schlechter")**.")
            }
        }
        let shortNights = entries.filter { entry in
            dataStore.sleepHistory.contains { calendar.isDate($0.date, inSameDayAs: entry.date) && $0.timeAsleep > 0 && $0.timeAsleep < 7 * 3600 }
        }.compactMap { $0.state.mood }.map(Double.init)
        let allMoods = entries.compactMap { $0.state.mood }.map(Double.init)
        if shortNights.count >= 3, Statistics.mean(shortNights) < Statistics.mean(allMoods) - 0.2 {
            parts.append("Nach Nächten unter 7 Std. sinkt die Stimmung spürbar.")
        }
        return parts.isEmpty ? "Deine Stimmung ist recht unabhängig von Training und Schlafdauer – schön ausgeglichen." : parts.joined(separator: " ")
    }

    private var moodTrendCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Was deine Stimmung hebt")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            MoodRecoveryChart(points: weekPoints.map { (start: $0.start, mood: $0.mood, recovery: $0.recovery) })
                .frame(height: 120)
            ChartLegend(items: [("Stimmung", AppPalette.age), ("Erholung", AppPalette.fillSuccess)])
            InsightBox(text: moodInsight, color: AppPalette.age)
        }
        .playfulCard()
    }

    // MARK: Einträge

    private var filteredEntries: [(key: String, date: Date, state: PlannerDayState)] {
        let needle = query.trimmed.lowercased()
        guard !needle.isEmpty else { return planner.journalDays }
        return planner.journalDays.filter { entry in
            let text = [entry.state.good, entry.state.grateful, entry.state.tomorrow].joined(separator: " ").lowercased()
            let tags = tagSource.tags(for: entry.date, state: entry.state).joined(separator: " ").lowercased()
            return text.contains(needle) || tags.contains(needle)
        }
    }

    private var entriesSection: some View {
        let entries = filteredEntries
        return VStack(alignment: .leading, spacing: 10) {
            SectionCaption(title: "Einträge", trailing: entries.isEmpty ? nil : "\(entries.count)")
            if entries.isEmpty {
                Text(query.trimmed.isEmpty ? "Noch keine Einträge – schließe abends im Planer deinen Tag ab." : "Keine Treffer für „\(query.trimmed)“.")
                    .font(AppPalette.font(14))
                    .foregroundStyle(AppPalette.textSecondary)
                    .padding(.horizontal, 4)
            } else {
                GroupList {
                    ForEach(Array(entries.prefix(60).enumerated()), id: \.element.key) { index, entry in
                        if index > 0 { GroupDivider(inset: 50) }
                        entryRow(entry)
                    }
                }
            }
        }
    }

    static func dayTitle(_ date: Date) -> String {
        let base = "\(PremiumFormat.weekdayShort(date)) \(Calendar.current.component(.day, from: date))."
        return Calendar.current.isDateInToday(date) ? "Heute, \(base)" : (Calendar.current.isDateInYesterday(date) ? "Gestern, \(base)" : base)
    }

    private func entryRow(_ entry: (key: String, date: Date, state: PlannerDayState)) -> some View {
        let tags = tagSource.tags(for: entry.date, state: entry.state)
        let summary = entry.state.good.trimmed.isEmpty ? (entry.state.grateful.trimmed.isEmpty ? MoodStyle.word(entry.state.mood) : entry.state.grateful) : entry.state.good
        return Button { onOpenEntry(entry.key) } label: {
            HStack(alignment: .top, spacing: 14) {
                Circle()
                    .fill(MoodStyle.color(entry.state.mood))
                    .frame(width: 14, height: 14)
                    .padding(.top, 4)
                VStack(alignment: .leading, spacing: 6) {
                    Text(Self.dayTitle(entry.date))
                        .font(AppPalette.font(15.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(summary)
                        .font(AppPalette.font(14))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if !tags.isEmpty {
                        FlowLayout(spacing: 6, lineSpacing: 6) {
                            ForEach(tags.prefix(4), id: \.self) { tag in
                                Text(tag)
                                    .font(AppPalette.font(12, .bold))
                                    .foregroundStyle(AppPalette.textSecondary)
                                    .padding(.horizontal, 10)
                                    .frame(height: 26)
                                    .background(Color.white.opacity(0.06), in: Capsule())
                            }
                        }
                    }
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.top, 4)
            }
            .padding(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Monatskalender: Tage eingefärbt nach Stimmung, heute mit Ring, Serie oben rechts; Pfeile bzw.
/// seitliches Wischen wechseln den Monat, Antippen öffnet den Eintrag.
private struct MonthCalendarCard: View {
    @ObservedObject var planner: PlannerStore
    @Binding var month: Date
    let onOpenEntry: (String) -> Void

    private static let monthName: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "LLLL"
        return formatter
    }()

    private var days: [Date?] {
        let calendar = DateHelpers.mondayFirstCalendar
        guard let interval = calendar.dateInterval(of: .month, for: month) else { return [] }
        let firstWeekday = (calendar.component(.weekday, from: interval.start) + 5) % 7
        let count = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        var result: [Date?] = Array(repeating: nil, count: firstWeekday)
        for offset in 0..<count {
            result.append(calendar.date(byAdding: .day, value: offset, to: interval.start))
        }
        return result
    }

    var body: some View {
        let streak = planner.journalStreak()
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Button { shift(-1) } label: { Image(systemName: "chevron.left").frame(width: 32, height: 44) }
                    .buttonStyle(.plain)
                    .foregroundStyle(AppPalette.textSecondary)
                Text(Self.monthName.string(from: month))
                    .font(AppPalette.font(19, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Button { shift(1) } label: { Image(systemName: "chevron.right").frame(width: 32, height: 44) }
                    .buttonStyle(.plain)
                    .foregroundStyle(AppPalette.textSecondary)
                Spacer()
                if streak > 0 {
                    HStack(spacing: 5) {
                        Image(systemName: "flame").font(.system(size: 13, weight: .semibold))
                        Text("\(streak) \(streak == 1 ? "Tag" : "Tage") in Folge").font(AppPalette.font(13.5, .bold))
                    }
                    .foregroundStyle(AppPalette.age)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"], id: \.self) { label in
                    Text(label)
                        .font(AppPalette.font(11.5, .bold))
                        .foregroundStyle(AppPalette.textMuted)
                }
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    if let day {
                        dayCell(day)
                    } else {
                        Color.clear.frame(height: 40)
                    }
                }
            }
            HStack(spacing: 6) {
                Text("Stimmung").font(AppPalette.font(12)).foregroundStyle(AppPalette.textMuted)
                Spacer()
                Text("schwer").font(AppPalette.font(12)).foregroundStyle(AppPalette.textMuted)
                ForEach(1...5, id: \.self) { mood in
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(MoodStyle.color(mood)).frame(width: 12, height: 12)
                }
                Text("super").font(AppPalette.font(12)).foregroundStyle(AppPalette.textMuted)
            }
        }
        .playfulCard()
        .gesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
                    shift(value.translation.width < 0 ? 1 : -1)
                }
        )
    }

    private func shift(_ months: Int) {
        guard let next = Calendar.current.date(byAdding: .month, value: months, to: month) else { return }
        withAnimation(.premium(0.35)) { month = next }
    }

    private func dayCell(_ day: Date) -> some View {
        let state = planner.state(for: day)
        let hasEntry = state.hasJournalContent
        let mood = state.mood
        let isToday = Calendar.current.isDateInToday(day)
        let isFuture = day > Date()
        return Button {
            if hasEntry { onOpenEntry(CheckInDay.key(day)) }
        } label: {
            Text("\(Calendar.current.component(.day, from: day))")
                .font(AppPalette.font(13.5, .bold))
                .foregroundStyle(hasEntry && (mood ?? 3) >= 3 ? AppPalette.bgApp : (isFuture ? AppPalette.textMuted : AppPalette.textPrimary))
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(hasEntry ? MoodStyle.color(mood ?? 3) : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(AppPalette.textPrimary, lineWidth: isToday ? 2 : 0)
                )
        }
        .buttonStyle(.plain)
        .disabled(!hasEntry)
    }
}

/// Zwei Linien über 12 Wochen: Stimmung (1–5, champagner) und Erholung (0–100, grün), beide auf
/// dieselbe Höhe normiert. Antippen/Wischen zeigt die Werte der Woche.
private struct MoodRecoveryChart: View {
    let points: [(start: Date, mood: Double?, recovery: Double?)]
    @State private var scrub: Double?

    private var selected: Int? {
        guard let scrub, points.count > 1 else { return nil }
        return min(points.count - 1, max(0, Int((scrub * Double(points.count - 1)).rounded())))
    }

    var body: some View {
        Canvas { context, size in
            guard points.count > 1 else { return }
            func line(_ values: [Double?], color: Color, fill: Bool) {
                var path = Path()
                var started = false
                var firstX: CGFloat = 0
                var lastX: CGFloat = 0
                for (index, value) in values.enumerated() {
                    guard let value else { continue }
                    let point = CGPoint(x: size.width * CGFloat(index) / CGFloat(values.count - 1), y: size.height * CGFloat(1 - value) * 0.9 + 6)
                    if started { path.addLine(to: point) } else { path.move(to: point); started = true; firstX = point.x }
                    lastX = point.x
                }
                guard started else { return }
                if fill {
                    var area = path
                    area.addLine(to: CGPoint(x: lastX, y: size.height))
                    area.addLine(to: CGPoint(x: firstX, y: size.height))
                    area.closeSubpath()
                    context.fill(area, with: .linearGradient(Gradient(colors: [color.opacity(0.22), color.opacity(0)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                }
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            }
            line(points.map { $0.recovery.map { $0 / 100 } }, color: AppPalette.fillSuccess, fill: false)
            line(points.map { $0.mood.map { ($0 - 1) / 4 } }, color: AppPalette.age, fill: true)
            if let selected {
                let x = size.width * CGFloat(selected) / CGFloat(points.count - 1)
                var guide = Path()
                guide.move(to: CGPoint(x: x, y: 0))
                guide.addLine(to: CGPoint(x: x, y: size.height))
                context.stroke(guide, with: .color(Color.white.opacity(0.3)), lineWidth: 1)
            }
        }
        .chartScrub($scrub)
        .overlay {
            if let selected {
                let point = points[selected]
                TooltipLayer(
                    anchor: Double(selected) / Double(points.count - 1),
                    title: "Woche ab \(PremiumFormat.dayMonth(point.start))",
                    lines: [
                        TooltipLine(text: "Stimmung \(point.mood.map { PremiumFormat.fix($0) } ?? "–")", color: AppPalette.age),
                        TooltipLine(text: "Erholung \(point.recovery.map { "\(Int($0.rounded())) %" } ?? "–")", color: AppPalette.fillSuccess),
                    ],
                    yOffset: -26
                )
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }
}

// MARK: - Einzelner Eintrag

struct JournalEntryScreen: View {
    @ObservedObject var planner: PlannerStore
    @ObservedObject var dataStore: HealthKitDataStore
    let dayKey: String
    let tagSource: JournalTagSource
    let onClose: () -> Void

    @State private var editing = false

    private var date: Date { CheckInDay.date(dayKey) ?? Date() }
    private var state: PlannerDayState { planner.state(for: date) }
    /// Nur bis zum Abschließen des Tages änderbar – danach ist der Eintrag final.
    private var editable: Bool { !state.closed && Date().timeIntervalSince(date) < 8 * 86400 }

    var body: some View {
        PremiumFocusScaffold(glow: .review, onClose: onClose) {
            DetailHeader(title: JournalScreen.dayTitle(date), dateText: "Journal", onBack: onClose)
        } sections: {
            let color = AppPalette.age
            FocusSection("Stimmung", color: color) { moodCard.fadeUp(0) }
            FocusSection("Eintrag", color: color) {
                VStack(alignment: .leading, spacing: 16) {
                    if editing && editable {
                        editCard.fadeUp(1)
                    } else {
                        answersCard.fadeUp(1)
                    }
                    footer
                }
            }
            FocusSection("Bilanz", color: color) { balanceCard.fadeUp(2) }
        }
    }

    /// Bearbeiten-Button bzw. Hinweis "final" unter dem Eintrag.
    @ViewBuilder
    private var footer: some View {
        if editable {
            Button {
                withAnimation(.premium(0.4)) { editing.toggle() }
            } label: {
                Text(editing ? "Fertig" : "Bearbeiten")
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(AppPalette.textPrimary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .fadeUp(3)
        } else if state.closed {
            HStack(spacing: 8) {
                Image(systemName: "lock.fill").font(.system(size: 12, weight: .semibold))
                Text("Tag abgeschlossen – dieser Eintrag ist final.")
                    .font(AppPalette.font(13))
            }
            .foregroundStyle(AppPalette.textMuted)
            .frame(maxWidth: .infinity)
            .fadeUp(3)
        }
    }

    private var moodCard: some View {
        let tags = tagSource.tags(for: date, state: state)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Circle().fill(MoodStyle.color(state.mood)).frame(width: 22, height: 22)
                    .shadow(color: AppPalette.age.opacity(0.5), radius: 8)
                VStack(alignment: .leading, spacing: 2) {
                    PremiumLabel(text: "Stimmung")
                    Text(MoodStyle.word(state.mood))
                        .font(AppPalette.font(22, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
            }
            if editing && editable {
                HStack(spacing: 6) {
                    ForEach(1...5, id: \.self) { mood in
                        Button {
                            planner.update(date) { $0.mood = mood }
                        } label: {
                            Text(MoodStyle.words[mood - 1])
                                .font(AppPalette.font(12, .bold))
                                .foregroundStyle(state.mood == mood ? AppPalette.textPrimary : AppPalette.textSecondary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background(state.mood == mood ? AppPalette.age.opacity(0.18) : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if !tags.isEmpty {
                FlowLayout(spacing: 6, lineSpacing: 6) {
                    ForEach(tags, id: \.self) { tag in
                        Text(tag)
                            .font(AppPalette.font(12, .bold))
                            .foregroundStyle(AppPalette.textSecondary)
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .background(Color.white.opacity(0.06), in: Capsule())
                    }
                }
            }
        }
        .playfulCard()
    }

    private var answersCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            answer("Was lief heute gut?", state.good)
            answer("Wofür bist du dankbar?", state.grateful)
            answer("Was nimmst du dir für morgen vor?", state.tomorrow)
            if !state.note.trimmed.isEmpty {
                answer("Notiz", state.note)
            }
        }
        .playfulCard()
    }

    private func answer(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(AppPalette.font(13, .bold))
                .foregroundStyle(AppPalette.textSecondary)
            Text(text.trimmed.isEmpty ? "–" : text)
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var editCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Was lief heute gut?").font(AppPalette.font(15, .bold)).foregroundStyle(AppPalette.textPrimary)
            DebouncedTextField(placeholder: "Ein, zwei Sätze …", initial: state.good) { text in planner.update(date) { $0.good = text } }
            Text("Wofür bist du dankbar?").font(AppPalette.font(15, .bold)).foregroundStyle(AppPalette.textPrimary)
            DebouncedTextField(placeholder: "Ein, zwei Sätze …", initial: state.grateful) { text in planner.update(date) { $0.grateful = text } }
            Text("Was nimmst du dir für morgen vor?").font(AppPalette.font(15, .bold)).foregroundStyle(AppPalette.textPrimary)
            DebouncedTextField(placeholder: "Ein, zwei Sätze …", initial: state.tomorrow) { text in planner.update(date) { $0.tomorrow = text } }
        }
        .playfulCard()
    }

    private var balanceCard: some View {
        let calendar = Calendar.current
        let recovery = dataStore.recoveryHistory.last { calendar.isDate($0.date, inSameDayAs: date) }?.recoveryScore
        let strain = dataStore.strainHistory.last { calendar.isDate($0.date, inSameDayAs: date) }
        let tasks = state.top3
        return VStack(alignment: .leading, spacing: 14) {
            Text("Tagesbilanz")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            HStack(spacing: 8) {
                MetricTile(label: "Erholung", value: recovery.map { "\(Int($0.rounded())) %" } ?? "–", valueColor: AppPalette.fillSuccess)
                MetricTile(label: "Belastung", value: strain.map { PremiumFormat.fix($0.strainScore) } ?? "–", valueColor: AppPalette.accentCoral)
                MetricTile(label: "Schritte", value: strain?.steps.map { PremiumFormat.num($0) } ?? "–", valueColor: AppPalette.accentBlue)
                MetricTile(label: "Top 3", value: tasks.isEmpty ? "–" : "\(tasks.filter(\.done).count)/\(tasks.count)", valueColor: AppPalette.age)
            }
        }
        .playfulCard()
    }
}
