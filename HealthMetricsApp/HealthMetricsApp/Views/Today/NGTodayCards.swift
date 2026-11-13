import SwiftUI

// Nachtgold · Heute (design/nachtgold/components/Startseite): Messwert-Karten, Vitalwerte und die Karte der nächsten
// Einheit. Reine Darstellung; die Werte kommen aus `DashboardView+Today`.

// MARK: - MetricCard

/// Material-Karte für genau einen Messwert: Label mit Tonpunkt, Wert in der hellen Tonfarbe, Nebenzeile und unten
/// eine kleine Grafik. Halbe Karten im 2er-Raster sind 178 pt hoch. Mit `onPress` öffnet sie ihre Seite.
struct NGMetricCard<Viz: View>: View {
    let label: String
    var tone: NGTone = .copper
    /// Fertig formatiert (Dezimalkomma); `nil` = noch kein Wert.
    let value: String?
    var unit: String?
    var caption: String?
    var height: CGFloat? = 178
    var accessibilityText: String?
    var onPress: (() -> Void)?
    /// Gemeinsame Elemente für den Zoom zur Seite ("today/zoom/sleep" → Titel, Wert, Einheit, Zeile fliegen mit).
    var zoomKey: String?
    @ViewBuilder var viz: () -> Viz

    @ObservedObject private var zoom = NGZoomShared.shared

    var body: some View {
        Group {
            if let onPress {
                Button(action: onPress) { card }
                    .buttonStyle(.ngCard)
                    .accessibilityHint("Details öffnen")
            } else {
                card
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText ?? [label, value, unit, caption].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(onPress == nil ? [] : .isButton)
    }

    /// Die Seite ist offen bzw. fliegt gerade zurück: Was kein Gegenstück hat, blendet aus (150 ms).
    private var zooming: Bool {
        guard let zoomKey else { return false }
        return zoom.hidden.contains(zoomKey + ".value") || zoom.hidden.contains(zoomKey + ".title")
    }

    private func part(_ name: String) -> String? {
        zoomKey.map { $0 + "." + name }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: NGSpace.s) {
            NGEyebrow(label, tone: tone)
                .ngZoomSource(part("title"))
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value ?? "– –")
                        .ngFont(.metric)
                        .foregroundStyle(value == nil ? NGColor.inkMuted : tone.light)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .contentTransition(.numericText())
                        .ngZoomSource(value == nil ? nil : part("value"))
                    if let unit, value != nil {
                        Text(unit)
                            .font(NGFont.fixed(15, weight: 500, tabular: false))
                            .foregroundStyle(NGColor.inkMuted)
                            .ngZoomSource(part("unit"))
                    }
                }
                if let caption {
                    Text(caption)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .ngZoomSource(value == nil ? nil : part("caption"))
                }
            }
            Spacer(minLength: 0)
            viz()
                .opacity(zooming ? 0 : 1)
                .animation(.easeOut(duration: zooming ? 0.15 : 0.2), value: zooming)
        }
        .padding(NGSpace.l)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .frame(height: height)
        .ngMaterial()
        .contentShape(RoundedRectangle(cornerRadius: NGRadius.card, style: .continuous))
    }
}

// MARK: - Vitalwerte

/// Ein Vitalwert der letzten Nacht mit persönlichem Normalbereich und Verlauf.
struct NGVitalItem: Identifiable {
    let key: VitalzeichenCard.TrendMetricKey
    var label: String
    /// Wert der letzten Nacht (`nil` = nicht gemessen).
    var value: Double?
    var unit: String
    /// Persönlicher Normalbereich (Ø ± Streuung der letzten 30 Tage); `nil`, solange die Basis fehlt.
    var normal: ClosedRange<Double>?
    /// Skala des Bereichsbalkens.
    var scale: ClosedRange<Double>
    /// Ton des Graphen (nur dort; die Liste bleibt farblos).
    var tone: NGTone
    /// Verlauf, ältester zuerst, der letzte Wert ist die letzte Nacht.
    var series: [Double]
    var labels: [String]
    var average: Double?
    var decimals = 0
    /// Mit Vorzeichen zeigen (Hauttemperatur als Abweichung).
    var signed = false
    var period = "Letzte 12 Nächte"
    /// Abweichung nach oben bzw. unten ist ungünstig oder ohne klare Richtung → auffällig (`alert`).
    var alertsHigh = true
    var alertsLow = true

