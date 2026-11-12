import SwiftUI

// Nachtgold · gemeinsame Bausteine der Abläufe (bundle.js `SayLine`, `FeelScale`, `TourQuestion`, `TourChips`;
// Maße aus bundle.css `ng-say`, `ng-feel`, `ng-tour-…`).

/// Großer Satz wie im Auftakt (34 pt): Wörter kommen nacheinander mit Schwung (je 60 ms, 820 ms), ein Wort leuchtet
/// im Ton.
struct NGSayLine: View {
    let beat: NGBeat
    var delay: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NGFlyLine(beat: beat, size: 34, lineHeight: 37, stagger: 0.06, duration: 0.82, delay: delay, animated: !reduceMotion)
            .padding(.horizontal, 6)
            .padding(.bottom, 6)
    }
}

/// Karte eines Ablaufs: Material, Radius der Karten, innen 18/16 pt.
struct NGTourCard: ViewModifier {
    var spacing: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .padding(.vertical, 18)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .ngMaterial(radius: NGRadius.card)
    }
}

extension View {
    func ngTourCard() -> some View { modifier(NGTourCard()) }
}

/// Blöcke kommen 28 pt aus der Richtung und 18 pt von unten (700 ms), nacheinander ab 160 ms im Abstand von 80 ms.
struct NGTourRise: ViewModifier {
    let index: Int
    let direction: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        let on = shown || reduceMotion
        content
            .offset(x: on ? 0 : 28 * direction, y: on ? 0 : 18)
            .opacity(on ? 1 : 0)
            .onAppear {
                guard !reduceMotion, !shown else { return }
                let delay = index == 0 ? 0 : 0.08 + 0.08 * Double(index)
                withAnimation(NGMotion.luxe(0.7).delay(delay)) { shown = true }
            }
    }
}

extension View {
    func ngTourRise(_ index: Int, direction: CGFloat) -> some View {
        modifier(NGTourRise(index: index, direction: direction))
    }
}

// MARK: - Gefühls-Skala

/// Eine Zeile aus 3–5 Wörtern; eine Glas-Linse gleitet auf die Wahl, links davon füllt sich der Ton. Antippen oder
/// waagrecht darüberziehen. `value` = Index ab 0 oder `nil`.
struct NGFeelScale: View {
    let options: [String]
    let value: Int?
    var tone: NGTone = .gold
    let label: String
    let onChange: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let count = Swift.max(1, options.count)
            let cell = proxy.size.width / CGFloat(count)
            let index = Swift.min(Swift.max(value ?? 0, 0), count - 1)
            let isSet = value != nil
            ZStack(alignment: .leading) {
                LinearGradient(stops: fillStops(index), startPoint: .leading, endPoint: .trailing)
                    .frame(width: cell * (CGFloat(index) + 0.5), height: 52)
                    .opacity(isSet ? 1 : 0)
                Color.clear
                    .frame(width: Swift.max(0, cell - 8), height: 44)
                    .ngGlass(in: Capsule(style: .continuous), interactive: false)
                    .scaleEffect(isSet ? 1 : 0.8)
                    .opacity(isSet ? 1 : 0)
                    .offset(x: cell * CGFloat(index) + 4)
                HStack(spacing: 0) {
                    ForEach(Array(options.enumerated()), id: \.offset) { item in
                        Text(item.element)
                            .font(NGFont.fixed(12.5, weight: 600, tabular: false))
                            .tracking(-0.12)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .foregroundStyle(wordColor(item.offset))
                            .padding(.horizontal, 2)
                            .frame(width: cell, height: 52)
                    }
                }
            }
            .frame(width: proxy.size.width, height: 52, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { location in
                pick(Int(location.x / Swift.max(cell, 1)))
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { drag in
                        guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                        pick(Int(drag.location.x / Swift.max(cell, 1)))
                    }
            )
        }
        .frame(height: 52)
        .background(Capsule(style: .continuous).fill(NGColor.fillFaint))
        .overlay(Capsule(style: .continuous).strokeBorder(NGColor.hairline, lineWidth: 1))
        .clipShape(Capsule(style: .continuous))
        .animation(reduceMotion ? nil : NGMotion.luxe(0.48), value: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value.flatMap { options.indices.contains($0) ? options[$0] : nil } ?? "Keine Auswahl")
        .accessibilityAdjustableAction { direction in
            let current = value ?? -1
            switch direction {
            case .increment: pick(Swift.min(options.count - 1, current + 1))
            case .decrement: pick(Swift.max(0, current - 1))
            @unknown default: break
            }
        }
    }

    private func pick(_ raw: Int) {
        let next = Swift.min(Swift.max(raw, 0), options.count - 1)
        guard next >= 0, next != value else { return }
        Feedback.ng(.snap)
        onChange(next)
    }

    private func wordColor(_ index: Int) -> Color {
        guard let value else { return NGColor.inkMuted }
        if index == value { return NGColor.ink }
        if index < value { return NGColor.inkSoft }
        return NGColor.inkMuted
    }

    /// Ton bis zur linken Kante der Wahl, unter der Linse wieder durchsichtig.
    private func fillStops(_ index: Int) -> [Gradient.Stop] {
        let peak = CGFloat(index) / (CGFloat(index) + 0.5)
        return [
            .init(color: tone.color.opacity(0), location: 0),
            .init(color: tone.color.opacity(0.4), location: peak),
            .init(color: tone.color.opacity(0), location: 1)
        ]
    }
}

