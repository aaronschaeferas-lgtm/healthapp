import SwiftUI

/// Nachtgold · „Training übernehmen“ (AdoptSheet): Pulskurve, Art mit Vorschlag und Sicherheit, Zeitraum mit Steppern in
/// 5-Minuten-Schritten (mindestens 5 min), vorhandene Daten, bei Kraft die Vorlage mit den Werten vom letzten Mal. "Weiter zum Abschluss" öffnet den Abschluss aus Teil 14 (`source: .detected`).
struct DetectedWorkoutSheet: View {
    let candidate: DetectedWorkout
    let initialType: WorkoutType
    @ObservedObject var store: TrainingAvatarStore
    let onClose: () -> Void
    let onContinue: (ActiveWorkout) -> Void

    @State private var type: WorkoutType = .kraft
    @State private var startFraction: Double = 0
    @State private var endFraction: Double = 1
    @State private var useTemplate = true
    @State private var loaded = false
    @State private var dragTick = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let kinds: [WorkoutType] = [.kraft, .laufen, .rad, .gehen, .hiit, .yoga, .sonst]

    private var total: TimeInterval { max(candidate.end.timeIntervalSince(candidate.start), 60) }
    private var start: Date { candidate.start.addingTimeInterval(total * startFraction) }
    private var end: Date { candidate.start.addingTimeInterval(total * endFraction) }
    private var minutes: Int { max(1, Int((end.timeIntervalSince(start) / 60).rounded())) }
    private var points: [HRPoint] { candidate.heartRate.filter { $0.t >= start && $0.t <= end } }