    var id: String { key.rawValue }

    enum Status { case normal, high, low }

    var status: Status {
        guard let value, let normal else { return .normal }
        if value > normal.upperBound { return .high }
        if value < normal.lowerBound { return .low }
        return .normal
    }

    /// Wort neben dem Namen, wenn der Wert außerhalb liegt.
    var statusWord: String? {
        switch status {
        case .normal: return nil
        case .high: return "erhöht"
        case .low: return "niedrig"
        }
    }

    /// Auffällig im Sinn von `alert` (nicht bei Abweichungen in die gute Richtung).
    var isAlert: Bool {
        switch status {
        case .normal: return false
        case .high: return alertsHigh
        case .low: return alertsLow
        }
    }

    func format(_ number: Double) -> String {
        let text = VelaFormat.decimal(abs(number), decimals)
        if signed {
            let rounded = (abs(number) * pow(10, Double(decimals))).rounded()
            if rounded == 0 { return "±" + text }
            return (number > 0 ? "+" : "−") + text
        }
        return (number < 0 ? "−" : "") + text
    }

    var normalText: String? {
        guard let normal else { return nil }
        return signed ? format(normal.lowerBound) + " bis " + format(normal.upperBound)
            : format(normal.lowerBound) + "–" + format(normal.upperBound)
    }
}

/// Die Vitalwerte der letzten Nacht als ruhige Liste: je Zeile Name, Wert und Bereichsbalken. Antippen klappt den
/// Verlauf auf (immer nur eine Zeile), das i öffnet die Detailseite. Werte stehen in `ink`; nur ein auffälliger Wert
/// wird `alert-light` und bekommt sein Wort.
struct NGVitalsCard: View {
    let items: [NGVitalItem]
    var meta: String? = "Letzte Nacht"
    /// Präfix der Zoom-Quelle je Zeile (`<prefix>-<key>`), z. B. „today/screen-vital“.
    var framePrefix: String?
    let onInfo: (VitalzeichenCard.TrendMetricKey) -> Void

    @State private var openKey: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var caption: String {
        let judged = items.filter { $0.value != nil && $0.normal != nil }
        guard !judged.isEmpty else { return "Dein Normalbereich entsteht nach fünf Nächten" }
        let inRange = judged.filter { $0.status == .normal }.count
        return "\(inRange) von \(judged.count) im Normalbereich"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: NGSpace.s) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Vitalwerte")
                        .ngFont(.sectionTitle)
                        .foregroundStyle(NGColor.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(caption)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
                Spacer(minLength: 0)
                if let meta {
                    Text(meta)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(1)
                        .padding(.top, 4)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)

            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                let open = openKey == item.id
                let previousOpen = index > 0 && openKey == items[index - 1].id
                NGVitalRow(
                    item: item,
                    open: open,
                    showsDivider: index > 0 && !open && !previousOpen,
                    delay: 0.32 + Double(index) * 0.07,
                    onToggle: { toggle(item) },
                    onInfo: { onInfo(item.key) }
                )
                .modifier(NGOptionalCardFrame(id: framePrefix.map { $0 + "-" + item.id }))
            }
        }
        .padding(6)
        .ngMaterial()
    }

    private func toggle(_ item: NGVitalItem) {
        guard item.series.count > 1 else { return }
        Feedback.ng(.veryLight)
        withAnimation(reduceMotion ? nil : NGMotion.luxe(NGMotion.expand)) {
            openKey = openKey == item.id ? nil : item.id
        }
    }
}

/// Meldet den Rahmen nur, wenn eine Kennung gesetzt ist.
struct NGOptionalCardFrame: ViewModifier {
    let id: String?

    func body(content: Content) -> some View {
        if let id {
            content.cardFrame(id)
        } else {
            content
        }
    }
}

