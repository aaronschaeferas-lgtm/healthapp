import SwiftUI

/// Vollbild-Unterseite "Workouts" (1:1 nach Referenzvorlage): Wochenziel-Ring mit Serie, Statistik-
/// Kacheln, Trainingsentwicklung-Verweis, "Meine Vorlagen" (horizontal scrollbar) und der nach Art
/// filterbare, wochenweise gruppierte Trainingsverlauf (in der App aufgezeichnete und früher importierte
/// Einheiten, siehe `WorkoutDisplayEntry`). "Training starten" öffnet den Ablauf aus Teil 14.
struct WorkoutsView: View {
    @ObservedObject var store: TrainingAvatarStore
    @ObservedObject var goalsStore: FitnessGoalsStore
    let strainHistory: [StrainMetrics]
    let recoveryHistory: [RecoveryMetrics]
    var maxHeartRate: Double = UserProfile.default.estimatedMaxHeartRate()

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var training = ActiveWorkoutController.shared
    @State private var filter: FilterOption = .all
    @State private var showingDevelopment = false
    @State private var showingNewTemplate = false
    @State private var sessionPendingDelete: WorkoutSessionEntry?
    @State private var detailEntry: WorkoutDisplayEntry?
    /// Teil 12: Zeile/Link wächst zur Seite (Zoom-Übergang).
    @Namespace private var zoom
    /// Alle Wochen außer der laufenden sind standardmäßig eingeklappt (nur Kopfzeile mit Anzahl/Dauer) und
    /// öffnen sich erst durch Antippen – sonst wird der Verlauf endlos lang. "Diese Woche" ist immer
    /// aufgeklappt. Enthält die `weeksAgo`-Werte der manuell aufgeklappten älteren Wochen.
    @State private var expandedOlderWeeks: Set<Int> = []

    enum FilterOption: String, CaseIterable, Identifiable {
        case all, kraft, cardio, mobility
        var id: String { rawValue }
        var label: String {
            switch self {
            case .all: return "Alle"
            case .kraft: return "Kraft"
            case .cardio: return "Cardio"
            case .mobility: return "Mobility"
            }
        }
        func matches(_ type: WorkoutType) -> Bool {
            self == .all || type.group.rawValue == rawValue
        }
    }

    private var goal: Int { goalsStore.targetWeeklyWorkouts }
    private var doneCount: Int { store.doneCount() }
    private var streak: Int { store.activeWeekStreak(goal: goal) }

