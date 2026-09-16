import SwiftUI

/// Tagesübersicht: fasst Schlaf, aus Apple Health erkannte Aktivitäten und im Trainingsavatar eingetragene
/// Krafttraining-Einheiten chronologisch zusammen (neueste zuerst) – umschaltbar zwischen "Tag" (nur heute)
/// und "Woche" (letzte 7 Tage). Eine manuell eingetragene Krafttraining-Einheit und ein zeitlich
/// naheliegendes, automatisch erkanntes Apple-Health-Workout werden zu einer einzigen Zeile verknüpft,
/// damit dasselbe Training nicht doppelt auftaucht. Aktivitäten und Krafttraining-Einträge lassen sich
/// antippen und klappen inline eine Detailansicht auf; Krafttraining-Einträge haben zusätzlich ein X zum
/// Löschen. Schlaf kommt aus Apple Health und ist hier nicht expandierbar/löschbar.
struct DailyOverviewCard: View {
    let sleepHistory: [SleepMetrics]            // letzte 7 Tage
    let activities: [WorkoutSummary]            // letzte 7 Tage
    let heartRateSamples: [HeartRateSample]     // letzte 7 Tage
    let strengthSessions: [WorkoutSessionEntry] // letzte 7 Tage
    let store: TrainingAvatarStore
    let maxHeartRate: Double
    let onDeleteSession: (WorkoutSessionEntry) -> Void

    @State private var sessionPendingDelete: WorkoutSessionEntry?
    @State private var range: OverviewRange = .day

    enum OverviewRange: String, CaseIterable, Identifiable {
        case day, week
        var id: String { rawValue }
        var label: String { self == .day ? "Tag" : "Woche" }
    }

    enum Kind {
        case sleep(SleepMetrics)
        case activity(WorkoutSummary)
        case strength(WorkoutSessionEntry)
        /// Manuell eingetragene Einheit + zeitlich zusammengehöriges automatisch erkanntes Workout.
        case combined(session: WorkoutSessionEntry, activity: WorkoutSummary)
    }

    struct Row: Identifiable {
        let id: String
        let time: Date
        let kind: Kind
    }

    /// Maximaler Abstand zwischen manuell eingetragener Einheit und automatisch erkanntem Workout,
    /// damit beide noch als "dasselbe Training" gelten (z.B. Apple Watch erkennt den Beginn, die Sätze
    /// werden aber erst nach dem Training in der App eingetragen).
    private static let linkWindow: TimeInterval = 3 * 60 * 60

    /// Ordnet jeder Krafttraining-Einheit das zeitlich naheliegendste (noch nicht verwendete) automatisch
    /// erkannte Workout zu, statt beide als getrennte Zeilen zu zeigen.
    private func matchedRows(activities: [WorkoutSummary], sessions: [WorkoutSessionEntry]) -> [Row] {
        var remainingActivities = activities
        var result: [Row] = []

        for session in sessions {
            let candidates = remainingActivities.indices.filter {
                abs(remainingActivities[$0].startDate.timeIntervalSince(session.date)) <= Self.linkWindow
            }
            if let bestIndex = candidates.min(by: {
                abs(remainingActivities[$0].startDate.timeIntervalSince(session.date))
                    < abs(remainingActivities[$1].startDate.timeIntervalSince(session.date))
            }) {
                let activity = remainingActivities.remove(at: bestIndex)
                result.append(Row(id: "combined-\(session.id)", time: session.date, kind: .combined(session: session, activity: activity)))
            } else {
                result.append(Row(id: "strength-\(session.id)", time: session.date, kind: .strength(session)))
            }
        }

        for activity in remainingActivities {
            result.append(Row(id: "activity-\(activity.id)", time: activity.startDate, kind: .activity(activity)))
        }
        return result
    }

