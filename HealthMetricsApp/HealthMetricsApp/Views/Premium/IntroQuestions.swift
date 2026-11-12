import SwiftUI

// Teil 17 · Bausteine für Fragen in Morgen-Tour, "Check-in nachholen" und Tagesrückblick: Glas-Frage-Karte
// (`.qc`) mit fünf Optionen und Zusatz-Chips, Chip (`.chp`), Mehrfachauswahl in Gruppen und Textfrage mit
// Diktat und Vorschlägen.

/// Darstellung der fünf Optionen: Nummer im Kreis (morgens) oder wachsende Punkte (Stimmung abends).
enum IntroOptionStyle {
    case numbers
    case dots
}

/// Frage-Block (Vela · Check-in): kleine Zeile mit „✓ gespeichert“, Frage (title.s) und die fünf Antworten als
/// Zeilen untereinander – die beste oben, Stufe als Balken-Zeichen, Auswahl mit Chalk-Rand und Haken; darunter die
/// Zusatz-Chips (`extra`).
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
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            if !label.isEmpty || !title.isEmpty || selection != nil {
            VStack(alignment: .leading, spacing: VelaSpace.s1) {
                HStack(spacing: VelaSpace.s2) {
                    Text(label)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                    Spacer(minLength: VelaSpace.s2)
                    if selection != nil {
                        Text("✓ gespeichert")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.stateHighText)
                            .transition(.opacity)
                    }
                }
                if !title.isEmpty {
                    Text(title)
                        .font(VelaFont.titleS)
                        .foregroundStyle(VelaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            }
            VStack(spacing: VelaSpace.s2) {
                ForEach(options.indices.reversed(), id: \.self) { index in
                    IntroOption(
                        value: index + 1, count: options.count, word: options[index], style: style,
                        selected: selection == index + 1
                    ) { onPick(index + 1) }
                }
            }
            extra()
        }
        .animation(.easeOut(duration: VelaMotion.fast), value: selection)
    }
}

extension IntroQuestionCard where Extra == EmptyView {
    init(label: String, color: Color, title: String, options: [String], style: IntroOptionStyle = .numbers, selection: Int?, onPick: @escaping (Int) -> Void) {
        self.init(label: label, color: color, title: title, options: options, style: style, selection: selection, onPick: onPick) { EmptyView() }
    }
}

/// Eine Antwort als Zeile (56 pt): Stufe als Balken (bzw. wachsender Punkt bei der Stimmung), Wort, Haken bei Auswahl.
private struct IntroOption: View {
    let value: Int
    let count: Int
    let word: String
    let style: IntroOptionStyle
    let selected: Bool
    let action: () -> Void

    @State private var pickToken = 0

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous)
        Button {
            pickToken += 1
            action()
        } label: {
            HStack(spacing: VelaSpace.s3) {
                indicator
                    .frame(width: 26)
                Text(word)
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: VelaSpace.s2)
                if selected {
                    VelaIcon(name: .check, size: 14)
                        .foregroundStyle(VelaColor.textInverse)
                        .frame(width: 24, height: 24)
                        .background(VelaColor.actionPrimary, in: Circle())
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, VelaSpace.s4)
            .frame(minHeight: 56)
            .background(VelaColor.bgSurface, in: shape)
            .overlay(shape.strokeBorder(selected ? VelaColor.textPrimary : VelaColor.borderSubtle, lineWidth: selected ? 1.5 : 1))
            .contentShape(shape)
        }
        .buttonStyle(VelaPlainPressStyle())
        .appHaptic(.selection, trigger: pickToken)
        .accessibilityLabel("\(word), Stufe \(value) von \(count)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder
    private var indicator: some View {
        switch style {
        case .numbers:
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(0..<count, id: \.self) { bar in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(bar < value ? VelaColor.textPrimary : VelaColor.dataNeutral)
                        .frame(width: 3, height: CGFloat(6 + bar * 3))
                }
            }
            .frame(height: 18, alignment: .bottom)
            .accessibilityHidden(true)
        case .dots:
            let size = CGFloat(6 + value * 3)
            Circle()
                .fill(selected ? VelaColor.textPrimary : VelaColor.dataNeutral)
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }
}