    /// Alle Einheiten dieser Woche (in der App aufgezeichnet bzw. früher importiert, siehe
    /// `WorkoutDisplayEntry`) – anders als `doneCount` (nur aufs Wochenziel angerechnete, rein manuelle
    /// Einheiten) für die allgemeinen Statistik-Kacheln gedacht, die JEDE Aktivität zeigen sollen.
    private var thisWeekRows: [WorkoutDisplayEntry] {
        let calendar = DateHelpers.mondayFirstCalendar
        guard let weekStart = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }
        let allRows = WorkoutDisplayEntry.rows(store: store)
        return allRows.filter { calendar.isDate($0.date, equalTo: weekStart, toGranularity: .weekOfYear) }
    }
    private var thisWeekMinutes: Int { thisWeekRows.reduce(0) { $0 + $1.durationMinutes } }
    private var thisWeekAvgRPE: Double? {
        let values = thisWeekRows.compactMap(\.rpe)
        return values.isEmpty ? nil : Statistics.mean(values.map(Double.init))
    }

    var body: some View {
        ZStack {
            ScreenGlow(style: .home)
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    Text("Workouts")
                        .font(AppPalette.headline(28, .bold))
                        .pulseHeadline(28)
                        .foregroundStyle(AppPalette.textPrimary)
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)

                PulseSectionScroll(bottomReserve: 32, showsLabels: false) {
                    let color = AppPalette.fillSuccess
                    FocusSection("Woche", color: color) {
                        VStack(alignment: .leading, spacing: 20) {
                            weekGoalCard
                            statTiles
                            developmentLink
                        }
                    }
                    FocusSection("Vorlagen", color: color) {
                        VStack(alignment: .leading, spacing: 20) {
                            templatesSection
                            addWorkoutButton
                        }
                    }
                    FocusSection("Verlauf", color: color) { historySection }
                }
            }
        }
        .fullScreenCover(isPresented: $showingDevelopment) {
            TrainingDevelopmentView(store: store, goalsStore: goalsStore, strainHistory: strainHistory, recoveryHistory: recoveryHistory)
                .cardDestination("development", in: zoom)
        }
        .fullScreenCover(item: $detailEntry) { entry in
            WorkoutDetailView(
                entry: entry, store: store, strainHistory: strainHistory, maxHeartRate: maxHeartRate,
                restingHeartRate: recoveryHistory.last(where: { $0.restingHeartRate != nil })?.restingHeartRate
            )
            .cardDestination("workout-\(entry.id)", in: zoom)
        }
        .sheet(isPresented: $showingNewTemplate) {
            NewTemplateSheet { name, type, exercises in
                store.addTemplate(name: name, type: type, exerciseNames: exercises)
            }
        }
        .alert("Workout löschen?", isPresented: .constant(sessionPendingDelete != nil), actions: {
            Button("Löschen", role: .destructive) {
                if let session = sessionPendingDelete { store.deleteSession(session) }
                sessionPendingDelete = nil
            }
            Button("Abbrechen", role: .cancel) { sessionPendingDelete = nil }
        }, message: {
            Text("Dieser Eintrag wird dauerhaft entfernt.")
        })
    }

    private var addWorkoutButton: some View {
        Button {
            training.open()
        } label: {
            HStack(spacing: 8) {
                if training.workout != nil {
                    Circle().fill(AppPalette.accentRed).frame(width: 9, height: 9)
                    Text("Training fortsetzen").font(AppPalette.font(16, .bold))
                } else {
                    Image(systemName: "play.fill").font(.system(size: 14, weight: .bold))
                    Text("Training starten").font(AppPalette.font(16, .bold))
                }
            }
            .foregroundStyle(AppPalette.bgApp)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        }
        .buttonStyle(PlayfulPressStyle())
    }

    private var header: some View {
        HStack {
            IconCircleButton(systemImage: "chevron.left", accessibilityLabel: "Zurück zur Übersicht") { dismiss() }
            Spacer()
            Button {
                training.open()
            } label: {
                Image(systemName: training.workout != nil ? "record.circle" : "play.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(width: 44, height: 44)
                    .background(AppPalette.fillSuccess, in: Circle())
            }
            .buttonStyle(PlayfulPressStyle())
            .accessibilityLabel(training.workout != nil ? "Training fortsetzen" : "Training starten")
        }
    }

    private var weekGoalCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                ZStack {
                    Circle().stroke(Color.white.opacity(0.1), lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: goal > 0 ? Statistics.clamp(Double(doneCount) / Double(goal), 0, 1) : 0)
                        .stroke(AppPalette.fillSuccess, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Text("\(doneCount)/\(goal)")
                        .font(AppPalette.font(17, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                }
                .frame(width: 66, height: 66)

                VStack(alignment: .leading, spacing: 3) {
                    Text("WOCHENZIEL")
                        .font(AppPalette.font(10.5, .bold))
                        .tracking(1.2)
                        .foregroundStyle(AppPalette.textMuted)
                    Text("\(doneCount) von \(goal) Einheiten")
                        .font(AppPalette.font(17, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    if streak > 0 {
                        HStack(spacing: 5) {
                            Image(systemName: "flame.fill").font(.system(size: 12))
                            Text("Serie: \(streak) aktive Woche\(streak == 1 ? "" : "n")")
                        }
                        .font(AppPalette.font(12.5, .semibold))
                        .foregroundStyle(AppPalette.accentCoral)
                    }
                }
                Spacer()
            }

            WeekdayDotsRow(store: store)
        }
        .padding(18)
        .playfulCard()
    }

    private var statTiles: some View {
        HStack(spacing: 10) {
            GoalStatTile(label: "EINHEITEN", value: "\(thisWeekRows.count)")
            GoalStatTile(label: "TRAININGSZEIT", value: durationLabel(thisWeekMinutes))
            GoalStatTile(label: "Ø INTENSITÄT", value: thisWeekAvgRPE.map { String(format: "%.1f RPE", $0) } ?? "–")
        }
    }

    private var developmentLink: some View {
        Button { showingDevelopment = true } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).fill(AppPalette.fillSuccess.opacity(0.14))
                    Image(systemName: "chart.bar.fill").font(.system(size: 16)).foregroundStyle(AppPalette.fillSuccess)
                }
                .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trainingsentwicklung").font(AppPalette.font(15, .semibold)).foregroundStyle(AppPalette.textPrimary)
                    Text("Trends, Belastung und Bestleistungen").font(AppPalette.font(12.5)).foregroundStyle(AppPalette.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(AppPalette.textMuted)
            }
            .padding(14)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
        .cardSource("development", in: zoom)
    }

    private var templatesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Meine Vorlagen")
                .font(AppPalette.font(19, .bold))
                .foregroundStyle(AppPalette.textPrimary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(store.templates) { template in
                        Button {
                            if template.type.isStrength {
                                training.startStrength(template: template, store: store)
                            } else {
                                training.open()
                                training.showSetup(template.type)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).fill(template.type.color.opacity(0.14))
                                    Image(systemName: template.type.systemImage).font(.system(size: 15)).foregroundStyle(template.type.color)
                                }
                                .frame(width: 36, height: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(template.name).font(AppPalette.font(15.5, .semibold)).foregroundStyle(AppPalette.textPrimary)
                                    Text(template.type.isStrength ? "\(template.exerciseNames.count) Übungen" : template.type.label)
                                        .font(AppPalette.font(11.5)).foregroundStyle(AppPalette.textSecondary)
                                }
                                Text(template.lastUsedAt.map { "Zuletzt: \(relativeDayLabel($0))" } ?? "Noch nicht genutzt")
                                    .font(AppPalette.font(11)).foregroundStyle(AppPalette.textMuted)
                            }
                            .padding(14)
                            .frame(width: 148, alignment: .leading)
                            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }

                    Button { showingNewTemplate = true } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "plus").font(.system(size: 20, weight: .medium))
                            Text("Neue Vorlage").font(AppPalette.font(13, .semibold))
                        }
                        .foregroundStyle(AppPalette.textSecondary)
                        .frame(width: 148, height: 116)
                        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).stroke(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).foregroundStyle(Color.white.opacity(0.16)))
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }
        }
    }

    private var filteredRows: [WorkoutDisplayEntry] {
        let all = WorkoutDisplayEntry.rows(store: store)
        return filter == .all ? all : all.filter { filter.matches($0.type) }
    }

    private var weekGroups: [(label: String, weeksAgo: Int, rows: [WorkoutDisplayEntry])] {
        let calendar = DateHelpers.mondayFirstCalendar
        guard let currentWeekStart = calendar.dateInterval(of: .weekOfYear, for: Date())?.start else { return [] }

        let grouped = Dictionary(grouping: filteredRows) { row -> Date in
            calendar.dateInterval(of: .weekOfYear, for: row.date)?.start ?? row.date
        }
        return grouped.keys.sorted(by: >).map { weekStart in
            let rows = (grouped[weekStart] ?? []).sorted { $0.date > $1.date }
            let weeksAgo = calendar.dateComponents([.weekOfYear], from: weekStart, to: currentWeekStart).weekOfYear ?? 0
            let label: String
            switch weeksAgo {
            case 0: label = "DIESE WOCHE"
            case 1: label = "LETZTE WOCHE"
            default: label = "VOR \(weeksAgo) WOCHEN"
            }
            return (label, weeksAgo, rows)
        }
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Verlauf")
                .font(AppPalette.font(19, .bold))
                .foregroundStyle(AppPalette.textPrimary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(FilterOption.allCases) { option in
                        Button { filter = option } label: {
                            Text(option.label)
                                .font(AppPalette.font(13.5, .semibold))
                                .foregroundStyle(option == filter ? AppPalette.bgApp : AppPalette.textPrimary)
                                .padding(.horizontal, 15)
                                .padding(.vertical, 8)
                                .background(option == filter ? AnyShapeStyle(AppPalette.textPrimary) : AnyShapeStyle(Color.white.opacity(0.04)), in: Capsule())
                                .overlay(Capsule().stroke(Color.white.opacity(option == filter ? 0 : 0.12), lineWidth: 1))
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
            }

            // Nur die laufende Woche – ältere Einheiten stecken in der Trainingsentwicklung.
            let currentWeek = weekGroups.filter { $0.weeksAgo == 0 }
            if currentWeek.isEmpty {
                Text("Diese Woche noch keine Workouts in dieser Ansicht.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity)
            } else {
                ForEach(currentWeek, id: \.label) { group in
                    // Nur "Diese Woche" (weeksAgo 0) ist immer aufgeklappt, alles davor nur nach Antippen
                    // der Kopfzeile – sonst wird der Verlauf endlos lang.
                    let isCollapsible = group.weeksAgo >= 1
                    let isExpanded = !isCollapsible || expandedOlderWeeks.contains(group.weeksAgo)

                    VStack(alignment: .leading, spacing: 8) {
                        let minutes = group.rows.reduce(0) { $0 + $1.durationMinutes }
                        Button {
                            guard isCollapsible else { return }
                            withAnimation(.playfulQuick) {
                                if expandedOlderWeeks.contains(group.weeksAgo) {
                                    expandedOlderWeeks.remove(group.weeksAgo)
                                } else {
                                    expandedOlderWeeks.insert(group.weeksAgo)
                                }
                            }
                        } label: {
                            HStack {
                                Text(group.label)
                                    .font(AppPalette.font(11.5, .bold))
                                    .tracking(1)
                                    .foregroundStyle(AppPalette.textMuted)
                                if isCollapsible {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(AppPalette.textMuted)
                                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                                }
                                Spacer()
                                Text("\(group.rows.count) · \(durationLabel(minutes))")
                                    .font(AppPalette.font(12.5))
                                    .foregroundStyle(AppPalette.textSecondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PlayfulPressStyle(scale: 0.99))
                        .disabled(!isCollapsible)

                        if isExpanded {
                            VStack(spacing: 0) {
                                ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, row in
                                    Button { detailEntry = row } label: {
                                        WorkoutHistoryRow(entry: row)
                                    }
                                    .buttonStyle(PlayfulPressStyle(scale: 0.99))
                                    .cardSource("workout-\(row.id)", in: zoom)
                                    .contextMenu {
                                        if let session = row.session {
                                            Button(role: .destructive) { sessionPendingDelete = session } label: {
                                                Label("Löschen", systemImage: "trash")
                                            }
                                        }
                                    }
                                    if index < group.rows.count - 1 {
                                        DashedDivider().padding(.leading, 58)
                                    }
                                }
                            }
                            .padding(.horizontal, 4)
                            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
                        }
                    }
                }
            }
        }
    }
}

private func durationLabel(_ minutes: Int) -> String {
    let h = minutes / 60
    let m = minutes % 60
    if h == 0 { return "\(m) min" }
    return m == 0 ? "\(h) h" : "\(h) h \(m) min"
}

private func relativeDayLabel(_ date: Date) -> String {
    let calendar = Calendar.current
    if calendar.isDateInToday(date) { return "Heute" }
    if calendar.isDateInYesterday(date) { return "Gestern" }
    let days = calendar.dateComponents([.day], from: date, to: Date()).day ?? 0
    if days < 7 {
        return relativeWeekdayFormatter.string(from: date)
    }
    return "vor \(days) Tagen"
}

private let relativeWeekdayFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "de_DE")
    formatter.dateFormat = "EE"
    return formatter
}()