// MARK: - Frage und Chips

/// Frage-Karte eines Ablaufs: kleine Zeile, Frage, Skala, darunter optionale Chips.
struct NGTourQuestion<Extra: View>: View {
    var kicker = "Und gefühlt?"
    let title: String
    let tone: NGTone
    var options: [String]?
    var value: Int?
    var onChange: (Int) -> Void = { _ in }
    @ViewBuilder var extra: () -> Extra

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NGEyebrow(kicker, tone: tone)
            Text(title)
                .ngFont(.headline)
                .foregroundStyle(NGColor.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let options {
                NGFeelScale(options: options, value: value, tone: tone, label: title, onChange: onChange)
            }
            extra()
        }
        .ngTourCard()
    }
}

/// Mehrfachauswahl als umbrechende Chips (gewählt = hell).
struct NGTourChips: View {
    var title: String?
    let options: [String]
    let selected: [String]
    var display: (String) -> String = { $0 }
    let onToggle: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            if let title {
                Text(title)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
            NGFlowLayout(spacing: 8) {
                ForEach(options, id: \.self) { option in
                    let on = selected.contains(option)
                    Button {
                        Feedback.ng(.veryLight)
                        onToggle(option)
                    } label: {
                        NGChip(text: display(option), style: on ? .on : .plain)
                    }
                    .buttonStyle(.ngCard)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }
}

// MARK: - Inhalte der Karten

/// Große Zahl der Tour (52 pt, dünn) mit kleiner Einheit.
struct NGTourNumber: View {
    let value: String
    var unit: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(value)
                .font(NGFont.fixed(52, weight: 200))
                .tracking(-2.6)
                .foregroundStyle(NGColor.ink)
            if let unit {
                Text(unit)
                    .font(NGFont.fixed(18, weight: 400, tabular: false))
                    .foregroundStyle(NGColor.inkSoft)
            }
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// Faktor mit Wert und Balken, füllt sich nach dem Ankommen.
struct NGTourFactor: View {
    let factor: NGTourData.Factor
    var delay: Double = 0.42
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var filled = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text(factor.name)
                    .ngFont(.callout)
                    .foregroundStyle(NGColor.inkSoft)
                Spacer(minLength: 8)
                Text(factor.value)
                    .font(NGFont.fixed(NGFont.size(.callout), weight: 600))
                    .foregroundStyle(NGColor.ink)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule(style: .continuous).fill(NGColor.fillSoft)
                    Capsule(style: .continuous)
                        .fill(factor.tone.color)
                        .frame(width: proxy.size.width * CGFloat(Swift.min(Swift.max(factor.ratio, 0), 1)))
                        .scaleEffect(x: filled || reduceMotion ? 1 : 0, y: 1, anchor: .leading)
                }
            }
            .frame(height: 4)
        }
        .accessibilityElement(children: .combine)
        .onAppear {
            guard !reduceMotion, !filled else { return }
            withAnimation(NGMotion.luxe(NGMotion.fill).delay(delay)) { filled = true }
        }
    }
}

/// Zeile mit Symbol im Kreis, Titel und kleiner zweiter Zeile.
struct NGTourRow: View {
    let row: NGTourData.Row
    var strong = true

    var body: some View {
        HStack(spacing: 12) {
            NGIcon(name: row.icon, size: 18)
                .foregroundStyle(row.tone.light)
                .frame(width: 34, height: 34)
                .background(Circle().fill(NGColor.fillFaint))
            VStack(alignment: .leading, spacing: 1) {
                Text(row.title)
                    .font(Font(NGFont.uiFont(size: NGFont.size(.body), weight: strong ? 600 : 400, tabular: false)))
                    .foregroundStyle(NGColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let sub = row.sub {
                    Text(sub)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Liste aus Zeilen mit Haarlinien dazwischen.
struct NGTourRows: View {
    let rows: [NGTourData.Row]
    var strong = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { item in
                NGTourRow(row: item.element, strong: strong)
                    .padding(.top, item.offset == 0 ? 2 : 11)
                    .padding(.bottom, item.offset == rows.count - 1 ? 0 : 11)
                    .overlay(alignment: .top) {
                        if item.offset > 0 {
                            Rectangle().fill(NGColor.hairline).frame(height: 0.5)
                        }
                    }
            }
        }
    }
}

/// Hinweis unten in einer Karte, über einer Haarlinie; `note` hängt auffällig (Warnton) an.
struct NGTourHint: View {
    let icon: NGIconName
    let text: String
    var note: String?

    var body: some View {
        HStack(alignment: .top, spacing: 9) {
            NGIcon(name: icon, size: 16)
                .foregroundStyle(NGColor.inkMuted)
                .padding(.top, 1)
            line
                .ngFont(.callout)
                .foregroundStyle(NGColor.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.top, 12)
        .overlay(alignment: .top) {
            Rectangle().fill(NGColor.hairlineStrong).frame(height: 0.5)
        }
        .accessibilityElement(children: .combine)
    }

    private var line: Text {
        guard let note else { return Text(text) }
        return Text(text) + Text(" · " + note).foregroundStyle(NGTone.alert.light)
    }
}