private struct NGVitalRow: View {
    let item: NGVitalItem
    let open: Bool
    let showsDivider: Bool
    let delay: Double
    let onToggle: () -> Void
    let onInfo: () -> Void

    @State private var scrub: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var shownValue: Double? {
        if let scrub, item.series.indices.contains(scrub) { return item.series[scrub] }
        return item.value
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: onToggle) { head }
                .buttonStyle(.ngRow)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityText)
                .accessibilityValue(open ? "Verlauf geöffnet" : "")
                .accessibilityHint(item.series.count > 1 ? "Verlauf zeigen" : "")
            if open, item.series.count > 1 {
                panel
                    .transition(.opacity.animation(.easeOut(duration: 0.36)))
            }
        }
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(open ? NGColor.rowOpen : .clear))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(NGColor.hairlineStrong)
                .frame(height: 0.5)
                .padding(.horizontal, 14)
                .opacity(showsDivider ? 1 : 0)
        }
        .overlay(alignment: .topTrailing) {
            // Das i federt herein, sobald die Zeile offen ist (150 ms später).
            Button(action: onInfo) {
                NGIcon(name: .info, size: 18, strokeWidth: 2)
                    .foregroundStyle(NGColor.ink)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(NGColor.fill))
                    .frame(width: NGLayout.hitTarget, height: NGLayout.hitTarget)
                    .contentShape(Circle())
            }
            .buttonStyle(.ngGlass)
            .padding(.top, 4)
            .padding(.trailing, 5)
            .opacity(open ? 1 : 0)
            .scaleEffect(open ? 1 : 0.55)
            .allowsHitTesting(open)
            .accessibilityHidden(!open)
            .accessibilityLabel(item.label + ": Details öffnen")
            .animation(reduceMotion ? nil : NGMotion.spring().delay(open ? 0.15 : 0), value: open)
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .onChange(of: open) { _, isOpen in
            if !isOpen { scrub = nil }
        }
    }

    private var head: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .center, spacing: NGSpace.s) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.label)
                        .font(Font(NGFont.uiFont(size: NGFont.size(.body), weight: 600, tabular: false)))
                        .foregroundStyle(NGColor.ink)
                        .lineLimit(1)
                    if let word = item.statusWord {
                        Text(word)
                            .ngFont(.meta)
                            .foregroundStyle(item.isAlert ? NGColor.alertLight : NGColor.inkSoft)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(shownValue.map(item.format) ?? "– –")
                        .ngFont(.vitalValue)
                        .foregroundStyle(valueColor)
                        .lineLimit(1)
                    if shownValue != nil {
                        Text(item.unit)
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkMuted)
                            .lineLimit(1)
                    }
                }
                .offset(x: open ? -44 : 0)
            }
            .frame(minHeight: 26)

            if let value = item.value, let normal = item.normal {
                NGRangeIndicator(value: value, low: normal.lowerBound, high: normal.upperBound,
                                 scaleMin: item.scale.lowerBound, scaleMax: item.scale.upperBound,
                                 delay: delay, alerts: item.isAlert)
            } else {
                // Ohne Wert oder Basis bleibt nur die Rille.
                Capsule(style: .continuous)
                    .fill(NGColor.rangeGroove)
                    .frame(height: 6)
                    .frame(height: 10)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 13)
        .padding(.bottom, 15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var valueColor: Color {
        if shownValue == nil { return NGColor.inkMuted }
        return item.isAlert && scrub == nil ? NGColor.alertLight : NGColor.ink
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: NGSpace.s) {
                Text(scrubLabel ?? item.period)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if let normalText = item.normalText {
                    Text("Normal " + normalText)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(1)
                }
            }
            GeometryReader { proxy in
                NGTrendChart(
                    values: item.series,
                    tone: item.tone,
                    band: item.normal,
                    average: item.average,
                    averageLabel: item.average.map { "Ø " + item.format($0) },
                    height: (proxy.size.width * 0.3).rounded(),
                    delay: 0.14,
                    drawDuration: 1.15,
                    accessibilityText: chartAccessibility,
                    onScrub: { scrub = $0 }
                )
            }
            .aspectRatio(1 / 0.3, contentMode: .fit)
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 14)
    }

    private var scrubLabel: String? {
        guard let scrub, item.labels.indices.contains(scrub) else { return nil }
        return item.labels[scrub]
    }

    private var accessibilityText: String {
        guard let value = item.value else { return item.label + ", kein Wert" }
        var text = item.label + " " + item.format(value) + " " + item.unit
        if let word = item.statusWord { text += ", " + word }
        if let normalText = item.normalText { text += ", normal " + normalText }
        return text
    }

    private var chartAccessibility: String {
        "Verlauf " + item.label + ", " + item.period
    }
}

