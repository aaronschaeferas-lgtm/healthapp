import SwiftUI

// MARK: - GoalDetailView (Vollbild-Detailansicht für Gewicht/Schritte)

/// Vollbild-Detailansicht (bewusst `.fullScreenCover`, kein `.sheet` – der Nutzer wollte explizit ein
/// eigenes "Fenster" statt eines Ausklapp-Bereichs auf der Startseite), 1:1 im dunklen Karten-Look der
/// Referenzvorlage (siehe `GoalCardPalette.swift`). Bei Gewicht: Wochen-/Monatsverlauf plus direkte
/// Eintragemöglichkeit. Bei Schritten: Wochenübersicht gegen das Tagesziel. Kalorien öffnen seit Teil 16
/// die Seite "Ernährung". `.fullScreenCover` bietet anders als `.sheet` keinen Wisch-zum-Schließen-
/// Mechanismus, daher der explizite Zurück-Button im Header.
struct GoalDetailView: View {
    let accent: GoalCardPalette.Accent
    let recoveryHistory: [RecoveryMetrics]
    let strainHistory: [StrainMetrics]
    let userProfile: UserProfile
    @ObservedObject var goalsStore: FitnessGoalsStore
    let onSaveWeight: (Double) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var range: TrendRange = .month
    @State private var showingWeightEntry = false
    @State private var weightInputText = ""
    @State private var isSavingWeight = false

    /// Nur einmal pro Öffnen der Detailansicht abgefragte HealthKit-Werte (siehe
    /// `HealthKitManager.fetchExerciseMinutes`/
    /// `.fetchFlightsClimbed`/`.fetchHourlySteps`) – bewusst nicht Teil des täglichen
    /// 30-Tage-Verlaufs in `DashboardViewModel`, da sie nur hier gebraucht werden.
    @State private var activityMode: ActivityMode = .week
    @State private var hourlySteps: [(hour: Int, steps: Double)] = []
    @State private var exerciseMinutes: Double?
    @State private var flightsClimbed: Double?

    enum ActivityMode: String, CaseIterable, Identifiable {
        case day = "Tag", week = "Woche", month = "Monat"
        var id: String { rawValue }
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE, d. MMMM"
        return formatter
    }()

    private var currentWeightKg: Double? {
        recoveryHistory.last(where: { $0.bodyWeightKg != nil })?.bodyWeightKg
    }

    private var weeklySteps: [(date: Date, value: Double)] {
        strainHistory.suffix(7).map { ($0.date, $0.steps ?? 0) }
    }

    /// Vier wochenweise aufsummierte Schritt-Werte aus den letzten 28 Tagen (für den "Monat"-Modus der
    /// "Aktivität"-Karte) – bewusst aus `strainHistory` berechnet statt einer eigenen HealthKit-Abfrage,
    /// da die letzten 30 Tage dort schon vorliegen.
    private var monthlyStepBuckets: [(date: Date, value: Double)] {
        let recent = Array(strainHistory.suffix(28))
        guard !recent.isEmpty else { return [] }
        var buckets: [(date: Date, value: Double)] = []
        var index = 0
        while index < recent.count {
            let chunk = recent[index..<min(index + 7, recent.count)]
            guard let firstDate = chunk.first?.date else { break }
            buckets.append((firstDate, chunk.reduce(0) { $0 + ($1.steps ?? 0) }))
            index += 7
        }
        return buckets
    }

    /// Anzahl aufeinanderfolgender Tage (rückwärts vom letzten erfassten Tag) mit erreichtem Schritteziel.
    private var currentStreak: Int {
        var streak = 0
        for day in strainHistory.reversed() {
            guard let steps = day.steps, steps >= Double(goalsStore.targetSteps) else { break }
            streak += 1
        }
        return streak
    }

    /// Alle Gewichtsmessungen (neueste zuerst) aus `recoveryHistory` für die "Messungen"-Liste.
    private var measurements: [(date: Date, weight: Double)] {
        recoveryHistory
            .compactMap { entry in entry.bodyWeightKg.map { (entry.date, $0) } }
            .sorted { $0.date > $1.date }
    }

