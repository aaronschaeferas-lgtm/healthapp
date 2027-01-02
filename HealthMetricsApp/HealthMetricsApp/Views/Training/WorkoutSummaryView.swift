import SwiftUI
import UIKit

/// Abschluss (`6_abschluss.png`): Häkchen-Kugel, Titel nach Ergebnis, Bestwert-Pillen, Route in
/// Zonenfarben (zeichnet sich Segment für Segment), Kennzahlen-Kacheln, Pulszonen, Kilometer-Splits bzw.
/// Übungen, AyriAI-Einordnung, danach RPE, Notiz, Wochenziel und "Training sichern".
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
        let color = workout.type.color
        let records = stats.records(store: store)
        return ZStack(alignment: .top) {
            ScreenGlow(colors: (color.opacity(0.16), color.opacity(0.05)))
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    hero(workout, stats: stats, records: records)
                    if workout.mode == .outdoor, workout.route.count > 1 { routeCard(workout) }
                    tilesGrid(workout, stats: stats)
                    if stats.calories >= 400 { nutritionHint(stats) }
                    if workout.isStrength {
                        if workout.heartRate.count > 1 { strengthTimeline(workout) }
                        exerciseList(workout, stats: stats)
                    }
                    if stats.zoneDurations.reduce(0, +) > 60 { zonesCard(stats) }
                    if !workout.splits.isEmpty { splitsCard(workout, stats: stats) }
                    if !stats.roundPeaks.isEmpty { roundsCard(stats) }
                    correctionCard(workout)
                    assessmentCard
                    rpeSection(workout)
                    noteSection(workout)
                    goalToggle(workout)
                    actions
                }
                .padding(.horizontal, 16)
                .padding(.top, 24)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear {
            if stats.activeSeconds < 60 { askShortDiscard = true }
            distanceText = workout.correctedDistanceKm.map { TrainingMath.decimal($0, 2) } ?? ""
            wattsText = workout.watts.map(String.init) ?? ""
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.55)) { orbShown = true }
            withAnimation(.premium(1.2).delay(0.35)) { revealed = true }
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
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: "fork.knife")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(NutritionPalette.accent)
                .frame(width: 34, height: 34)
                .background(NutritionPalette.accent.opacity(0.12), in: Circle())
            Text(PremiumFormat.markdown(text))
                .font(AppPalette.font(14.5))
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(NutritionPalette.accent.opacity(0.2), lineWidth: 1))
    }

    // MARK: Kopf

    private func hero(_ workout: ActiveWorkout, stats: WorkoutSummaryStats, records: [String]) -> some View {
        let color = workout.type.color
        let headline = ([workout.title, workout.modeLabel, Self.timeFormatter.string(from: workout.startedAt)] as [String?])
            .compactMap { $0 }.joined(separator: " · ")
        var subtitle: [String] = []
        if let km = stats.distanceKm { subtitle.append("\(TrainingMath.decimal(km, 2)) km in \(TrainingMath.clock(stats.activeSeconds))") }
        else { subtitle.append(TrainingMath.clock(stats.activeSeconds)) }
        if workout.isStrength { subtitle.append("\(stats.setCount) Sätze") }
        if stats.goalReached { subtitle.append("Ziel erreicht") }
        let strong = stats.goalReached || !records.isEmpty
        return VStack(spacing: 12) {
            Image(systemName: "checkmark")
                .font(.system(size: 30, weight: .heavy))
                .foregroundStyle(AppPalette.bgApp)
                .frame(width: 96, height: 96)
                .background(color, in: Circle())
                .scaleEffect(orbShown ? 1 : 0.4)
                .opacity(orbShown ? 1 : 0)
            PremiumLabel(text: headline, color: color, size: 12)
                .padding(.top, 6)
            Text(TrainingMath.summaryTitle(type: workout.type, strong: strong, zoneDurations: stats.zoneDurations))
                .font(AppPalette.headline(26, .bold))
                .pulseHeadline(26)
                .foregroundStyle(AppPalette.textPrimary)
            Text(subtitle.joined(separator: " · "))
                .font(AppPalette.font(16))
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
            if !records.isEmpty {
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(records, id: \.self) { record in
                        HStack(spacing: 6) {
                            Image(systemName: "sparkle").font(.system(size: 11, weight: .bold))
                            Text(record).font(AppPalette.font(14, .bold))
                        }
                        .foregroundStyle(AppPalette.gold)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(AppPalette.gold.opacity(0.12), in: Capsule())
                        .overlay(Capsule().strokeBorder(AppPalette.gold.opacity(0.4), lineWidth: 1))
                    }
                }
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Route

    private func routeCard(_ workout: ActiveWorkout) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: routeDone)) { context in
                RouteCanvas(route: workout.route, maxHeartRate: controller.maxHeartRate, progress: routeProgress(context.date))
            }
            .frame(height: 230)
            HStack(spacing: 6) {
                ForEach(0..<5, id: \.self) { index in
                    Capsule().fill(TrainingStyle.zoneColors[index]).frame(width: 18, height: 5)
                }
                Spacer()
                Text("Farbe = Pulszone")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textMuted)
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
    }

    private var routeDone: Bool { reduceMotion || routeFinished }

    private func routeProgress(_ now: Date) -> Double {
        guard !reduceMotion, let routeStart else { return 1 }
        return min(max(now.timeIntervalSince(routeStart) / 3, 0), 1)
    }

    // MARK: Kacheln

    private struct Tile: Identifiable {
        let label: String
        let value: String
        let unit: String?
        var color: Color = AppPalette.textPrimary
        var id: String { label }
    }

    private func tileData(_ workout: ActiveWorkout, stats: WorkoutSummaryStats) -> [Tile] {
        var tiles = [Tile(label: "Zeit", value: TrainingMath.clock(stats.activeSeconds), unit: nil)]
        if workout.isStrength {
            tiles.append(Tile(label: "Volumen", value: "\(Int(stats.volume.rounded()))", unit: "kg"))
            tiles.append(Tile(label: "Sätze", value: "\(stats.setCount)", unit: nil))
            tiles.append(Tile(label: "Wdh.", value: "\(stats.reps)", unit: nil))
        }
        if let km = stats.distanceKm { tiles.append(Tile(label: "Distanz", value: TrainingMath.decimal(km, 2), unit: "km")) }
        if let pace = stats.averagePace { tiles.append(Tile(label: "Ø Pace", value: TrainingMath.pace(pace), unit: "/km", color: workout.type.color)) }
        if let speed = stats.averageSpeed { tiles.append(Tile(label: "Ø Tempo", value: TrainingMath.decimal(speed, 1), unit: "km/h", color: workout.type.color)) }
        if let per100 = stats.pacePer100 { tiles.append(Tile(label: "Pace /100 m", value: TrainingMath.pace(per100 * 10), unit: nil, color: workout.type.color)) }
        if workout.type == .schwimmen { tiles.append(Tile(label: "Bahnen", value: "\(workout.poolLaps)", unit: nil)) }
        if let avg = stats.avgHeartRate { tiles.append(Tile(label: "Ø Puls", value: "\(Int(avg.rounded()))", unit: "bpm", color: AppPalette.accentRed)) }
        if let max = stats.maxHeartRate { tiles.append(Tile(label: "Max Puls", value: "\(Int(max))", unit: "bpm")) }
        if workout.type.showsCalories || workout.isStrength, stats.calories > 0 {
            tiles.append(Tile(label: "Kalorien", value: "\(Int(stats.calories.rounded()))", unit: "kcal"))
        }
        if workout.mode == .outdoor, workout.elevationGain > 0 { tiles.append(Tile(label: "Höhe", value: "↑ \(Int(workout.elevationGain.rounded()))", unit: "m")) }
        if let cadence = stats.cadence, cadence > 0 { tiles.append(Tile(label: "Kadenz", value: "\(cadence)", unit: "spm")) }
        if workout.type == .gehen, workout.steps > 0 { tiles.append(Tile(label: "Schritte", value: "\(workout.steps)", unit: nil)) }
        if let drop = workout.recoveryDrop { tiles.append(Tile(label: "Erholung", value: "−\(drop)", unit: "bpm/min", color: AppPalette.fillSuccess)) }
        return tiles
    }

    private func tilesGrid(_ workout: ActiveWorkout, stats: WorkoutSummaryStats) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(tileData(workout, stats: stats)) { tile in
                VStack(alignment: .leading, spacing: 6) {
                    PremiumLabel(text: tile.label, color: AppPalette.textMuted, size: 10)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text(revealed ? tile.value : "0")
                            .font(AppPalette.font(21, .bold))
                            .monospacedDigit()
                            .foregroundStyle(tile.color)
                            .contentTransition(.numericText())
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        if let unit = tile.unit {
                            Text(unit)
                                .font(AppPalette.font(11.5, .bold))
                                .foregroundStyle(AppPalette.textMuted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 12)
                .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            }
        }
    }

    // MARK: Zonen

    private func zonesCard(_ stats: WorkoutSummaryStats) -> some View {
        let total = max(stats.zoneDurations.reduce(0, +), 1)
        return VStack(alignment: .leading, spacing: 16) {
            Text("Pulszonen")
                .font(AppPalette.font(20, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            GeometryReader { proxy in
                HStack(spacing: 2) {
                    ForEach(0..<5, id: \.self) { index in
                        let share = stats.zoneDurations[index] / total
                        if share > 0 {
                            Capsule()
                                .fill(TrainingStyle.zoneColors[index])
                                .frame(width: max(4, (proxy.size.width - 8) * CGFloat(share)))
                                .scaleEffect(x: revealed ? 1 : 0, anchor: .leading)
                                .animation(.premium(0.5).delay(0.4 + Double(index) * 0.15), value: revealed)
                        }
                    }
                }
            }
            .frame(height: 12)
            VStack(spacing: 8) {
                ForEach(0..<5, id: \.self) { index in
                    HStack(spacing: 10) {
                        Circle().fill(TrainingStyle.zoneColors[index]).frame(width: 8, height: 8)
                        Text("Zone \(index + 1) · \(TrainingStyle.zoneNames[index])")
                            .font(AppPalette.font(15))
                            .foregroundStyle(AppPalette.textSecondary)
                        Spacer()
                        Text("\(Int((stats.zoneDurations[index] / 60).rounded())) Min.")
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                    }
                }
            }
        }
        .padding(20)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
    }

    // MARK: Splits

    private func splitsCard(_ workout: ActiveWorkout, stats: WorkoutSummaryStats) -> some View {
        let fastestPace = workout.splits.map(\.pace).min() ?? 1
        let isPace = workout.type.usesPace
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(workout.type == .rad ? "5-km-Abschnitte" : "Kilometer")
                    .font(AppPalette.font(20, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                PremiumLabel(text: isPace ? "Pace · Puls · Höhe" : "km/h · Puls · Höhe", color: AppPalette.textMuted, size: 10)
            }
            ForEach(workout.splits) { split in
                let fastest = split.index == stats.fastestSplitIndex
                HStack(spacing: 12) {
                    Text("\(Int((Double(split.index) * split.meters / 1000).rounded()))")
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(width: 26, alignment: .leading)
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.06))
                            Capsule()
                                .fill(fastest ? workout.type.color : workout.type.color.opacity(0.45))
                                .frame(width: proxy.size.width * CGFloat(min(1, fastestPace / max(split.pace, 1))))
                                .scaleEffect(x: revealed ? 1 : 0, anchor: .leading)
                                .animation(.premium(0.6).delay(0.3 + Double(split.index) * 0.08), value: revealed)
                        }
                    }
                    .frame(height: 8)
                    Text(isPace ? TrainingMath.pace(split.pace) : TrainingMath.decimal(split.meters / split.seconds * 3.6, 1))
                        .font(AppPalette.font(16, .bold))
                        .monospacedDigit()
                        .foregroundStyle(fastest ? workout.type.color : AppPalette.textPrimary)
                        .frame(width: 56, alignment: .trailing)
                    Text(split.avgBPM.map(String.init) ?? "–")
                        .font(AppPalette.font(15))
                        .foregroundStyle(AppPalette.accentRed.opacity(0.85))
                        .frame(width: 40, alignment: .trailing)
                    Text(split.elevation.map { "\($0 >= 0 ? "+" : "−")\(Int(abs($0).rounded())) m" } ?? "–")
                        .font(AppPalette.font(14))
                        .foregroundStyle(AppPalette.textMuted)
                        .frame(width: 52, alignment: .trailing)
                }
            }
        }
        .padding(20)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
    }

    private func roundsCard(_ stats: WorkoutSummaryStats) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Puls je Runde")
                .font(AppPalette.font(20, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            let peaks = stats.roundPeaks
            let top = Double(peaks.max() ?? 1)
            HStack(alignment: .bottom, spacing: 6) {
                ForEach(Array(peaks.enumerated()), id: \.offset) { index, peak in
                    VStack(spacing: 4) {
                        Text("\(peak)").font(AppPalette.font(11, .bold)).foregroundStyle(AppPalette.textSecondary)
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(TrainingStyle.zoneColor(TrainingMath.zoneIndex(bpm: Double(peak), maxHeartRate: controller.maxHeartRate)))
                            .frame(height: max(8, 90 * CGFloat(Double(peak) / top)))
                            .scaleEffect(y: revealed ? 1 : 0, anchor: .bottom)
                            .animation(.premium(0.5).delay(0.3 + Double(index) * 0.06), value: revealed)
                        Text("\(index + 1)").font(AppPalette.font(11)).foregroundStyle(AppPalette.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(20)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
    }

    // MARK: Kraft

    private func strengthTimeline(_ workout: ActiveWorkout) -> some View {
        let spans = workout.exercises.flatMap(\.sets).compactMap { set -> (start: Date, end: Date)? in
            guard set.isDone, let start = set.startedAt, let end = set.completedAt else { return nil }
            return (start, end)
        }
        return VStack(alignment: .leading, spacing: 12) {
            Text("Puls & Sätze")
                .font(AppPalette.font(20, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            HeartRateLine(points: workout.heartRate, spans: spans, now: workout.endedAt ?? Date())
                .frame(height: 110)
            Text("Grüne Felder = deine Sätze")
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textMuted)
        }
        .padding(20)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
    }

    private func exerciseList(_ workout: ActiveWorkout, stats: WorkoutSummaryStats) -> some View {
        let recordNames = stats.recordExercises(store: store)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Übungen")
                .font(AppPalette.font(20, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            ForEach(workout.exercises) { exercise in
                let done = exercise.sets.filter(\.isDone)
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(exercise.name).font(AppPalette.font(16, .bold)).foregroundStyle(AppPalette.textPrimary)
                        Text(done.isEmpty ? "nicht gemacht" : done.map { set in
                            let kg = set.kg ?? 0
                            return kg > 0 ? "\(TrainingMath.kgText(kg))×\(set.reps ?? 0)" : "\(set.reps ?? 0)"
                        }.joined(separator: " · "))
                        .font(AppPalette.font(13.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(2)
                    }
                    Spacer()
                    if recordNames.contains(exercise.name) {
                        Text("Bestwert")
                            .font(AppPalette.font(12, .bold))
                            .foregroundStyle(AppPalette.gold)
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .background(AppPalette.gold.opacity(0.12), in: Capsule())
                    }
                }
                .padding(.vertical, 6)
            }
        }
        .padding(20)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
    }

    // MARK: Korrekturen

    @ViewBuilder
    private func correctionCard(_ workout: ActiveWorkout) -> some View {
        if workout.mode == .treadmill || workout.mode == .indoor {
            VStack(alignment: .leading, spacing: 12) {
                Text(workout.mode == .treadmill ? "Distanz vom Laufband" : "Werte vom Rad (optional)")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(workout.mode == .treadmill
                     ? "Geschätzt: \(TrainingMath.decimal(workout.distanceMeters / 1000, 2)) km. Trag den Wert vom Gerät ein, die Pace wird neu berechnet."
                     : "Distanz und Watt vom Gerät nachtragen.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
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
            .padding(18)
            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        } else if workout.type == .schwimmen {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Bahnen").font(AppPalette.font(17, .bold)).foregroundStyle(AppPalette.textPrimary)
                    Text("\(workout.poolLaps) × \(workout.prefs?.poolLength ?? 25) m = \(Int(workout.distanceKm * 1000)) m")
                        .font(AppPalette.font(13.5)).foregroundStyle(AppPalette.textSecondary)
                }
                Spacer()
                Stepper("", value: Binding(get: { workout.poolLaps }, set: { value in controller.update { $0.poolLaps = max(0, value) } }), in: 0...500)
                    .labelsHidden()
            }
            .padding(18)
            .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        }
    }

    private func correctionField(_ unit: String, text: Binding<String>, keyboard: UIKeyboardType, commit: @escaping (String) -> Void) -> some View {
        HStack(spacing: 6) {
            TextField("0", text: text)
                .keyboardType(keyboard)
                .font(AppPalette.font(20, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .onChange(of: text.wrappedValue) { _, value in commit(value) }
            Text(unit).font(AppPalette.font(15, .bold)).foregroundStyle(AppPalette.textMuted)
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
    }

    // MARK: AyriAI

    private var assessmentCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "sparkle")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(AppPalette.lilac)
            if let assessment {
                Text(assessment)
                    .font(AppPalette.font(15.5))
                    .foregroundStyle(AppPalette.textPrimary.opacity(0.92))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach([1.0, 0.9, 0.6], id: \.self) { width in
                        GeometryReader { proxy in
                            Capsule().fill(Color.white.opacity(0.07)).frame(width: proxy.size.width * width)
                        }
                        .frame(height: 12)
                    }
                }
                .redacted(reason: .placeholder)
            }
            Spacer(minLength: 0)
        }
        .padding(18)
        .background(AppPalette.lilac.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.lilac.opacity(0.2), lineWidth: 1))
        .animation(.premium(0.4), value: assessment)
    }

    // MARK: RPE, Notiz, Wochenziel

    private static let rpeLabels = ["Sehr leicht", "Sehr leicht", "Leicht", "Moderat", "Moderat", "Fordernd", "Anstrengend", "Sehr anstrengend", "Extrem", "Maximal"]

    private func rpeSection(_ workout: ActiveWorkout) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: "Intensität (RPE)", color: AppPalette.textMuted, size: 12)
                Spacer()
                Text("\(workout.rpe) · \(Self.rpeLabels[min(max(workout.rpe, 1), 10) - 1])")
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
            }
            HStack(spacing: 5) {
                ForEach(1...10, id: \.self) { value in
                    Button { controller.update { $0.rpe = value } } label: {
                        Text("\(value)")
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(value <= workout.rpe ? AppPalette.bgApp : AppPalette.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(value <= workout.rpe ? (value >= 8 ? AppPalette.accentCoral : AppPalette.fillSuccess) : Color.white.opacity(0.05),
                                        in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    }
                    .buttonStyle(PlayfulPressStyle())
                }
            }
            HStack {
                Text("Sehr leicht")
                Spacer()
                Text("Maximal")
            }
            .font(AppPalette.font(12.5))
            .foregroundStyle(AppPalette.textMuted)
        }
    }

    private func noteSection(_ workout: ActiveWorkout) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            PremiumLabel(text: "Notiz", color: AppPalette.textMuted, size: 12)
            TextField("Wie hat sich das Training angefühlt?", text: Binding(get: { controller.workout?.note ?? "" }, set: { value in controller.update { $0.note = value } }), axis: .vertical)
                .lineLimit(3...6)
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(16)
                .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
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
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Zählt zum Wochenziel")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(goalText(workout, goal: goal, done: done))
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            Spacer()
            Toggle("", isOn: Binding(get: { workout.countsTowardGoal }, set: { value in controller.update { $0.countsTowardGoal = value } }))
                .labelsHidden()
                .tint(AppPalette.fillSuccess)
        }
        .padding(18)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
    }

    private var actions: some View {
        VStack(spacing: 12) {
            Button { controller.save(store: store) } label: {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark").font(.system(size: 16, weight: .heavy))
                    Text("Training sichern").font(AppPalette.font(18, .bold))
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(AppPalette.fillSuccess, in: Capsule())
            }
            .buttonStyle(PlayfulPressStyle())
            Button("Training verwerfen") { confirmDiscard = true }
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(AppPalette.accentRed)
                .frame(minHeight: 44)
        }
    }
}
