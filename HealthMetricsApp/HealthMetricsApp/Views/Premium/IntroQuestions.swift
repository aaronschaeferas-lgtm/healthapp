import SwiftUI

// Teil 17 · Bausteine für Fragen in Morgen-Tour, "Check-in nachholen" und Tagesrückblick: Glas-Frage-Karte
// (`.qc`) mit fünf Optionen und Zusatz-Chips, Chip (`.chp`), Mehrfachauswahl in Gruppen und Textfrage mit
// Diktat und Vorschlägen.

/// Darstellung der fünf Optionen: Nummer im Kreis (morgens) oder wachsende Punkte (Stimmung abends).
enum IntroOptionStyle {
    case numbers
    case dots
}

/// Glas-Karte unten: Label in der Akzentfarbe, "✓ gespeichert", Frage (19/700), fünf Optionen, darunter
/// die Zusatz-Chips (`extra`).
struct IntroQuestionCard<Extra: View>: View {
    let label: String
    let color: Color
    let title: String
    let options: [String]
    var style: IntroOptionStyle = .numbers
    let selection: Int?
    let onPick: (Int) -> Void
    @ViewBuilder let extra: () -> Extra

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    Image(systemName: "sparkle").font(.system(size: 11, weight: .bold))
                    PremiumLabel(text: label, color: color, size: 11)
                    Spacer(minLength: 8)
                    if selection != nil {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                            Text("gespeichert").font(AppPalette.font(13, .bold))
                        }
                        .foregroundStyle(AppPalette.fillSuccess)
                        .transition(.opacity)
                    }
                }
                .foregroundStyle(color)
                Text(title)
                    .font(AppPalette.font(19, .bold))
                    .tracking(-0.3)
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 7) {
                ForEach(options.indices, id: \.self) { index in
                    IntroOption(
                        value: index + 1, word: options[index], style: style, color: color,
                        selected: selection == index + 1
                    ) { onPick(index + 1) }
                }
            }
            extra()
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 16)
        .background(Color(hex: "14141E").opacity(0.82), in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(Color.white.opacity(0.11), lineWidth: 1))
        .shadow(color: .black.opacity(0.7), radius: 30, y: 24)
        .animation(.easeOut(duration: 0.3), value: selection)
    }
}

extension IntroQuestionCard where Extra == EmptyView {
    init(label: String, color: Color, title: String, options: [String], style: IntroOptionStyle = .numbers, selection: Int?, onPick: @escaping (Int) -> Void) {
        self.init(label: label, color: color, title: title, options: options, style: style, selection: selection, onPick: onPick) { EmptyView() }
    }
}

/// Eine der fünf Optionen: federt beim Antippen (`pick`), Kreis bzw. Punkt färbt sich ein (`pdot`).
private struct IntroOption: View {
    let value: Int
    let word: String
    let style: IntroOptionStyle
    let color: Color
    let selected: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pickToken = 0

