import SwiftUI

// Teil 15 · Zwei optionale Karten für die Startseite: AyriAge kompakt und Dein Tag.

// MARK: - AyriAge kompakt

/// AyriAge auf der Startseite: Wert wie im AyriAge-Bereich, Abstand zum Kalenderalter, die zwei stärksten
/// Faktoren. Ohne Geburtsdatum bzw. mit weniger als 4 Wochen Daten der Leerzustand des Bereichs.
struct HomeAgeCard: View {
    @ObservedObject var dataStore: HealthKitDataStore
    let strengthDates: [Date]
    let onOpen: () -> Void

    @AppStorage("hm.birthDate") private var storedBirthDate: Double = 0
    @State private var memo = HomeAgeMemo()

    private var birthDate: Date? {
        storedBirthDate > 0 ? Date(timeIntervalSince1970: storedBirthDate) : dataStore.userProfile.dateOfBirth
    }

    var body: some View {
        let values = self.values
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                PremiumLabel(text: "AyriAge", color: AppPalette.textSecondary, size: 11)
                Spacer()
                Button(action: onOpen) {
                    HStack(spacing: 4) {
                        Text("Details")
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                    }
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, -10)

            if let result = values.result {
                filled(result)
            } else {
                empty(available: values.available)
            }
        }
        .playfulCard(padding: 22)
        .overlay(
            RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
                .strokeBorder(AppPalette.line, lineWidth: 1)
        )
    }

    private func filled(_ result: BodyAgeCalculator.Result) -> some View {
        let delta = result.bodyAge - result.calendarAge
        let younger = delta <= 0
        let strongest = result.factors
            .filter { abs($0.effect) >= 0.05 }
            .sorted { abs($0.effect) > abs($1.effect) }
            .prefix(2)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 16) {
                Text(PremiumFormat.fix(result.bodyAge))
                    .font(AppPalette.font(64, .ultraLight))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(PremiumFormat.signed(delta, decimals: 1)) Jahre")
                        .font(AppPalette.font(17, .bold))
                        .foregroundStyle(younger ? AppPalette.fillSuccess : AppPalette.accentCoral)
                    Text(younger ? "jünger als dein Kalenderalter" : "älter als dein Kalenderalter")
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            if !strongest.isEmpty {
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(Array(strongest)) { factor in
                        HStack(spacing: 6) {
                            Image(systemName: Self.icon(factor.key))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(factor.effect <= 0 ? AppPalette.accentCoral : AppPalette.textMuted)
                            Text("\(factor.label) \(PremiumFormat.signed(factor.effect, decimals: 1)) J.")
                                .font(AppPalette.font(13, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                        }
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .background(Color.white.opacity(0.06), in: Capsule())
                    }
                }
            }
            Text("Aktualisiert jeden Montag · zuletzt \(PremiumFormat.dayMonth(result.cutoff))")
                .font(AppPalette.font(12))
                .foregroundStyle(AppPalette.textMuted)
        }
    }

    private func empty(available: Int) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "hourglass")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: 48, height: 48)
                .background(AppPalette.textPrimary.opacity(0.1), in: Circle())
            VStack(alignment: .leading, spacing: 8) {
                if birthDate == nil {
                    Text("Für dein AyriAge fehlt noch dein Geburtsdatum")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Dein AyriAge berechnen wir, sobald 4 Wochen Daten vorliegen")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    SolidBar(fraction: Double(available) / Double(BodyAgeCalculator.minimumDays), color: AppPalette.textPrimary, height: 5)
                    Text("\(available) von \(BodyAgeCalculator.minimumDays) Tagen")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
        }
    }

    /// AyriAge-Wert als Text ("21.8") für die Mini-Vorschau im Bearbeiten-Modus, `nil` ohne Ergebnis.
    @MainActor
    static func bodyAgeText(dataStore: HealthKitDataStore, strengthDates: [Date]) -> String? {
        let stored = UserDefaults.standard.double(forKey: "hm.birthDate")
        guard let birthDate = stored > 0 ? Date(timeIntervalSince1970: stored) : dataStore.userProfile.dateOfBirth else { return nil }
        let cutoff = BodyAgeCalculator.cutoff()
        let available = BodyAgeCalculator.availableDays(sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory, before: cutoff)
        guard available >= BodyAgeCalculator.minimumDays else { return nil }
        let result = BodyAgeCalculator.result(
            birthDate: birthDate, sex: dataStore.userProfile.biologicalSex, cutoff: cutoff,
            sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory,
            strainHistory: dataStore.strainHistory, strengthDates: strengthDates
        )
        return PremiumFormat.fix(result.bodyAge)
    }

    static func icon(_ key: BodyAgeCalculator.FactorKey) -> String {
        switch key {
        case .duration, .regularity, .restorative: return "moon"
        case .vo2, .zone2: return "figure.run"
        case .steps: return "figure.walk"
        case .strength: return "dumbbell"
        case .rhr, .hrv: return "heart"
        }
    }

    /// Wie im AyriAge-Bereich: Wert zum letzten Montag, nur mit Geburtsdatum und genug Tagen. Teuer, daher
    /// nur bei geänderten Daten neu berechnet.
    private var values: HomeAgeMemo.Values {
        let cutoff = BodyAgeCalculator.cutoff()
        let key = HomeAgeMemo.Key(
            birthDate: birthDate, sex: dataStore.userProfile.biologicalSex, cutoff: cutoff,
            revision: dataStore.historyRevision, strengthDates: strengthDates
        )
        if let cached = memo.values, memo.key == key { return cached }
        let available = BodyAgeCalculator.availableDays(sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory, before: cutoff)
        var result: BodyAgeCalculator.Result?
        if let birthDate, available >= BodyAgeCalculator.minimumDays {
            result = BodyAgeCalculator.result(
                birthDate: birthDate, sex: dataStore.userProfile.biologicalSex, cutoff: cutoff,
                sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory,
                strainHistory: dataStore.strainHistory, strengthDates: strengthDates
            )
        }
        let values = HomeAgeMemo.Values(available: available, result: result)
        memo.key = key
        memo.values = values
        return values
    }
}