/// Chip: Auswahl mit Chalk-Rand und Haken; `plus` für Vorschläge zum Einfügen.
struct IntroChip: View {
    let title: String
    var selected = false
    var color: Color = VelaColor.accentRecovery
    var plus = false
    var large = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: VelaSpace.s1) {
                if plus {
                    VelaIcon(name: .add, size: 14)
                } else if selected {
                    VelaIcon(name: .check, size: 14)
                }
                Text(title)
                    .font(large ? VelaFont.bodyM : VelaFont.label)
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? VelaColor.textPrimary : VelaColor.textSecondary)
            .padding(.horizontal, large ? VelaSpace.s4 : VelaSpace.s3)
            .frame(height: large ? 44 : 36)
            .background(selected ? VelaColor.bgOverlay : VelaColor.bgSurface, in: Capsule())
            .overlay(Capsule().strokeBorder(selected ? VelaColor.textPrimary : VelaColor.borderDefault, lineWidth: selected ? 1.5 : 1))
            .frame(minHeight: VelaLayout.hitTarget)
            .contentShape(Capsule())
        }
        .buttonStyle(VelaPlainPressStyle())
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
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.textSecondary)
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

    private let color = VelaColor.mood

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    TourLabel(icon: "moon", text: "Gestern", color: color)
                    Text("Was trifft auf gestern zu?")
                        .font(VelaFont.titleM)
                        .foregroundStyle(VelaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 14)
                    Text("Daraus lernt AyriAI, was deinen Schlaf und deine Erholung beeinflusst.")
                        .font(VelaFont.bodyM)
                        .lineSpacing(3)
                        .foregroundStyle(VelaColor.textSecondary)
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
                        .font(VelaFont.titleM)
                        .foregroundStyle(VelaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)
                    Text(subtitle)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 10)

                    field
                        .padding(.top, 30)

                    if let hint {
                        HStack(spacing: 8) {
                            Image(systemName: "arrow.right").font(.footnote)
                            Text(hint).font(VelaFont.label)
                        }
                        .foregroundStyle(VelaColor.accentRecovery)
                        .padding(.top, 14)
                    }

                    if !suggestions.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 6) {
                                Image(systemName: "sparkle").font(.caption2)
                                PremiumLabel(text: "Aus deinem Tag", color: VelaColor.accentRecovery, size: 10.5)
                            }
                            .foregroundStyle(VelaColor.accentRecovery)
                            FlowLayout(spacing: 8, lineSpacing: 8) {
                                ForEach(suggestions, id: \.self) { suggestion in
                                    IntroChip(title: suggestion.label, color: VelaColor.accentRecovery, plus: true) { insert(suggestion.text) }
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
            TextField("", text: $text, prompt: Text("Ein Satz reicht …").foregroundColor(VelaColor.textTertiary), axis: .vertical)
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textPrimary)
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
                    Group {
                        if dictation.isRecording {
                            // Hört zu: Welle rollt durch den Orb, solange das Diktat läuft.
                            VelaOrb(state: .listening, size: .compact, tint: VelaColor.accentRecovery)
                        } else {
                            Image(systemName: "mic")
                                .font(.title3)
                                .foregroundStyle(VelaColor.accentRecovery)
                        }
                    }
                    .frame(width: 46, height: 46)
                    .background(VelaColor.accentRecovery.opacity(dictation.isRecording ? 0.28 : 0.16), in: Circle())
                }
                .buttonStyle(.plain)
                .padding(10)
                .accessibilityLabel(dictation.isRecording ? "Diktieren beenden" : "Diktieren")
            }
        }
        .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(focused ? VelaColor.focusRing : VelaColor.borderDefault, lineWidth: focused ? 1.5 : 1))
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
        Button(title, action: action)
            .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
    }
}

struct IntroSecondaryButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(title, action: action)
            .buttonStyle(VelaButtonStyle(.tertiary, size: .medium, fullWidth: true))
    }
}

/// Fortschrittssegmente oben (Check-in, Tagesrückblick): erledigt Chalk, aktuell Chalk zur Hälfte, Rest leer; rechts
/// ein runder Schließen-Knopf (bzw. Text, wenn `trailing` kein „Später“/„Schließen“ ist).
struct IntroSegments: View {
    let count: Int
    let current: Int
    var color: Color = VelaColor.accentRecovery
    let trailing: String
    let onTrailing: () -> Void

    var body: some View {
        HStack(spacing: VelaSpace.s4) {
            HStack(spacing: VelaSpace.s1) {
                ForEach(0..<count, id: \.self) { index in
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(VelaColor.bgPressed)
                            Capsule()
                                .fill(VelaColor.textPrimary)
                                .frame(width: index < current ? proxy.size.width : (index == current ? proxy.size.width * 0.5 : 0))
                        }
                    }
                    .frame(height: 4)
                }
            }
            .animation(VelaMotion.standard, value: current)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Schritt \(min(current + 1, count)) von \(count)")
            if trailing == "Später" || trailing == "Schließen" {
                VelaIconButton(icon: .close, label: trailing, action: onTrailing)
            } else {
                Button(trailing, action: onTrailing)
                    .buttonStyle(VelaButtonStyle(.tertiary, size: .small))
            }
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
                .font(VelaFont.titleS)
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
    }
}

/// Kleine Zeile mit Symbol über einem Abschnitt (früher in der Morgen-Tour).
struct TourLabel: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon).font(.caption2)
            PremiumLabel(text: text, color: color)
        }
        .foregroundStyle(color)
    }
}