    private var rows: [Row] {
        let calendar = Calendar.current
        let filteredSleep = range == .day ? sleepHistory.filter { calendar.isDateInToday($0.date) } : sleepHistory
        let filteredActivities = range == .day ? activities.filter { calendar.isDateInToday($0.startDate) } : activities
        let filteredSessions = range == .day ? strengthSessions.filter { calendar.isDateInToday($0.date) } : strengthSessions

        var result: [Row] = []
        for metrics in filteredSleep {
            if let wakeTime = metrics.wakeTime {
                result.append(Row(id: "sleep-\(metrics.date)", time: wakeTime, kind: .sleep(metrics)))
            }
        }
        result.append(contentsOf: matchedRows(activities: filteredActivities, sessions: filteredSessions))
        return result.sorted { $0.time > $1.time }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Tagesübersicht")
                    .font(AppPalette.display(20, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(OverviewRange.allCases) { r in
                        Button {
                            range = r
                        } label: {
                            Text(r.label)
                                .font(AppPalette.body(11.5, weight: .medium))
                                .foregroundStyle(r == range ? AppPalette.textPrimary : AppPalette.textMuted)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(r == range ? AppPalette.fillControl : .clear, in: Capsule())
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
                .padding(3)
                .background(AppPalette.surfaceAlt, in: Capsule())
            }
            .padding(.bottom, 18)

            if rows.isEmpty {
                Text(range == .day ? "Noch keine Einträge für heute." : "Noch keine Einträge für diese Woche.")
                    .font(AppPalette.body(13))
                    .foregroundStyle(AppPalette.textMuted)
            } else {
                VStack(spacing: 8) {
                    ForEach(rows) { row in
                        DailyOverviewRowView(
                            row: row,
                            showDate: range == .week,
                            heartRateSamples: heartRateSamples,
                            maxHeartRate: maxHeartRate,
                            store: store,
                            onRequestDelete: { session in sessionPendingDelete = session }
                        )
                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                    }
                }
            }
        }
        .playfulCard()
        .confirmationDialog(
            "Eintrag löschen?",
            isPresented: Binding(get: { sessionPendingDelete != nil }, set: { if !$0 { sessionPendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Löschen", role: .destructive) {
                if let session = sessionPendingDelete {
                    onDeleteSession(session)
                }
                sessionPendingDelete = nil
            }
            Button("Abbrechen", role: .cancel) {
                sessionPendingDelete = nil
            }
        } message: {
            if let session = sessionPendingDelete {
                Text("\(session.displayTitle) wird unwiderruflich gelöscht.")
            }
        }
    }
}

private struct DailyOverviewRowView: View {
    let row: DailyOverviewCard.Row
    let showDate: Bool
    let heartRateSamples: [HeartRateSample]
    let maxHeartRate: Double
    let store: TrainingAvatarStore
    let onRequestDelete: (WorkoutSessionEntry) -> Void

    @State private var isExpanded = false

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE, d.M."
        return formatter
    }()

    private var datePrefix: String {
        showDate ? Self.dayFormatter.string(from: row.time) + " · " : ""
    }

    private var isExpandable: Bool {
        switch row.kind {
        case .sleep: return false
        case .activity, .strength, .combined: return true
        }
    }

    private var deletableSession: WorkoutSessionEntry? {
        switch row.kind {
        case .strength(let session): return session
        case .combined(let session, _): return session
        case .sleep, .activity: return nil
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if isExpanded {
                DashedDivider().padding(.vertical, 10)
                detail
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous).stroke(AppPalette.ink, lineWidth: AppPalette.borderWidthItem))
    }

    // MARK: - Kopfzeile

    private var header: some View {
        HStack(spacing: 12) {
            iconCircle
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(AppPalette.body(14, weight: .medium))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(AppPalette.body(12))
                    .foregroundStyle(AppPalette.textMuted)
            }
            Spacer(minLength: 4)
            if let trailingText {
                Text(trailingText)
                    .font(AppPalette.body(12))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            if isExpandable {
                Image(systemName: "chevron.down")
                    .font(AppPalette.body(12, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .animation(.playful, value: isExpanded)
            }
            if let session = deletableSession {
                Button {
                    onRequestDelete(session)
                } label: {
                    Image(systemName: "xmark")
                        .font(AppPalette.display(10, weight: .bold))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(width: 22, height: 22)
                        .background(AppPalette.fillControl, in: Circle())
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard isExpandable else { return }
            withAnimation(.playful) {
                isExpanded.toggle()
            }
        }
    }

    private var iconCircle: some View {
        let (icon, tint): (String, Color) = {
            switch row.kind {
            case .sleep: return ("moon.fill", AppPalette.blue)
            case .activity: return ("flame.fill", AppPalette.accentCoral)
            case .strength(let session): return (session.category.systemImage, AppPalette.fillSuccess)
            case .combined(let session, _): return (session.category.systemImage, AppPalette.fillSuccess)
            }
        }()
        return ZStack {
            Circle().fill(tint.opacity(0.18)).frame(width: 34, height: 34)
            Image(systemName: icon).font(AppPalette.body(14, weight: .semibold)).foregroundStyle(tint)
        }
    }

    private var title: String {
        switch row.kind {
        case .sleep: return "Schlaf"
        case .activity(let activity): return activity.activityName
        case .strength(let session): return session.displayTitle
        case .combined(let session, _): return session.displayTitle
        }
    }

    private var subtitle: String {
        switch row.kind {
        case .sleep(let metrics):
            guard let bedTime = metrics.bedTime, let wakeTime = metrics.wakeTime else { return datePrefix + "–" }
            return datePrefix + "\(Self.timeFormatter.string(from: bedTime)) – \(Self.timeFormatter.string(from: wakeTime))"
        case .activity(let activity):
            return datePrefix + Self.timeFormatter.string(from: activity.startDate)
        case .strength(let session):
            return datePrefix + "Gespeichert um \(Self.timeFormatter.string(from: session.date))"
        case .combined(_, let activity):
            return datePrefix + Self.timeFormatter.string(from: activity.startDate) + " · mit Apple Health verknüpft"
        }
    }

    private var trailingText: String? {
        switch row.kind {
        case .sleep(let metrics):
            let totalMinutes = Int(metrics.timeAsleep / 60)
            return "\(totalMinutes / 60):\(String(format: "%02d", totalMinutes % 60))"
        case .activity(let activity):
            return "\(Int(activity.endDate.timeIntervalSince(activity.startDate) / 60)) min"
        case .strength:
            return nil
        case .combined(_, let activity):
            return "\(Int(activity.endDate.timeIntervalSince(activity.startDate) / 60)) min"
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        switch row.kind {
        case .sleep:
            EmptyView()
        case .activity(let activity):
            cardioDetail(activity)
        case .strength(let session):
            strengthDetail(session)
        case .combined(let session, let activity):
            VStack(alignment: .leading, spacing: 16) {
                cardioDetail(activity)
                DashedDivider()
                strengthDetail(session)
            }
        }
    }

    @ViewBuilder
    private func cardioDetail(_ workout: WorkoutSummary) -> some View {
        let duration = workout.endDate.timeIntervalSince(workout.startDate)
        let durationMin = Int(duration / 60)
        let samples = heartRateSamples
            .filter { $0.date >= workout.startDate && $0.date <= workout.endDate }
            .sorted { $0.date < $1.date }
        let totalZoneDuration = workout.zoneDurations.reduce(0) { $0 + $1.duration }

        VStack(alignment: .leading, spacing: 14) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                statBlock(value: "\(durationMin) min", label: "DAUER", color: AppPalette.accentBlue)
                statBlock(value: workout.totalEnergyBurned.map { "\(Int($0)) kcal" } ?? "–", label: "KALORIEN", color: AppPalette.accentCoral)
                statBlock(value: workout.totalDistance.map { String(format: "%.1f km", $0 / 1000) } ?? "–", label: "DISTANZ", color: AppPalette.textPrimary)
                statBlock(value: paceText(distance: workout.totalDistance, duration: duration), label: "PACE", color: AppPalette.textPrimary)
            }

            if samples.count >= 2 {
                Text("HERZFREQUENZ NACH ZONE")
                    .font(AppPalette.body(11))
                    .tracking(0.3)
                    .foregroundStyle(AppPalette.textMuted)
                WorkoutHeartRateZoneChart(samples: samples, maxHeartRate: maxHeartRate)
                    .frame(height: 70)
                HStack {
                    Text(Self.timeFormatter.string(from: workout.startDate))
                    Spacer()
                    Text(Self.timeFormatter.string(from: workout.endDate))
                }
                .font(AppPalette.body(11))
                .foregroundStyle(AppPalette.textMuted)
            }

            if totalZoneDuration > 0 {
                VStack(spacing: 8) {
                    ForEach(workout.zoneDurations, id: \.zone) { zoneDuration in
                        zoneBar(zoneDuration, total: totalZoneDuration)
                    }
                }
            }
        }
    }

    private func paceText(distance: Double?, duration: TimeInterval) -> String {
        guard let distance, distance > 0 else { return "–" }
        let paceSecondsPerKm = duration / (distance / 1000)
        let minutes = Int(paceSecondsPerKm) / 60
        let seconds = Int(paceSecondsPerKm) % 60
        return String(format: "%d:%02d /km", minutes, seconds)
    }

    @ViewBuilder
    private func statBlock(value: String, label: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(AppPalette.display(18, weight: .semibold))
                .foregroundStyle(color)
            Text(label)
                .font(AppPalette.body(10.5))
                .tracking(0.3)
                .foregroundStyle(AppPalette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func zoneLabel(_ zone: HeartRateZone) -> String {
        switch zone {
        case .zone1: return "Zone 1 · Aufwärmen"
        case .zone2: return "Zone 2 · Leicht"
        case .zone3: return "Zone 3 · Moderat"
        case .zone4: return "Zone 4 · Hart"
        case .zone5: return "Zone 5 · Maximal"
        }
    }

    private func zoneColor(_ zone: HeartRateZone) -> Color {
        switch zone {
        case .zone1: return AppPalette.accentBlue
        case .zone2: return AppPalette.fillSuccess
        case .zone3: return AppPalette.gold
        case .zone4: return AppPalette.accentCoral
        case .zone5: return AppPalette.danger
        }
    }

    @ViewBuilder
    private func zoneBar(_ zoneDuration: HeartRateZoneDuration, total: TimeInterval) -> some View {
        let fraction = total > 0 ? zoneDuration.duration / total : 0
        let minutes = Int(zoneDuration.duration / 60)
        VStack(spacing: 4) {
            HStack {
                HStack(spacing: 4) {
                    Text(zoneLabel(zoneDuration.zone))
                        .foregroundStyle(AppPalette.textSecondary)
                    Text("\(Int((fraction * 100).rounded())) %")
                        .foregroundStyle(AppPalette.textMuted)
                }
                .font(AppPalette.body(12.5))
                Spacer()
                Text("\(minutes) min")
                    .font(AppPalette.body(12.5, weight: .medium))
                    .foregroundStyle(AppPalette.textPrimary)
            }
            ZStack(alignment: .leading) {
                Capsule().fill(AppPalette.fillControl)
                Capsule().fill(zoneColor(zoneDuration.zone))
                    .scaleEffect(x: Statistics.clamp(fraction, 0, 1), y: 1, anchor: .leading)
            }
            .frame(height: 6)
        }
    }

    @ViewBuilder
    private func strengthDetail(_ session: WorkoutSessionEntry) -> some View {
        let result = SessionComparison.compare(
            exercises: session.exercises,
            reference: { name in store.lastSnapshot(forExercise: name, category: session.category, excluding: session.id) }
        )

        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(result.summary)
                    .font(AppPalette.display(16, weight: .semibold))
                    .foregroundStyle(result.color)
                Text(result.detail)
                    .font(AppPalette.body(12))
                    .foregroundStyle(AppPalette.textMuted)
            }

            VStack(spacing: 8) {
                ForEach(result.rows) { row in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.name)
                                .font(AppPalette.body(12.5, weight: .medium))
                                .foregroundStyle(AppPalette.textPrimary)
                            Text(row.today)
                                .font(AppPalette.body(11))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        Spacer()
                        if !row.delta.isEmpty {
                            Text(row.delta)
                                .font(AppPalette.body(12, weight: .medium))
                                .foregroundStyle(row.deltaColor)
                        }
                    }
                }
            }
        }
    }
}

#Preview {
    DailyOverviewCard(
        sleepHistory: [],
        activities: [],
        heartRateSamples: [],
        strengthSessions: [],
        store: TrainingAvatarStore(),
        maxHeartRate: 190,
        onDeleteSession: { _ in }
    )
    .padding()
    .background(AppPalette.bgApp)
}