    private static let weekLabelFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d.M."
        return formatter
    }()

    private static let measurementDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMM"
        return formatter
    }()

    var body: some View {
        ZStack {
            ScreenGlow(style: .home)
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 6)
                PulseSectionScroll(bottomReserve: 32, showsLabels: false) {
                    let color = accent.bright
                    switch accent {
                    case .weight:
                        FocusSection("Überblick", color: color) {
                            VStack(alignment: .leading, spacing: 16) {
                                weightSummaryCard
                                weightChartCard
                            }
                        }
                        FocusSection("Ziel & Maße", color: color) {
                            VStack(alignment: .leading, spacing: 16) {
                                targetWeightCard
                                measurementsCard
                            }
                        }
                    case .steps, .calories:
                        // Kalorien öffnen "Ernährung" (Teil 16) und kommen hier nicht an.
                        // Wenig Inhalt – alles ein Bereich (lässt sich bei Bedarf innerhalb verschieben).
                        FocusSection("Schritte", color: color) {
                            VStack(alignment: .leading, spacing: 16) {
                                weeklySummaryCard(
                                    points: weeklySteps, goal: Double(goalsStore.targetSteps), decimals: 0, unit: "",
                                    subtitle: stepsSubtitle
                                )
                                activityCard
                                streakCard
                                stepsStatTileRow
                            }
                        }
                    }
                }
            }
        }
        .alert("Gewicht eintragen", isPresented: $showingWeightEntry) {
            TextField("z.B. 72,5", text: $weightInputText)
                .keyboardType(.decimalPad)
            Button("Speichern") { saveWeightInput() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Wird zusätzlich in Apple Health gespeichert.")
        }
        .task(id: accent) {
            await loadOnDemandData()
        }
    }

    /// Lädt die für den jeweiligen Bereich benötigten Zusatzwerte aus Apple Health nach, sobald diese
    /// Detailansicht geöffnet wird (siehe die `@State`-Felder oben) – sequenziell statt über eine
    /// `TaskGroup`, da `HealthKitManager` nicht `Sendable` ist und diese lokalen Abfragen ohnehin schnell
    /// genug sind.
    private func loadOnDemandData() async {
        let manager = HealthKitManager.shared
        let todayStart = Calendar.current.startOfDay(for: Date())
        switch accent {
        case .weight:
            break
        case .steps, .calories:
            hourlySteps = (try? await manager.fetchHourlySteps(for: Date())) ?? []
            exerciseMinutes = (try? await manager.fetchExerciseMinutes(from: todayStart, to: Date())) ?? nil
            flightsClimbed = (try? await manager.fetchFlightsClimbed(from: todayStart, to: Date())) ?? nil
        }
    }

    private var header: some View {
        ZStack {
            VStack(spacing: 2) {
                Text(Self.dateFormatter.string(from: Date()).uppercased())
                    .font(AppPalette.font(11, .semibold))
                    .tracking(0.8)
                    .foregroundStyle(GoalCardPalette.textMuted)
                Text(accent.title)
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(GoalCardPalette.textPrimary)
            }
            HStack {
                IconCircleButton(systemImage: "chevron.left", accessibilityLabel: "Zurück") { dismiss() }
                Spacer()
                InfoButton(info: .goals, size: 44)
            }
        }
        .padding(.top, 4)
        .padding(.bottom, 4)
    }

    // MARK: Gewicht

    private var weightSummaryCard: some View {
        let monthComputed = trendComputed(recoveryHistory: recoveryHistory, keyPath: \.bodyWeightKg, range: .month)
        let target = goalsStore.targetWeightKg
        let start = monthComputed?.points.first?.value ?? currentWeightKg ?? target
        let remaining = abs((currentWeightKg ?? target) - target)
        let progress = weightGoalProgress(current: currentWeightKg, target: target)

        return VStack(alignment: .leading, spacing: 16) {
            Text("AKTUELL")
                .font(AppPalette.font(10.5, .semibold))
                .tracking(0.7)
                .foregroundStyle(GoalCardPalette.textMuted)

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(currentWeightKg.map { trendFormat($0, decimals: 1) } ?? "–")
                            .font(AppPalette.font(36, .heavy))
                            .foregroundStyle(GoalCardPalette.textPrimary)
                        Text("kg")
                            .font(AppPalette.font(15, .medium))
                            .foregroundStyle(GoalCardPalette.textMuted)
                    }
                    if let monthComputed, abs(monthComputed.delta) > 0.05 {
                        Text("\(monthComputed.delta > 0 ? "+" : "−")\(trendFormat(abs(monthComputed.delta), decimals: 1)) kg im letzten Monat")
                            .font(AppPalette.font(12.5, .medium))
                            .foregroundStyle(accent.bright)
                    }
                }
                Spacer()
                AccentRingView(progress: progress, accent: accent, diameter: 78, lineWidth: 9)
                    .overlay {
                        VStack(spacing: 0) {
                            Text("\(Int((progress * 100).rounded()))%")
                                .font(AppPalette.font(15, .heavy))
                                .foregroundStyle(GoalCardPalette.textPrimary)
                            Text("ZUM ZIEL")
                                .font(AppPalette.font(7.5, .semibold))
                                .tracking(0.4)
                                .foregroundStyle(GoalCardPalette.textMuted)
                        }
                    }
            }

            HStack(spacing: 10) {
                GoalStatTile(label: "START", value: trendFormat(start, decimals: 1) + " kg")
                GoalStatTile(label: "ZIEL", value: trendFormat(target, decimals: 1) + " kg", valueColor: accent.bright)
                GoalStatTile(label: "NOCH", value: trendFormat(remaining, decimals: 1) + " kg")
            }

            Button {
                weightInputText = currentWeightKg.map { trendFormat($0, decimals: 1) } ?? ""
                showingWeightEntry = true
            } label: {
                HStack(spacing: 6) {
                    if isSavingWeight {
                        ProgressView().tint(GoalCardPalette.background)
                    } else {
                        Image(systemName: "plus")
                    }
                    Text(isSavingWeight ? "Speichert…" : "Gewicht eintragen")
                }
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(GoalCardPalette.background)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(accent.buttonGradient, in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .disabled(isSavingWeight)
        }
        .goalGlassCard()
    }

    private var weightChartCard: some View {
        let computed = trendComputed(recoveryHistory: recoveryHistory, keyPath: \.bodyWeightKg, range: range)

        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Verlauf")
                    .font(AppPalette.font(17, .heavy))
                    .foregroundStyle(GoalCardPalette.textPrimary)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(TrendRange.allCases) { r in
                        Button { range = r } label: {
                            Text(r.label)
                                .font(AppPalette.font(11.5, .medium))
                                .foregroundStyle(r == range ? GoalCardPalette.textPrimary : GoalCardPalette.textMuted)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(r == range ? Color.white.opacity(0.1) : .clear, in: Capsule())
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
                .padding(3)
                .background(Color.white.opacity(0.05), in: Capsule())
            }

            if let computed {
                GoalWeightChartView(points: computed.points, goal: goalsStore.targetWeightKg, accent: accent)
                    .frame(height: 130)

                HStack {
                    ForEach(Array(computed.points.enumerated()), id: \.offset) { _, point in
                        Text(trendAxisLabel(for: point.date, range: range))
                            .font(AppPalette.font(10))
                            .foregroundStyle(GoalCardPalette.textMuted)
                            .frame(maxWidth: .infinity)
                    }
                }

                HStack(spacing: 10) {
                    GoalStatTile(
                        label: "VERÄNDERUNG",
                        value: (computed.delta > 0 ? "+" : computed.delta < 0 ? "−" : "±") + trendFormat(abs(computed.delta), decimals: 1) + " kg",
                        valueColor: accent.bright
                    )
                    GoalStatTile(label: "Ø SCHNITT", value: trendFormat(computed.avg, decimals: 1) + " kg")
                    GoalStatTile(label: "TIEFSTWERT", value: trendFormat(computed.min, decimals: 1) + " kg")
                }

                Text(abs(computed.delta) < 0.3
                    ? "Dein Gewicht ist in diesem Zeitraum stabil geblieben."
                    : "Dein Gewicht hat sich in diesem Zeitraum um \(trendFormat(abs(computed.delta), decimals: 1)) kg verändert.")
                    .font(AppPalette.font(13))
                    .foregroundStyle(GoalCardPalette.textMuted)
                    .lineSpacing(3)
            } else {
                Text("Noch nicht genug Daten für diesen Zeitraum.")
                    .font(AppPalette.font(13))
                    .foregroundStyle(GoalCardPalette.textMuted)
                    .padding(.vertical, 20)
                    .frame(maxWidth: .infinity)
            }
        }
        .goalGlassCard()
    }

    /// Editierbares Zielgewicht direkt in der Detailansicht (dieselbe Auf/Ab-Logik wie
    /// `APIKeySettingsSheet.GoalStepperRow`, hier bewusst separat statt einer geteilten Komponente, da nur
    /// ein einzelnes Feld benötigt wird).
    private var targetWeightCard: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous)
                    .fill(accent.tint)
                    .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).stroke(accent.tintBorder, lineWidth: 1))
                Image(systemName: "target")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accent.bright)
            }
            .frame(width: 32, height: 32)

            Text("Zielgewicht")
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(GoalCardPalette.textPrimary)

            Spacer()

            Button { goalsStore.adjustTargetWeight(by: -0.5) } label: { stepperIcon("minus") }
                .buttonStyle(PlayfulPressStyle())
            Text(trendFormat(goalsStore.targetWeightKg, decimals: 1) + " kg")
                .font(AppPalette.font(14.5, .semibold))
                .foregroundStyle(GoalCardPalette.textPrimary)
                .frame(minWidth: 66)
                .multilineTextAlignment(.center)
            Button { goalsStore.adjustTargetWeight(by: 0.5) } label: { stepperIcon("plus") }
                .buttonStyle(PlayfulPressStyle())
        }
        .goalGlassCard()
    }

    private func stepperIcon(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(GoalCardPalette.textPrimary)
            .frame(width: 26, height: 26)
            .background(Color.white.opacity(0.08), in: Circle())
    }

    /// Reverse-chronologische Liste aller Gewichtsmessungen mit Differenz zur jeweils vorherigen
    /// Messung – bewusst ohne Farbwertung (grün/rot), da Zunahme je nach individuellem Ziel gut oder
    /// schlecht sein kann.
    @ViewBuilder
    private var measurementsCard: some View {
        if !measurements.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                Text("Messungen")
                    .font(AppPalette.font(17, .heavy))
                    .foregroundStyle(GoalCardPalette.textPrimary)

                VStack(spacing: 0) {
                    ForEach(Array(measurements.prefix(10).enumerated()), id: \.offset) { index, entry in
                        let previous: Double? = index + 1 < measurements.count ? measurements[index + 1].weight : nil
                        let delta = previous.map { entry.weight - $0 }

                        HStack {
                            Text(Self.measurementDateFormatter.string(from: entry.date))
                                .font(AppPalette.font(13.5))
                                .foregroundStyle(GoalCardPalette.textMuted)
                            Spacer()
                            Text(trendFormat(entry.weight, decimals: 1) + " kg")
                                .font(AppPalette.font(14, .semibold))
                                .foregroundStyle(GoalCardPalette.textPrimary)
                            if let delta, abs(delta) > 0.05 {
                                Text("\(delta > 0 ? "+" : "−")\(trendFormat(abs(delta), decimals: 1))")
                                    .font(AppPalette.font(12, .medium))
                                    .foregroundStyle(GoalCardPalette.textMuted)
                                    .frame(minWidth: 44, alignment: .trailing)
                            }
                        }
                        .padding(.vertical, 9)

                        if index < min(measurements.count, 10) - 1 {
                            DashedDivider()
                        }
                    }
                }
            }
            .goalGlassCard()
        }
    }

    // MARK: Schritte (Wochenübersicht)

    private var stepsNote: String {
        guard let today = weeklySteps.last?.value else { return "" }
        let remaining = max(0, Double(goalsStore.targetSteps) - today)
        return remaining > 0
            ? "Dir fehlen noch \(Int(remaining.rounded())) Schritte bis zum Tagesziel."
            : "Tagesziel erreicht – weiter so!"
    }

    /// "von 10.000 Schritten" – Ziel als Bezugsgröße, analog zur Referenzvorlage.
    private var stepsSubtitle: String { "von \(goalsStore.targetSteps) Schritten" }
    @ViewBuilder
    private func weeklySummaryCard(points: [(date: Date, value: Double)], goal: Double?, decimals: Int, unit: String, subtitle: String) -> some View {
        let today = points.last?.value ?? 0
        let progress = ratioGoalProgress(current: today, target: goal ?? 0)

        VStack(alignment: .leading, spacing: 16) {
            Text("HEUTE")
                .font(AppPalette.font(10.5, .semibold))
                .tracking(0.7)
                .foregroundStyle(GoalCardPalette.textMuted)

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(trendFormat(today, decimals: decimals))
                            .font(AppPalette.font(36, .heavy))
                            .foregroundStyle(GoalCardPalette.textPrimary)
                        if !unit.isEmpty {
                            Text(unit)
                                .font(AppPalette.font(15, .medium))
                                .foregroundStyle(GoalCardPalette.textMuted)
                        }
                    }
                    if goal != nil {
                        Text(subtitle)
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(GoalCardPalette.textMuted)
                    }
                }
                Spacer()
                if goal != nil {
                    AccentRingView(progress: progress, accent: accent, diameter: 78, lineWidth: 9)
                        .overlay {
                            Text("\(Int((progress * 100).rounded()))%")
                                .font(AppPalette.font(15, .heavy))
                                .foregroundStyle(GoalCardPalette.textPrimary)
                        }
                }
            }
        }
        .goalGlassCard()
    }

    // MARK: Schritte (Aktivität/Serie/Statistik-Kacheln)

    /// "Aktivität"-Karte mit Tag/Woche/Monat-Umschalter: Tag zeigt Schritte pro Stunde
    /// (`HealthKitManager.fetchHourlySteps`), Woche/Monat als `WeeklyBarChartView`, im
    /// Monats-Modus mit wochenweise aufsummierten Werten.
    @ViewBuilder
    private var activityCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Aktivität")
                    .font(AppPalette.font(17, .heavy))
                    .foregroundStyle(GoalCardPalette.textPrimary)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(ActivityMode.allCases) { mode in
                        Button { activityMode = mode } label: {
                            Text(mode.rawValue)
                                .font(AppPalette.font(11.5, .medium))
                                .foregroundStyle(mode == activityMode ? GoalCardPalette.textPrimary : GoalCardPalette.textMuted)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(mode == activityMode ? Color.white.opacity(0.1) : .clear, in: Capsule())
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
                .padding(3)
                .background(Color.white.opacity(0.05), in: Capsule())
            }

            switch activityMode {
            case .day:
                if hourlySteps.contains(where: { $0.steps > 0 }) {
                    HourlyStepsChartView(points: hourlySteps, accent: accent)
                        .frame(height: 130)
                } else {
                    Text("Noch keine stündlichen Schrittdaten für heute.")
                        .font(AppPalette.font(13))
                        .foregroundStyle(GoalCardPalette.textMuted)
                        .padding(.vertical, 20)
                        .frame(maxWidth: .infinity)
                }
            case .week:
                WeeklyBarChartView(points: weeklySteps, goal: Double(goalsStore.targetSteps), accent: accent, decimals: 0)
                    .frame(height: 150)
            case .month:
                if monthlyStepBuckets.isEmpty {
                    Text("Noch nicht genug Daten für diesen Zeitraum.")
                        .font(AppPalette.font(13))
                        .foregroundStyle(GoalCardPalette.textMuted)
                        .padding(.vertical, 20)
                        .frame(maxWidth: .infinity)
                } else {
                    WeeklyBarChartView(
                        points: monthlyStepBuckets, goal: Double(goalsStore.targetSteps) * 7, accent: accent, decimals: 0,
                        labelFormatter: { Self.weekLabelFormatter.string(from: $0) }
                    )
                    .frame(height: 150)
                }
            }
        }
        .goalGlassCard()
    }

    /// Anzahl aufeinanderfolgender Tage mit erreichtem Schritteziel (siehe `currentStreak`).
    private var streakCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(accent.tint)
                Image(systemName: "flame.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(accent.bright)
            }
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 2) {
                Text(currentStreak == 1 ? "1 Tag in Folge" : "\(currentStreak) Tage in Folge")
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(GoalCardPalette.textPrimary)
                Text("Tagesziel von \(goalsStore.targetSteps) Schritten erreicht")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(GoalCardPalette.textMuted)
            }
            Spacer()
        }
        .goalGlassCard()
    }

    /// Distanz/Aktiv-Minuten/Etagen/Kalorien des Tages – Distanz und Kalorien liegen bereits im täglichen
    /// Verlauf (`StrainMetrics`), Aktiv-Minuten und Etagen sind auf Abruf geladene HealthKit-Werte.
    private var stepsStatTileRow: some View {
        let distanceKm = (strainHistory.last?.totalDistance ?? 0) / 1000
        let kcal = strainHistory.last?.activeEnergyBurned ?? 0

        return HStack(spacing: 10) {
            GoalStatTile(label: "DISTANZ", value: trendFormat(distanceKm, decimals: 1) + " km")
            GoalStatTile(label: "AKTIV", value: exerciseMinutes.map { "\(Int($0.rounded())) min" } ?? "–")
            GoalStatTile(label: "ETAGEN", value: flightsClimbed.map { "\(Int($0.rounded()))" } ?? "–")
            GoalStatTile(label: "KCAL", value: "\(Int(kcal.rounded()))")
        }
    }

    /// Grobe Plausibilitätsprüfung (20-300 kg) statt eines Fehlers erst beim HealthKit-Schreibversuch –
    /// Tippfehler wie "725" statt "72,5" landen so nicht als Ausreißer im Gewichtsverlauf/in Health.
    private func saveWeightInput() {
        let normalized = weightInputText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let value = Double(normalized), value >= 20, value <= 300 else { return }
        isSavingWeight = true
        Task {
            await onSaveWeight(value)
            isSavingWeight = false
        }
    }
}