    var body: some View {
        // Als Wert übernommen – der Keyframe-Inhalt läuft in einer `@Sendable`-Closure.
        let still = reduceMotion
        Button {
            pickToken += 1
            action()
        } label: {
            VStack(spacing: 7) {
                indicator
                    .frame(height: 30)
                Text(word)
                    .font(AppPalette.font(11.5, .bold))
                    .foregroundStyle(selected ? AppPalette.textPrimary : AppPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 12)
            .padding(.bottom, 10)
            .padding(.horizontal, 2)
            .background(selected ? color.opacity(0.14) : Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(selected ? color.opacity(0.85) : Color.white.opacity(0.07), lineWidth: selected ? 1.5 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .keyframeAnimator(initialValue: 1.0, trigger: pickToken) { content, scale in
                content.scaleEffect(still ? 1 : scale)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(0.92, duration: 0.18)
                    SpringKeyframe(1.0, duration: 0.27, spring: .bouncy)
                }
            }
        }
        .buttonStyle(.plain)
        .appHaptic(.selection, trigger: pickToken)
        .accessibilityLabel("\(value), \(word)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private var indicator: some View {
        switch style {
        case .numbers:
            Text("\(value)")
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(selected ? AppPalette.bgApp : AppPalette.textSecondary)
                .frame(width: 30, height: 30)
                .background(selected ? color : Color.white.opacity(0.08), in: Circle())
                .shadow(color: selected ? color.opacity(0.9) : .clear, radius: 8)
        case .dots:
            let size = CGFloat(10 + value * 4)
            Circle()
                .fill(selected ? color : Color.white.opacity(0.22))
                .frame(width: size, height: size)
                .shadow(color: selected ? color.opacity(0.9) : .clear, radius: 8)
        }
    }
}

/// Chip (`.chp`): Häkchen + Akzentfarbe, wenn ausgewählt; `plus` für Vorschläge zum Einfügen.
struct IntroChip: View {
    let title: String
    var selected = false
    var color: Color = AppPalette.fillSuccess
    var plus = false
    var large = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if plus {
                    Image(systemName: "plus").font(.system(size: 12, weight: .bold)).foregroundStyle(color)
                } else if selected {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                }
                Text(title)
                    .font(AppPalette.font(large ? 15 : 14, .bold))
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? color : AppPalette.textPrimary)
            .padding(.horizontal, large ? 18 : 14)
            .frame(height: large ? 46 : 40)
            .background(selected ? color.opacity(0.14) : Color.white.opacity(plus ? 0.06 : 0.05), in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? color.opacity(0.75) : Color.white.opacity(0.08), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Mehrfachauswahl umschalten; `exclusive` (z.B. "Keiner") schließt alle anderen aus und umgekehrt.
enum IntroSelection {
    static func toggled(_ list: [String], _ tag: String, exclusive: String? = nil) -> [String] {
        if list.contains(tag) { return list.filter { $0 != tag } }
        if let exclusive {
            if tag == exclusive { return [tag] }
            return list.filter { $0 != exclusive } + [tag]
        }
        return list + [tag]
    }
}

/// Chip-Abschnitt mit kleiner Überschrift ("Muskelkater?").
struct IntroChipSection: View {
    var title: String?
    let tags: [String]
    let selection: [String]
    let color: Color
    let onToggle: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title)
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            FlowLayout(spacing: 8, lineSpacing: 8) {
                ForEach(tags, id: \.self) { tag in
                    IntroChip(title: tag, selected: selection.contains(tag), color: color) {
                        withAnimation(.premium(0.25)) { onToggle(tag) }
                    }
                }
            }
        }
    }
}

// MARK: - Gestern

/// "Was trifft auf gestern zu?" – Vollbild-Frage mit Chips in drei Gruppen (Konsum, Abend, Zustand) und
/// den Buttons "Weiter · n ausgewählt" / "Nichts davon".
struct IntroYesterdayQuestion: View {
    let selection: [String]
    let onToggle: (String) -> Void
    let onContinue: () -> Void
    let onNone: () -> Void

    private let color = AppPalette.age

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    TourLabel(icon: "moon", text: "Gestern", color: color)
                    Text("Was trifft auf gestern zu?")
                        .font(AppPalette.font(32, .bold))
                        .tracking(-0.9)
                        .foregroundStyle(AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 14)
                    Text("Daraus lernt AyriAI, was deinen Schlaf und deine Erholung beeinflusst.")
                        .font(AppPalette.font(15))
                        .lineSpacing(3)
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)
                    VStack(alignment: .leading, spacing: 22) {
                        ForEach(CheckInOptions.yesterdayGroups.indices, id: \.self) { index in
                            let group = CheckInOptions.yesterdayGroups[index]
                            VStack(alignment: .leading, spacing: 10) {
                                PremiumLabel(text: group.title, size: 10.5)
                                FlowLayout(spacing: 8, lineSpacing: 8) {
                                    ForEach(group.tags, id: \.self) { tag in
                                        IntroChip(title: CheckInOptions.shortTag(tag), selected: selection.contains(tag), color: color, large: true) {
                                            withAnimation(.premium(0.25)) { onToggle(tag) }
                                        }
                                        .appHaptic(.selection, trigger: selection.contains(tag))
                                    }
                                }
                            }
                        }
                    }
                    .padding(.top, 26)
                }
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)

            VStack(spacing: 6) {
                IntroPrimaryButton(title: selection.isEmpty ? "Weiter" : "Weiter · \(selection.count) ausgewählt", action: onContinue)
                IntroSecondaryButton(title: "Nichts davon", action: onNone)
            }
            .padding(.top, 10)
        }
    }
}

// MARK: - Textfrage

/// Vorschlag "Aus deinem Tag": Chip-Text und eingefügter Text (z.B. "Offen: Wochenbericht" → "Wochenbericht").
struct IntroSuggestion: Hashable {
    let label: String
    let text: String

    init(_ label: String, text: String? = nil) {
        self.label = label
        self.text = text ?? label
    }
}

/// Textfrage (Tagesrückblick): großes Feld mit Diktat-Knopf (pulsiert während der Aufnahme), optional ein
/// Hinweis und Vorschläge "Aus deinem Tag", die per Tipp ins Feld wandern.
struct IntroTextQuestion: View {
    let label: String
    let labelColor: Color
    let title: String
    let subtitle: String
    @Binding var text: String
    var hint: String?
    var suggestions: [IntroSuggestion] = []
    let onContinue: () -> Void
    let onSkip: () -> Void

