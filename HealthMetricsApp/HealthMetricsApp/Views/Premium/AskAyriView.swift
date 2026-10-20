import SwiftUI

// Teil 12 · Frag AyriAI: Blatt von unten mit Leerzustand (Vorschläge passend zur Lage),
// Unterhaltung (Frage rechts, Antwort links mit Mini-Grafik, Ursachen, Quellen, Folgefragen) und
// Eingabeleiste mit Diktieren.

// MARK: - Einstieg

private struct AskSheetItem: Identifiable {
    let id = UUID()
    let topic: AskTopic?
}

/// Legt `\.askAyri` in die Umgebung und zeigt das Blatt. Auf der Startseite und in Vollbild-Seiten, die
/// selbst Einstiege haben (Trainingsentwicklung → Übung), weil ein Blatt nur vom obersten Bildschirm aus
/// erscheinen kann.
private struct AskAyriPresenter: ViewModifier {
    @Environment(\.askAyriModel) private var model
    @State private var item: AskSheetItem?

    func body(content: Content) -> some View {
        content
            .environment(\.askAyri, model == nil ? nil : AskAyriAction { topic in item = AskSheetItem(topic: topic) })
            .sheet(item: $item) { item in
                if let model {
                    AskAyriView(model: model, topic: item.topic)
                }
            }
    }
}

extension View {
    func askAyriPresenter() -> some View {
        modifier(AskAyriPresenter())
    }
}

/// Runder 44-pt-Knopf mit dem AyriAI-Zeichen (Orbit auf Tide-Tint).
struct AskAyriButton: View {
    @Environment(\.askAyri) private var askAyri

    var body: some View {
        VelaAyriButton { askAyri?() }
    }
}

/// Chip am Ende der Detailseiten: "Frag AyriAI zu <Thema>" – der Seiten-Kontext ist vorausgefüllt.
struct AskTopicChip: View {
    let topic: AskTopic
    @Environment(\.askAyri) private var askAyri

    var body: some View {
        if let askAyri {
            Button { askAyri(topic) } label: {
                HStack(spacing: VelaSpace.s2) {
                    VelaIcon(name: .orbit, size: 18)
                        .foregroundStyle(VelaColor.accentRecovery)
                    Text("Frag AyriAI zu \(topic.title)")
                        .lineLimit(1)
                }
            }
            .buttonStyle(VelaButtonStyle(.secondary, size: .medium))
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Blatt

/// Vela · AyriAI-Blatt: Kopf (Orbit, „AyriAI“, Schließen), Chips „Thema · …“ (entfernbar) und „Letzte Fragen“,
/// Unterhaltung (Frage rechts als Blase, Antwort als Text mit Ursachen ↑ ↓ –, Mini-Grafik, Quellen, Folgefragen) und
/// die Eingabe mit Diktieren und Senden.
struct AskAyriView: View {
    @ObservedObject var model: AskAyriModel
    let topic: AskTopic?

    @StateObject private var dictation = SpeechDictation()
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""
    @State private var showingHistory = false
    @State private var topicCleared = false
    @FocusState private var inputFocused: Bool

    private static let bottomID = "ask-bottom"

    /// Seiten-Kontext (Chip „Thema · …“), solange er nicht entfernt wurde.
    private var activeTopic: AskTopic? { topicCleared ? nil : topic }

    var body: some View {
        VStack(spacing: 0) {
            header
            chips
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: VelaSpace.s6) {
                        if model.messages.isEmpty {
                            emptyState
                        } else {
                            ForEach(model.messages) { message in
                                messageView(message)
                            }
                        }
                        Color.clear.frame(height: 1).id(Self.bottomID)
                    }
                    .padding(.horizontal, VelaLayout.margin)
                    .padding(.top, VelaSpace.s3)
                    .padding(.bottom, VelaSpace.s4)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: model.messages) { _, _ in
                    withAnimation(VelaMotion.standard(VelaMotion.slow)) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
                }
            }
            inputBar
        }
        .overlay(alignment: .top) {
            if showingHistory { historyList }
        }
        .onChange(of: dictation.transcript) { _, text in
            if dictation.isRecording { input = text }
        }
        .onDisappear { if dictation.isRecording { dictation.stop() } }
        // Im Blatt öffnet ein Druck auf das Zeichen nicht erneut das Blatt.
        .environment(\.askAyri, nil)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(VelaRadius.xxl)
        .presentationBackground {
            VelaColor.bgRaised
        }
    }

