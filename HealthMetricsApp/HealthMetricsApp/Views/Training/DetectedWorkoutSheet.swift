import SwiftUI

/// Teil 18 · "Training übernehmen" (`4_uebernehmen.png`): Art (Vorschlag vorausgewählt), Zeitraum über der
/// Pulskurve mit zwei Griffen zum Kürzen, vorhandene Daten, bei Kraft die Vorlage mit den Werten vom
/// letzten Mal. "Weiter zum Abschluss" öffnet den Abschluss aus Teil 14 (`source: .detected`).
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

    private static let green = AppPalette.fillSuccess
    private static let kinds: [WorkoutType] = [.kraft, .laufen, .rad, .hiit, .gehen, .sonst]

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
            ScreenGlow(colors: (Self.green.opacity(0.14), AppPalette.accentBlue.opacity(0.05)))
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    kindPicker
                    timeCard
                    dataCard
                    if let template { templateCard(template) }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 150)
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

    // MARK: Kopf & Art

    private var header: some View {
        ZStack {
            Text("Training übernehmen")
                .font(AppPalette.font(19, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            HStack {
                NutritionHeaderButton(icon: "xmark", label: "Schließen", action: onClose)
                Spacer()
            }
        }
    }

    private var kindPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: "Art")
                Spacer()
                Text("Vorschlag: \(candidate.type.shortLabel) · \(Int((candidate.typeConfidence * 100).rounded())) %")
                    .font(AppPalette.font(13.5, .semibold))
                    .foregroundStyle(Self.green)
            }
            HStack(spacing: 6) {
                ForEach(Self.kinds, id: \.self) { kind in
                    let selected = kind == type
                    Button {
                        withAnimation(.premium(0.25)) { type = kind }
                        Feedback.play(.select)
                    } label: {
                        VStack(spacing: 6) {
                            Image(systemName: kind.systemImage)
                                .font(.system(size: 17, weight: .semibold))
                            Text(kind == .sonst ? "Sonst." : (kind == .rad ? "Rad" : kind.shortLabel))
                                .font(AppPalette.font(12, .bold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .foregroundStyle(selected ? Self.green : AppPalette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 70)
                        .background(selected ? Self.green.opacity(0.12) : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
                            .strokeBorder(selected ? Self.green.opacity(0.7) : Color.white.opacity(0.07), lineWidth: selected ? 1.5 : 1))
                    }
                    .buttonStyle(PlayfulPressStyle())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
    }

    // MARK: Zeitraum

    private var timeCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Zeitraum")
                    .font(AppPalette.font(19, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Text("\(minutes) Min.")
                    .font(AppPalette.font(15))
                    .foregroundStyle(AppPalette.textSecondary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            GeometryReader { proxy in
                let width = proxy.size.width
                let height = proxy.size.height
                ZStack(alignment: .topLeading) {
                    Color.white.opacity(0.03)
                    if candidate.heartRate.count >= 3 {
                        DetectedPulseCurve(points: candidate.heartRate, start: candidate.start, end: candidate.end)
                            .padding(.vertical, 18)
                    } else {
                        Text(candidate.signals.joined(separator: " · "))
                            .font(AppPalette.font(13))
                            .foregroundStyle(AppPalette.textMuted)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    // Abgedunkelt außerhalb der Auswahl.
                    Rectangle().fill(Color.black.opacity(0.55))
                        .frame(width: width * startFraction)
                    Rectangle().fill(Color.black.opacity(0.55))
                        .frame(width: width * (1 - endFraction))
                        .offset(x: width * endFraction)
                    RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
                        .strokeBorder(Self.green, lineWidth: 2.5)
                        .frame(width: max(24, width * (endFraction - startFraction)), height: height)
                        .offset(x: width * startFraction)
                    handle(width: width, height: height, isStart: true)
                    handle(width: width, height: height, isStart: false)
                }
                .clipShape(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                .coordinateSpace(name: "trim")
            }
            .frame(height: 170)
            HStack(spacing: 6) {
                (Text("Start ").foregroundColor(AppPalette.textPrimary) + Text(PremiumFormat.time(start)).foregroundColor(AppPalette.textPrimary).bold())
                Spacer(minLength: 4)
                Text("Griffe ziehen zum Kürzen")
                    .foregroundStyle(AppPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 4)
                (Text("Ende ").foregroundColor(AppPalette.textPrimary) + Text(PremiumFormat.time(end)).foregroundColor(AppPalette.textPrimary).bold())
            }
            .font(AppPalette.font(13.5))
            .monospacedDigit()
        }
        .nutritionCard(padding: 18)
    }

    private func handle(width: CGFloat, height: CGFloat, isStart: Bool) -> some View {
        let fraction = isStart ? startFraction : endFraction
        return Capsule()
            .fill(Self.green)
            .frame(width: 12, height: 44)
            .frame(width: 44, height: height)
            .contentShape(Rectangle())
            .offset(x: width * fraction - 22)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("trim"))
                    .onChanged { value in
                        let raw = min(1, max(0, value.location.x / max(width, 1)))
                        // Mindestens 5 Minuten bleiben übrig.
                        let minimum = min(0.5, 300 / total)
                        let previousMinute = Int(total * fraction / 60)
                        if isStart {
                            startFraction = min(raw, endFraction - minimum)
                        } else {
                            endFraction = max(raw, startFraction + minimum)
                        }
                        let currentMinute = Int(total * (isStart ? startFraction : endFraction) / 60)
                        if currentMinute != previousMinute { dragTick += 1 }
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(isStart ? "Start \(PremiumFormat.time(start))" : "Ende \(PremiumFormat.time(end))")
            .accessibilityAdjustableAction { direction in
                let step = 60 / total
                let delta = direction == .increment ? step : -step
                if isStart { startFraction = min(max(0, startFraction + delta), endFraction - step) } else { endFraction = max(min(1, endFraction + delta), startFraction + step) }
            }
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
        return VStack(alignment: .leading, spacing: 10) {
            PremiumLabel(text: "Vorhandene Daten")
            VStack(spacing: 0) {
                dataRow(
                    "heart", AppPalette.accentRed, "Puls",
                    avg.map { "Ø \($0) · max \(values.max() ?? $0) · Zonen" } ?? "keine Pulsdaten in diesem Zeitraum",
                    ok: avg != nil
                )
                divider
                dataRow(
                    "drop", NutritionPalette.accent, "Kalorien",
                    "ca. \(PremiumFormat.num(energy.kcal)) kcal " + (energy.fromHeartRate ? "aus Puls" : "(geschätzt)"),
                    ok: true
                )
                divider
                dataRow("mappin.and.ellipse", AppPalette.accentBlue, "Ort", candidate.placeName ?? "kein Trainingsort", ok: candidate.placeName != nil)
                divider
                if type == .kraft || type == .hiit {
                    dataRow("waveform.path.ecg", AppPalette.textSecondary, "Distanz & GPS", "bei \(type.shortLabel) nicht nötig", ok: nil)
                } else if let distance, distance > 100 {
                    dataRow("waveform.path.ecg", AppPalette.textSecondary, "Distanz & GPS", "ca. \(PremiumFormat.fix(distance / 1000, 2)) km aus dem Schrittzähler (geschätzt)", ok: true)
                } else {
                    dataRow("waveform.path.ecg", AppPalette.textSecondary, "Distanz & GPS", "keine Distanz – im Abschluss eintragbar", ok: nil)
                }
            }
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        }
    }

    private var divider: some View {
        Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 56)
    }

    private func dataRow(_ icon: String, _ color: Color, _ title: String, _ detail: String, ok: Bool?) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(AppPalette.font(16, .bold)).foregroundStyle(AppPalette.textPrimary)
                Text(detail)
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Image(systemName: ok == true ? "checkmark" : "minus")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(ok == true ? Self.green : AppPalette.textMuted)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: Übungen

    private func templateCard(_ template: WorkoutTemplate) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: "Übungen")
                Spacer()
                Text("optional").font(AppPalette.font(12.5)).foregroundStyle(AppPalette.textMuted)
            }
            HStack(spacing: 14) {
                Image(systemName: "dumbbell.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Self.green)
                    .frame(width: 44, height: 44)
                    .background(Self.green.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Vorlage „\(template.name)“ übernehmen")
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("\(template.exerciseNames.count) Übungen mit den Werten vom letzten Mal – danach anpassbar")
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Toggle("", isOn: $useTemplate)
                    .labelsHidden()
                    .tint(Self.green)
            }
            .padding(16)
            .background(Self.green.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Self.green.opacity(0.2), lineWidth: 1))
            if !useTemplate {
                Text("Ohne Vorlage zählt die Einheit fürs Wochenziel, aber nicht für den Kraftverlauf.")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textMuted)
            }
        }
    }

    // MARK: Weiter

    private var bottom: some View {
        VStack(spacing: 8) {
            Button(action: proceed) {
                Text("Weiter zum Abschluss")
                    .font(AppPalette.font(17, .heavy))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .background(Color.white.opacity(0.95), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            Text("Danach wie gewohnt: Intensität, Notiz, Wochenziel")
                .font(AppPalette.font(12.5))
                .foregroundStyle(AppPalette.textMuted)
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background(
            LinearGradient(colors: [AppPalette.bgApp.opacity(0), AppPalette.bgApp], startPoint: .top, endPoint: .center)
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