/// Einfacher Flächen-/Linien-Chart für den Gewichtsverlauf in `GoalDetailView` mit gestrichelter
/// Ziellinie.
private struct GoalWeightChartView: View {
    let points: [(date: Date, value: Double)]
    let goal: Double
    let accent: GoalCardPalette.Accent

    /// Per Finger-Drag ausgewählter Punkt.
    @State private var hoverIndex: Int?

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMM"
        return formatter
    }()

    private var values: [Double] { points.map(\.value) }

    private var bounds: (lo: Double, hi: Double) {
        let allValues = values + [goal]
        let minV = allValues.min() ?? 0
        let maxV = allValues.max() ?? 1
        let span = maxV - minV == 0 ? 1 : maxV - minV
        let padding = span * 0.18
        return (minV - padding, maxV + padding)
    }

    private func point(_ index: Int, size: CGSize) -> CGPoint {
        let (lo, hi) = bounds
        let x = size.width * CGFloat(index) / CGFloat(max(values.count - 1, 1))
        let denom = hi - lo == 0 ? 1 : hi - lo
        let y = size.height * (1 - CGFloat((values[index] - lo) / denom))
        return CGPoint(x: x, y: y)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size

            ZStack(alignment: .topLeading) {
                Canvas { context, canvasSize in
                    guard values.count >= 2 else { return }
                    let (lo, hi) = bounds
                    let denom = hi - lo == 0 ? 1 : hi - lo
                    let goalY = canvasSize.height * (1 - CGFloat((goal - lo) / denom))

                    var goalLine = Path()
                    goalLine.move(to: CGPoint(x: 0, y: goalY))
                    goalLine.addLine(to: CGPoint(x: canvasSize.width, y: goalY))
                    context.stroke(goalLine, with: .color(GoalCardPalette.textFaint), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))

                    var linePath = Path()
                    var areaPath = Path()
                    areaPath.move(to: CGPoint(x: 0, y: canvasSize.height))
                    for i in 0..<values.count {
                        let p = point(i, size: canvasSize)
                        if i == 0 { linePath.move(to: p) } else { linePath.addLine(to: p) }
                        areaPath.addLine(to: p)
                    }
                    areaPath.addLine(to: CGPoint(x: canvasSize.width, y: canvasSize.height))
                    areaPath.closeSubpath()

                    context.fill(areaPath, with: .color(accent.bright.opacity(0.16)))
                    context.stroke(linePath, with: .color(accent.bright), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                    // Größerer Kreis in Hintergrundfarbe zuerst, kleinerer Punkt in der Akzentfarbe darüber
                    // – beim Ziehen an der aktuell berührten Stelle, sonst am
                    // letzten (aktuellsten) Punkt.
                    if let hoverIndex, values.indices.contains(hoverIndex) {
                        let hp = point(hoverIndex, size: canvasSize)
                        var guideLine = Path()
                        guideLine.move(to: CGPoint(x: hp.x, y: 0))
                        guideLine.addLine(to: CGPoint(x: hp.x, y: canvasSize.height))
                        context.stroke(guideLine, with: .color(GoalCardPalette.textFaint.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                        context.fill(Path(ellipseIn: CGRect(x: hp.x - 6, y: hp.y - 6, width: 12, height: 12)), with: .color(GoalCardPalette.background))
                        context.fill(Path(ellipseIn: CGRect(x: hp.x - 5, y: hp.y - 5, width: 10, height: 10)), with: .color(accent.bright))
                    } else {
                        let last = point(values.count - 1, size: canvasSize)
                        context.fill(Path(ellipseIn: CGRect(x: last.x - 5, y: last.y - 5, width: 10, height: 10)), with: .color(GoalCardPalette.background))
                        context.fill(Path(ellipseIn: CGRect(x: last.x - 4, y: last.y - 4, width: 8, height: 8)), with: .color(accent.bright))
                    }
                }

                if let hoverIndex, points.indices.contains(hoverIndex) {
                    tooltip(for: hoverIndex, size: size)
                }
            }
            .appHaptic(.selection, trigger: hoverIndex)
            .contentShape(Rectangle())
            .scrubGesture { location in
                guard values.count >= 2, size.width > 0 else { return }
                let fraction = Statistics.clamp(Double(location.x / size.width), 0, 1)
                let index = Int((fraction * Double(values.count - 1)).rounded())
                if hoverIndex != index {
                    hoverIndex = index
                }
            } onEnd: {
                withAnimation(.playfulQuick) {
                    hoverIndex = nil
                }
            }
        }
    }

    @ViewBuilder
    private func tooltip(for index: Int, size: CGSize) -> some View {
        let entry = points[index]
        let anchor = point(index, size: size)

        VStack(alignment: .leading, spacing: 1) {
            Text(Self.dateFormatter.string(from: entry.date))
                .font(AppPalette.font(9.5, .semibold))
                .foregroundStyle(GoalCardPalette.textMuted)
            Text(trendFormat(entry.value, decimals: 1) + " kg")
                .font(AppPalette.font(12, .bold))
                .foregroundStyle(accent.bright)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(GoalCardPalette.background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))
        .fixedSize()
        .position(x: min(max(anchor.x, 34), max(size.width - 34, 34)), y: max(anchor.y - 24, 16))
        .allowsHitTesting(false)
    }
}

