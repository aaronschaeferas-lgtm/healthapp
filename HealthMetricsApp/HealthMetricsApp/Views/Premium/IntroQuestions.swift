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
