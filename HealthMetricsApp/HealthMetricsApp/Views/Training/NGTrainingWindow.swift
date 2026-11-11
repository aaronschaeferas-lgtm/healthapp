import SwiftUI

// Nachtgold · Rahmen des Trainingsfensters (bundle.js `WinHead`, `SensorPill`, Bühne aus Training/README):
// Fenster sind dunkel mit Kupfer-Plasma bei 0,42; Countdown und Live sind OLED-schwarz.

/// Grund eines Fensters: `ground` mit Kupfer-Plasma (bzw. reines Schwarz für Countdown und Live).
struct NGTrainingBackdrop: View {
    var oled = false
    /// Ton des Plasmas (Training kupfern, Ernährung `leaf`).
    var tone: NGTone = .copper

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if !oled {
                NGColor.ground.ignoresSafeArea()
                NGPlasma(tone: tone, speed: 0.8, opacity: 0.42, interactive: false)
                    .allowsHitTesting(false)
            }
        }
    }
}

/// Kopf eines Fensters: optional Zurück (Glas), Zeile darüber, Titel (groß oder als `headline`), rechts eigene
/// Elemente und optional Schließen (Glas).
struct NGWindowHead<Right: View>: View {
    var kicker: String?
    let title: String
    var small = false
    var onBack: (() -> Void)?
    var onClose: (() -> Void)?
    var closeLabel = "Schließen"
    @ViewBuilder var right: () -> Right

    var body: some View {
        HStack(alignment: small ? .center : .bottom, spacing: NGSpace.s) {
            if let onBack {
                NGGlassButton(label: "Zurück", icon: .back, size: 44, action: onBack)
            }
            VStack(alignment: .leading, spacing: 2) {
                if let kicker {
                    Text(kicker)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                        .lineLimit(1)
                }
                Text(title)
                    .ngFont(small ? .headline : .titleLarge)
                    .foregroundStyle(NGColor.ink)
                    .lineLimit(small ? 1 : 2)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
            }
            Spacer(minLength: 0)
            right()
            if let onClose {
                NGGlassButton(label: closeLabel, icon: .close, size: 44, action: onClose)
            }
        }
    }
}

extension NGWindowHead where Right == EmptyView {
    init(kicker: String? = nil, title: String, small: Bool = false, onBack: (() -> Void)? = nil,
         onClose: (() -> Void)? = nil, closeLabel: String = "Schließen") {
        self.init(kicker: kicker, title: title, small: small, onBack: onBack, onClose: onClose, closeLabel: closeLabel,
                  right: { EmptyView() })
    }
}

/// Puls-Pille aus dem Pulsgurt (vier Zustände); Tippen öffnet „Puls verbinden“.
struct NGHeartRatePill: View {
    @ObservedObject var monitor: HeartRateMonitor
    var lost = false
    var onTap: (() -> Void)?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 2)) { context in
            let bpm = monitor.currentBPM(now: context.date)
            NGSensorPill(kind: .heartRate, status: status(bpm: bpm), value: bpm, action: onTap)
        }
    }

    private func status(bpm: Int?) -> NGSensorPill.Status {
        if bpm != nil { return .good }
        if lost { return .lost }
        if monitor.state == .connecting || monitor.state == .searching || monitor.state == .connected { return .waiting }
        return .off
    }
}

/// GPS-Pille (bereit mit Genauigkeit, sucht, schwach, aus).
struct NGGPSPill: View {
    @ObservedObject var location: LocationTracker

    var body: some View {
        switch location.status {
        case .ready:
            NGSensorPill(kind: .gps, status: .good, value: location.accuracy.map { Int($0.rounded()) })
        case .weak:
            NGSensorPill(kind: .gps, status: .lost)
        case .waiting:
            NGSensorPill(kind: .gps, status: .waiting)
        case .denied:
            NGSensorPill(kind: .gps, status: .off)
        case .off:
            EmptyView()
        }
    }
}

/// Kachel in der Auswahl: Symbol, Name, eine Zeile darunter; optional gestrichelt („Frei“).
struct NGStartTile: View {
    var icon: NGIconName
    var iconTone: NGTone = .copper
    let title: String
    var sub: String?
    var dashed = false
    var minHeight: CGFloat = 116
    let action: () -> Void

    var body: some View {
        Button {
            Feedback.ng(.snap)
            action()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                NGIcon(name: icon, size: 18)
                    .foregroundStyle(iconTone.light)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(NGColor.fillSoft))
                Spacer(minLength: 14)
                Text(title)
                    .font(Font(NGFont.uiFont(size: 17, weight: 600, tabular: false)))
                    .foregroundStyle(NGColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                if let sub {
                    Text(sub)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 2)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
            .background {
                if dashed {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(NGColor.hairlineStrong, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                }
            }
            .modifier(NGTileSurface(enabled: !dashed))
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.ngCard)
        .accessibilityElement(children: .combine)
    }
}

/// Material nur für volle Kacheln (gestrichelte bleiben offen).
private struct NGTileSurface: ViewModifier {
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.ngMaterial(radius: 22)
        } else {
            content
        }
    }
}

/// Abschnittskopf im Fenster („Kraft“ … „Vorlagen bearbeiten“).
struct NGWindowSection<Content: View>: View {
    let title: String
    var action: (title: String, run: () -> Void)?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: NGSpace.s) {
            HStack {
                Text(title)
                    .ngFont(.sectionTitle)
                    .foregroundStyle(NGColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                if let action {
                    NGTextButton(action.title, action: action.run)
                }
            }
            .padding(.horizontal, 4)
            content()
        }
    }
}
