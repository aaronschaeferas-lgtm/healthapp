import SwiftUI

// Teil 12 · Frag AyriAI: Blatt von unten mit Leerzustand (Kugel + Vorschläge passend zur Lage),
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

/// Runder 44-pt-Knopf mit kleiner Aurora-Kugel (Kopfzeile der Startseite, links neben den Einstellungen).
struct AskAyriButton: View {
    @Environment(\.askAyri) private var askAyri

    var body: some View {
        Button { askAyri?() } label: {
            // Statisch, damit die Startseite keine Dauer-Animation im Kopf hat.
            AuroraOrb(size: 26, showsHalo: false, paused: true)
                .frame(width: 44, height: 44)
                .background(Color.white.opacity(0.06), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityLabel("Frag AyriAI")
    }
}

/// Chip am Ende der Detailseiten: "✦ Frag AyriAI zu <Thema>" – der Seiten-Kontext ist vorausgefüllt.
struct AskTopicChip: View {
    let topic: AskTopic
    @Environment(\.askAyri) private var askAyri

    var body: some View {
        if let askAyri {
            Button { askAyri(topic) } label: {
                HStack(spacing: 8) {
                    Image(systemName: "sparkle")
                        .font(.system(size: 13, weight: .bold))
                    Text("Frag AyriAI zu \(topic.title)")
                        .font(AppPalette.font(14.5, .bold))
                        .lineLimit(1)
                }
                .foregroundStyle(AppPalette.fillSuccess)
                .padding(.horizontal, 18)
                .frame(height: 48)
                .background(Color.white.opacity(0.05), in: Capsule())
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
                .contentShape(Capsule())
            }
            .buttonStyle(PlayfulPressStyle())
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Blatt

struct AskAyriView: View {
    @ObservedObject var model: AskAyriModel
    let topic: AskTopic?

    @StateObject private var dictation = SpeechDictation()
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""
    @State private var showingHistory = false
    @FocusState private var inputFocused: Bool

    private static let bottomID = "ask-bottom"

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        if model.messages.isEmpty {
                            emptyState
                        } else {
                            ForEach(model.messages) { message in
                                messageView(message)
                            }
                        }
                        Color.clear.frame(height: 1).id(Self.bottomID)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: model.messages) { _, _ in
                    withAnimation(PremiumMotion.ease(0.5)) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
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
        // Im Blatt öffnet ein langer Druck auf die Kugel nicht erneut das Blatt.
        .environment(\.askAyri, nil)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(AppPalette.radiusSheet)
        .presentationBackground {
            AppPalette.surface
        }
    }

    // MARK: Kopf

    private var header: some View {
        ZStack {
            if !model.messages.isEmpty {
                HStack(spacing: 8) {
                    AuroraOrb(size: 26, showsHalo: false, paused: !model.isThinking)
                    AyriAIWordmark(size: 14, showsIcon: false)
                }
                .transition(.opacity)
            }
            HStack {
                Spacer()
                Button {
                    withAnimation(PremiumMotion.ease(0.35)) { showingHistory.toggle() }
                } label: {
                    Image(systemName: showingHistory ? "xmark" : "clock.arrow.circlepath")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(AppPalette.textSecondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(showingHistory ? "Verlauf schließen" : "Letzte Fragen")
                .opacity(model.recentQuestions.isEmpty ? 0 : 1)
                .disabled(model.recentQuestions.isEmpty)
            }
        }
        .frame(height: 44)
        .padding(.horizontal, 12)
        .padding(.top, 16)
    }

    private var historyList: some View {
        VStack(alignment: .leading, spacing: 0) {
            PremiumLabel(text: "Letzte Fragen")
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(model.recentQuestions, id: \.self) { question in
                        Button {
                            withAnimation(PremiumMotion.ease(0.35)) { showingHistory = false }
                            send(question)
                        } label: {
                            Text(question)
                                .font(AppPalette.font(14.5, .medium))
                                .foregroundStyle(AppPalette.textPrimary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 18)
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(maxHeight: 360)
        }
        .background(AppPalette.surface, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        .padding(.horizontal, 16)
        .padding(.top, 64)
        .transition(.opacity.combined(with: .move(edge: .top)))
    }

    // MARK: Leerzustand

    private var emptyState: some View {
        VStack(spacing: 14) {
            AuroraOrb(size: 84)
                .padding(.top, 8)
                .padding(.bottom, 6)
            Text("Frag AyriAI")
                .font(AppPalette.headline(24, .bold))
                .pulseHeadline(24)
                .foregroundStyle(AppPalette.textPrimary)
            Text("Ich kenne deine Daten der letzten 90 Tage.")
                .font(AppPalette.font(14.5))
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.bottom, 14)

            VStack(spacing: 10) {
                ForEach(Array(model.suggestions(for: topic).enumerated()), id: \.element.id) { index, suggestion in
                    Button { send(suggestion.text) } label: {
                        HStack(spacing: 14) {
                            Image(systemName: suggestion.icon)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(suggestion.color)
                                .frame(width: 32, height: 32)
                                .background(suggestion.color.opacity(0.14), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                            Text(suggestion.text)
                                .font(AppPalette.font(15, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
                        .contentShape(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    }
                    .buttonStyle(PlayfulPressStyle(scale: 0.98))
                    .fadeUp(index + 1)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Unterhaltung

    @ViewBuilder
    private func messageView(_ message: AskMessage) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Spacer(minLength: 56)
                Text(message.question)
                    .font(AppPalette.font(15, .medium))
                    .foregroundStyle(AppPalette.textPrimary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
            }

            HStack(alignment: .top, spacing: 10) {
                // Avatare stehen still, nur die gerade denkende Antwort dreht sich.
                AuroraOrb(size: 28, showsHalo: false, paused: !message.isPending)
                    .padding(.top, 2)
                switch message.state {
                case .thinking:
                    ThinkingDots()
                        .padding(.top, 10)
                case .streaming(let text):
                    // Text erscheint, während AyriAI schreibt; Grafik, Ursachen und Folgefragen folgen am Ende.
                    Text(text.replacingOccurrences(of: "**", with: ""))
                        .font(AppPalette.font(15.5))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 4)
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
                    VStack(alignment: .leading, spacing: 10) {
                        Text("AyriAI ist gerade nicht erreichbar")
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Text(reason)
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textMuted)
                        Button("Erneut senden") { model.retry(message.id) }
                            .font(AppPalette.font(14, .bold))
                            .foregroundStyle(AppPalette.bgApp)
                            .padding(.horizontal, 16)
                            .frame(height: 40)
                            .background(Color.white, in: Capsule())
                            .buttonStyle(PlayfulPressStyle())
                    }
                    .padding(.top, 4)
                }
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: Eingabe

    private var inputBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let topic, model.messages.isEmpty {
                // Seiten-Kontext ist vorausgefüllt.
                HStack(spacing: 6) {
                    Image(systemName: "sparkle").font(.system(size: 10, weight: .bold))
                    Text("Zu: \(topic.title)").font(AppPalette.font(12, .bold))
                }
                .foregroundStyle(topic.color)
                .padding(.horizontal, 12)
                .frame(height: 26)
                .background(topic.color.opacity(0.12), in: Capsule())
                .padding(.leading, 6)
            }
            HStack(spacing: 6) {
                TextField("Frag etwas …", text: $input)
                    .font(AppPalette.font(15.5))
                    .foregroundStyle(AppPalette.textPrimary)
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit { send(input) }
                    .padding(.leading, 20)

                if dictation.isAvailable {
                    Button { dictation.toggle() } label: {
                        Image(systemName: dictation.isRecording ? "mic.fill" : "mic")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(dictation.isRecording ? AppPalette.accentRed : AppPalette.textSecondary)
                            .frame(width: 40, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(dictation.isRecording ? "Diktieren beenden" : "Diktieren")
                }

                Button { send(input) } label: {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(width: 44, height: 44)
                        .background(Color.white, in: Circle())
                }
                .buttonStyle(PlayfulPressStyle())
                .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.isThinking)
                .opacity(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.isThinking ? 0.5 : 1)
                .accessibilityLabel("Senden")
            }
            .padding(6)
            .frame(minHeight: 56)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !model.isThinking else { return }
        if dictation.isRecording { dictation.stop() }
        // Seiten-Kontext gilt für die erste Frage; Folgefragen bauen auf der Unterhaltung auf.
        model.ask(trimmed, topic: model.messages.isEmpty ? topic : nil)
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
        VStack(alignment: .leading, spacing: 14) {
            // Ohne Einblenden: der Text stand während des Streamings schon da.
            Text(Self.styled(answer.text))
                .font(AppPalette.font(15.5))
                .foregroundStyle(AppPalette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            if let chart = answer.chart {
                let points = model.series(metric: chart.metric, days: chart.days)
                if points.count >= 2 {
                    AskChartView(chart: chart, points: points)
                        .fadeUp(1)
                }
            }

            if !answer.causes.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(answer.causes) { cause in
                        HStack(spacing: 12) {
                            Image(systemName: cause.icon)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AppPalette.lilac)
                                .frame(width: 28, height: 28)
                                .background(AppPalette.lilac.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            Text(cause.text)
                                .font(AppPalette.font(14))
                                .foregroundStyle(AppPalette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .fadeUp(2)
            }

            if let closing = answer.closing {
                Text(Self.styled(closing))
                    .font(AppPalette.font(15.5))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .fadeUp(3)
            }

            if !answer.sources.isEmpty {
                Text("Quellen: " + answer.sources.joined(separator: ", "))
                    .font(AppPalette.font(11.5))
                    .foregroundStyle(AppPalette.textMuted)
                    .fadeUp(4)
            }

            if !answer.followups.isEmpty {
                // Folgefragen brechen in die nächste Zeile um, statt seitlich abgeschnitten zu werden.
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(answer.followups, id: \.self) { question in
                        Button { onFollowUp(question) } label: {
                            Text(question)
                                .font(AppPalette.font(13.5, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .frame(minHeight: 38)
                                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
                        }
                        .buttonStyle(PlayfulPressStyle())
                    }
                }
                .fadeUp(5)
            }
        }
    }

    /// `**…**` aus der Antwort fett in Gold (wichtigste Zahl).
    static func styled(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        var string = (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
        let strong = string.runs.compactMap { run in
            run.inlinePresentationIntent?.contains(.stronglyEmphasized) == true ? run.range : nil
        }
        for range in strong {
            string[range].foregroundColor = AppPalette.gold
            string[range].font = AppPalette.font(15.5, .bold)
        }
        return string
    }
}

/// Mini-Grafik mit den App-eigenen Bausteinen: Balken (bis 14 Tage) bzw. Linie, hervorgehobene Tage gold.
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

        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("\(info.label) · letzte \(chart.days) Tage")
                    .font(AppPalette.font(13, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                Spacer()
                Text("Ø " + PremiumFormat.fix(average, info.decimals) + (info.unit.isEmpty ? "" : " " + info.unit))
                    .font(AppPalette.font(12.5, .bold))
                    .foregroundStyle(AppPalette.textMuted)
                    .monospacedDigit()
            }

            if useBars {
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(points.indices, id: \.self) { index in
                        let point = points[index]
                        let highlighted = isHighlighted(point)
                        VStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(highlighted ? AppPalette.gold : info.color.opacity(0.55))
                                .frame(height: max(6, 64 * CGFloat(point.value / maxValue)))
                                .growY(delay: Double(index) * 0.03)
                            Text(PremiumFormat.weekdayShort(point.date))
                                .font(AppPalette.font(11, highlighted ? .bold : .medium))
                                .foregroundStyle(highlighted ? AppPalette.gold : AppPalette.textMuted)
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
                        .stroke(info.color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                        ForEach(points.indices.filter { isHighlighted(points[$0]) }, id: \.self) { index in
                            Circle()
                                .fill(AppPalette.gold)
                                .frame(width: 8, height: 8)
                                .position(position(index))
                        }
                    }
                }
                .frame(height: 80)
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
    }
}

/// Drei hüpfende lila Punkte, solange AyriAI nachdenkt.
private struct ThinkingDots: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { index in
                    let phase = (time * 2.4 - Double(index) * 0.35).truncatingRemainder(dividingBy: 2)
                    let lift = phase < 1 ? sin(phase * .pi) : 0
                    Circle()
                        .fill(AppPalette.lilac)
                        .frame(width: 8, height: 8)
                        .offset(y: -6 * lift)
                        .opacity(0.5 + 0.5 * lift)
                }
            }
        }
        .frame(height: 20)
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
        let peach = AppPalette.accentCoral
        VStack(alignment: .leading, spacing: 12) {
            Text("Klingt nach einem Ziel! Ich plane dir die Wochen bis dahin – mit Einschätzung, Phasen und Schlüssel-Einheiten.")
                .font(AppPalette.font(15.5))
                .foregroundStyle(AppPalette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                Image(systemName: "flag")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(peach)
                    .frame(width: 36, height: 36)
                    .background(peach.opacity(0.14), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                Text(suggestion.summary)
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if suggestion.status == .created {
                Label("Geöffnet im Tab Training", systemImage: "checkmark")
                    .font(AppPalette.font(13.5, .bold))
                    .foregroundStyle(AppPalette.fillSuccess)
            } else {
                Button {
                    Feedback.play(.press)
                    onCreate()
                } label: {
                    Text("Ziel anlegen")
                        .font(AppPalette.font(15, .heavy))
                        .foregroundStyle(AppPalette.bgApp)
                        .padding(.horizontal, 18)
                        .frame(height: 44)
                        .background(peach, in: Capsule())
                }
                .buttonStyle(PlayfulPressStyle())
            }
        }
        .padding(.top, 4)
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
                ProgressView().tint(AppPalette.textSecondary)
                Text("Ich lese dein Training …")
                    .font(AppPalette.font(15))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            .padding(.top, 6)
        case .superseded:
            Text("Entwurf aktualisiert ↓")
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textMuted)
                .padding(.top, 6)
        case .discarded:
            Text("Verworfen.")
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textMuted)
                .padding(.top, 6)
        case .saved:
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(AppPalette.fillSuccess)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Eingetragen")
                        .font(AppPalette.font(15.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(summaryLine)
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textSecondary)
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
                .font(AppPalette.font(15.5))
                .foregroundStyle(AppPalette.textPrimary)
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Image(systemName: draft.type.systemImage)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(color)
                        .frame(width: 40, height: 40)
                        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(draft.name.isEmpty ? draft.type.label : draft.name)
                            .font(AppPalette.font(17, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Text("\(Self.dayFormatter.string(from: draft.start)) · \(PremiumFormat.time(draft.start))–\(PremiumFormat.time(draft.end)) · \(TrainingMath.clock(draft.duration))")
                            .font(AppPalette.font(13))
                            .foregroundStyle(AppPalette.textSecondary)
                    }
                }
                if let km = draft.distanceKm {
                    detail("Distanz", "\(TrainingMath.decimal(km, 2)) km")
                }
                if !draft.exercises.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(draft.exercises) { exercise in
                            Text("\(exercise.name) · \(exercise.sets) × \(exercise.reps)\(exercise.kg.map { " · \(TrainingMath.kgText($0)) kg" } ?? "")")
                                .font(AppPalette.font(13.5))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                    }
                }
                if let rpe = draft.rpe { detail("Intensität", "RPE \(rpe)") }
                Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1)
                if log.status == .loadingPulse {
                    HStack(spacing: 8) {
                        ProgressView().tint(AppPalette.textSecondary)
                        Text("Hole Pulswerte aus Google Health …")
                            .font(AppPalette.font(13.5))
                            .foregroundStyle(AppPalette.textSecondary)
                    }
                } else if beats.isEmpty {
                    Text("Keine Pulswerte für diesen Zeitraum – du kannst trotzdem eintragen, fehlende Werte lädt die App später nach.")
                        .font(AppPalette.font(13.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "heart.fill").foregroundStyle(AppPalette.accentRed)
                        Text("Ø \(Int((beats.reduce(0, +) / Double(beats.count)).rounded())) · max \(Int(beats.max() ?? 0)) bpm")
                            .font(AppPalette.font(14.5, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Spacer(minLength: 0)
                        Text(log.fromGoogle ? "Google Health" : "Apple Health")
                            .font(AppPalette.font(11.5))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    HeartRateLine(points: log.heartRates.map { HRPoint(t: $0.date, bpm: Int($0.bpm.rounded())) }, now: draft.end)
                        .frame(height: 54)
                    if log.coverage < 0.9 {
                        Text("Puls für ca. \(Int((log.coverage * Double(minutes)).rounded())) von \(minutes) Min. – Google Health hat den Rest evtl. noch nicht synchronisiert. Die App lädt ihn automatisch nach.")
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.gold)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(16)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(color.opacity(0.25), lineWidth: 1))

            if let hint = log.hint {
                Text(hint)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textMuted)
            }
            Text(draft.isValid
                 ? "Stimmt etwas nicht? Schreib es einfach, z. B. „Ende war 12:30“ oder „es waren 4 Sätze“."
                 : "Der Zeitraum passt noch nicht – schreib mir z. B. „von 10:10 bis 12:10“.")
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button(action: onSave) {
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark").font(.system(size: 13, weight: .heavy))
                        Text("Eintragen").font(AppPalette.font(14.5, .bold))
                    }
                    .foregroundStyle(AppPalette.bgApp)
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .background(Color.white, in: Capsule())
                }
                .disabled(log.status != .ready || !draft.isValid)
                .opacity(log.status == .ready && draft.isValid ? 1 : 0.5)
                Button("Formular", action: onEdit)
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .padding(.horizontal, 14)
                    .frame(height: 40)
                    .background(Color.white.opacity(0.08), in: Capsule())
                Button("Verwerfen", action: onDiscard)
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(AppPalette.textMuted)
                    .padding(.horizontal, 8)
                    .frame(height: 40)
            }
            .buttonStyle(PlayfulPressStyle())
        }
        .padding(.top, 2)
    }

    private func detail(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).font(AppPalette.font(13.5)).foregroundStyle(AppPalette.textMuted)
            Spacer()
            Text(value).font(AppPalette.font(14, .bold)).foregroundStyle(AppPalette.textPrimary)
        }
    }
}

