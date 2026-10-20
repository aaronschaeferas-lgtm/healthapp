import SwiftUI

/// "Check-in nachholen" (Teil 17): nur die Fragen der Morgen-Tour – Schlaf, Körper, Kopf, Gestern – im
/// selben Stil, ohne Messwert-Inszenierung. Weiter geht es über "Weiter" oder Wischen (Zeit für die
/// Zusatz-Chips), jede Änderung wird sofort gespeichert. "Später" schließt jederzeit.
struct CheckInFlowView: View {
    @ObservedObject var store: CheckInStore
    let onClose: () -> Void

    @State private var step = 0
    @State private var answers: CheckInEntry

    private static let steps = 4

    init(store: CheckInStore, onClose: @escaping () -> Void) {
        self.store = store
        self.onClose = onClose
        _answers = State(initialValue: store.entry(for: Date()) ?? CheckInEntry(day: CheckInDay.key(Date()), savedAt: Date()))
    }

    var body: some View {
        ZStack {
            VelaColor.bgBase.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                IntroSegments(count: Self.steps, current: step, color: VelaColor.accentRecovery, trailing: "Später", onTrailing: onClose)
                    .padding(.horizontal, VelaLayout.margin)
                    .padding(.top, VelaSpace.s2)

                Group {
                    if step < 3 {
                        questionPage
                    } else {
                        IntroYesterdayQuestion(
                            selection: answers.yesterday,
                            onToggle: { tag in answers.yesterday = IntroSelection.toggled(answers.yesterday, tag) },
                            onContinue: onClose,
                            onNone: {
                                answers.yesterday = []
                                onClose()
                            }
                        )
                    }
                }
                .id(step)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(x: 24)),
                    removal: .opacity.combined(with: .offset(x: -24))
                ))
                .padding(.horizontal, VelaLayout.margin)
                .padding(.top, VelaSpace.s8)
                .padding(.bottom, VelaSpace.s4)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    guard step < 3, abs(value.translation.height) < 90 else { return }
                    if value.translation.width < -60 { goTo(step + 1) }
                    if value.translation.width > 60, step > 0 { goTo(step - 1) }
                }
        )
        .onChange(of: answers) { _, entry in
            guard entry.hasAnswers else { return }
            var saved = entry
            saved.day = CheckInDay.key(Date())
            saved.savedAt = Date()
            saved.source = "nachholen"
            store.save(saved)
        }
    }

    // MARK: Fragen

    private var questionPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Check-in · Frage \(step + 1) von \(Self.steps)")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                    Text(pageTitle)
                        .font(VelaFont.titleL)
                        .tracking(VelaFont.tracking(forSize: 30))
                        .foregroundStyle(VelaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, VelaSpace.s2)
                    Text("Deine Antwort fließt in die Erholung ein. Nach 14 Check-ins siehst du, was dir guttut.")
                        .font(VelaFont.bodyL)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, VelaSpace.s2)
                    card
                        .padding(.top, VelaSpace.s6)
                }
                .padding(.bottom, VelaSpace.s4)
            }
            .scrollIndicators(.hidden)
            VStack(spacing: VelaSpace.s1) {
                IntroPrimaryButton(title: "Weiter") { goTo(step + 1) }
                    .disabled(currentAnswer == nil)
                IntroSecondaryButton(title: "Frage überspringen") { goTo(step + 1) }
            }
            .padding(.top, VelaSpace.s3)
        }
    }

    private var pageTitle: String {
        switch step {
        case 0: return "Wie erholt bist du aufgewacht?"
        case 1: return "Wie fühlt sich dein Körper an?"
        default: return "Wie ist deine Stimmung heute?"
        }
    }

    @ViewBuilder
    private var card: some View {
        switch step {
        case 0:
            IntroQuestionCard(
                label: "", color: VelaColor.accentRecovery, title: "",
                options: CheckInOptions.sleepWords, selection: answers.sleepFeel, onPick: { value in answers.sleepFeel = value }
            ) {
                chips(CheckInOptions.sleepNotes, selection: answers.sleepNotes, color: VelaColor.accentRecovery, title: nil) { tag in
                    answers.sleepNotes = IntroSelection.toggled(answers.sleepNotes, tag)
                }
            }
        case 1:
            IntroQuestionCard(
                label: "", color: VelaColor.accentRecovery, title: "",
                options: CheckInOptions.fitWords, selection: answers.fit, onPick: { value in answers.fit = value }
            ) {
                chips(CheckInOptions.sore, selection: answers.sore, color: VelaColor.accentRecovery, title: "Muskelkater?") { tag in
                    answers.sore = IntroSelection.toggled(answers.sore, tag, exclusive: CheckInOptions.soreNone)
                }
            }
        default:
            IntroQuestionCard(
                label: "", color: VelaColor.accentRecovery, title: "",
                options: CheckInOptions.moodWords, selection: answers.mood, onPick: { value in answers.mood = value }
            ) {
                let tension = answers.tension.map { CheckInOptions.tensionWords[$0] }
                chips(CheckInOptions.tensionWords, selection: tension.map { [$0] } ?? [], color: VelaColor.accentRecovery, title: "Angespannt?") { tag in
                    let index = CheckInOptions.tensionWords.firstIndex(of: tag)
                    answers.tension = answers.tension == index ? nil : index
                }
            }
        }
    }

    private func chips(_ tags: [String], selection: [String], color: Color, title: String?, onToggle: @escaping (String) -> Void) -> some View {
        IntroChipSection(title: title, tags: tags, selection: selection, color: color, onToggle: onToggle)
    }

    private var currentAnswer: Int? {
        switch step {
        case 0: return answers.sleepFeel
        case 1: return answers.fit
        case 2: return answers.mood
        default: return nil
        }
    }

    private func goTo(_ newStep: Int) {
        guard newStep != step, newStep >= 0, newStep < Self.steps else { return }
        withAnimation(VelaMotion.standard) { step = newStep }
    }
}
