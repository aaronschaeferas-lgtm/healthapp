import SwiftUI
import UIKit

/// Nachtgold · Abschluss (design/nachtgold/components/Abschluss): oben Zeitraum, Titel, der Hauptwert groß, ein Satz und
/// drei Werte, direkt darunter Momente (Ziel erreicht, Bestwerte) und bei Cardio draußen die Route. Danach Kennzahlen,
/// Zeit in Zonen, Splits, Puls je Runde bzw. Kraft je Übung, die Einordnung von AyriAI, der Ernährungshinweis ab
/// 400 kcal, „Werte korrigieren“ eingeklappt, „Dein Eindruck“ (RPE, Notiz) und „Zählt zum Wochenziel“. Unten
/// „Training verwerfen“ (mit Rückfrage) und „Training sichern“ in Gold.
struct WorkoutSummaryView: View {
    @ObservedObject var controller: ActiveWorkoutController
    @ObservedObject var store: TrainingAvatarStore
    @ObservedObject var goalsStore: FitnessGoalsStore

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
        formatter.dateFormat = "H:mm"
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
        let tiles = tileData(workout, stats: stats)
        return ScrollView {
            VStack(alignment: .leading, spacing: NGSpace.m) {
                hero(workout, stats: stats, keyTiles: Array(tiles.prefix(3)))
                    .padding(.bottom, NGSpace.xs)
                if stats.goalReached {
                    NGMomentCard(moment: NGMomentData(kicker: "Ziel der Einheit", title: "Ziel erreicht", icon: .flag))
                }
                ForEach(records, id: \.self) { record in
                    NGMomentCard(moment: NGMomentData(kicker: "Bestwert", title: record))
                }
                if workout.mode == .outdoor, workout.route.count > 1 { routeCard(workout) }
                if tiles.count > 3 { statsCard(Array(tiles.dropFirst(3))) }
                if stats.zoneDurations.reduce(0, +) > 60 { zonesSection(stats) }
                if !workout.splits.isEmpty { splitsSection(workout, stats: stats) }
                if !stats.roundPeaks.isEmpty { roundsSection(stats) }
                if workout.isStrength {
                    if workout.heartRate.count > 1 { strengthTimeline(workout) }
                    exerciseList(workout, stats: stats)
                }
                assessmentCard
                if stats.calories >= 400 { nutritionHint(stats) }
                correctionCard(workout)
                impressionCard(workout)
                goalToggle(workout)
                NGTextButton("Training verwerfen", role: .danger) { confirmDiscard = true }
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, NGLayout.margin)
            .padding(.top, NGSpace.l)
            .padding(.bottom, NGSpace.xl)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            NGGoldButton(title: "Training sichern", icon: .check) { controller.save(store: store) }
                .padding(.horizontal, NGLayout.margin)
                .padding(.top, NGSpace.s)
                .padding(.bottom, NGSpace.xs)
                .background(
                    LinearGradient(colors: [NGColor.ground.opacity(0), NGColor.ground.opacity(0.92)], startPoint: .top, endPoint: .center)
                        .ignoresSafeArea()
                )
        }
        .onAppear {
            distanceText = workout.correctedDistanceKm.map { TrainingMath.decimal($0, 2) } ?? ""
            wattsText = workout.watts.map(String.init) ?? ""
            withAnimation(reduceMotion ? .easeInOut(duration: NGMotion.fade) : NGMotion.luxe(0.8).delay(0.15)) { revealed = true }
            routeStart = Date().addingTimeInterval(0.4)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 900))
                // Rückfrage erst, wenn der Abschluss steht.
                if stats.activeSeconds < 60 { askShortDiscard = true }
                try? await Task.sleep(for: .milliseconds(2700))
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

    // MARK: Kopf

    /// Zeitraum, Titel, Hauptwert groß (glänzt bei Ziel oder Bestwert einmal golden), ein Satz, drei Werte.
    private func hero(_ workout: ActiveWorkout, stats: WorkoutSummaryStats, keyTiles: [Tile]) -> some View {
        let end = workout.endedAt ?? Date()
        let range = Self.timeFormatter.string(from: workout.startedAt) + "–" + Self.timeFormatter.string(from: end)
        let strong = stats.goalReached || !stats.records(store: store).isEmpty
        let main: (value: String, unit: String?) = Self.mainValue(stats)
        var subtitle: [String] = []
        if stats.distanceKm != nil { subtitle.append("in \(TrainingMath.clock(stats.activeSeconds))") }
        if workout.isStrength { subtitle.append(stats.setCount == 1 ? "1 Satz" : "\(stats.setCount) Sätze") }
        return VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    NGTypeIcon(type: workout.type, mini: true)
                    Text("Abgeschlossen · " + range)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                }
                Text(([workout.title, workout.modeLabel] as [String?]).compactMap { $0 }.joined(separator: " · "))
                    .ngFont(.titleLarge)
                    .foregroundStyle(NGColor.ink)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(main.value)
                    .font(NGFont.fixed(96, weight: 200))
                    .tracking(-3.5)
                    .foregroundStyle(strong && revealed ? NGColor.goldLight : NGColor.ink)
                    .shadow(color: strong && revealed ? NGColor.gold.opacity(0.35) : .clear, radius: 14)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if let unit = main.unit {
                    Text(unit)
                        .font(NGFont.fixed(28, weight: 300))
                        .foregroundStyle(NGColor.inkSoft)
                }
            }
            .opacity(revealed ? 1 : 0)
            .scaleEffect(revealed ? 1 : 0.96, anchor: .leading)
            Text(TrainingMath.summaryTitle(type: workout.type, strong: strong, zoneDurations: stats.zoneDurations)
                 + (subtitle.isEmpty ? "" : " · " + subtitle.joined(separator: " · ")))
                .font(Font(NGFont.uiFont(size: NGFont.size(.headline), weight: 400, tabular: false)))
                .foregroundStyle(NGColor.inkBody)
                .fixedSize(horizontal: false, vertical: true)
            NGKeyStats(items: keyTiles.map { NGKeyStat(label: $0.label, value: $0.value, unit: $0.unit) })
                .padding(.top, 6)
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

    /// Karte mit Abschnittstitel.
    private func section<Content: View>(_ title: String, trailing: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: NGSpace.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .ngFont(.sectionTitle)
                    .foregroundStyle(NGColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if let trailing {
                    Text(trailing)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
            }
            content()
        }
        .padding(NGSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ngMaterial()
    }

    // MARK: Route

    private func routeCard(_ workout: ActiveWorkout) -> some View {
        VStack(alignment: .leading, spacing: NGSpace.s) {
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: routeDone)) { context in
                RouteCanvas(route: workout.route, maxHeartRate: controller.maxHeartRate, progress: routeProgress(context.date))
            }
            .frame(height: 200)
            HStack(spacing: 4) {
                ForEach(0..<5, id: \.self) { index in
                    Capsule().fill(NGColor.pulseZones[index]).frame(width: 18, height: 4)
                }
                Spacer()
                Text("Farbe = Pulszone")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
        }
        .padding(NGSpace.s)
        .ngMaterial()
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
        var id: String { label }
    }

    private func tileData(_ workout: ActiveWorkout, stats: WorkoutSummaryStats) -> [Tile] {
        var tiles = [Tile(label: "Dauer", value: TrainingMath.clock(stats.activeSeconds), unit: nil)]
        if let pace = stats.averagePace { tiles.append(Tile(label: "Ø Pace", value: TrainingMath.pace(pace), unit: "/km")) }
        if let speed = stats.averageSpeed { tiles.append(Tile(label: "Ø Tempo", value: TrainingMath.decimal(speed, 1), unit: "km/h")) }
        if workout.isStrength {
            tiles.append(Tile(label: "Sätze", value: "\(stats.setCount)", unit: nil))
            tiles.append(Tile(label: "Wdh.", value: "\(stats.reps)", unit: nil))
        }
        if let avg = stats.avgHeartRate { tiles.append(Tile(label: "Ø Puls", value: "\(Int(avg.rounded()))", unit: "bpm")) }
        if let per100 = stats.pacePer100 { tiles.append(Tile(label: "Pace /100 m", value: TrainingMath.pace(per100 * 10), unit: nil)) }
        if workout.type == .schwimmen { tiles.append(Tile(label: "Bahnen", value: "\(workout.poolLaps)", unit: nil)) }
        if workout.type.showsCalories || workout.isStrength, stats.calories > 0 {
            tiles.append(Tile(label: "kcal", value: "\(Int(stats.calories.rounded()))", unit: nil))
        }
        if let max = stats.maxHeartRate { tiles.append(Tile(label: "Max Puls", value: "\(Int(max))", unit: "bpm")) }
        if stats.distanceKm != nil, workout.isStrength == false, stats.volume > 0 {
            tiles.append(Tile(label: "Volumen", value: "\(Int(stats.volume.rounded()))", unit: "kg"))
        }
        if workout.mode == .outdoor, workout.elevationGain > 0 { tiles.append(Tile(label: "Höhe", value: "+\(Int(workout.elevationGain.rounded()))", unit: "m")) }
        if let cadence = stats.cadence, cadence > 0 { tiles.append(Tile(label: "Kadenz", value: "\(cadence)", unit: "spm")) }
        if workout.type == .gehen, workout.steps > 0 { tiles.append(Tile(label: "Schritte", value: "\(workout.steps)", unit: nil)) }
        if let drop = workout.recoveryDrop { tiles.append(Tile(label: "Erholung", value: "−\(drop)", unit: "bpm/min")) }
        return tiles
    }

    /// Übrige Kennzahlen in drei Spalten.
    private func statsCard(_ tiles: [Tile]) -> some View {
        let rows = stride(from: 0, to: tiles.count, by: 3).map { Array(tiles[$0..<min($0 + 3, tiles.count)]) }
        return section("Kennzahlen") {
            VStack(spacing: 14) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    NGKeyStats(items: row.map { NGKeyStat(label: $0.label, value: $0.value, unit: $0.unit) }
                               + (0..<(3 - row.count)).map { _ in NGKeyStat(label: "", value: "") })
                }
            }
        }
    }

    // MARK: Zonen

    /// Zeit in Zonen: ein Balken aus fünf Abschnitten, darunter je Zone die Minuten.
    private func zonesSection(_ stats: WorkoutSummaryStats) -> some View {
        let total = max(stats.zoneDurations.reduce(0, +), 1)
        let longest = stats.zoneDurations.firstIndex(of: stats.zoneDurations.max() ?? 0)
        return section("Zeit in Zonen") {
            GeometryReader { proxy in
                let usable = proxy.size.width - 4 * 4
                HStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { index in
                        let share = stats.zoneDurations[index] / total
                        if share > 0 {
                            Capsule()
                                .fill(NGColor.pulseZones[index])
                                .frame(width: max(6, usable * CGFloat(share)), height: 10)
                                .scaleEffect(x: revealed ? 1 : 0, anchor: .leading)
                                .animation(reduceMotion ? nil : NGMotion.luxe(0.7).delay(0.3 + Double(index) * 0.08), value: revealed)
                        }
                    }
                }
            }
            .frame(height: 10)
            .accessibilityHidden(true)
            VStack(spacing: 8) {
                ForEach(0..<5, id: \.self) { index in
                    let minutes = Int((stats.zoneDurations[index] / 60).rounded())
                    HStack(spacing: 8) {
                        NGDot(color: NGColor.pulseZones[index], size: 8)
                        Text("Zone \(index + 1) · \(TrainingStyle.zoneNames[index])")
                            .ngFont(.meta)
                            .foregroundStyle(index == longest ? NGColor.ink : NGColor.inkSoft)
                        Spacer()
                        Text("\(minutes) min")
                            .ngFont(.meta)
                            .foregroundStyle(minutes == 0 ? NGColor.inkMuted : NGColor.ink)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    // MARK: Splits

    /// Tabelle km · Pace · Puls · Höhe; der schnellste mit Etikett.
    private func splitsSection(_ workout: ActiveWorkout, stats: WorkoutSummaryStats) -> some View {
        let isPace = workout.type.usesPace
        return section(workout.type == .rad ? "5-km-Abschnitte" : "Splits") {
            VStack(spacing: 0) {
                HStack(spacing: NGSpace.s) {
                    Text("km").frame(width: 28, alignment: .leading)
                    Text(isPace ? "Pace" : "km/h").frame(maxWidth: .infinity, alignment: .leading)
                    Text("Puls").frame(width: 48, alignment: .leading)
                    Text("Höhe").frame(width: 52, alignment: .leading)
                }
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkMuted)
                .padding(.bottom, 6)
                ForEach(workout.splits) { split in
                    let fastest = split.index == stats.fastestSplitIndex
                    HStack(spacing: NGSpace.s) {
                        Text("\(Int((Double(split.index) * split.meters / 1000).rounded()))")
                            .frame(width: 28, alignment: .leading)
                            .foregroundStyle(NGColor.inkSoft)
                        HStack(spacing: 8) {
                            Text(isPace ? TrainingMath.pace(split.pace) : TrainingMath.decimal(split.meters / split.seconds * 3.6, 1))
                                .fontWeight(.semibold)
                                .foregroundStyle(NGColor.ink)
                            if fastest { NGBadge(text: "Schnellster", tone: .gold) }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Text(split.avgBPM.map(String.init) ?? "–")
                            .frame(width: 48, alignment: .leading)
                            .foregroundStyle(NGColor.inkBody)
                        Text(split.elevation.map { "\($0 >= 0 ? "+" : "−")\(Int(abs($0).rounded())) m" } ?? "–")
                            .frame(width: 52, alignment: .leading)
                            .foregroundStyle(NGColor.inkSoft)
                    }
                    .font(NGFont.fixed(15, weight: 400))
                    .frame(minHeight: 40)
                    .overlay(alignment: .top) { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func roundsSection(_ stats: WorkoutSummaryStats) -> some View {
        let peaks = stats.roundPeaks
        let top = Double(peaks.max() ?? 1)
        let highest = peaks.firstIndex(of: peaks.max() ?? 0)
        return section("Puls je Runde") {
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(peaks.enumerated()), id: \.offset) { index, peak in
                    VStack(spacing: 4) {
                        RoundedRectangle(cornerRadius: NGRadius.xs, style: .continuous)
                            .fill(index == highest ? NGColor.copperLight : NGColor.fillStrong)
                            .frame(height: max(8, 80 * CGFloat(Double(peak) / top)))
                            .scaleEffect(y: revealed ? 1 : 0, anchor: .bottom)
                            .animation(reduceMotion ? nil : NGMotion.luxe(0.7).delay(0.2 + Double(index) * 0.05), value: revealed)
                        Text("\(peak)")
                            .font(NGFont.fixed(12, weight: index == highest ? 700 : 500))
                            .foregroundStyle(index == highest ? NGColor.ink : NGColor.inkSoft)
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
        return section("Puls und Sätze", trailing: "Felder = Sätze") {
            HeartRateLine(points: workout.heartRate, spans: spans, now: workout.endedAt ?? Date())
                .frame(height: 100)
        }
    }

    private func exerciseList(_ workout: ActiveWorkout, stats: WorkoutSummaryStats) -> some View {
        let recordNames = stats.recordExercises(store: store)
        return section("Übungen") {
            VStack(spacing: 0) {
                ForEach(Array(workout.exercises.enumerated()), id: \.element.id) { index, exercise in
                    HStack(spacing: NGSpace.s) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text(exercise.name)
                                    .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                                    .foregroundStyle(NGColor.ink)
                                if recordNames.contains(exercise.name) { NGBadge(text: "Bestwert", tone: .gold) }
                            }
                            Text(Self.setsText(exercise))
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkMuted)
                                .lineLimit(2)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 10)
                    .overlay(alignment: .top) {
                        if index > 0 { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private static func setsText(_ exercise: WorkoutExerciseInput) -> String {
        let done = exercise.sets.filter(\.isDone)
        guard !done.isEmpty else { return "nicht gemacht" }
        return done.map { set in
            let kg = set.kg ?? 0
            return kg > 0 ? "\(TrainingMath.kgText(kg)) × \(set.reps ?? 0)" : "\(set.reps ?? 0) Wdh."
        }.joined(separator: " · ")
    }

    // MARK: AyriAI

    /// Einordnung von AyriAI; bis der Satz da ist ein Skeleton.
    private var assessmentCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                NGAiOrb(size: 20)
                Text("Einordnung")
                    .ngFont(.callout)
                    .foregroundStyle(NGColor.ink)
            }
            if let assessment {
                Text(assessment)
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkBody)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach([1.0, 0.9, 0.6], id: \.self) { width in
                        GeometryReader { proxy in
                            Capsule().fill(NGColor.fillSoft).frame(width: proxy.size.width * width, height: 12)
                        }
                        .frame(height: 12)
                    }
                }
                .accessibilityLabel("Einordnung wird geladen")
            }
        }
        .padding(NGSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ngMaterial()
        .animation(NGMotion.luxe(0.4), value: assessment)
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
        return HStack(alignment: .top, spacing: NGSpace.s) {
            NGIcon(name: .ernaehrung, size: 18)
                .foregroundStyle(NGColor.leafLight)
                .accessibilityHidden(true)
            Text(PremiumFormat.markdown(text))
                .ngFont(.body)
                .foregroundStyle(NGColor.inkBody)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    // MARK: Korrekturen

    @ViewBuilder
    private func correctionCard(_ workout: ActiveWorkout) -> some View {
        if workout.mode == .treadmill || workout.mode == .indoor {
            NGDisclosure("Werte korrigieren") {
                VStack(alignment: .leading, spacing: NGSpace.s) {
                    Text(workout.mode == .treadmill
                         ? "Geschätzt: \(TrainingMath.decimal(workout.distanceMeters / 1000, 2)) km. Trag den Wert vom Laufband ein, die Pace wird neu berechnet."
                         : "Distanz und Watt vom Gerät nachtragen.")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: NGSpace.s) {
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
                .padding(.top, NGSpace.xs)
            }
        } else if workout.type == .schwimmen {
            NGDisclosure("Werte korrigieren") {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Bahnen")
                            .ngFont(.body)
                            .fontWeight(.semibold)
                            .foregroundStyle(NGColor.ink)
                        Text("\(workout.poolLaps) × \(workout.prefs?.poolLength ?? 25) m = \(Int(workout.distanceKm * 1000)) m")
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkMuted)
                    }
                    Spacer()
                    NGStepper(accessibilityName: "Bahnen", canDecrement: workout.poolLaps > 0, compact: true, onStep: { delta in
                        controller.update { $0.poolLaps = max(0, min(500, $0.poolLaps + delta)) }
                    }) {
                        Text("\(workout.poolLaps)")
                            .font(NGFont.fixed(20, weight: 400))
                            .foregroundStyle(NGColor.ink)
                    }
                }
                .padding(.top, NGSpace.xs)
            }
        }
    }

    private func correctionField(_ unit: String, text: Binding<String>, keyboard: UIKeyboardType, commit: @escaping (String) -> Void) -> some View {
        HStack(spacing: 8) {
            TextField("0", text: text)
                .keyboardType(keyboard)
                .font(NGFont.fixed(20, weight: 400))
                .foregroundStyle(NGColor.ink)
                .onChange(of: text.wrappedValue) { _, value in commit(value) }
            Text(unit).ngFont(.meta).foregroundStyle(NGColor.inkMuted)
        }
        .padding(.horizontal, 14)
        .frame(height: 52)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(NGColor.fillSoft))
    }

    // MARK: Eindruck, Wochenziel

    private static let rpeLabels = ["Sehr leicht", "Sehr leicht", "Leicht", "Moderat", "Moderat", "Fordernd", "Anstrengend", "Sehr anstrengend", "Extrem", "Maximal"]

    /// RPE 1–10 mit Wort, darunter die Notiz.
    private func impressionCard(_ workout: ActiveWorkout) -> some View {
        section("Dein Eindruck") {
            HStack(spacing: 4) {
                ForEach(1...10, id: \.self) { value in
                    let on = value == workout.rpe
                    Button {
                        Feedback.ng(.veryLight)
                        controller.update { $0.rpe = value }
                    } label: {
                        Text("\(value)")
                            .font(NGFont.fixed(15, weight: 600))
                            .foregroundStyle(on ? NGColor.onGold : NGColor.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(on ? (value >= 8 ? NGColor.copperLight : NGColor.gold) : NGColor.fillSoft))
                    }
                    .buttonStyle(.ngCard)
                    .accessibilityLabel("RPE \(value), \(Self.rpeLabels[value - 1])")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            Text(workout.rpe > 0 ? "\(workout.rpe) · \(Self.rpeLabels[min(max(workout.rpe, 1), 10) - 1])" : "Tippe, wie anstrengend es war")
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkMuted)
            TextField("Notiz", text: Binding(get: { controller.workout?.note ?? "" }, set: { value in controller.update { $0.note = value } }), axis: .vertical)
                .lineLimit(3...6)
                .ngFont(.body)
                .foregroundStyle(NGColor.ink)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(NGColor.fillSoft))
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
        return NGOptionRow(label: "Zählt zum Wochenziel", sub: goalText(workout, goal: goal, done: done)) {
            Toggle("Zählt zum Wochenziel", isOn: Binding(get: { workout.countsTowardGoal }, set: { value in controller.update { $0.countsTowardGoal = value } }))
                .labelsHidden()
                .toggleStyle(.ng)
        }
        .padding(.horizontal, NGSpace.l)
        .padding(.vertical, 10)
        .ngMaterial()
    }
}
