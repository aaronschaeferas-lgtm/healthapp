import SwiftUI

/// "Training nachtragen" (Teil 14b): Training in eigenen Worten beschreiben (tippen oder diktieren) –
/// AyriAI füllt daraus das Formular, das sich danach prüfen und anpassen lässt. Für den Zeitraum kommt der
/// Puls aus Google Health (sonst Apple Health). Ohne AyriAI-Schlüssel dient das Formular als manuelle
/// Eingabe.
struct TrainingLogView: View {
    @ObservedObject var controller: ActiveWorkoutController
    @ObservedObject var store: TrainingAvatarStore

    @StateObject private var dictation = SpeechDictation()
    @State private var text = ""
    @State private var draft = TrainingLogDraft.empty()
    @State private var recognizing = false
    @State private var recognized = false
    @State private var hint: String?
    @State private var distanceText = ""
    @State private var heartRates: [HeartRateSample] = []
    @State private var fromGoogle = false
    @State private var loadingHeartRate = false
    @FocusState private var textFocused: Bool

    private var color: Color { draft.type.color }

    var body: some View {
        ZStack(alignment: .top) {
            ScreenGlow(colors: (VelaColor.accentStrain.opacity(0.14), color.opacity(0.06)))
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    ayriCard
                    formCard
                    heartRateCard
                    saveButton
                }
                .padding(.horizontal, 16)
                .padding(.top, 18)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear {
            if let prepared = controller.logDraft {
                draft = prepared
                distanceText = prepared.distanceKm.map { TrainingMath.decimal($0, 2) } ?? ""
                recognized = true
            } else if let initial = controller.logText, !initial.isEmpty, text.isEmpty {
                text = initial
                recognize()
            }
        }
        .onChange(of: dictation.transcript) { _, value in
            if dictation.isRecording { text = value }
        }
        .onDisappear { if dictation.isRecording { dictation.stop() } }
        .task(id: rangeKey) { await loadHeartRate() }
        .onChange(of: draft.start) { _, start in
            // Beginn nach hinten verschoben: Ende mitziehen, Dauer bleibt erhalten.
            if draft.end <= start { draft.end = min(start.addingTimeInterval(3600), Date()) }
        }
    }