/// Referenztyp im `@State`: Schreiben beim Zeichnen löst kein erneutes Zeichnen aus.
private final class HomeAgeMemo {
    struct Key: Equatable {
        let birthDate: Date?
        let sex: UserProfile.BiologicalSex
        let cutoff: Date
        let revision: Int
        let strengthDates: [Date]
    }

    struct Values {
        let available: Int
        let result: BodyAgeCalculator.Result?
    }

    var key: Key?
    var values: Values?
}

// MARK: - Dein Tag

/// Der Planer im Kleinen (Teil 13-Phasen): Als Nächstes, Top 3 zum Abhaken und je nach Phase Los-Check,
/// nächster Termin, Abendroutine oder Bett-/Weckzeit. Höchstens drei Zeilen.
struct HomeDayCard: View {
    @ObservedObject var planner: PlannerStore
    @ObservedObject var calendar: CalendarService
    @ObservedObject var weather: WeatherService
    let phase: PlannerPhaseInfo
    let sleepPlan: SleepPlan
    let now: Date
    let trainingNames: [String]
    let onOpen: () -> Void

    private struct Row: Identifiable {
        enum Kind { case status, task }
        let id: String
        let kind: Kind
        let icon: String
        let title: String
        let detail: String
        var task: PlannerTask?
    }

    private var state: PlannerDayState { planner.state(for: phase.logicalDay) }
    private var context: PlannerDayContext {
        PlannerDayContext(date: now, events: calendar.today, weather: weather.today, routines: planner.routines)
    }
    private var color: Color { AppPalette.lilac }