// MARK: - SessionCard

/// Eine Phase der nächsten Einheit (Einlaufen, Hauptteil, Auslaufen).
struct NGSessionPhase: Identifiable {
    let id = UUID()
    var name: String
    var detail: String
    var minutes: Double
    /// Hauptteil: breiter, Vorgabe in `copper-light`, in Wiederholungen geteilt.
    var isMain = false
    var reps = 1
}

/// Was die Karte „Jetzt dran“ zeigt.
struct NGSessionCardData {
    enum Action {
        /// Goldener Schieber.
        case slide(label: String, accessibility: String, run: () -> Void)
        /// Textknöpfe (laufendes Training öffnen, Ergebnis).
        case buttons([NGSessionButton])
    }

    var label: String
    var meta: String?
    var title: String
    var detail: String?
    var phases: [NGSessionPhase] = []
    var action: Action
    /// Tippen auf die Karte (z. B. Tab Training).
    var onOpen: (() -> Void)?
    /// Begriffe für das ⓘ (Plan-Glossar).
    var termsText: String?
}

struct NGSessionButton: Identifiable {
    let id = UUID()
    var title: String
    var role: NGTextButton.Role = .normal
    var action: () -> Void
}

/// Die Karte für das nächste Training: Label, Titel, Zeitleiste der Phasen mit den Wiederholungen, Phasen-Chips und
/// unten der goldene Schieber zum Starten. Gestartet wird nur per Schieber; beendet wird im Training durch Halten.
struct NGSessionCard: View {
    let data: NGSessionCardData
    /// 0–1, während der Schieber gezogen wird (das Plasma heizt sich auf).
    var onSlide: ((CGFloat) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: NGSpace.m) {
            HStack(spacing: NGSpace.s) {
                NGEyebrow(data.label, tone: .copper)
                Spacer(minLength: 0)
                if let meta = data.meta {
                    Text(meta)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(1)
                }
            }
            titleBlock
            if !data.phases.isEmpty {
                timeline
                chips
            }
            actionView
        }
        .padding(NGSpace.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ngMaterial()
    }

    @ViewBuilder
    private var titleBlock: some View {
        let block = VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: NGSpace.xs) {
                Text(data.title)
                    .ngFont(.title)
                    .foregroundStyle(NGColor.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                if let terms = data.termsText {
                    PlanTermInfoButton(text: terms)
                }
            }
            if let detail = data.detail {
                Text(detail)
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkBody)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if let onOpen = data.onOpen {
            block
                .contentShape(Rectangle())
                .onTapGesture(perform: onOpen)
                .accessibilityAddTraits(.isButton)
        } else {
            block
        }
    }