/// Balkendiagramm für die Wochenübersicht (Schritte/Kalorien) in `GoalDetailView`: ein Balken pro Tag,
/// gestrichelte Ziellinie. Bewusst kein Linien-Chart wie beim Gewicht – Tageswerte gegen ein festes
/// Tagesziel lassen sich als Balken intuitiver vergleichen als als Linie.
private struct WeeklyBarChartView: View {
    let points: [(date: Date, value: Double)]
    let goal: Double?
    let accent: GoalCardPalette.Accent
    let decimals: Int
    /// Ersetzt das Standard-Wochentagskürzel unter den Balken, z.B. für den "Monat"-Modus der
    /// "Aktivität"-Karte (dort steht das Startdatum jeder Wochen-Kachel statt eines Wochentags).
    var labelFormatter: ((Date) -> String)? = nil

    /// Per Finger-Drag ausgewählter Balken (analog `GoalWeightChartView`) – ohne
    /// Berührung ist standardmäßig der letzte (aktuellste) Balken hervorgehoben.
    @State private var hoverIndex: Int?

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE"
        return formatter
    }()

    private static let tooltipDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EEEE"
        return formatter
    }()

    private var maxValue: Double {
        max(points.map(\.value).max() ?? 0, goal ?? 0, 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                let size = proxy.size
                // 18pt oben für die kleinen Wert-Labels über den Balken reserviert, damit die
                // gestrichelte Ziellinie sich exakt auf die tatsächliche Balkenhöhe bezieht (die Balken
                // selbst sind unten an der ganzen Canvas ausgerichtet, nicht an diesem Teilbereich).
                let barAreaHeight = max(size.height - 18, 1)
                ZStack(alignment: .bottom) {
                    if let goal, goal > 0 {
                        let y = size.height - barAreaHeight * CGFloat(goal / maxValue)
                        Path { path in
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: size.width, y: y))
                        }
                        .stroke(GoalCardPalette.textFaint, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    }
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                            let fraction = maxValue > 0 ? point.value / maxValue : 0
                            let isHighlighted = hoverIndex.map { $0 == index } ?? (index == points.count - 1)
                            VStack(spacing: 4) {
                                Text(point.value > 0 ? trendFormat(point.value, decimals: decimals) : "")
                                    .font(AppPalette.font(9, .medium))
                                    .foregroundStyle(GoalCardPalette.textMuted)
                                    .fixedSize()
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(isHighlighted ? AnyShapeStyle(accent.gradient) : AnyShapeStyle(accent.bright.opacity(0.35)))
                                    .frame(height: max(barAreaHeight * CGFloat(fraction), point.value > 0 ? 3 : 0))
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }

                    if let hoverIndex, points.indices.contains(hoverIndex) {
                        tooltip(for: hoverIndex, size: size)
                    }
                }
                .appHaptic(.selection, trigger: hoverIndex)
                .contentShape(Rectangle())
                .scrubGesture { location in
                    guard !points.isEmpty, size.width > 0 else { return }
                    let fraction = Statistics.clamp(Double(location.x / size.width), 0, 1)
                    let index = min(points.count - 1, Int(fraction * Double(points.count)))
                    if hoverIndex != index {
                        hoverIndex = index
                    }
                } onEnd: {
                    withAnimation(.playfulQuick) {
                        hoverIndex = nil
                    }
                }
            }

            HStack(spacing: 10) {
                ForEach(Array(points.enumerated()), id: \.offset) { index, point in
                    Text(labelFormatter?(point.date) ?? Self.dayFormatter.string(from: point.date))
                        .font(AppPalette.font(10, hoverIndex == index ? .bold : .regular))
                        .foregroundStyle(hoverIndex == index ? GoalCardPalette.textPrimary : GoalCardPalette.textMuted)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }

    @ViewBuilder
    private func tooltip(for index: Int, size: CGSize) -> some View {
        let entry = points[index]
        let slot = size.width / CGFloat(points.count)
        let anchorX = slot * (CGFloat(index) + 0.5)

        VStack(alignment: .leading, spacing: 1) {
            Text(labelFormatter == nil ? Self.tooltipDateFormatter.string(from: entry.date) : Self.dayFormatter.string(from: entry.date))
                .font(AppPalette.font(9.5, .semibold))
                .foregroundStyle(GoalCardPalette.textMuted)
            Text(trendFormat(entry.value, decimals: decimals))
                .font(AppPalette.font(12, .bold))
                .foregroundStyle(accent.bright)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(GoalCardPalette.background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))
        .fixedSize()
        .position(x: min(max(anchorX, 34), max(size.width - 34, 34)), y: 16)
        .allowsHitTesting(false)
    }
}