    var body: some View {
        let context = self.context
        let tasks = state.top3
        let rows = self.rows(context)
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                PremiumLabel(text: "Dein Tag · \(phase.phase.label)-Phase", color: color, size: 11)
                Spacer()
                Button(action: onOpen) {
                    HStack(spacing: 4) {
                        Text("Planer")
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                    }
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(color)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, -10)

            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(title(context))
                    .font(AppPalette.font(21, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !tasks.isEmpty {
                    Text("Top 3 · \(tasks.filter(\.done).count)/\(tasks.count)")
                        .font(AppPalette.font(14, .bold))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.age)
                        .fixedSize()
                }
            }

            if !rows.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                        if index > 0 {
                            Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1).padding(.leading, 58)
                        }
                        rowView(row)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
                .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            }
        }
        .playfulCard(padding: 22)
        .animation(.playful, value: rows.map(\.id))
        // Termine ohne Nachfrage nachladen (nur bei bereits erteiltem Kalenderzugriff).
        .task { await calendar.refreshIfAuthorized(trainingNames: trainingNames) }
    }

    // MARK: Inhalt je Phase

    private func nextEvent(_ context: PlannerDayContext) -> PlannerEvent? {
        context.timedEvents.filter { $0.end > now }.min { $0.start < $1.start }
    }

    private func title(_ context: PlannerDayContext) -> String {
        switch phase.phase {
        case .morning where state.departedAt == nil && !context.allEntries.isEmpty:
            return "Als Nächstes: Los um \(PremiumFormat.time(context.departure))"
        case .evening:
            let progress = eveningProgress
            if progress.total > 0, progress.done < progress.total { return "Als Nächstes: Abendroutine" }
            return "Bett um \(PremiumFormat.time(sleepPlan.bedtime))"
        case .night:
            return "Gute Nacht"
        default:
            if let next = nextEvent(context) { return "Als Nächstes: \(PlannerDayContext.shortTitle(next.title))" }
            if let task = state.top3.first(where: { !$0.done }) { return "Als Nächstes: \(task.title)" }
            return "Nichts mehr geplant"
        }
    }

    private var eveningProgress: (done: Int, total: Int) {
        let steps = planner.routines.evening
        return (steps.filter { state.checks["e:" + $0.id.uuidString] == true }.count, steps.count)
    }

    private func rows(_ context: PlannerDayContext) -> [Row] {
        var rows: [Row] = []
        switch phase.phase {
        case .morning:
            let entries = context.allEntries
            if !entries.isEmpty {
                let done = entries.filter { state.checks[$0.id.uuidString] == true }.count
                if let departed = state.departedAt {
                    rows.append(Row(id: "los", kind: .status, icon: "checkmark.circle", title: "Los-Check erledigt",
                                    detail: "\(PremiumFormat.time(departed)) · \(done) von \(entries.count) dabei"))
                } else {
                    rows.append(Row(id: "los", kind: .status, icon: "bag", title: "Los-Check · \(done) von \(entries.count)",
                                    detail: "Los um \(PremiumFormat.time(context.departure)) · \(PlannerCountdown.text(to: context.departure, now: now))"))
                }
            }
        case .day:
            if let next = nextEvent(context) {
                rows.append(eventRow(next, context: context))
            }
        case .evening:
            let progress = eveningProgress
            if progress.total > 0 {
                rows.append(Row(id: "abend", kind: .status, icon: "moon", title: "Abendroutine · \(progress.done) von \(progress.total)",
                                detail: progress.done == progress.total ? "alles erledigt" : "Bett um \(PremiumFormat.time(sleepPlan.bedtime))"))
            }
        case .night:
            rows.append(Row(id: "nacht", kind: .status, icon: "moon.stars",
                            title: "Bett um \(PremiumFormat.time(sleepPlan.bedtime)) · Wecker \(PremiumFormat.time(sleepPlan.wake))",
                            detail: "Schlaf gut"))
        }
        for task in state.top3 where !task.done && rows.count < 3 {
            let open = state.top3.filter { !$0.done }
            rows.append(Row(id: task.id.uuidString, kind: .task, icon: "pencil", title: task.title,
                            detail: open.count == 1 ? "letzte offene Top-3-Aufgabe" : "Top 3", task: task))
        }
        return rows
    }

    private func eventRow(_ event: PlannerEvent, context: PlannerDayContext) -> Row {
        var detail = event.start <= now ? "läuft gerade" : PlannerCountdown.text(to: event.start, now: now)
        // Training: was laut Los-Check dazugehört (z.B. "Sporttasche dabei").
        if event.kind == .training, let item = planner.routines.rules.first(where: { $0.condition == .training }) {
            detail += " · \(item.label) dabei"
        }
        return Row(id: "event-" + event.id, kind: .status, icon: "calendar",
                   title: "\(event.title) · \(PremiumFormat.time(event.start))", detail: detail)
    }

    // MARK: Zeilen

    private func rowView(_ row: Row) -> some View {
        HStack(spacing: 14) {
            if let task = row.task {
                Button { toggle(task) } label: {
                    ZStack {
                        Circle().strokeBorder(Color.white.opacity(task.done ? 0 : 0.22), lineWidth: 1.5)
                        if task.done {
                            Circle().fill(color)
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(AppPalette.bgApp)
                        }
                    }
                    .frame(width: 28, height: 28)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(task.done ? "\(task.title) – erledigt" : "\(task.title) abhaken")
            } else {
                Image(systemName: row.icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 44, height: 44)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if row.kind == .task {
                        Image(systemName: row.icon)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    Text(row.title)
                        .font(AppPalette.font(15.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                }
                Text(row.detail)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 6)
        .padding(.trailing, 14)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .onTapGesture { if row.kind == .status { onOpen() } }
    }

    private func toggle(_ task: PlannerTask) {
        planner.update(phase.logicalDay) { state in
            guard let index = state.top3.firstIndex(where: { $0.id == task.id }) else { return }
            state.top3[index].done.toggle()
            state.top3[index].doneAt = state.top3[index].done ? Date() : nil
        }
        Feedback.play(.tick)
    }
}

/// "in 3 Std. 50 Min." (Planer und "Dein Tag").
enum PlannerCountdown {
    static func text(to date: Date, now: Date) -> String {
        let remaining = date.timeIntervalSince(now)
        if remaining > 60 { return "in \(PremiumFormat.longDuration(remaining))" }
        if remaining > -60 { return "jetzt" }
        return "vor \(PremiumFormat.longDuration(-remaining))"
    }
}
