import SwiftUI

/// "Check-in nachholen" (Teil 17): nur die Fragen der Morgen-Tour – Schlaf, Körper, Kopf, Gestern – im
/// selben Stil, ohne Messwert-Inszenierung. Eine Antwort schaltet nach 600 ms weiter (außer Zusatz-Chips
/// wurden angetippt), jede Änderung wird sofort gespeichert. "Später" schließt jederzeit.
struct CheckInFlowView: View {
    @ObservedObject var store: CheckInStore
    let onClose: () -> Void

    @State private var step = 0
    @State private var answers: CheckInEntry
    @State private var chipsTouched = false
    @State private var autoToken = 0

    private static let steps = 4

    init(store: CheckInStore, onClose: @escaping () -> Void) {
        self.store = store
        self.onClose = onClose
        _answers = State(initialValue: store.entry(for: Date()) ?? CheckInEntry(day: CheckInDay.key(Date()), savedAt: Date()))
    }

    var body: some View {
        ZStack {
            ScreenGlow(style: .checkIn)
            VStack(alignment: .leading, spacing: 0) {
                IntroSegments(count: Self.steps, current: step, color: AppPalette.fillSuccess, trailing: "Später", onTrailing: onClose)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)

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
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 24)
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
            PremiumLabel(text: "Check-in · \(step + 1) von \(Self.steps)", color: AppPalette.fillSuccess, size: 11)
            Text(pageTitle)
                .font(AppPalette.font(30, .bold))
                .tracking(-0.9)
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
            Text("Dein Gefühl ist der beste Abgleich zu deinen Messwerten.")
                .font(AppPalette.font(15))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 10)
            Spacer(minLength: 24)
            card
            HStack {
                Spacer()
                Button { goTo(step + 1) } label: {
                    HStack(spacing: 5) {
                        Text(currentAnswer == nil ? "Überspringen" : "Weiter").font(AppPalette.font(14.5, .bold))
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(AppPalette.textSecondary)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 8)
        }
    }

    private var pageTitle: String {
        switch step {
        case 0: return "Wie hast du geschlafen?"
        case 1: return "Wie geht es deinem Körper?"
        default: return "Wie ist dein Kopf heute?"
        }
    }

    @ViewBuilder
    private var card: some View {
        switch step {
        case 0:
            IntroQuestionCard(
                label: "Schlaf", color: AppPalette.accentBlue, title: "Wie erholt bist du aufgewacht?",
                options: CheckInOptions.sleepWords, selection: answers.sleepFeel, onPick: { value in pick { answers.sleepFeel = value } }
            ) {
                chips(CheckInOptions.sleepNotes, selection: answers.sleepNotes, color: AppPalette.accentBlue, title: nil) { tag in
                    answers.sleepNotes = IntroSelection.toggled(answers.sleepNotes, tag)
                }
            }
        case 1:
            IntroQuestionCard(
                label: "Körper", color: AppPalette.fillSuccess, title: "Wie fühlt sich dein Körper an?",
                options: CheckInOptions.fitWords, selection: answers.fit, onPick: { value in pick { answers.fit = value } }
            ) {
                chips(CheckInOptions.sore, selection: answers.sore, color: AppPalette.fillSuccess, title: "Muskelkater?") { tag in
                    answers.sore = IntroSelection.toggled(answers.sore, tag, exclusive: CheckInOptions.soreNone)
                }
            }
        default:
            IntroQuestionCard(
                label: "Kopf", color: AppPalette.lilac, title: "Wie ist deine Stimmung heute?",
                options: CheckInOptions.moodWords, selection: answers.mood, onPick: { value in pick { answers.mood = value } }
            ) {
                let tension = answers.tension.map { CheckInOptions.tensionWords[$0] }
                chips(CheckInOptions.tensionWords, selection: tension.map { [$0] } ?? [], color: AppPalette.lilac, title: "Angespannt?") { tag in
                    let index = CheckInOptions.tensionWords.firstIndex(of: tag)
                    answers.tension = answers.tension == index ? nil : index
                }
            }
        }
    }

    private func chips(_ tags: [String], selection: [String], color: Color, title: String?, onToggle: @escaping (String) -> Void) -> some View {
        IntroChipSection(title: title, tags: tags, selection: selection, color: color) { tag in
            chipsTouched = true
            autoToken += 1
            onToggle(tag)
        }
    }

    private var currentAnswer: Int? {
        switch step {
        case 0: return answers.sleepFeel
        case 1: return answers.fit
        case 2: return answers.mood
        default: return nil
        }
    }

    private func pick(_ change: () -> Void) {
        change()
        guard !chipsTouched else { return }
        autoToken += 1
        let token = autoToken
        let current = step
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            guard token == autoToken, step == current else { return }
            goTo(step + 1)
        }
    }

    private func goTo(_ newStep: Int) {
        guard newStep != step, newStep >= 0, newStep < Self.steps else { return }
        chipsTouched = false
        autoToken += 1
        withAnimation(.premium(0.32)) { step = newStep }
    }
}
