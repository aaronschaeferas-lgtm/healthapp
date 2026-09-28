import SwiftUI

/// Vollbild-Unterseite mit den Details einer einzelnen Trainingseinheit (manuell erfasst, automatisch aus
/// Apple Health erkannt, oder beides über `WorkoutMatcher` zusammengeführt) – ersetzt die Möglichkeit, die
/// es vor dem Trainingsbereich-Redesign in der (inzwischen entfernten) Tagesübersicht gab, eine einzelne
/// Aktivität zu öffnen. Zusätzlich lässt sich hier bei reinen Health-Einträgen ohne manuelle Einheit
/// nachträglich einschalten, dass sie aufs Wochenziel angerechnet werden (`TrainingAvatarStore.
/// promoteHealthActivity`), und bei jeder Einheit die Anrechnung nachträglich umschalten.
struct WorkoutDetailView: View {
    let entry: WorkoutDisplayEntry
    @ObservedObject var store: TrainingAvatarStore

    @Environment(\.dismiss) private var dismiss
    @State private var countsTowardGoal: Bool
    @State private var linkedSessionID: UUID?
    @State private var showingDeleteConfirm = false

    init(entry: WorkoutDisplayEntry, store: TrainingAvatarStore) {
        self.entry = entry
        self.store = store
        _countsTowardGoal = State(initialValue: entry.countsTowardGoal)
        _linkedSessionID = State(initialValue: entry.session?.id)
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, d. MMMM · HH:mm"
        return formatter
    }()

    private var zoneDurations: [HeartRateZoneDuration] { entry.activity?.zoneDurations ?? [] }
    private var totalZoneDuration: TimeInterval { zoneDurations.reduce(0) { $0 + $1.duration } }

    var body: some View {
        ZStack {
            AppPalette.bgApp.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    titleSection
                    statsGrid
                    if totalZoneDuration > 0 {
                        heartRateZonesSection
                    }
                    goalToggleSection
                    if linkedSessionID != nil {
                        deleteButton
                    }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
        }
        .alert("Workout löschen?", isPresented: $showingDeleteConfirm, actions: {
            Button("Löschen", role: .destructive) {
                if let sessionID = linkedSessionID, let session = store.history.first(where: { $0.id == sessionID }) {
                    store.deleteSession(session)
                }
                dismiss()
            }
            Button("Abbrechen", role: .cancel) {}
        }, message: {
            Text("Dieser Eintrag wird dauerhaft entfernt.")
        })
    }

    private var header: some View {
        HStack {
            Button { dismiss() } label: {
                HStack(spacing: 2) {
                    Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold))
                    Text("Zurück").font(.system(size: 16, weight: .medium, design: .rounded))
                }
                .foregroundStyle(AppPalette.fillSuccess)
            }
            .buttonStyle(PlayfulPressStyle())
            Spacer()
        }
    }

    private var titleSection: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous).fill(entry.type.color.opacity(0.14))
                Image(systemName: entry.type.systemImage).font(.system(size: 22, weight: .medium)).foregroundStyle(entry.type.color)
            }
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(entry.title)
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .foregroundStyle(AppPalette.textPrimary)
                    if entry.isFromHealth {
                        Text("Health")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(AppPalette.textSecondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                }
                Text(Self.dateFormatter.string(from: entry.date))
                    .font(.system(size: 13.5, design: .rounded))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            Spacer()
        }
    }

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            GoalStatTile(label: "DAUER", value: "\(entry.durationMinutes) min")
            if let distance = entry.distanceKm {
                GoalStatTile(label: "DISTANZ", value: String(format: "%.1f km", distance))
            }
            if let hr = entry.avgHeartRate {
                GoalStatTile(label: "Ø HERZFREQUENZ", value: "\(Int(hr.rounded())) bpm")
            }
            if let rpe = entry.rpe {
                GoalStatTile(label: "RPE", value: "\(rpe)")
            }
            if entry.exerciseCount > 0 {
                GoalStatTile(label: "ÜBUNGEN", value: "\(entry.exerciseCount)")
            }
            if let calories = entry.activity?.totalEnergyBurned {
                GoalStatTile(label: "KALORIEN", value: "\(Int(calories.rounded())) kcal")
            }
        }
    }

    private func zoneLabel(_ zone: HeartRateZone) -> String {
        switch zone {
        case .zone1: return "Zone 1 · Regeneration"
        case .zone2: return "Zone 2 · Grundlage"
        case .zone3: return "Zone 3 · Tempo"
        case .zone4: return "Zone 4 · Schwelle"
        case .zone5: return "Zone 5 · Maximal"
        }
    }
    private func zoneColor(_ zone: HeartRateZone) -> Color {
        switch zone {
        case .zone1: return Color(hex: "#5B6B8C")
        case .zone2: return AppPalette.accentBlue
        case .zone3: return AppPalette.fillSuccess
        case .zone4: return AppPalette.accentCoral
        case .zone5: return AppPalette.accentRed
        }
    }
    private func durationLabel(_ interval: TimeInterval) -> String {
        let totalMinutes = Int((interval / 60).rounded())
        let h = totalMinutes / 60
        let m = totalMinutes % 60
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }

    private var heartRateZonesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Herzfrequenzzonen").font(.system(size: 18, weight: .bold, design: .rounded)).foregroundStyle(AppPalette.textPrimary)

            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(HeartRateZone.allCases, id: \.self) { zone in
                        let duration = zoneDurations.first { $0.zone == zone }?.duration ?? 0
                        if duration > 0 {
                            Rectangle().fill(zoneColor(zone)).frame(width: geo.size.width * CGFloat(duration / totalZoneDuration))
                        }
                    }
                }
            }
            .frame(height: 14)
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))

            VStack(alignment: .leading, spacing: 8) {
                ForEach(HeartRateZone.allCases, id: \.self) { zone in
                    let duration = zoneDurations.first { $0.zone == zone }?.duration ?? 0
                    if duration > 0 {
                        HStack(spacing: 10) {
                            Circle().fill(zoneColor(zone)).frame(width: 10, height: 10)
                            Text(zoneLabel(zone)).font(.system(size: 14, design: .rounded)).foregroundStyle(AppPalette.textPrimary)
                            Spacer()
                            Text(durationLabel(duration)).font(.system(size: 13.5, design: .rounded)).foregroundStyle(AppPalette.textSecondary)
                        }
                    }
                }
            }
        }
        .padding(20)
        .playfulCard()
    }

    private var goalToggleSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Zählt zum Wochenziel")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(countsTowardGoal ? "Wird auf dein Wochenziel angerechnet." : "Wird nicht mitgezählt.")
                        .font(.system(size: 12.5, design: .rounded))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                Spacer()
                Toggle("", isOn: $countsTowardGoal)
                    .labelsHidden()
                    .tint(AppPalette.fillSuccess)
                    .onChange(of: countsTowardGoal) { _, newValue in applyCountsTowardGoal(newValue) }
            }
            .padding(14)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    private func applyCountsTowardGoal(_ newValue: Bool) {
        if let sessionID = linkedSessionID {
            store.setCountsTowardGoal(newValue, for: sessionID)
        } else if newValue, let activity = entry.activity {
            let created = store.promoteHealthActivity(activity, type: entry.type)
            linkedSessionID = created.id
        }
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            showingDeleteConfirm = true
        } label: {
            Text("Workout löschen")
                .font(.system(size: 15.5, weight: .semibold, design: .rounded))
                .foregroundStyle(AppPalette.accentRed)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(AppPalette.accentRed.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(PlayfulPressStyle())
    }
}