    private var template: WorkoutTemplate? {
        guard type == .kraft else { return nil }
        if let name = candidate.templateName, let match = store.templates.first(where: { $0.name == name && $0.type.isStrength }) {
            return match
        }
        return nil
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            NGTrainingBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: NGSpace.m) {
                    NGWindowHead(kicker: "Training erkannt · " + Self.dayText(candidate.start), title: "Training übernehmen",
                                 onClose: onClose)
                    pulseCard
                    kindPicker
                    timeCard
                    dataCard
                    if let template { templateCard(template) }
                }
                .padding(.horizontal, NGLayout.margin)
                .padding(.top, NGSpace.l)
                .padding(.bottom, 170)
            }
            .scrollIndicators(.hidden)
            bottom
        }
        .appHaptic(.selection, trigger: dragTick)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            type = initialType
        }
    }

    private static func dayText(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "heute" }
        if calendar.isDateInYesterday(date) { return "gestern" }
        return PremiumFormat.weekdayLong(date)
    }

    // MARK: Puls

    /// Pulskurve des erkannten Zeitraums, außerhalb der Auswahl abgedunkelt.
    private var pulseCard: some View {
        VStack(spacing: 8) {
            GeometryReader { proxy in
                let width = proxy.size.width
                ZStack(alignment: .topLeading) {
                    if candidate.heartRate.count >= 3 {
                        DetectedPulseCurve(points: candidate.heartRate, start: candidate.start, end: candidate.end)
                    } else {
                        Text(candidate.signals.joined(separator: " · "))
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkMuted)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    Rectangle().fill(Color.black.opacity(0.45))
                        .frame(width: width * startFraction)
                    Rectangle().fill(Color.black.opacity(0.45))
                        .frame(width: width * (1 - endFraction))
                        .offset(x: width * endFraction)
                }
            }
            .frame(height: 80)
            HStack {
                Text(PremiumFormat.time(start))
                Spacer()
                Text("\(minutes) min")
                    .foregroundStyle(NGColor.inkMuted)
                Spacer()
                Text(PremiumFormat.time(end))
            }
            .ngFont(.meta)
            .foregroundStyle(NGColor.inkSoft)
        }
        .padding(NGSpace.l)
        .ngMaterial()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Puls von \(PremiumFormat.time(start)) bis \(PremiumFormat.time(end)), \(minutes) Minuten")
    }

    // MARK: Art

    private var kindPicker: some View {
        VStack(alignment: .leading, spacing: NGSpace.s) {
            HStack(alignment: .firstTextBaseline) {
                Text("Art")
                    .ngFont(.sectionTitle)
                    .foregroundStyle(NGColor.ink)
                Spacer()
                Text("Vorschlag: \(candidate.type.shortLabel) · \(Int((candidate.typeConfidence * 100).rounded())) %")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
            }
            NGChipRow(options: Self.kinds.map { (value: $0, label: $0.label, icon: Optional($0.ngIcon)) },
                      isOn: { $0 == type }, wrap: true) { kind in
                withAnimation(NGMotion.luxe(0.25)) { type = kind }
            }
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    // MARK: Zeitraum

    /// Beginn und Ende als Uhrzeit mit Steppern in 5-Minuten-Schritten; mindestens 5 min.
    private var timeCard: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Zeitraum")
                .ngFont(.sectionTitle)
                .foregroundStyle(NGColor.ink)
                .padding(.bottom, 6)
            timeRow(isStart: true)
            Rectangle().fill(NGColor.hairline).frame(height: 0.5)
            timeRow(isStart: false)
            Text("\(minutes) min · mindestens 5 min")
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkMuted)
                .padding(.top, 6)
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    private func timeRow(isStart: Bool) -> some View {
        let fraction = isStart ? startFraction : endFraction
        let shifted = Int((total * (isStart ? fraction : fraction - 1) / 60).rounded())
        let detected = isStart ? candidate.start : candidate.end
        let note: String
        if shifted == 0 {
            note = "Wie erkannt"
        } else {
            note = "Erkannt \(PremiumFormat.time(detected)) · \(abs(shifted)) min " + (shifted > 0 ? "später" : "früher")
        }
        let step = 300 / total
        let minimum = min(0.5, 300 / total)
        return HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(isStart ? "Beginn" : "Ende")
                    .ngFont(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(NGColor.ink)
                Text(note)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
            Spacer()
            NGStepper(accessibilityName: isStart ? "Beginn" : "Ende",
                      canDecrement: isStart ? startFraction > 0.0001 : endFraction - step >= startFraction + minimum - 0.0001,
                      canIncrement: isStart ? startFraction + step <= endFraction - minimum + 0.0001 : endFraction < 0.9999,
                      compact: true,
                      onStep: { delta in
                          if isStart {
                              startFraction = min(max(0, startFraction + Double(delta) * step), endFraction - minimum)
                          } else {
                              endFraction = max(min(1, endFraction + Double(delta) * step), startFraction + minimum)
                          }
                          dragTick += 1
                      }) {
                Text(PremiumFormat.time(isStart ? start : end))
                    .font(NGFont.fixed(20, weight: 400))
                    .foregroundStyle(NGColor.ink)
                    .contentTransition(.numericText())
            }
        }
        .frame(minHeight: 56)
    }

    // MARK: Daten

    private var calories: (kcal: Double, fromHeartRate: Bool) {
        let controller = ActiveWorkoutController.shared
        let profile = controller.profile
        let weight = controller.weightKg ?? 75
        if points.count >= 3 {
            let kcal = TrainingMath.calories(points, weightKg: weight, age: Double(profile.age ?? 30), sex: profile.biologicalSex)
            if kcal > 0 { return (kcal, true) }
        }
        // Ohne Puls: MET-Schätzung je Art.
        let met: Double
        switch type {
        case .laufen: met = 9
        case .rad: met = 7
        case .hiit: met = 8
        case .gehen: met = 4
        case .kraft: met = 5
        default: met = 5
        }
        return (met * weight * end.timeIntervalSince(start) / 3600, false)
    }

    private var dataCard: some View {
        let values = points.map(\.bpm)
        let avg = values.isEmpty ? nil : values.reduce(0, +) / values.count
        let energy = calories
        let fraction = (endFraction - startFraction)
        let distance = candidate.distanceMeters.map { $0 * fraction }
        let distanceText: String
        var distanceOK: Bool?
        if type == .kraft || type == .hiit {
            distanceText = "bei \(type.shortLabel) nicht nötig"
        } else if let distance, distance > 100 {
            distanceText = "etwa \(PremiumFormat.fix(distance / 1000, 2)) km aus dem Schrittzähler (geschätzt)"
            distanceOK = true
        } else {
            distanceText = "keine Distanz – im Abschluss eintragbar"
        }
        return VStack(alignment: .leading, spacing: 4) {
            Text("Vorhandene Daten")
                .ngFont(.sectionTitle)
                .foregroundStyle(NGColor.ink)
                .padding(.bottom, 6)
            dataRow("Puls", avg.map { "Ø \($0) · max \(values.max() ?? $0) · Zonen" } ?? "keine Pulsdaten in diesem Zeitraum", ok: avg != nil)
            dataRow("Kalorien", "etwa \(PremiumFormat.num(energy.kcal)) kcal " + (energy.fromHeartRate ? "aus dem Puls" : "(geschätzt)"), ok: true)
            dataRow("Ort", candidate.placeName ?? "kein Trainingsort", ok: candidate.placeName != nil)
            dataRow("Distanz und GPS", distanceText, ok: distanceOK)
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    private func dataRow(_ title: String, _ detail: String, ok: Bool?) -> some View {
        HStack(spacing: NGSpace.s) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .ngFont(.body)
                    .fontWeight(.semibold)
                    .foregroundStyle(NGColor.ink)
                Text(detail)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            NGIcon(name: ok == true ? .check : .minus, size: 14, strokeWidth: 2.4)
                .foregroundStyle(ok == true ? NGColor.jadeLight : NGColor.inkMuted)
        }
        .padding(.vertical, 10)
        .overlay(alignment: .top) { Rectangle().fill(NGColor.hairline).frame(height: 0.5) }
        .accessibilityElement(children: .combine)
    }

    // MARK: Übungen

    private func templateCard(_ template: WorkoutTemplate) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            NGOptionRow(label: "Vorlage „\(template.name)“ übernehmen",
                        sub: "\(template.exerciseNames.count) Übungen mit den Werten vom letzten Mal – danach anpassbar") {
                Toggle("Vorlage übernehmen", isOn: $useTemplate).labelsHidden().toggleStyle(.ng)
            }
            if !useTemplate {
                Text("Ohne Vorlage zählt die Einheit fürs Wochenziel, aber nicht für den Kraftverlauf.")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    // MARK: Weiter

    private var bottom: some View {
        VStack(spacing: 4) {
            NGGoldButton(title: "Weiter zum Abschluss", action: proceed)
            NGTextButton("Kein Training", role: .quiet) {
                TrainingDetectionStore.shared.reject(candidate)
                onClose()
            }
        }
        .padding(.horizontal, NGLayout.margin)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .background(
            LinearGradient(colors: [NGColor.ground.opacity(0), NGColor.ground.opacity(0.94)], startPoint: .top, endPoint: .center)
                .ignoresSafeArea()
        )
    }

    private func proceed() {
        let template = self.template
        var workout = ActiveWorkout(
            type: type, name: type == .kraft ? (template?.name ?? "") : "", templateID: template?.id, startedAt: start
        )
        workout.endedAt = end
        workout.heartRate = points
        workout.detected = true
        workout.countsTowardGoal = true
        if type != .kraft, type != .hiit, let distance = candidate.distanceMeters {
            workout.distanceMeters = distance * (endFraction - startFraction)
        }
        if let steps = candidate.steps { workout.steps = Int(Double(steps) * (endFraction - startFraction)) }
        if let template, useTemplate {
            workout.exercises = Self.exercises(template, store: store, start: start, end: end)
        }
        Feedback.play(.success)
        onContinue(workout)
    }

    /// Übungen der Vorlage mit den Werten vom letzten Mal, als "nicht bestätigt" (geschätzt).
    private static func exercises(_ template: WorkoutTemplate, store: TrainingAvatarStore, start: Date, end: Date) -> [WorkoutExerciseInput] {
        let names = template.exerciseNames
        let totalSets = names.reduce(0) { $0 + (store.lastSnapshot(forExercise: $1)?.sets ?? 3) }
        let step = end.timeIntervalSince(start) / Double(max(totalSets, 1))
        var index = 0
        return names.map { name in
            let snapshot = store.lastSnapshot(forExercise: name)
            let count = max(snapshot?.sets ?? 3, 1)
            let sets = (0..<count).map { _ -> WorkoutSetInput in
                index += 1
                var set = WorkoutSetInput()
                if let snapshot {
                    set.kgText = NutritionFormat.amount(snapshot.kg)
                    set.repsText = "\(snapshot.reps)"
                }
                set.isDone = snapshot != nil
                set.isEstimated = true
                set.startedAt = start.addingTimeInterval(step * Double(index - 1))
                set.completedAt = start.addingTimeInterval(step * Double(index))
                return set
            }
            return WorkoutExerciseInput(name: name, sets: sets)
        }
    }
}
