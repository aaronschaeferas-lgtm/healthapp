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
            ScrollView {
                VStack(alignment: .leading, spacing: NGSpace.m) {
                    header
                    ayriCard
                    formCard
                    heartRateCard
                    saveButton
                }
                .padding(.horizontal, NGLayout.margin)
                .padding(.top, 12)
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
        VStack(alignment: .leading, spacing: 8) {
            NGWindowHead(title: "Training nachtragen", onClose: { controller.closeLog() })
            Text("Erzähl AyriAI, was du wann gemacht hast – den Puls holt die App aus deinen Gesundheitsdaten.")
                .ngFont(.body)
                .foregroundStyle(NGColor.inkBody)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: AyriAI

    private var ayriCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "sparkle").font(.footnote.weight(.bold))
                Text("AyriAI").ngFont(.callout)
            }
            .foregroundStyle(NGColor.copper)
            TextField("z. B. Gestern 18:00 bis 19:10 Push, Bankdrücken 3×8 mit 80 kg", text: $text, axis: .vertical)
                .lineLimit(2...5)
                .ngFont(.body)
                .foregroundStyle(NGColor.ink)
                .focused($textFocused)
                .submitLabel(.done)
            HStack(spacing: 10) {
                if dictation.isAvailable {
                    Button { dictation.toggle() } label: {
                        Image(systemName: dictation.isRecording ? "mic.fill" : "mic")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(dictation.isRecording ? NGColor.alertLight : NGColor.inkSoft)
                            .frame(width: 44, height: 44)
                            .background(NGColor.fill, in: Circle())
                    }
                    .buttonStyle(.ngCard)
                    .accessibilityLabel(dictation.isRecording ? "Diktieren beenden" : "Diktieren")
                }
                Spacer()
                Button(action: recognize) {
                    HStack(spacing: 8) {
                        if recognizing {
                            ProgressView().tint(NGColor.onGold)
                        } else {
                            Image(systemName: "sparkle").font(.footnote.weight(.bold))
                        }
                        Text(recognizing ? "Erkenne …" : "Erkennen").ngFont(.body)
                    }
                    .foregroundStyle(NGColor.onGold)
                    .padding(.horizontal, 18)
                    .frame(height: 44)
                    .background(NGColor.copper, in: Capsule())
                }
                .buttonStyle(.ngCard)
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || recognizing)
                .opacity(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.5 : 1)
            }
            if let hint {
                Text(hint)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .ngMaterial()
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
                                Text(type.shortLabel).ngFont(.body)
                            }
                            .foregroundStyle(draft.type == type ? type.color : NGColor.inkSoft)
                            .padding(.horizontal, 14)
                            .frame(height: 40)
                            .background(draft.type == type ? type.color.opacity(0.12) : NGColor.fillSoft, in: Capsule())
                            .overlay(Capsule().strokeBorder(draft.type == type ? type.color.opacity(0.5) : NGColor.fill, lineWidth: 1))
                        }
                        .buttonStyle(.ngCard)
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
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                Spacer()
                Text(TrainingMath.clock(draft.duration))
                    .ngFont(.body)
                    .monospacedDigit()
                    .foregroundStyle(draft.isValid ? NGColor.ink : NGColor.alertLight)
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
                        Text("km").foregroundStyle(NGColor.inkMuted)
                    }
                }
            }
            if draft.type.isStrength { exercisesEditor }
            rpeRow
            TextField("Notiz (optional)", text: $draft.note, axis: .vertical)
                .lineLimit(1...4)
                .ngFont(.body)
                .foregroundStyle(NGColor.ink)
                .padding(14)
                .background(NGColor.fillSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(18)
        .ngMaterial()
    }

    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .ngFont(.body)
                .foregroundStyle(NGColor.ink)
            Spacer(minLength: 8)
            content()
                .ngFont(.body)
                .foregroundStyle(NGColor.ink)
        }
        .frame(minHeight: 44)
    }

    private var exercisesEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: "Übungen", color: NGColor.inkMuted, size: 11)
                Spacer()
                Menu {
                    ForEach(store.templates.filter(\.type.isStrength)) { template in
                        Button("Aus \(template.name)") { applyTemplate(template) }
                    }
                    Button("Leere Übung") {
                        draft.exercises.append(TrainingLogDraft.Exercise(name: "", sets: 3, reps: 10, kg: nil))
                    }
                } label: {
                    Text("+ Übung").ngFont(.body).foregroundStyle(NGColor.gold)
                }
            }
            if draft.exercises.isEmpty {
                Text("Optional – ohne Übungen zählt das Training trotzdem.")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
            ForEach($draft.exercises) { $exercise in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        TextField("Übung", text: $exercise.name)
                            .ngFont(.body)
                            .foregroundStyle(NGColor.ink)
                        Button {
                            draft.exercises.removeAll { $0.id == exercise.id }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(NGColor.inkMuted)
                                .frame(width: 28, height: 28)
                                .background(NGColor.fill, in: Circle())
                                .frame(minWidth: 44, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Übung entfernen")
                        .buttonStyle(.ngCard)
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
                            .ngFont(.body)
                            Text("kg").ngFont(.meta).foregroundStyle(NGColor.inkMuted)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 40)
                        .background(NGColor.fillSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .padding(12)
                .background(NGColor.fillSoft, in: RoundedRectangle(cornerRadius: NGRadius.card, style: .continuous))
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
                Text("\(value.wrappedValue)").ngFont(.body).monospacedDigit()
                Text(unit).ngFont(.meta).foregroundStyle(NGColor.inkMuted)
            }
            .frame(minWidth: 34)
            Button { value.wrappedValue = min(range.upperBound, value.wrappedValue + 1) } label: {
                Image(systemName: "plus").font(.caption2.weight(.bold)).frame(width: 26, height: 26)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Mehr")
        }
        .foregroundStyle(NGColor.ink)
        .buttonStyle(.ngCard)
        .padding(.horizontal, 6)
        .frame(height: 40)
        .background(NGColor.fillSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
                PremiumLabel(text: "Intensität (RPE)", color: NGColor.inkMuted, size: 11)
                Spacer()
                if draft.rpe != nil {
                    Button("Leeren") { draft.rpe = nil }
                        .ngFont(.callout)
                        .foregroundStyle(NGColor.inkMuted)
                }
            }
            HStack(spacing: 4) {
                ForEach(1...10, id: \.self) { value in
                    Button { draft.rpe = value } label: {
                        Text("\(value)")
                            .ngFont(.callout)
                            .foregroundStyle(value <= (draft.rpe ?? 0) ? NGColor.onGold : NGColor.inkSoft)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(value <= (draft.rpe ?? 0) ? (value >= 8 ? NGColor.copper : NGColor.gold) : NGColor.fillSoft,
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.ngCard)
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
                NGIcon(name: .heartFill, size: 18).foregroundStyle(NGColor.copperLight)
                if loadingHeartRate {
                    Text("Suche Pulswerte …")
                        .ngFont(.body)
                        .foregroundStyle(NGColor.inkSoft)
                    Spacer()
                    ProgressView().tint(NGColor.inkSoft)
                } else if beats.isEmpty {
                    Text(draft.isValid ? "Keine Pulswerte für diesen Zeitraum" : "Zeitraum prüfen")
                        .ngFont(.body)
                        .foregroundStyle(NGColor.inkSoft)
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ø \(beats.reduce(0, +) / beats.count) · max \(beats.max() ?? 0) bpm")
                            .ngFont(.body)
                            .foregroundStyle(NGColor.ink)
                        Text("\(beats.count) Werte aus \(fromGoogle ? "Google Health" : "Apple Health")")
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkMuted)
                    }
                }
                Spacer(minLength: 0)
            }
            if points.count > 1 {
                HeartRateLine(points: points, now: draft.end)
                    .frame(height: 70)
            }
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    // MARK: Sichern

    private var saveButton: some View {
        NGGoldButton(title: "Training eintragen", icon: .check) {
            if dictation.isRecording { dictation.stop() }
            controller.saveLog(draft, heartRates: heartRates, fromGoogle: fromGoogle, store: store)
        }
        .disabled(!draft.isValid || loadingHeartRate)
        .opacity(draft.isValid && !loadingHeartRate ? 1 : 0.5)
    }
}