    /// Zeitleiste: Phasen nach Dauer, der Hauptteil in seine Wiederholungen geteilt.
    private var timeline: some View {
        let total = max(data.phases.reduce(0) { $0 + max(0, $1.minutes) }, 0.0001)
        return GeometryReader { proxy in
            let gaps = CGFloat(max(0, data.phases.count - 1)) * 3
            let usable = max(0, proxy.size.width - gaps)
            HStack(spacing: 3) {
                ForEach(data.phases) { phase in
                    let width = usable * CGFloat(max(0, phase.minutes) / total)
                    if phase.isMain {
                        HStack(spacing: 2) {
                            ForEach(0..<max(1, phase.reps), id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(Color(ngRed: 224, 138, 90, 0.38))
                            }
                        }
                        .frame(width: width)
                    } else {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(NGColor.fillStrong)
                            .frame(width: width)
                    }
                }
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }

    private var chips: some View {
        NGSessionChipRow(phases: data.phases)
    }

    @ViewBuilder
    private var actionView: some View {
        switch data.action {
        case .slide(let label, let accessibility, let run):
            NGSlideToConfirm(label: label, accessibilityLabel: accessibility, onProgress: onSlide, onConfirm: run)
        case .buttons(let buttons):
            HStack(spacing: NGSpace.l) {
                ForEach(buttons) { button in
                    NGTextButton(button.title, role: button.role, action: button.action)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

/// Phasen-Chips in einer Zeile: der Hauptteil 1,35-fach breit.
private struct NGSessionChipRow: View {
    let phases: [NGSessionPhase]

    var body: some View {
        let weights = phases.map { $0.isMain ? 1.35 : 1.0 }
        let total = max(weights.reduce(0, +), 0.0001)
        GeometryReader { proxy in
            let gaps = CGFloat(max(0, phases.count - 1)) * 6
            let usable = max(0, proxy.size.width - gaps)
            HStack(alignment: .top, spacing: 6) {
                ForEach(Array(phases.enumerated()), id: \.element.id) { index, phase in
                    chip(phase)
                        .frame(width: usable * CGFloat(weights[index] / total), alignment: .leading)
                }
            }
        }
        .frame(height: 52)
    }

    private func chip(_ phase: NGSessionPhase) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(phase.name)
                .ngFont(.callout)
                .foregroundStyle(NGColor.ink)
                .lineLimit(1)
            Text(phase.detail)
                .ngFont(.meta)
                .foregroundStyle(phase.isMain ? NGColor.copperLight : NGColor.inkMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: NGRadius.chip, style: .continuous)
            .fill(phase.isMain ? NGColor.fillActive : NGColor.fillFaint))
        .overlay(RoundedRectangle(cornerRadius: NGRadius.chip, style: .continuous)
            .strokeBorder(phase.isMain ? NGColor.hairlineStrong : NGColor.hairline, lineWidth: 0.5))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Mitteilung im Kopf

/// Mitteilung als Glas-Kapsel rechts neben dem Titel (wie „Training erkannt“): eine Sache, die gerade dran ist –
/// Pause, Check-in, Morgen-Tour, Woche planen, Rückblick. Höchstens eine, nach Priorität.
struct NGNoteCapsule: View {
    let icon: NGIconName
    var tone: NGTone = .gold
    let title: String
    var subtitle: String?
    let onOpen: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.velaCascadeActive) private var paneActive
    @State private var shown = false

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: 10) {
                NGIcon(name: icon, size: 15, strokeWidth: 2)
                    .foregroundStyle(tone.light)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(tone.color.opacity(0.26)))
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(NGFont.fixed(14, weight: 600, tabular: false))
                        .foregroundStyle(NGColor.ink)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(NGFont.fixed(12, weight: 400))
                            .foregroundStyle(NGColor.inkSoft)
                            .lineLimit(1)
                    }
                }
            }
            .padding(.leading, 6)
            .padding(.trailing, NGSpace.l)
            .frame(height: 42)
            .ngGlassCapsule(interactive: true)
            .contentShape(Capsule())
        }
        .buttonStyle(.ngGlass)
        .opacity(shown ? 1 : 0)
        .offset(y: shown ? 0 : -10)
        .scaleEffect(shown ? 1 : 0.94)
        .onAppear(perform: drop)
        .onChange(of: paneActive) { _, active in
            if active { drop() }
        }
        .accessibilityLabel("Mitteilung: " + title + (subtitle.map { ", " + $0 } ?? ""))
    }

    private func drop() {
        guard !reduceMotion else {
            shown = true
            return
        }
        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) { shown = false }
        DispatchQueue.main.async {
            withAnimation(NGMotion.spring(0.64).delay(0.7)) { shown = true }
        }
    }
}