/// Schmales Balkendiagramm für Schritte pro Stunde (Tag-Modus der "Aktivität"-Karte, siehe
/// `HealthKitManager.fetchHourlySteps`) – bewusst ein eigener, einfacherer Chart statt einer
/// Wiederverwendung von `WeeklyBarChartView` (24 statt 7 Balken, keine Ziellinie/Wert-Labels nötig).
private struct HourlyStepsChartView: View {
    let points: [(hour: Int, steps: Double)]
    let accent: GoalCardPalette.Accent

    /// Per Finger-Drag ausgewählte Stunde (analog `WeeklyBarChartView`).
    @State private var hoverIndex: Int?

    private var maxValue: Double { max(points.map(\.steps).max() ?? 0, 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { proxy in
                let size = proxy.size
                ZStack(alignment: .bottom) {
                    HStack(alignment: .bottom, spacing: 2) {
                        ForEach(Array(points.enumerated()), id: \.offset) { index, entry in
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(AnyShapeStyle(
                                    hoverIndex == index ? accent.bright : accent.bright.opacity(entry.steps > 0 ? 0.75 : 0.12)
                                ))
                                .frame(height: max(size.height * CGFloat(entry.steps / maxValue), entry.steps > 0 ? 2 : 1))
                        }
                    }
                    .frame(height: size.height, alignment: .bottom)

                    if let hoverIndex, points.indices.contains(hoverIndex) {
                        tooltip(for: hoverIndex, size: size)
                    }
                }
                .appHaptic(.selection, trigger: hoverIndex)
                .contentShape(Rectangle())
                .scrubGesture { location in
                    guard !points.isEmpty, size.width > 0 else { return }
                    let fraction = Statistics.clamp(Double(location.x / size.width), 0, 1)
                    let index = min(points.count - 1, Int(fraction * Double(points.count)))
                    if hoverIndex != index {
                        hoverIndex = index
                    }
                } onEnd: {
                    withAnimation(.playfulQuick) {
                        hoverIndex = nil
                    }
                }
            }
            HStack {
                ForEach([0, 6, 12, 18], id: \.self) { hour in
                    Text("\(hour) Uhr")
                        .font(AppPalette.font(10))
                        .foregroundStyle(GoalCardPalette.textMuted)
                    if hour != 18 { Spacer() }
                }
            }
        }
    }