    // MARK: Kopf

    private var header: some View {
        HStack(spacing: VelaSpace.s3) {
            VelaIcon(name: .orbit, size: 24)
                .foregroundStyle(VelaColor.accentRecovery)
                .frame(width: 44, height: 44)
                .background(VelaColor.stateHighTint, in: Circle())
                .overlay(Circle().strokeBorder(VelaColor.normalBandEdge, lineWidth: 1))
                .accessibilityHidden(true)
            Text("AyriAI")
                .font(VelaFont.titleL)
                .foregroundStyle(VelaColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if model.isThinking {
                VelaSpinner(size: 16, color: VelaColor.accentRecovery)
            }
            Spacer()
            VelaIconButton(icon: .close, label: "Schließen") { dismiss() }
        }
        .padding(.horizontal, VelaLayout.margin)
        .padding(.top, VelaSpace.s6)
    }

    /// „Thema · Erholung ×“ (nur vor der ersten Frage wirksam) und „Letzte Fragen“.
    @ViewBuilder
    private var chips: some View {
        let showsTopic = activeTopic != nil && model.messages.isEmpty
        if showsTopic || !model.recentQuestions.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: VelaSpace.s2) {
                    if showsTopic, let activeTopic {
                        Button {
                            withAnimation(VelaMotion.standard) { topicCleared = true }
                        } label: {
                            HStack(spacing: VelaSpace.s2) {
                                Text("Thema · \(activeTopic.title)")
                                VelaIcon(name: .close, size: 12)
                            }
                            .font(VelaFont.label)
                            .foregroundStyle(VelaColor.stateHighText)
                            .padding(.horizontal, VelaSpace.s4)
                            .frame(height: 36)
                            .background(VelaColor.stateHighTint, in: Capsule())
                            .contentShape(Capsule())
                        }
                        .buttonStyle(VelaPlainPressStyle())
                        .accessibilityLabel("Thema \(activeTopic.title) entfernen")
                    }
                    if !model.recentQuestions.isEmpty {
                        Button {
                            withAnimation(VelaMotion.standard) { showingHistory.toggle() }
                        } label: {
                            Text(showingHistory ? "Schließen" : "Letzte Fragen")
                                .font(VelaFont.label)
                                .foregroundStyle(VelaColor.textSecondary)
                                .padding(.horizontal, VelaSpace.s4)
                                .frame(height: 36)
                                .overlay(Capsule().strokeBorder(VelaColor.borderDefault, lineWidth: 1))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(VelaPlainPressStyle())
                    }
                }
                .padding(.horizontal, VelaLayout.margin)
                .padding(.vertical, VelaSpace.s1)
            }
            .scrollIndicators(.hidden)
            .padding(.top, VelaSpace.s4)
        }
    }

    private var historyList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Letzte Fragen")
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.textSecondary)
                .padding(.horizontal, VelaSpace.s4)
                .padding(.vertical, VelaSpace.s3)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(model.recentQuestions.enumerated()), id: \.offset) { index, question in
                        if index > 0 { VelaListDivider() }
                        Button {
                            withAnimation(VelaMotion.standard) { showingHistory = false }
                            send(question)
                        } label: {
                            Text(question)
                                .font(VelaFont.bodyM)
                                .foregroundStyle(VelaColor.textPrimary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .padding(.horizontal, VelaSpace.s4)
                                .padding(.vertical, VelaSpace.s2)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 360)
        }
        .background(VelaColor.bgOverlay, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        .padding(.horizontal, VelaLayout.margin)
        .padding(.top, 128)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    // MARK: Leerzustand

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            Text("Ich kenne deine Daten der letzten 90 Tage. Frag mich etwas – oder nimm einen Vorschlag.")
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, VelaSpace.s2)
            VStack(spacing: 0) {
                ForEach(Array(model.suggestions(for: activeTopic).enumerated()), id: \.element.id) { index, suggestion in
                    if index > 0 { VelaListDivider() }
                    Button { send(suggestion.text) } label: {
                        HStack(spacing: VelaSpace.s3) {
                            Image(systemName: suggestion.icon)
                                .font(.subheadline)
                                .foregroundStyle(VelaColor.textSecondary)
                                .frame(width: 24)
                                .accessibilityHidden(true)
                            Text(suggestion.text)
                                .font(VelaFont.bodyL)
                                .foregroundStyle(VelaColor.textPrimary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            VelaIcon(name: .arrowUp, size: 14)
                                .foregroundStyle(VelaColor.textTertiary)
                                .rotationEffect(.degrees(45))
                        }
                        .padding(.horizontal, VelaSpace.s4)
                        .frame(minHeight: 56)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(VelaRowButtonStyle())
                    .fadeUp(index + 1)
                }
            }
            .velaSurface()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Unterhaltung

    @ViewBuilder
    private func messageView(_ message: AskMessage) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s5) {
            HStack {
                Spacer(minLength: 56)
                Text(message.question)
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .padding(.horizontal, VelaSpace.s4)
                    .padding(.vertical, VelaSpace.s3)
                    .background(VelaColor.bgOverlay, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            }

            Group {
                switch message.state {
                case .thinking:
                    ThinkingDots()
                case .streaming(let text):
                    // Text erscheint, während AyriAI schreibt; Grafik, Ursachen und Folgefragen folgen am Ende.
                    (Text(text.replacingOccurrences(of: "**", with: "")) + Text(" ▍").foregroundColor(VelaColor.accentRecovery))
                        .font(VelaFont.bodyL)
                        .foregroundStyle(VelaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                case .answer(let answer):
                    AskAnswerView(answer: answer, model: model, onFollowUp: { send($0) })
                case .trainingLog(let log):
                    // Teil 14b: Training nachtragen direkt im Chat.
                    AskTrainingLogCard(
                        log: log,
                        onSave: { model.saveTrainingLog(message.id) },
                        onEdit: { model.editTrainingLogInForm(message.id) },
                        onDiscard: { model.discardTrainingLog(message.id) }
                    )
                case .goal(let suggestion):
                    // Teil 20: Ziel mit Datum → "Ziel anlegen" im Tab Training.
                    AskGoalCard(suggestion: suggestion) {
                        model.createGoal(message.id)
                        dismiss()
                    }
                case .failed(let reason):
                    VStack(alignment: .leading, spacing: VelaSpace.s2) {
                        Text("AyriAI ist gerade nicht erreichbar")
                            .font(VelaFont.titleS)
                            .foregroundStyle(VelaColor.textPrimary)
                        Text(reason)
                            .font(VelaFont.caption)
                            .foregroundStyle(VelaColor.textTertiary)
                        Button("Erneut senden") { model.retry(message.id) }
                            .buttonStyle(VelaButtonStyle(.secondary, size: .medium))
                            .padding(.top, VelaSpace.s1)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Eingabe

    private var inputBar: some View {
        HStack(spacing: VelaSpace.s3) {
            HStack(spacing: VelaSpace.s2) {
                TextField("", text: $input, prompt: Text("Frag AyriAI …").foregroundStyle(VelaColor.textTertiary))
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .tint(VelaColor.focusRing)
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit { send(input) }
                if dictation.isAvailable {
                    Button { dictation.toggle() } label: {
                        VelaIcon(name: dictation.isRecording ? .stop : .mic, size: 20)
                            .foregroundStyle(dictation.isRecording ? VelaColor.accentStrain : VelaColor.textSecondary)
                            .frame(width: 40, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(dictation.isRecording ? "Diktieren beenden" : "Diktieren")
                }
            }
            .padding(.leading, VelaSpace.s4)
            .padding(.trailing, VelaSpace.s1)
            .frame(minHeight: 52)
            .background(VelaColor.bgSurface, in: Capsule())
            .overlay(Capsule().strokeBorder(inputFocused ? VelaColor.focusRing : VelaColor.borderDefault, lineWidth: inputFocused ? 1.5 : 1))
            let empty = input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.isThinking
            Button { send(input) } label: {
                VelaIcon(name: .arrowUp, size: 20)
                    .foregroundStyle(VelaColor.textInverse)
                    .frame(width: 52, height: 52)
                    .background(VelaColor.actionPrimary, in: Circle())
            }
            .buttonStyle(VelaPlainPressStyle())
            .disabled(empty)
            .opacity(empty ? 0.4 : 1)
            .accessibilityLabel("Senden")
        }
        .padding(.horizontal, VelaLayout.margin)
        .padding(.top, VelaSpace.s2)
        .padding(.bottom, VelaSpace.s3)
    }

    private func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !model.isThinking else { return }
        if dictation.isRecording { dictation.stop() }
        // Seiten-Kontext gilt für die erste Frage; Folgefragen bauen auf der Unterhaltung auf.
        model.ask(trimmed, topic: model.messages.isEmpty ? activeTopic : nil)
        input = ""
        inputFocused = false
    }
}

// MARK: - Antwort

private struct AskAnswerView: View {
    let answer: AskAnswer
    let model: AskAyriModel
    let onFollowUp: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s4) {
            // Ohne Einblenden: der Text stand während des Streamings schon da.
            Text(Self.styled(answer.text))
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if !answer.causes.isEmpty {
                VStack(alignment: .leading, spacing: VelaSpace.s3) {
                    ForEach(answer.causes) { cause in
                        HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s3) {
                            Image(systemName: cause.icon)
                                .font(.subheadline)
                                .foregroundStyle(VelaColor.accentRecovery)
                                .frame(width: 20)
                                .accessibilityHidden(true)
                            Text(Self.styled(cause.text))
                                .font(VelaFont.bodyL)
                                .foregroundStyle(VelaColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .fadeUp(1)
            }

            if let closing = answer.closing {
                Text(Self.styled(closing))
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .fadeUp(2)
            }

            if let chart = answer.chart {
                let points = model.series(metric: chart.metric, days: chart.days)
                if points.count >= 2 {
                    AskChartView(chart: chart, points: points)
                        .fadeUp(3)
                }
            }

            if !answer.sources.isEmpty {
                Text("Quellen · " + answer.sources.joined(separator: " · "))
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
                    .fadeUp(4)
            }

            if !answer.followups.isEmpty {
                // Folgefragen brechen in die nächste Zeile um, statt seitlich abgeschnitten zu werden.
                FlowLayout(spacing: VelaSpace.s2, lineSpacing: VelaSpace.s2) {
                    ForEach(answer.followups, id: \.self) { question in
                        Button { onFollowUp(question) } label: {
                            Text(question)
                                .font(VelaFont.bodyM)
                                .foregroundStyle(VelaColor.textPrimary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, VelaSpace.s4)
                                .padding(.vertical, VelaSpace.s2)
                                .frame(minHeight: 44)
                                .overlay(Capsule().strokeBorder(VelaColor.borderDefault, lineWidth: 1))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(VelaPlainPressStyle())
                    }
                }
                .fadeUp(5)
            }
        }
    }

    /// `**…**` aus der Antwort hervorgehoben (Chalk, medium) – die wichtigste Zahl.
    static func styled(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        var string = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
        let strong = string.runs.compactMap { run in
            run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true ? run.range : nil
        }
        for range in strong {
            string[range].foregroundColor = VelaColor.textPrimary
            string[range].font = Font.custom(VelaFontName.medium, size: 17, relativeTo: .body)
        }
        return string
    }
}

/// Mini-Grafik: Balken (bis 14 Tage) bzw. Linie, hervorgehobene Tage in Tide.
private struct AskChartView: View {
    let chart: AskAnswer.Chart
    let points: [AskSeriesPoint]

    private var info: (label: String, unit: String, decimals: Int, color: Color) { AskAyriModel.metricInfo(chart.metric) }

    private static let dayKey: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private func isHighlighted(_ point: AskSeriesPoint) -> Bool {
        chart.highlight.contains(Self.dayKey.string(from: point.date))
    }

    var body: some View {
        let info = self.info
        let values = points.map(\.value)
        let average = Statistics.mean(values)
        let maxValue = max(values.max() ?? 1, 0.0001)
        let minValue = values.min() ?? 0
        let useBars = chart.kind == .bars && points.count <= 14

        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack {
                Text("\(info.label) · letzte \(chart.days) Tage")
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                Spacer()
                Text("Ø " + PremiumFormat.fix(average, info.decimals) + (info.unit.isEmpty ? "" : " " + info.unit))
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .monospacedDigit()
            }

            if useBars {
                HStack(alignment: .bottom, spacing: VelaSpace.s2) {
                    ForEach(points.indices, id: \.self) { index in
                        let point = points[index]
                        let highlighted = isHighlighted(point)
                        VStack(spacing: VelaSpace.s1) {
                            RoundedRectangle(cornerRadius: VelaRadius.xs, style: .continuous)
                                .fill(highlighted ? VelaColor.accentRecovery : VelaColor.dataNeutral)
                                .frame(height: max(6, 64 * CGFloat(point.value / maxValue)))
                                .growY(delay: Double(index) * 0.03)
                            Text(PremiumFormat.weekdayShort(point.date))
                                .font(VelaFont.micro)
                                .foregroundStyle(highlighted ? VelaColor.textPrimary : VelaColor.textTertiary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 86, alignment: .bottom)
            } else {
                GeometryReader { geo in
                    let span = max(maxValue - minValue, 0.0001)
                    let step = geo.size.width / CGFloat(max(points.count - 1, 1))
                    let position: (Int) -> CGPoint = { index in
                        CGPoint(x: CGFloat(index) * step,
                                y: geo.size.height - 6 - (geo.size.height - 12) * CGFloat((points[index].value - minValue) / span))
                    }
                    ZStack {
                        Path { path in
                            for index in points.indices {
                                if index == 0 { path.move(to: position(index)) } else { path.addLine(to: position(index)) }
                            }
                        }
                        .stroke(VelaColor.accentRecovery, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        ForEach(points.indices.filter { isHighlighted(points[$0]) }, id: \.self) { index in
                            Circle()
                                .fill(VelaColor.textPrimary)
                                .frame(width: 8, height: 8)
                                .position(position(index))
                        }
                    }
                }
                .frame(height: 80)
            }
        }
        .padding(VelaSpace.s4)
        .velaSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(info.label), letzte \(chart.days) Tage, Durchschnitt \(PremiumFormat.fix(average, info.decimals)) \(info.unit)")
    }
}

/// Drei ruhig pulsierende Tide-Punkte, solange AyriAI nachdenkt.
private struct ThinkingDots: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: VelaSpace.s2) {
                ForEach(0..<3, id: \.self) { index in
                    let phase = (time * 1.6 - Double(index) * 0.3).truncatingRemainder(dividingBy: 2)
                    let glow = phase < 1 ? sin(phase * .pi) : 0
                    Circle()
                        .fill(VelaColor.accentRecovery)
                        .frame(width: 8, height: 8)
                        .opacity(0.3 + 0.7 * glow)
                }
            }
        }
        .frame(height: 24)
        .accessibilityLabel("AyriAI denkt nach")
    }
}

// MARK: - Training nachtragen (Teil 14b)

/// Entwurf eines nachgetragenen Trainings im Chat: erkannte Daten, Puls aus Google Health (mit Abdeckung),
/// Korrekturen per Nachricht, "Eintragen" / "Formular" / "Verwerfen".
/// Teil 20: "Klingt nach einem Ziel" mit Zusammenfassung und "Ziel anlegen".
private struct AskGoalCard: View {
    let suggestion: AskGoalSuggestion
    let onCreate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            Text("Klingt nach einem Ziel! Ich plane dir die Wochen bis dahin – mit Einschätzung, Phasen und Schlüssel-Einheiten.")
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: VelaSpace.s3) {
                VelaIcon(name: .goal, size: 20)
                    .foregroundStyle(VelaColor.textSecondary)
                Text(suggestion.summary)
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(VelaSpace.s4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .velaSurface()
            if suggestion.status == .created {
                Text("✓ Geöffnet im Tab Training")
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.stateHighText)
            } else {
                Button("Ziel anlegen") {
                    Feedback.play(.press)
                    onCreate()
                }
                .buttonStyle(VelaButtonStyle(.primary, size: .medium))
            }
        }
    }
}

private struct AskTrainingLogCard: View {
    let log: AskTrainingLog
    let onSave: () -> Void
    let onEdit: () -> Void
    let onDiscard: () -> Void

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE, d. MMM"
        return formatter
    }()

    private var draft: TrainingLogDraft { log.draft }

    var body: some View {
        switch log.status {
        case .parsing:
            HStack(spacing: 10) {
                VelaSpinner(size: 16, color: VelaColor.textSecondary)
                Text("Ich lese dein Training …")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
            }
            .padding(.top, 6)
        case .superseded:
            Text("Entwurf aktualisiert ↓")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textTertiary)
                .padding(.top, 6)
        case .discarded:
            Text("Verworfen.")
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textTertiary)
                .padding(.top, 6)
        case .saved:
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title3)
                    .foregroundStyle(VelaColor.stateHighText)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Eingetragen")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(summaryLine)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                }
            }
            .padding(.top, 4)
        case .loadingPulse, .ready:
            card
        }
    }

    private var summaryLine: String {
        let title = draft.name.isEmpty ? draft.type.label : draft.name
        return "\(title) · \(Self.dayFormatter.string(from: draft.start)) · \(PremiumFormat.time(draft.start))–\(PremiumFormat.time(draft.end))"
    }

    private var card: some View {
        let color = draft.type.color
        let beats = log.heartRates.map(\.bpm)
        let minutes = Int((draft.duration / 60).rounded())
        return VStack(alignment: .leading, spacing: 14) {
            Text("So würde ich es eintragen:")
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: draft.type.systemImage)
                        .font(.body)
                        .foregroundStyle(color)
                        .frame(width: 40, height: 40)
                        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(draft.name.isEmpty ? draft.type.label : draft.name)
                            .font(VelaFont.titleS)
                            .foregroundStyle(VelaColor.textPrimary)
                        Text("\(Self.dayFormatter.string(from: draft.start)) · \(PremiumFormat.time(draft.start))–\(PremiumFormat.time(draft.end)) · \(TrainingMath.clock(draft.duration))")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                }
                if let km = draft.distanceKm {
                    detail("Distanz", "\(TrainingMath.decimal(km, 2)) km")
                }
                if !draft.exercises.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(draft.exercises) { exercise in
                            Text("\(exercise.name) · \(exercise.sets) × \(exercise.reps)\(exercise.kg.map { " · \(TrainingMath.kgText($0)) kg" } ?? "")")
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(VelaColor.textSecondary)
                        }
                    }
                }
                if let rpe = draft.rpe { detail("Intensität", "RPE \(rpe)") }
                Rectangle().fill(VelaColor.borderSubtle).frame(height: 1)
                if log.status == .loadingPulse {
                    HStack(spacing: 8) {
                        VelaSpinner(size: 16, color: VelaColor.textSecondary)
                        Text("Hole Pulswerte aus Google Health …")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                } else if beats.isEmpty {
                    Text("Keine Pulswerte für diesen Zeitraum – du kannst trotzdem eintragen, fehlende Werte lädt die App später nach.")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "heart.fill").foregroundStyle(VelaColor.accentStrain)
                        Text("Ø \(Int((beats.reduce(0, +) / Double(beats.count)).rounded())) · max \(Int(beats.max() ?? 0)) bpm")
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.textPrimary)
                        Spacer(minLength: 0)
                        Text(log.fromGoogle ? "Google Health" : "Apple Health")
                            .font(VelaFont.caption)
                            .foregroundStyle(VelaColor.textTertiary)
                    }
                    HeartRateLine(points: log.heartRates.map { HRPoint(t: $0.date, bpm: Int($0.bpm.rounded())) }, now: draft.end)
                        .frame(height: 54)
                    if log.coverage < 0.9 {
                        Text("Puls für ca. \(Int((log.coverage * Double(minutes)).rounded())) von \(minutes) Min. – Google Health hat den Rest evtl. noch nicht synchronisiert. Die App lädt ihn automatisch nach.")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.stateLowText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(16)
            .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(color.opacity(0.25), lineWidth: 1))

            if let hint = log.hint {
                Text(hint)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textTertiary)
            }
            Text(draft.isValid
                 ? "Stimmt etwas nicht? Schreib es einfach, z. B. „Ende war 12:30“ oder „es waren 4 Sätze“."
                 : "Der Zeitraum passt noch nicht – schreib mir z. B. „von 10:10 bis 12:10“.")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(action: onSave) {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark").font(.footnote)
                        Text("Eintragen").font(VelaFont.bodyM)
                    }
                    .foregroundStyle(VelaColor.textInverse)
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .background(VelaColor.actionPrimary, in: Capsule())
                }
                .disabled(log.status != .ready || !draft.isValid)
                .opacity(log.status == .ready && draft.isValid ? 1 : 0.5)
                Button("Formular", action: onEdit)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(VelaColor.bgOverlay, in: Capsule())
                Button("Verwerfen", action: onDiscard)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textTertiary)
                    .padding(.horizontal, 8)
                    .frame(height: 40)
            }
            .buttonStyle(VelaPlainPressStyle())
        }
        .padding(.top, 2)
    }

    private func detail(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(VelaFont.labelRegular).foregroundStyle(VelaColor.textTertiary)
            Spacer()
            Text(value).font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
        }
    }
}

