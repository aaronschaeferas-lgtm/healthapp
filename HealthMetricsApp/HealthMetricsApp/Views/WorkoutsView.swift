import SwiftUI

/// Nachtgold · „Alle Workouts“ (WorkoutsPage): Woche als Zusammenfassung (Balken statt Ring, Serie, drei Werte,
/// Trainingsentwicklung), Vorlagen zum Starten mit „Bearbeiten“ und „Neue Vorlage“, darunter der Verlauf über alle
/// Wochen – gruppiert, mit Filter und „Ältere Wochen laden“. Langes Drücken auf ein Workout bietet „Löschen“.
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
    @State private var showingTemplates = false
    @State private var sessionPendingDelete: WorkoutSessionEntry?
    @State private var detailEntry: WorkoutDisplayEntry?
    /// Wie viele Wochen der Verlauf zeigt (je „Ältere Wochen laden“ vier mehr).
    @State private var visibleWeeks = 4
    @Namespace private var zoom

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

    private var goal: Int? { PauseCenter.weeklyGoal(base: goalsStore.targetWeeklyWorkouts) }
    private var doneCount: Int { store.doneCount() }
    private var streak: Int { store.activeWeekStreak(goal: goalsStore.targetWeeklyWorkouts) }

    /// Alle Einheiten dieser Woche (auch nicht angerechnete) für die Werte.
    private var thisWeekRows: [WorkoutDisplayEntry] {
        let calendar = DateHelpers.mondayFirstCalendar
        return WorkoutDisplayEntry.rows(store: store).filter { calendar.isDate($0.date, equalTo: Date(), toGranularity: .weekOfYear) }
    }
    private var thisWeekMinutes: Int { thisWeekRows.reduce(0) { $0 + $1.durationMinutes } }
    private var thisWeekAvgRPE: Double? {
        let values = thisWeekRows.compactMap(\.rpe)
        return values.isEmpty ? nil : Statistics.mean(values.map(Double.init))
    }

    var body: some View {
        ZStack {
            NGTrainingBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: NGSpace.m) {
                    NGWindowHead(kicker: Self.weekKicker, title: "Alle Workouts", onBack: { dismiss() }) {
                        NGPlayButton(size: 44, label: training.workout != nil ? "Training fortsetzen" : "Training starten") {
                            training.open()
                        }
                    }
                    weekSummary
                    templatesSection
                    historySection
                }
                .padding(.horizontal, NGLayout.margin)
                .padding(.top, NGSpace.s)
                .padding(.bottom, 48)
            }
            .scrollIndicators(.hidden)
        }
        .preferredColorScheme(.dark)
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
        .sheet(isPresented: $showingTemplates) { TemplateManagerSheet(store: store) }
        .alert("Workout löschen?", isPresented: Binding(get: { sessionPendingDelete != nil }, set: { if !$0 { sessionPendingDelete = nil } }), actions: {
            Button("Löschen", role: .destructive) {
                if let session = sessionPendingDelete { store.deleteSession(session) }
                sessionPendingDelete = nil
            }
            Button("Abbrechen", role: .cancel) { sessionPendingDelete = nil }
        }, message: {
            Text("Dieser Eintrag wird dauerhaft entfernt.")
        })
    }

    private static var weekKicker: String {
        "Woche \(Calendar(identifier: .iso8601).component(.weekOfYear, from: Date()))"
    }

    // MARK: Woche

    /// Diese Woche: „2/4 · noch 2 offen“, Balken, Serie, drei Werte und die Trainingsentwicklung.
    private var weekSummary: some View {
        let reached = goal.map { doneCount >= $0 } ?? false
        let share = goal.map { $0 > 0 ? min(1, Double(doneCount) / Double($0)) : 0 } ?? 0
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("\(doneCount)")
                        .font(NGFont.fixed(52, weight: 200))
                        .foregroundStyle(NGColor.ink)
                    if let goal {
                        Text("/\(goal)")
                            .font(NGFont.fixed(22, weight: 300))
                            .foregroundStyle(NGColor.inkSoft)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(reached ? "Wochenziel erreicht" : "Einheiten diese Woche")
                        .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                        .foregroundStyle(reached ? NGColor.jadeLight : NGColor.ink)
                    Text(goal == nil ? "Ziel pausiert" : (reached ? "alles darüber ist Bonus" : "noch \(max(0, (goal ?? 0) - doneCount)) offen"))
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
                Spacer(minLength: 0)
                if streak >= 2 {
                    HStack(spacing: 4) {
                        NGIcon(name: .bolt, size: 13, strokeWidth: 2.2).foregroundStyle(NGColor.goldLight)
                        Text("\(streak) Wochen").ngFont(.meta).foregroundStyle(NGColor.ink)
                    }
                }
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous).fill(NGColor.fillStrong)
                    Capsule(style: .continuous)
                        .fill(reached ? NGColor.jade : NGColor.copper)
                        .frame(width: proxy.size.width * CGFloat(share))
                }
            }
            .frame(height: 8)
            .accessibilityHidden(true)
            NGKeyStats(items: [
                NGKeyStat(label: "Einheiten", value: "\(thisWeekRows.count)"),
                NGKeyStat(label: "Trainingszeit", value: durationLabel(thisWeekMinutes)),
                NGKeyStat(label: "Ø Intensität", value: thisWeekAvgRPE.map { VelaFormat.decimal($0, 1) } ?? "–", unit: thisWeekAvgRPE == nil ? nil : "RPE")
            ])
            NGLinkRow(title: "Trainingsentwicklung", detail: "Trends und Bestwerte") { showingDevelopment = true }
                .cardSource("development", in: zoom)
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    // MARK: Vorlagen

    private var templatesSection: some View {
        VStack(alignment: .leading, spacing: NGSpace.s) {
            HStack {
                Text("Vorlagen")
                    .ngFont(.sectionTitle)
                    .foregroundStyle(NGColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if !store.templates.isEmpty {
                    NGTextButton("Bearbeiten") { showingTemplates = true }
                }
            }
            .padding(.horizontal, 4)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NGSpace.s) {
                    ForEach(store.templates) { template in
                        NGStartTile(icon: template.type.ngIcon, title: template.name,
                                    sub: (template.type.isStrength ? "\(template.exerciseNames.count) Übungen" : template.type.label)
                                        + " · " + (template.lastUsedAt.map { relativeDayLabel($0) } ?? "noch nie")) {
                            start(template)
                        }
                        .frame(width: 156)
                    }
                    NGStartTile(icon: .plus, iconTone: .gold, title: "Neue Vorlage", sub: "Name, Art und Übungen", dashed: true) {
                        showingNewTemplate = true
                    }
                    .frame(width: 156)
                }
                .padding(.vertical, 2)
            }
        }
    }

    private func start(_ template: WorkoutTemplate) {
        if template.type.isStrength {
            training.startStrength(template: template, store: store)
        } else {
            training.open()
            training.showSetup(template.type)
        }
    }

    // MARK: Verlauf

    private var filteredRows: [WorkoutDisplayEntry] {
        let all = WorkoutDisplayEntry.rows(store: store)
        return filter == .all ? all : all.filter { filter.matches($0.type) }
    }

    private struct WeekGroup: Identifiable {
        let start: Date
        let label: String
        let rows: [WorkoutDisplayEntry]
        var id: Date { start }
    }

    private var weekGroups: [WeekGroup] {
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
            case 0: label = "Diese Woche"
            case 1: label = "Letzte Woche"
            default:
                let end = calendar.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
                let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: weekStart)
                label = "Woche \(week) · \(PremiumFormat.dayMonth(weekStart))–\(PremiumFormat.dayMonth(end))"
            }
            return WeekGroup(start: weekStart, label: label, rows: rows)
        }
    }

    private var historySection: some View {
        let groups = weekGroups
        return VStack(alignment: .leading, spacing: NGSpace.s) {
            Text("Verlauf")
                .ngFont(.sectionTitle)
                .foregroundStyle(NGColor.ink)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 4)
            NGChipRow(options: FilterOption.allCases.map { (value: $0, label: $0.label, icon: NGIconName?.none) },
                      isOn: { $0 == filter }) { option in
                withAnimation(NGMotion.luxe(0.3)) {
                    filter = option
                    visibleWeeks = 4
                }
            }
            if groups.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Noch keine Workouts")
                        .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                        .foregroundStyle(NGColor.ink)
                    Text(filter == .all ? "Starte oben dein erstes Training." : "In dieser Auswahl gibt es noch nichts.")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
                .padding(NGSpace.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .ngMaterial()
            } else {
                ForEach(groups.prefix(visibleWeeks)) { group in
                    weekGroupCard(group)
                }
                if groups.count > visibleWeeks {
                    NGTextButton("Ältere Wochen laden") {
                        withAnimation(NGMotion.luxe(0.4)) { visibleWeeks += 4 }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func weekGroupCard(_ group: WeekGroup) -> some View {
        let minutes = group.rows.reduce(0) { $0 + $1.durationMinutes }
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(group.label)
                    .ngFont(.callout)
                    .foregroundStyle(NGColor.ink)
                Spacer()
                Text("\(group.rows.count) · \(durationLabel(minutes))")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
            .padding(.bottom, 4)
            ForEach(Array(group.rows.enumerated()), id: \.element.id) { index, row in
                Button { detailEntry = row } label: {
                    NGWorkoutRow(entry: row)
                }
                .buttonStyle(.ngRow)
                .overlay(alignment: .top) {
                    if index > 0 { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
                }
                .cardSource("workout-\(row.id)", in: zoom)
                .contextMenu {
                    if let session = row.session {
                        Button(role: .destructive) { sessionPendingDelete = session } label: {
                            Label("Löschen", systemImage: "trash")
                        }
                    }
                }
            }
        }
        .padding(.horizontal, NGSpace.l)
        .padding(.top, 14)
        .padding(.bottom, 4)
        .ngMaterial()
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
    if calendar.isDateInToday(date) { return "heute" }
    if calendar.isDateInYesterday(date) { return "gestern" }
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
                .foregroundStyle(NGColor.inkSoft)
                .frame(width: 40, height: 40)
                .background(NGColor.fillSoft, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: VelaSpace.s2) {
                    Text(entry.title)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(NGColor.ink)
                        .lineLimit(1)
                    if entry.isImported {
                        VelaBadge(.label("Import"))
                    }
                }
                Text(subtitle)
                    .font(VelaFont.caption)
                    .foregroundStyle(NGColor.inkSoft)
                    .lineLimit(1)
            }
            Spacer(minLength: VelaSpace.s1)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text("\(entry.durationMinutes)")
                    .font(VelaFont.bodyM)
                    .monospacedDigit()
                    .foregroundStyle(NGColor.ink)
                Text("min")
                    .font(VelaFont.caption)
                    .foregroundStyle(NGColor.inkSoft)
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
/// Vorlage anlegen bzw. bearbeiten: Name, Art als Chips, bei Kraft die Übungen je Zeile (Freitext, kein Katalog).
struct NewTemplateSheet: View {
    /// Vorhandene Vorlage zum Bearbeiten, sonst neu.
    var initial: WorkoutTemplate?
    let onSave: (String, WorkoutType, [String]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var type: WorkoutType = .kraft
    @State private var exerciseText = ""
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NGSpace.m) {
                NGWindowHead(title: initial == nil ? "Neue Vorlage" : "Vorlage bearbeiten", small: true,
                             onClose: { dismiss() })
                TextField("Name der Vorlage", text: $name)
                    .ngFont(.body)
                    .foregroundStyle(NGColor.ink)
                    .padding(.horizontal, 14)
                    .frame(height: 50)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(NGColor.fillSoft))
                VStack(alignment: .leading, spacing: 8) {
                    Text("Art")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                    NGChipRow(options: WorkoutType.allCases.map { (value: $0, label: $0.shortLabel, icon: Optional($0.ngIcon)) },
                              isOn: { $0 == type }, wrap: true) { value in type = value }
                }
                if type.isStrength {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Übungen, eine je Zeile")
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkSoft)
                        TextEditor(text: $exerciseText)
                            .ngFont(.body)
                            .foregroundStyle(NGColor.ink)
                            .scrollContentBackground(.hidden)
                            .frame(height: 160)
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(NGColor.fillSoft))
                    }
                }
            }
            .padding(.horizontal, NGLayout.margin)
            .padding(.top, 20)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            NGGoldButton(title: "Vorlage speichern", icon: .check) {
                let exercises = exerciseText.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                onSave(name.trimmingCharacters(in: .whitespaces).isEmpty ? type.label : name, type, exercises)
                dismiss()
            }
            .padding(.horizontal, NGLayout.margin)
            .padding(.bottom, 8)
        }
        .ngSheetBackground()
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .preferredColorScheme(.dark)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let initial {
                name = initial.name
                type = initial.type
                exerciseText = initial.exerciseNames.joined(separator: "\n")
            }
        }
    }
}