    @ViewBuilder
    private func tooltip(for index: Int, size: CGSize) -> some View {
        let entry = points[index]
        let slot = size.width / CGFloat(points.count)
        let anchorX = slot * (CGFloat(index) + 0.5)

        VStack(alignment: .leading, spacing: 1) {
            Text("\(entry.hour):00 Uhr")
                .font(AppPalette.font(9.5, .semibold))
                .foregroundStyle(GoalCardPalette.textMuted)
            Text("\(Int(entry.steps.rounded())) Schritte")
                .font(AppPalette.font(12, .bold))
                .foregroundStyle(accent.bright)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(GoalCardPalette.background, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color.white.opacity(0.12), lineWidth: 1))
        .fixedSize()
        .position(x: min(max(anchorX, 34), max(size.width - 34, 34)), y: 16)
        .allowsHitTesting(false)
    }
}

#Preview("Ziele") {
    ZStack {
        GoalCardPalette.background.ignoresSafeArea()
        TrendCard(
            recoveryHistory: [], strainHistory: [], userProfile: .default,
            goalsStore: FitnessGoalsStore(),
            onSaveWeight: { _ in }, onOpenNutrition: {}
        )
        .padding()
    }
}

#Preview("Vitalzeichen") {
    VitalzeichenCard(recoveryHistory: [])
        .padding()
        .background(AppPalette.bgApp)
}