/// Sieben Wochentags-Punkte (Mo–So), grün eingefärbt am Tag einer auf das Ziel angerechneten Einheit.
private struct WeekdayDotsRow: View {
    @ObservedObject var store: TrainingAvatarStore
    private static let symbols = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    var body: some View {
        let calendar = DateHelpers.mondayFirstCalendar
        let today = calendar.startOfDay(for: Date())
        let weekStart = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
        let sessions = store.sessions(inWeekOf: today).filter(\.countsTowardGoal)

        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { offset in
                let day = calendar.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
                let type = sessions.first { calendar.isDate($0.date, inSameDayAs: day) }?.type
                let isToday = calendar.isDate(day, inSameDayAs: today)

                VStack(spacing: 6) {
                    Text(Self.symbols[offset])
                        .font(AppPalette.font(11))
                        .foregroundStyle(isToday ? AppPalette.textPrimary : AppPalette.textMuted)
                    if let type {
                        Circle().fill(type.color).frame(width: 30, height: 30)
                    } else if isToday {
                        Circle().strokeBorder(AppPalette.fillSuccess, lineWidth: 2).frame(width: 26, height: 26)
                    } else {
                        Circle().fill(Color.white.opacity(0.06)).frame(width: 30, height: 30)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// Eine Zeile im gruppierten Trainingsverlauf (auch "Zuletzt" im Tab Training).
struct WorkoutHistoryRow: View {
    let entry: WorkoutDisplayEntry

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "EE, HH:mm"
        return f
    }()

    private var subtitle: String {
        var parts = [Self.dateFormatter.string(from: entry.date)]
        if let distance = entry.distanceKm {
            parts.append(String(format: "%.1f km", distance))
        } else if entry.exerciseCount > 0 {
            parts.append("\(entry.exerciseCount) Übungen")
        }
        if let hr = entry.avgHeartRate { parts.append("Ø \(Int(hr.rounded())) bpm") }
        else if let rpe = entry.rpe { parts.append("RPE \(rpe)") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        HStack(spacing: VelaSpace.s3) {
            Image(systemName: entry.type.systemImage)
                .font(.body)
                .foregroundStyle(VelaColor.textSecondary)
                .frame(width: 40, height: 40)
                .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: VelaSpace.s2) {
                    Text(entry.title)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                        .lineLimit(1)
                    if entry.isImported {
                        VelaBadge(.label("Import"))
                    }
                }
                Text(subtitle)
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: VelaSpace.s1)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(entry.durationMinutes)")
                    .font(VelaFont.bodyM)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textPrimary)
                Text("min")
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textSecondary)
            }
        }
        .padding(.vertical, VelaSpace.s3)
        .padding(.horizontal, VelaSpace.s4)
        .frame(minHeight: 64)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Kleines Formular zum Anlegen einer neuen Vorlage.
struct NewTemplateSheet: View {
    let onSave: (String, WorkoutType, [String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var type: WorkoutType = .kraft
    @State private var exerciseText = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                Text("Neue Vorlage")
                    .font(AppPalette.display(18, weight: .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(AppPalette.display(15, weight: .semibold)).foregroundStyle(AppPalette.textMuted)
                }
            }

            TextField("Name der Vorlage", text: $name)
                .font(AppPalette.body(15))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(WorkoutType.allCases) { t in
                        Button { type = t } label: {
                            Text(t.shortLabel)
                                .font(AppPalette.font(13.5, .semibold))
                                .foregroundStyle(t == type ? AppPalette.bgApp : AppPalette.textPrimary)
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(t == type ? AnyShapeStyle(t.color) : AnyShapeStyle(AppPalette.surfaceAlt), in: Capsule())
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
            }

            if type.isStrength {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Übungen (eine je Zeile)")
                        .font(AppPalette.body(11.5, weight: .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                    TextEditor(text: $exerciseText)
                        .font(AppPalette.body(14))
                        .foregroundStyle(AppPalette.textPrimary)
                        .scrollContentBackground(.hidden)
                        .frame(height: 120)
                        .padding(10)
                        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                }
            }

            Spacer()

            Button {
                let exercises = exerciseText.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                onSave(name.trimmingCharacters(in: .whitespaces).isEmpty ? type.label : name, type, exercises)
                dismiss()
            } label: {
                Text("Vorlage speichern")
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(AppPalette.fillSuccess, in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
        }
        .padding(20)
        .background(AppPalette.bgApp.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