    @StateObject private var dictation = SpeechDictation()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool
    /// Text vor Beginn des Diktats – das Erkannte wird angehängt.
    @State private var dictationBase = ""
    @State private var pulse = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    PremiumLabel(text: label, color: labelColor, size: 11)
                    Text(title)
                        .font(AppPalette.font(32, .bold))
                        .tracking(-0.9)
                        .foregroundStyle(AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)
                    Text(subtitle)
                        .font(AppPalette.font(15))
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)

                    field
                        .padding(.top, 30)

                    if let hint {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.right").font(.system(size: 12, weight: .bold))
                            Text(hint).font(AppPalette.font(13.5, .bold))
                        }
                        .foregroundStyle(AppPalette.fillSuccess)
                        .padding(.top, 14)
                    }

                    if !suggestions.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 6) {
                                Image(systemName: "sparkle").font(.system(size: 10, weight: .bold))
                                PremiumLabel(text: "Aus deinem Tag", color: AppPalette.lilac, size: 10.5)
                            }
                            .foregroundStyle(AppPalette.lilac)
                            FlowLayout(spacing: 8, lineSpacing: 8) {
                                ForEach(suggestions, id: \.self) { suggestion in
                                    IntroChip(title: suggestion.label, color: AppPalette.fillSuccess, plus: true) { insert(suggestion.text) }
                                }
                            }
                        }
                        .padding(.top, 16)
                    }
                }
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)

            VStack(spacing: 6) {
                IntroPrimaryButton(title: "Weiter") { finish(onContinue) }
                IntroSecondaryButton(title: "Überspringen") { finish(onSkip) }
            }
            .padding(.top, 10)
        }
        .onChange(of: dictation.transcript) { _, value in
            guard dictation.isRecording, !value.isEmpty else { return }
            text = dictationBase.isEmpty ? value : dictationBase + " " + value
        }
        .onChange(of: dictation.isRecording) { _, recording in
            pulse = recording && !reduceMotion
        }
        .onDisappear { if dictation.isRecording { dictation.stop() } }
    }

    private var field: some View {
        ZStack(alignment: .bottomTrailing) {
            TextField("", text: $text, prompt: Text("Ein Satz reicht …").foregroundColor(AppPalette.textMuted), axis: .vertical)
                .font(AppPalette.font(17))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(4...9)
                .focused($focused)
                .padding(18)
                .padding(.trailing, 44)
                .frame(maxWidth: .infinity, minHeight: 190, alignment: .topLeading)
            if dictation.isAvailable {
                Button {
                    if !dictation.isRecording { dictationBase = text.trimmed }
                    focused = false
                    dictation.toggle()
                } label: {
                    Image(systemName: dictation.isRecording ? "mic.fill" : "mic")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(dictation.isRecording ? AppPalette.accentRed : AppPalette.lilac)
                        .frame(width: 46, height: 46)
                        .background(AppPalette.lilac.opacity(dictation.isRecording ? 0.28 : 0.16), in: Circle())
                        .scaleEffect(pulse ? 1.1 : 1)
                        .animation(pulse ? .easeInOut(duration: 0.7).repeatForever(autoreverses: true) : .default, value: pulse)
                }
                .buttonStyle(.plain)
                .padding(10)
                .accessibilityLabel(dictation.isRecording ? "Diktieren beenden" : "Diktieren")
            }
        }
        .background(Color(hex: "161A2E").opacity(0.85), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Color.white.opacity(0.09), lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
    }

    private func insert(_ suggestion: String) {
        let current = text.trimmed
        if current.isEmpty {
            text = suggestion
        } else {
            let separator = current.hasSuffix(".") || current.hasSuffix("!") || current.hasSuffix(",") ? " " : ", "
            text = current + separator + suggestion
        }
        Feedback.play(.tick)
    }

    private func finish(_ action: () -> Void) {
        if dictation.isRecording { dictation.stop() }
        focused = false
        action()
    }
}

// MARK: - Buttons

struct IntroPrimaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AppPalette.font(16.5, .heavy))
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(AppPalette.textPrimary, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PlayfulPressStyle())
    }
}

struct IntroSecondaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AppPalette.font(14.5, .bold))
                .foregroundStyle(AppPalette.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Fortschrittssegmente oben (Tagesrückblick, "Check-in nachholen") mit Knopf rechts ("Später").
struct IntroSegments: View {
    let count: Int
    let current: Int
    var color: Color = AppPalette.accentBlue
    let trailing: String
    let onTrailing: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 6) {
                ForEach(0..<count, id: \.self) { index in
                    Capsule()
                        .fill(index < current ? Color.white.opacity(0.9) : (index == current ? color : Color.white.opacity(0.16)))
                        .frame(height: 3)
                }
            }
            .animation(.easeOut(duration: 0.3), value: current)
            Button(action: onTrailing) {
                Text(trailing)
                    .font(AppPalette.font(13, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(Color.white.opacity(0.07), in: Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

/// Kleine Kachel mit Tageszahl (Abend: Erholung, Belastung, Kalorien, Top 3).
struct IntroStatTile: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            PremiumLabel(text: label, size: 9)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(value)
                .font(AppPalette.font(17, .bold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }
}