    // MARK: Kopf

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Training nachtragen")
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textPrimary)
                Text("Erzähl AyriAI, was du wann gemacht hast – den Puls holt die App aus Google Health.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            IconCircleButton(systemImage: "xmark", accessibilityLabel: "Schließen") { controller.closeLog() }
        }
    }

    // MARK: AyriAI

    private var ayriCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "sparkle").font(.footnote.weight(.bold))
                Text("AyriAI").font(VelaFont.label)
            }
            .foregroundStyle(VelaColor.accentStrain)
            TextField("z. B. Gestern 18:00 bis 19:10 Push, Bankdrücken 3×8 mit 80 kg", text: $text, axis: .vertical)
                .lineLimit(2...5)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
                .focused($textFocused)
                .submitLabel(.done)
            HStack(spacing: 10) {
                if dictation.isAvailable {
                    Button { dictation.toggle() } label: {
                        Image(systemName: dictation.isRecording ? "mic.fill" : "mic")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(dictation.isRecording ? VelaColor.statusCritical : VelaColor.textSecondary)
                            .frame(width: 44, height: 44)
                            .background(VelaColor.bgOverlay, in: Circle())
                    }
                    .buttonStyle(VelaPlainPressStyle())
                    .accessibilityLabel(dictation.isRecording ? "Diktieren beenden" : "Diktieren")
                }
                Spacer()
                Button(action: recognize) {
                    HStack(spacing: 8) {
                        if recognizing {
                            ProgressView().tint(VelaColor.bgBase)
                        } else {
                            Image(systemName: "sparkle").font(.footnote.weight(.bold))
                        }
                        Text(recognizing ? "Erkenne …" : "Erkennen").font(VelaFont.bodyM)
                    }
                    .foregroundStyle(VelaColor.bgBase)
                    .padding(.horizontal, 18)
                    .frame(height: 44)
                    .background(VelaColor.accentStrain, in: Capsule())
                }
                .buttonStyle(VelaPlainPressStyle())
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || recognizing)
                .opacity(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
            }
            if let hint {
                Text(hint)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .background(VelaColor.accentStrain.opacity(0.07), in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.accentStrain.opacity(0.25), lineWidth: 1))
    }

    private func recognize() {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty, !recognizing else { return }
        if dictation.isRecording { dictation.stop() }
        textFocused = false
        recognizing = true
        hint = nil
        let templates = store.templates
        Task { @MainActor in
            let key = APIKeySettingsStore.currentKey
            var result: TrainingLogDraft?
            if APIKeySettingsStore.hasAnyKey {
                if let raw = try? await FitnessBriefingService.generateJSON(
                    prompt: TrainingLogParser.prompt(text: input, now: Date(), templates: templates), apiKey: key,
                    maxOutputTokens: 800, thinkingBudget: 0, timeout: 20, retryOnTimeout: false
                ) {
                    result = TrainingLogParser.parse(json: raw)
                }
                if result == nil { hint = "AyriAI war nicht erreichbar – grob erkannt, bitte kurz prüfen." }
            } else {
                hint = "Ohne AyriAI-Schlüssel grob erkannt – bitte kurz prüfen."
            }
            let parsed = result ?? TrainingLogParser.parseLocally(input, templates: templates)
            withAnimation(.premium(0.4)) {
                draft = parsed
                distanceText = parsed.distanceKm.map { TrainingMath.decimal($0, 2) } ?? ""
                recognized = true
            }
            recognizing = false
            Feedback.play(.soft)
        }
    }

    // MARK: Formular

    private var formCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(WorkoutType.allCases) { type in
                        Button { withAnimation(.premium(0.3)) { draft.type = type } } label: {
                            HStack(spacing: 6) {
                                Image(systemName: type.systemImage).font(.footnote.weight(.semibold))
                                Text(type.shortLabel).font(VelaFont.bodyM)
                            }
                            .foregroundStyle(draft.type == type ? type.color : VelaColor.textSecondary)
                            .padding(.horizontal, 14)
                            .frame(height: 40)
                            .background(draft.type == type ? type.color.opacity(0.12) : VelaColor.bgRaised, in: Capsule())
                            .overlay(Capsule().strokeBorder(draft.type == type ? type.color.opacity(0.5) : VelaColor.bgOverlay, lineWidth: 1))
                        }
                        .buttonStyle(VelaPlainPressStyle())
                    }
                }
            }
            field("Name") {
                TextField(draft.type.label, text: $draft.name)
                    .multilineTextAlignment(.trailing)
            }
            field("Beginn") {
                DatePicker("", selection: $draft.start, in: ...Date(), displayedComponents: [.date, .hourAndMinute])
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "de_DE"))
            }
            field("Ende") {
                DatePicker("", selection: $draft.end, in: min(draft.start, Date())...Date().addingTimeInterval(300), displayedComponents: [.date, .hourAndMinute])
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "de_DE"))
            }
            HStack {
                Text("Dauer")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textTertiary)
                Spacer()
                Text(TrainingMath.clock(draft.duration))
                    .font(VelaFont.bodyM)
                    .monospacedDigit()
                    .foregroundStyle(draft.isValid ? VelaColor.textPrimary : VelaColor.statusCritical)
            }
            if draft.type.measuresDistance || draft.type == .schwimmen {
                field("Distanz") {
                    HStack(spacing: 4) {
                        TextField("0,0", text: $distanceText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .onChange(of: distanceText) { _, value in
                                draft.distanceKm = Double(value.replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 ? $0 : nil }
                            }
                        Text("km").foregroundStyle(VelaColor.textTertiary)
                    }
                }
            }
            if draft.type.isStrength { exercisesEditor }
            rpeRow
            TextField("Notiz (optional)", text: $draft.note, axis: .vertical)
                .lineLimit(1...4)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
                .padding(14)
                .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
        }
        .padding(18)
        .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderSubtle, lineWidth: 1))
    }

    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
            Spacer(minLength: 8)
            content()
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
        }
        .frame(minHeight: 44)
    }

    private var exercisesEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: "Übungen", color: VelaColor.textTertiary, size: 11)
                Spacer()
                Menu {
                    ForEach(store.templates.filter(\.type.isStrength)) { template in
                        Button("Aus \(template.name)") { applyTemplate(template) }
                    }
                    Button("Leere Übung") {
                        draft.exercises.append(TrainingLogDraft.Exercise(name: "", sets: 3, reps: 10, kg: nil))
                    }
                } label: {
                    Text("+ Übung").font(VelaFont.bodyM).foregroundStyle(VelaColor.actionPrimary)
                }
            }
            if draft.exercises.isEmpty {
                Text("Optional – ohne Übungen zählt das Training trotzdem.")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textTertiary)
            }
            ForEach($draft.exercises) { $exercise in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        TextField("Übung", text: $exercise.name)
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.textPrimary)
                        Button {
                            draft.exercises.removeAll { $0.id == exercise.id }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(VelaColor.textTertiary)
                                .frame(width: 28, height: 28)
                                .background(VelaColor.bgOverlay, in: Circle())
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Übung entfernen")
                        .buttonStyle(VelaPlainPressStyle())
                    }
                    HStack(spacing: 8) {
                        miniStepper(value: $exercise.sets, unit: "Sätze", range: 1...20)
                        miniStepper(value: $exercise.reps, unit: "Wdh.", range: 0...100)
                        HStack(spacing: 4) {
                            TextField("kg", text: Binding(
                                get: { $exercise.wrappedValue.kg.map { TrainingMath.kgText($0) } ?? "" },
                                set: { $exercise.wrappedValue.kg = Double($0.replacingOccurrences(of: ",", with: ".")) }
                            ))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.center)
                            .font(VelaFont.bodyM)
                            Text("kg").font(VelaFont.caption).foregroundStyle(VelaColor.textTertiary)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 40)
                        .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                    }
                }
                .padding(12)
                .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            }
        }
    }

    private func miniStepper(value: Binding<Int>, unit: String, range: ClosedRange<Int>) -> some View {
        HStack(spacing: 6) {
            Button { value.wrappedValue = max(range.lowerBound, value.wrappedValue - 1) } label: {
                Image(systemName: "minus").font(.caption2.weight(.bold)).frame(width: 26, height: 26)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Weniger")
            VStack(spacing: 0) {
                Text("\(value.wrappedValue)").font(VelaFont.bodyM).monospacedDigit()
                Text(unit).font(VelaFont.micro).foregroundStyle(VelaColor.textTertiary)
            }
            .frame(minWidth: 34)
            Button { value.wrappedValue = min(range.upperBound, value.wrappedValue + 1) } label: {
                Image(systemName: "plus").font(.caption2.weight(.bold)).frame(width: 26, height: 26)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Mehr")
        }
        .foregroundStyle(VelaColor.textPrimary)
        .buttonStyle(VelaPlainPressStyle())
        .padding(.horizontal, 6)
        .frame(height: 40)
        .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
    }

    private func applyTemplate(_ template: WorkoutTemplate) {
        if draft.name.isEmpty { draft.name = template.name }
        let existing = Set(draft.exercises.map(\.name))
        for name in template.exerciseNames where !existing.contains(name) {
            let reference = store.referenceSnapshot(forExercise: name)
            draft.exercises.append(TrainingLogDraft.Exercise(
                name: name, sets: reference?.sets ?? 3, reps: reference?.reps ?? 10,
                kg: reference.flatMap { $0.kg > 0 ? $0.kg : nil }
            ))
        }
    }

    private var rpeRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                PremiumLabel(text: "Intensität (RPE)", color: VelaColor.textTertiary, size: 11)
                Spacer()
                if draft.rpe != nil {
                    Button("Leeren") { draft.rpe = nil }
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
            HStack(spacing: 4) {
                ForEach(1...10, id: \.self) { value in
                    Button { draft.rpe = value } label: {
                        Text("\(value)")
                            .font(VelaFont.label)
                            .foregroundStyle(value <= (draft.rpe ?? 0) ? VelaColor.bgBase : VelaColor.textSecondary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(value <= (draft.rpe ?? 0) ? (value >= 8 ? VelaColor.accentStrain : VelaColor.actionPrimary) : VelaColor.bgRaised,
                                        in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                    }
                    .buttonStyle(VelaPlainPressStyle())
                }
            }
        }
    }

    // MARK: Puls

    private var rangeKey: String { "\(Int(draft.start.timeIntervalSince1970))-\(Int(draft.end.timeIntervalSince1970))" }

    private func loadHeartRate() async {
        guard draft.isValid, let lookup = controller.heartRateLookup else {
            heartRates = []
            return
        }
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled else { return }
        loadingHeartRate = true
        let result = await lookup(draft.start, draft.end)
        guard !Task.isCancelled else { return }
        heartRates = result.samples
        fromGoogle = result.fromGoogle
        loadingHeartRate = false
    }

    private var heartRateCard: some View {
        let points = heartRates.map { HRPoint(t: $0.date, bpm: Int($0.bpm.rounded())) }
        let beats = points.map(\.bpm)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "heart.fill").foregroundStyle(VelaColor.statusCritical)
                if loadingHeartRate {
                    Text("Suche Pulswerte …")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer()
                    ProgressView().tint(VelaColor.textSecondary)
                } else if beats.isEmpty {
                    Text(draft.isValid ? "Keine Pulswerte für diesen Zeitraum" : "Zeitraum prüfen")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ø \(beats.reduce(0, +) / beats.count) · max \(beats.max() ?? 0) bpm")
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.textPrimary)
                        Text("\(beats.count) Werte aus \(fromGoogle ? "Google Health" : "Apple Health")")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textTertiary)
                    }
                }
                Spacer(minLength: 0)
            }
            if points.count > 1 {
                HeartRateLine(points: points, now: draft.end)
                    .frame(height: 70)
            }
        }
        .padding(18)
        .background(VelaColor.statusCritical.opacity(0.05), in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.statusCritical.opacity(0.16), lineWidth: 1))
    }

    // MARK: Sichern

    private var saveButton: some View {
        Button {
            if dictation.isRecording { dictation.stop() }
            controller.saveLog(draft, heartRates: heartRates, fromGoogle: fromGoogle, store: store)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "checkmark").font(.body.weight(.heavy))
                Text("Training eintragen").font(VelaFont.titleS)
            }
            .foregroundStyle(VelaColor.bgBase)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(VelaColor.actionPrimary, in: Capsule())
        }
        .buttonStyle(VelaPlainPressStyle())
        .disabled(!draft.isValid || loadingHeartRate)
        .opacity(draft.isValid && !loadingHeartRate ? 1 : 0.5)
    }
}
