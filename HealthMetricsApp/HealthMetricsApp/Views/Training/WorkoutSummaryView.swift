import SwiftUI
import UIKit

/// Vela · Abschluss: Zeitraum, Ergebnis-Zeile (Bestwert/Ziel in Tide), Hauptwert groß, Titel; Werte in drei
/// Spalten ohne Kacheln, Route in Zonenfarben (zeichnet sich Segment für Segment), Zeit in Zonen, Kilometer bzw.
/// Runden, Übungen, AyriAI-Einordnung, danach RPE, Notiz, Wochenziel und unten "Training sichern".
struct WorkoutSummaryView: View {
    @ObservedObject var controller: ActiveWorkoutController
    @ObservedObject var store: TrainingAvatarStore
    @ObservedObject var goalsStore: FitnessGoalsStore

    @State private var orbShown = false
    @State private var revealed = false
    @State private var routeStart: Date?
    @State private var routeFinished = false
    @State private var assessment: String?
    @State private var confirmDiscard = false
    @State private var askShortDiscard = false
    @State private var distanceText = ""
    @State private var wattsText = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var body: some View {
        if let workout = controller.workout, let stats = controller.summaryStats() {
            content(workout, stats: stats)
        } else {
            Color.clear
        }
    }

    private func content(_ workout: ActiveWorkout, stats: WorkoutSummaryStats) -> some View {
        let records = stats.records(store: store)
        return ZStack(alignment: .top) {
            VelaColor.bgBase.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: VelaSpace.s6) {
                    hero(workout, stats: stats, records: records)
                    statsGrid(workout, stats: stats)
                    if workout.mode == .outdoor, workout.route.count > 1 { routeCard(workout) }
                    if stats.zoneDurations.reduce(0, +) > 60 { zonesSection(stats) }
                    if !workout.splits.isEmpty { splitsSection(workout, stats: stats) }
                    if !stats.roundPeaks.isEmpty { roundsSection(stats) }
                    if workout.isStrength {
                        if workout.heartRate.count > 1 { strengthTimeline(workout) }
                        exerciseList(workout, stats: stats)
                    }
                    if stats.calories >= 400 { nutritionHint(stats) }
                    correctionCard(workout)
                    assessmentRow
                    rpeSection(workout)
                    noteSection(workout)
                    goalToggle(workout)
                    Button("Training verwerfen") { confirmDiscard = true }
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.statusCritical)
                        .frame(maxWidth: .infinity, minHeight: VelaLayout.hitTarget)
                        .buttonStyle(.plain)
                }
                .padding(.horizontal, VelaLayout.margin)
                .padding(.top, VelaSpace.s5)
                .padding(.bottom, VelaSpace.s6)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button { controller.save(store: store) } label: {
                Text("Training sichern")
            }
            .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
            .padding(.horizontal, VelaLayout.margin)
            .padding(.top, VelaSpace.s3)
            .padding(.bottom, VelaSpace.s2)
            .background(VelaColor.bgBase.ignoresSafeArea())
        }
        .onAppear {
            if stats.activeSeconds < 60 { askShortDiscard = true }
            distanceText = workout.correctedDistanceKm.map { TrainingMath.decimal($0, 2) } ?? ""
            wattsText = workout.watts.map(String.init) ?? ""
            withAnimation(reduceMotion ? .easeInOut(duration: VelaMotion.fast) : VelaMotion.standard(VelaMotion.slow)) { orbShown = true }
            withAnimation(VelaMotion.standard(VelaMotion.reveal).delay(0.2)) { revealed = true }
            routeStart = Date().addingTimeInterval(0.4)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(3600))
                routeFinished = true
            }
        }
        .task {
            assessment = await ActiveWorkoutController.assessment(for: stats)
        }
        .alert("Verwerfen?", isPresented: $askShortDiscard) {
            Button("Verwerfen", role: .destructive) { controller.discard() }
            Button("Trotzdem sichern", role: .cancel) {}
        } message: {
            Text("Die Einheit war kürzer als eine Minute.")
        }
        .confirmationDialog("Training verwerfen?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Verwerfen", role: .destructive) { controller.discard() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Die Aufzeichnung wird gelöscht und nicht gesichert.")
        }
    }

    // MARK: Ernährung (Teil 16)

    /// Bei hohem Verbrauch: "Heute 650 kcal verbrannt – Protein-Ziel im Blick".
    private func nutritionHint(_ stats: WorkoutSummaryStats) -> some View {
        let dayKey = NutritionStore.dayKey(for: Date())
        let goals = NutritionGoals.shared
        let targets = goals.targets(on: dayKey)
        let eaten = NutritionStore.shared.totals(on: dayKey)
        let proteinLeft = max(0, targets.protein - eaten.protein)
        var text = "Heute **\(Int(stats.calories.rounded())) kcal** verbrannt – Protein-Ziel im Blick"
        if proteinLeft >= 10 {
            text += ": noch **\(Int(proteinLeft.rounded())) g** offen."
        } else {
            text += " – das passt schon."
        }
        if goals.settings.creditTraining {
            text += " Dein Kalorienbudget steigt heute entsprechend."
        }
        return HStack(alignment: .top, spacing: VelaSpace.s3) {
            VelaIcon(name: .bowl, size: 20)
                .foregroundStyle(VelaColor.textSecondary)
                .accessibilityHidden(true)
            Text(PremiumFormat.markdown(text))
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(VelaSpace.s4)
        .velaSurface()
    }

    // MARK: Kopf

    /// Zeitraum, Ergebnis-Zeile (Bestwert/Ziel in Tide), Hauptwert groß, Titel und Satz; Bestwerte als Badges.
    private func hero(_ workout: ActiveWorkout, stats: WorkoutSummaryStats, records: [String]) -> some View {
        let end = workout.endedAt ?? Date()
        let range = Self.timeFormatter.string(from: workout.startedAt) + "–" + Self.timeFormatter.string(from: end)
        let strong = stats.goalReached || !records.isEmpty
        let resultLine: String? = records.first.map { "Neuer Bestwert · " + $0 } ?? (stats.goalReached ? "Ziel erreicht" : nil)
        let main: (value: String, unit: String?) = Self.mainValue(stats)
        var subtitle: [String] = []
        if stats.distanceKm != nil { subtitle.append("in \(TrainingMath.clock(stats.activeSeconds))") }
        if workout.isStrength { subtitle.append("\(stats.setCount) Sätze") }
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            Text("Abgeschlossen · " + range)
                .font(VelaFont.labelRegular)
                .monospacedDigit()
                .foregroundStyle(VelaColor.textSecondary)
            if let resultLine {
                Text(resultLine)
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.stateHighText)
                    .padding(.top, VelaSpace.s3)
            }
            HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s2) {
                Text(main.value)
                    .font(VelaFont.displayXL)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let unit = main.unit {
                    Text(unit)
                        .font(VelaFont.titleM)
                        .foregroundStyle(VelaColor.textSecondary)
                }
            }
            .scaleEffect(orbShown ? 1 : 0.96, anchor: .leading)
            .opacity(orbShown ? 1 : 0)
            Text(TrainingMath.summaryTitle(type: workout.type, strong: strong, zoneDurations: stats.zoneDurations)
                 + (subtitle.isEmpty ? "" : " · " + subtitle.joined(separator: " · ")))
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if records.count > 1 {
                FlowLayout(spacing: VelaSpace.s2, lineSpacing: VelaSpace.s2) {
                    ForEach(records.dropFirst(), id: \.self) { record in
                        VelaBadge(.highlight(record))
                    }
                }
                .padding(.top, VelaSpace.s1)
            }
            Text(([workout.title, workout.modeLabel] as [String?]).compactMap { $0 }.joined(separator: " · "))
                .font(VelaFont.titleM)
                .foregroundStyle(VelaColor.textPrimary)
                .padding(.top, VelaSpace.s4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Hauptwert: Distanz, sonst Volumen (Kraft), sonst Zeit.
    private static func mainValue(_ stats: WorkoutSummaryStats) -> (value: String, unit: String?) {
        if let km = stats.distanceKm { return (value: TrainingMath.decimal(km, 2), unit: "km") }
        if stats.volume > 0 { return (value: groupedNumber.string(from: NSNumber(value: stats.volume)) ?? "0", unit: "kg") }
        return (value: TrainingMath.clock(stats.activeSeconds), unit: nil)
    }

    private static let groupedNumber: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    // MARK: Route

    private func routeCard(_ workout: ActiveWorkout) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: routeDone)) { context in
                RouteCanvas(route: workout.route, maxHeartRate: controller.maxHeartRate, progress: routeProgress(context.date))
            }
            .frame(height: 230)
            HStack(spacing: VelaSpace.s1) {
                ForEach(0..<5, id: \.self) { index in
                    Capsule().fill(TrainingStyle.zoneColors[index]).frame(width: 18, height: 4)
                }
                Spacer()
                Text("Farbe = Pulszone")
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
            }
        }
        .padding(VelaSpace.s3)
        .velaSurface()
    }

    private var routeDone: Bool { reduceMotion || routeFinished }

    private func routeProgress(_ now: Date) -> Double {
        guard !reduceMotion, let routeStart else { return 1 }
        return min(max(now.timeIntervalSince(routeStart) / 3, 0), 1)
    }

    // MARK: Werte

    private struct Tile: Identifiable {
        let label: String
        let value: String
        let unit: String?
        var color: Color = VelaColor.textPrimary
        var id: String { label }
    }

    private func tileData(_ workout: ActiveWorkout, stats: WorkoutSummaryStats) -> [Tile] {
        var tiles = [Tile(label: "Dauer", value: TrainingMath.clock(stats.activeSeconds), unit: nil)]
        if workout.isStrength {
            tiles.append(Tile(label: "Volumen", value: "\(Int(stats.volume.rounded()))", unit: "kg"))
            tiles.append(Tile(label: "Sätze", value: "\(stats.setCount)", unit: nil))
            tiles.append(Tile(label: "Wdh.", value: "\(stats.reps)", unit: nil))
        }
        if let km = stats.distanceKm { tiles.append(Tile(label: "Distanz", value: TrainingMath.decimal(km, 2), unit: "km")) }
        if let pace = stats.averagePace { tiles.append(Tile(label: "Ø Pace", value: TrainingMath.pace(pace), unit: "/km")) }
        if let speed = stats.averageSpeed { tiles.append(Tile(label: "Ø Tempo", value: TrainingMath.decimal(speed, 1), unit: "km/h")) }
        if let per100 = stats.pacePer100 { tiles.append(Tile(label: "Pace /100 m", value: TrainingMath.pace(per100 * 10), unit: nil)) }
        if workout.type == .schwimmen { tiles.append(Tile(label: "Bahnen", value: "\(workout.poolLaps)", unit: nil)) }
        if let avg = stats.avgHeartRate { tiles.append(Tile(label: "Ø Puls", value: "\(Int(avg.rounded()))", unit: "bpm")) }
        if let max = stats.maxHeartRate { tiles.append(Tile(label: "Max Puls", value: "\(Int(max))", unit: "bpm")) }
        if workout.type.showsCalories || workout.isStrength, stats.calories > 0 {
            tiles.append(Tile(label: "Kalorien", value: "\(Int(stats.calories.rounded()))", unit: "kcal"))
        }
        if workout.mode == .outdoor, workout.elevationGain > 0 { tiles.append(Tile(label: "Höhe", value: "↑ \(Int(workout.elevationGain.rounded()))", unit: "m")) }
        if let cadence = stats.cadence, cadence > 0 { tiles.append(Tile(label: "Kadenz", value: "\(cadence)", unit: "spm")) }
        if workout.type == .gehen, workout.steps > 0 { tiles.append(Tile(label: "Schritte", value: "\(workout.steps)", unit: nil)) }
        if let drop = workout.recoveryDrop { tiles.append(Tile(label: "Erholung", value: "−\(drop)", unit: "bpm/min", color: VelaColor.stateHighText)) }
        return tiles
    }

    /// Drei Spalten, zwischen den Reihen eine Linie (keine Kacheln).
    private func statsGrid(_ workout: ActiveWorkout, stats: WorkoutSummaryStats) -> some View {
        let tiles = tileData(workout, stats: stats)
        let rows = stride(from: 0, to: tiles.count, by: 3).map { Array(tiles[$0..<min($0 + 3, tiles.count)]) }
        return VStack(spacing: 0) {
            Rectangle().fill(VelaColor.borderSubtle).frame(height: 1)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(alignment: .top, spacing: VelaSpace.s3) {
                    ForEach(row) { tile in
                        statCell(tile)
                    }
                    ForEach(0..<(3 - row.count), id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                    }
                }
                .padding(.vertical, VelaSpace.s4)
                Rectangle().fill(VelaColor.borderSubtle).frame(height: 1)
            }
        }
    }

    private func statCell(_ tile: Tile) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s1) {
            Text(tile.label)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(revealed ? tile.value : "0")
                    .font(VelaFont.titleL)
                    .monospacedDigit()
                    .foregroundStyle(tile.color)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unit = tile.unit {
                    Text(unit)
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Zonen

    /// Zeit in Zonen: ein Balken aus fünf Abschnitten (Breite nach Zeit), darunter je Zone die Minuten.
    private func zonesSection(_ stats: WorkoutSummaryStats) -> some View {
        let total = max(stats.zoneDurations.reduce(0, +), 1)
        let longest = stats.zoneDurations.firstIndex(of: stats.zoneDurations.max() ?? 0)
        return VStack(alignment: .leading, spacing: VelaSpace.s3) {
            Text("Zeit in Zonen")
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.textSecondary)
                .accessibilityAddTraits(.isHeader)
            GeometryReader { proxy in
                let usable = proxy.size.width - 4 * 4
                HStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { index in
                        let share = stats.zoneDurations[index] / total
                        if share > 0 {
                            Capsule()
                                .fill(TrainingStyle.zoneColors[index])
                                .frame(width: max(6, usable * CGFloat(share)), height: 12)
                                .scaleEffect(x: revealed ? 1 : 0, anchor: .leading)
                                .animation(VelaMotion.standard(VelaMotion.slow).delay(0.3 + Double(index) * 0.08), value: revealed)
                        }
                    }
                }
            }
            .frame(height: 12)
            .accessibilityHidden(true)
            VStack(spacing: VelaSpace.s2) {
                ForEach(0..<5, id: \.self) { index in
                    let minutes = Int((stats.zoneDurations[index] / 60).rounded())
                    HStack(spacing: VelaSpace.s2) {
                        RoundedRectangle(cornerRadius: 2).fill(TrainingStyle.zoneColors[index]).frame(width: 8, height: 8)
                        Text("Zone \(index + 1) · \(TrainingStyle.zoneNames[index])")
                            .font(index == longest ? VelaFont.label : VelaFont.labelRegular)
                            .foregroundStyle(index == longest ? VelaColor.textPrimary : VelaColor.textSecondary)
                        Spacer()
                        Text("\(minutes) min")
                            .font(VelaFont.labelRegular)
                            .monospacedDigit()
                            .foregroundStyle(minutes == 0 ? VelaColor.textTertiary : VelaColor.textPrimary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    // MARK: Splits

    private func splitsSection(_ workout: ActiveWorkout, stats: WorkoutSummaryStats) -> some View {
        let fastestPace = workout.splits.map(\.pace).min() ?? 1
        let isPace = workout.type.usesPace
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: workout.type == .rad ? "5-km-Abschnitte" : "Kilometer",
                             trailing: isPace ? "Pace · Puls · Höhe" : "km/h · Puls · Höhe")
            VStack(spacing: VelaSpace.s3) {
                ForEach(workout.splits) { split in
                    let fastest = split.index == stats.fastestSplitIndex
                    HStack(spacing: VelaSpace.s3) {
                        Text("\(Int((Double(split.index) * split.meters / 1000).rounded()))")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textTertiary)
                            .frame(width: 24, alignment: .leading)
                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                Capsule().fill(VelaColor.bgPressed)
                                Capsule()
                                    .fill(fastest ? VelaColor.accentRecovery : VelaColor.dataNeutral)
                                    .frame(width: proxy.size.width * CGFloat(min(1, fastestPace / max(split.pace, 1))))
                                    .scaleEffect(x: revealed ? 1 : 0, anchor: .leading)
                                    .animation(VelaMotion.standard(VelaMotion.slow).delay(0.2 + Double(split.index) * 0.05), value: revealed)
                            }
                        }
                        .frame(height: 8)
                        Text(isPace ? TrainingMath.pace(split.pace) : TrainingMath.decimal(split.meters / split.seconds * 3.6, 1))
                            .font(fastest ? VelaFont.label : VelaFont.labelRegular)
                            .monospacedDigit()
                            .foregroundStyle(fastest ? VelaColor.stateHighText : VelaColor.textPrimary)
                            .frame(width: 52, alignment: .trailing)
                        Text(split.avgBPM.map(String.init) ?? "–")
                            .font(VelaFont.labelRegular)
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textSecondary)
                            .frame(width: 36, alignment: .trailing)
                        Text(split.elevation.map { "\($0 >= 0 ? "+" : "−")\(Int(abs($0).rounded())) m" } ?? "–")
                            .font(VelaFont.caption)
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textTertiary)
                            .frame(width: 48, alignment: .trailing)
                    }
                }
            }
            .padding(VelaSpace.s4)
            .velaSurface()
        }
    }

    private func roundsSection(_ stats: WorkoutSummaryStats) -> some View {
        let peaks = stats.roundPeaks
        let top = Double(peaks.max() ?? 1)
        let highest = peaks.firstIndex(of: peaks.max() ?? 0)
        return VStack(alignment: .leading, spacing: VelaSpace.s3) {
            Text("Puls je Runde")
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.textSecondary)
            HStack(alignment: .bottom, spacing: VelaSpace.s2) {
                ForEach(Array(peaks.enumerated()), id: \.offset) { index, peak in
                    VStack(spacing: VelaSpace.s1) {
                        RoundedRectangle(cornerRadius: VelaRadius.xs, style: .continuous)
                            .fill(index == highest ? VelaColor.accentStrain : VelaColor.dataNeutral)
                            .frame(height: max(8, 80 * CGFloat(Double(peak) / top)))
                            .scaleEffect(y: revealed ? 1 : 0, anchor: .bottom)
                            .animation(VelaMotion.standard(VelaMotion.slow).delay(0.2 + Double(index) * 0.05), value: revealed)
                        Text("\(peak)")
                            .font(index == highest ? VelaFont.label : VelaFont.labelRegular)
                            .monospacedDigit()
                            .foregroundStyle(index == highest ? VelaColor.textPrimary : VelaColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Runde \(index + 1), Spitze \(peak) bpm")
                }
            }
        }
    }

    // MARK: Kraft

    private func strengthTimeline(_ workout: ActiveWorkout) -> some View {
        let spans = workout.exercises.flatMap(\.sets).compactMap { set -> (start: Date, end: Date)? in
            guard set.isDone, let start = set.startedAt, let end = set.completedAt else { return nil }
            return (start: start, end: end)
        }
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: "Puls & Sätze", trailing: "Felder = Sätze")
            HeartRateLine(points: workout.heartRate, spans: spans, now: workout.endedAt ?? Date())
                .frame(height: 110)
                .padding(VelaSpace.s4)
                .velaSurface()
        }
    }

    private func exerciseList(_ workout: ActiveWorkout, stats: WorkoutSummaryStats) -> some View {
        let recordNames = stats.recordExercises(store: store)
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: "Übungen")
            VStack(spacing: 0) {
                ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { index, exercise in
                    if index > 0 { VelaListDivider() }
                    HStack(spacing: VelaSpace.s3) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exercise.name)
                                .font(VelaFont.bodyL)
                                .foregroundStyle(VelaColor.textPrimary)
                            Text(Self.setsText(exercise))
                                .font(VelaFont.caption)
                                .monospacedDigit()
                                .foregroundStyle(VelaColor.textSecondary)
                                .lineLimit(2)
                        }
                        Spacer()
                        if recordNames.contains(exercise.name) {
                            VelaBadge(.highlight("Bestwert"))
                        }
                    }
                    .padding(.horizontal, VelaSpace.s4)
                    .padding(.vertical, VelaSpace.s3)
                    .frame(minHeight: 60)
                    .accessibilityElement(children: .combine)
                }
            }
            .velaSurface()
        }
    }

    private static func setsText(_ exercise: WorkoutExerciseInput) -> String {
        let done = exercise.sets.filter(\.isDone)
        guard !done.isEmpty else { return "nicht gemacht" }
        return done.map { set in
            let kg = set.kg ?? 0
            return kg > 0 ? "\(TrainingMath.kgText(kg)) × \(set.reps ?? 0)" : "\(set.reps ?? 0)"
        }.joined(separator: " · ")
    }

    // MARK: Korrekturen

    @ViewBuilder
    private func correctionCard(_ workout: ActiveWorkout) -> some View {
        if workout.mode == .treadmill || workout.mode == .indoor {
            VStack(alignment: .leading, spacing: VelaSpace.s3) {
                Text(workout.mode == .treadmill ? "Distanz vom Laufband" : "Werte vom Rad (optional)")
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                Text(workout.mode == .treadmill
                     ? "Geschätzt: \(TrainingMath.decimal(workout.distanceMeters / 1000, 2)) km. Trag den Wert vom Gerät ein, die Pace wird neu berechnet."
                     : "Distanz und Watt vom Gerät nachtragen.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: VelaSpace.s3) {
                    correctionField("km", text: $distanceText, keyboard: .decimalPad) { value in
                        let km = Double(value.replacingOccurrences(of: ",", with: "."))
                        controller.update { $0.correctedDistanceKm = km.flatMap { $0 > 0 ? $0 : nil } }
                    }
                    if workout.mode == .indoor {
                        correctionField("Watt", text: $wattsText, keyboard: .numberPad) { value in
                            controller.update { $0.watts = Int(value) }
                        }
                    }
                }
            }
            .padding(VelaSpace.s4)
            .velaSurface()
        } else if workout.type == .schwimmen {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bahnen").font(VelaFont.titleS).foregroundStyle(VelaColor.textPrimary)
                    Text("\(workout.poolLaps) × \(workout.prefs?.poolLength ?? 25) m = \(Int(workout.distanceKm * 1000)) m")
                        .font(VelaFont.labelRegular)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                }
                Spacer()
                Stepper("", value: Binding(get: { workout.poolLaps }, set: { value in controller.update { $0.poolLaps = max(0, value) } }), in: 0...500)
                    .labelsHidden()
            }
            .padding(VelaSpace.s4)
            .velaSurface()
        }
    }

    private func correctionField(_ unit: String, text: Binding<String>, keyboard: UIKeyboardType, commit: @escaping (String) -> Void) -> some View {
        HStack(spacing: VelaSpace.s2) {
            TextField("0", text: text)
                .keyboardType(keyboard)
                .font(VelaFont.titleM)
                .foregroundStyle(VelaColor.textPrimary)
                .onChange(of: text.wrappedValue) { _, value in commit(value) }
            Text(unit).font(VelaFont.bodyM).foregroundStyle(VelaColor.textSecondary)
        }
        .padding(.horizontal, VelaSpace.s3)
        .frame(height: 52)
        .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
    }

    // MARK: AyriAI

    private var assessmentRow: some View {
        HStack(alignment: .top, spacing: VelaSpace.s3) {
            VelaIcon(name: .orbit, size: 18)
                .foregroundStyle(VelaColor.accentRecovery)
                .padding(.top, 2)
                .accessibilityHidden(true)
            if let assessment {
                Text("AyriAI: " + assessment)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            } else {
                VStack(alignment: .leading, spacing: VelaSpace.s2) {
                    ForEach([1.0, 0.9, 0.6], id: \.self) { width in
                        GeometryReader { proxy in
                            VelaSkeletonBlock(width: proxy.size.width * width, height: 12)
                        }
                        .frame(height: 12)
                    }
                }
                .accessibilityLabel("Einschätzung wird geladen")
            }
            Spacer(minLength: 0)
        }
        .animation(VelaMotion.standard, value: assessment)
    }

    // MARK: RPE, Notiz, Wochenziel

    private static let rpeLabels = ["Sehr leicht", "Sehr leicht", "Leicht", "Moderat", "Moderat", "Fordernd", "Anstrengend", "Sehr anstrengend", "Extrem", "Maximal"]

    private func rpeSection(_ workout: ActiveWorkout) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: "Intensität (RPE)", trailing: "\(workout.rpe) · \(Self.rpeLabels[min(max(workout.rpe, 1), 10) - 1])")
            HStack(spacing: VelaSpace.s1) {
                ForEach(1...10, id: \.self) { value in
                    Button {
                        Feedback.play(.tick)
                        controller.update { $0.rpe = value }
                    } label: {
                        Text("\(value)")
                            .font(VelaFont.label)
                            .monospacedDigit()
                            .foregroundStyle(value <= workout.rpe ? VelaColor.textInverse : VelaColor.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(value <= workout.rpe ? (value >= 8 ? VelaColor.accentStrain : VelaColor.actionPrimary) : VelaColor.bgRaised,
                                        in: RoundedRectangle(cornerRadius: VelaRadius.sm, style: .continuous))
                    }
                    .buttonStyle(VelaPlainPressStyle())
                    .accessibilityLabel("RPE \(value), \(Self.rpeLabels[value - 1])")
                    .accessibilityAddTraits(value == workout.rpe ? .isSelected : [])
                }
            }
            HStack {
                Text("Sehr leicht")
                Spacer()
                Text("Maximal")
            }
            .font(VelaFont.caption)
            .foregroundStyle(VelaColor.textTertiary)
        }
    }

    private func noteSection(_ workout: ActiveWorkout) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: "Notiz")
            TextField("Wie hat sich das Training angefühlt?", text: Binding(get: { controller.workout?.note ?? "" }, set: { value in controller.update { $0.note = value } }), axis: .vertical)
                .lineLimit(3...6)
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textPrimary)
                .padding(VelaSpace.s4)
                .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        }
    }

    /// Teil 19: In einer Pause wird gespeichert, zählt aber nicht gegen ein Ziel.
    private func goalText(_ workout: ActiveWorkout, goal: Int?, done: Int) -> String {
        guard workout.countsTowardGoal else { return "Wird nicht mitgezählt" }
        guard let goal, !PauseCenter.trainingGoalPausedNow else { return "Pause · zählt nicht gegen ein Ziel" }
        return "Danach \(min(done + 1, max(goal, done + 1))) von \(goal) Einheiten"
    }

    private func goalToggle(_ workout: ActiveWorkout) -> some View {
        let goal = PauseCenter.weeklyGoal(base: goalsStore.targetWeeklyWorkouts)
        let done = store.doneCount()
        return VelaListGroup {
            VelaListRow("Zählt zum Wochenziel", subtitle: goalText(workout, goal: goal, done: done),
                        accessory: .toggle(Binding(get: { workout.countsTowardGoal }, set: { value in controller.update { $0.countsTowardGoal = value } })))
        }
    }
}
