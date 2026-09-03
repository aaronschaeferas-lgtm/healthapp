import SwiftUI

/// Tagesübersicht: fasst Schlaf, aus Apple Health erkannte Aktivitäten/Workouts und im
/// Trainingsavatar eingetragene Krafttraining-Einheiten des heutigen Tages chronologisch zusammen
/// (neueste zuerst). Tippen auf einen Krafttraining-Eintrag zeigt die eingetragenen Gewichte/
/// Wiederholungen je Übung (siehe `WorkoutSessionDetailView`); das X löscht ihn (mit Bestätigung).
/// Schlaf und Health-Aktivitäten kommen aus Apple Health und sind hier nicht löschbar.
struct DailyOverviewCard: View {
    let sleepMetrics: SleepMetrics?
    let activities: [WorkoutSummary]
    let strengthSessions: [WorkoutSessionEntry]
    let onDeleteSession: (WorkoutSessionEntry) -> Void

    @State private var selectedSession: WorkoutSessionEntry?
    @State private var sessionPendingDelete: WorkoutSessionEntry?

    enum Kind {
        case sleep(SleepMetrics)
        case activity(WorkoutSummary)
        case strength(WorkoutSessionEntry)
    }

    struct Row: Identifiable {
        let id: String
        let time: Date
        let kind: Kind
    }

    private var rows: [Row] {
        var result: [Row] = []

        if let sleepMetrics, let wakeTime = sleepMetrics.wakeTime {
            result.append(Row(id: "sleep", time: wakeTime, kind: .sleep(sleepMetrics)))
        }
        for activity in activities {
            result.append(Row(id: "activity-\(activity.id)", time: activity.startDate, kind: .activity(activity)))
        }
        for session in strengthSessions {
            result.append(Row(id: "strength-\(session.id)", time: session.date, kind: .strength(session)))
        }

        return result.sorted { $0.time > $1.time }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Heute")
                .font(.system(size: 13))
                .foregroundStyle(AppPalette.textMuted)
                .padding(.bottom, 2)

            Text("Tagesübersicht")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.bottom, 18)

            if rows.isEmpty {
                Text("Noch keine Einträge für heute.")
                    .font(.system(size: 13))
                    .foregroundStyle(AppPalette.textMuted)
            } else {
                VStack(spacing: 8) {
                    ForEach(rows) { row in
                        DailyOverviewRow(
                            row: row,
                            onTap: {
                                if case .strength(let session) = row.kind {
                                    selectedSession = session
                                }
                            },
                            onDelete: {
                                if case .strength(let session) = row.kind {
                                    sessionPendingDelete = session
                                }
                            }
                        )
                    }
                }
            }
        }
        .padding(24)
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .sheet(item: $selectedSession) { session in
            WorkoutSessionDetailView(entry: session)
        }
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
                Text("\(session.category.label) wird unwiderruflich gelöscht.")
            }
        }
    }
}

private struct DailyOverviewRow: View {
    let row: DailyOverviewCard.Row
    let onTap: () -> Void
    let onDelete: () -> Void

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var body: some View {
        switch row.kind {
        case .sleep(let metrics):
            content(icon: "moon.fill", tint: AppPalette.blue, title: "Schlaf", subtitle: sleepSubtitle(metrics), trailing: durationText(metrics.timeAsleep), isTappable: false, isDeletable: false)
        case .activity(let activity):
            content(
                icon: "flame.fill",
                tint: AppPalette.coral,
                title: activity.activityName,
                subtitle: Self.timeFormatter.string(from: activity.startDate),
                trailing: "\(Int(activity.endDate.timeIntervalSince(activity.startDate) / 60)) min",
                isTappable: false,
                isDeletable: false
            )
        case .strength(let session):
            content(
                icon: session.category.systemImage,
                tint: AppPalette.fillSuccess,
                title: session.category.label,
                subtitle: "Gespeichert um \(Self.timeFormatter.string(from: session.date))",
                trailing: nil,
                isTappable: true,
                isDeletable: true
            )
        }
    }

    @ViewBuilder
    private func content(icon: String, tint: Color, title: String, subtitle: String, trailing: String?, isTappable: Bool, isDeletable: Bool) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(tint.opacity(0.18)).frame(width: 34, height: 34)
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(AppPalette.textMuted)
            }

            Spacer(minLength: 4)

            if let trailing {
                Text(trailing)
                    .font(.system(size: 12))
                    .foregroundStyle(AppPalette.textSecondary)
            }

            if isTappable {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppPalette.textMuted)
            }

            // Eigener Button statt die ganze Zeile in einen Button zu packen: so lässt sich das X
            // unabhängig vom Zeilen-Tap (öffnet die Detailansicht) antippen.
            if isDeletable {
                Button(action: onDelete) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(width: 22, height: 22)
                        .background(AppPalette.fillControl, in: Circle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 9)
        .padding(.horizontal, 10)
        .background(AppPalette.surfaceAlt, in: RoundedRectangle(cornerRadius: AppPalette.radiusItem, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: AppPalette.radiusItem))
        .onTapGesture {
            if isTappable { onTap() }
        }
    }

    private func sleepSubtitle(_ metrics: SleepMetrics) -> String {
        guard let bedTime = metrics.bedTime, let wakeTime = metrics.wakeTime else { return "–" }
        return "\(Self.timeFormatter.string(from: bedTime)) – \(Self.timeFormatter.string(from: wakeTime))"
    }

    private func durationText(_ interval: TimeInterval) -> String {
        let totalMinutes = Int(interval / 60)
        return "\(totalMinutes / 60):\(String(format: "%02d", totalMinutes % 60))"
    }
}

#Preview {
    DailyOverviewCard(sleepMetrics: nil, activities: [], strengthSessions: [], onDeleteSession: { _ in })
        .padding()
        .background(AppPalette.bgApp)
}
