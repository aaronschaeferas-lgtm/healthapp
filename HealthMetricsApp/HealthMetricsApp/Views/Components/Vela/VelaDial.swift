import SwiftUI

/// Wertebereich einer Skala.
enum VelaDialScale {
    /// Score 0–100 (Erholung, Schlaf, Stress, Tagesziele in %).
    case score
    /// Belastung 0–21 – eigene Strichteilung (0,5er bzw. 1er), immer Ember.
    case strain
    /// Anteil 0–1 (z. B. Satzpause, die sich leert).
    case fraction

    var maximum: Double {
        switch self {
        case .score: return 100
        case .strain: return 21
        case .fraction: return 1
        }
    }
}

/// **Die Skala** – Signatur von Vela (DESIGN.md §1, §4): 270°-Bogen aus Teilstrichen, Start 135°, Öffnung unten.
/// Ersetzt alle Ringe, Bögen und Gauges. Gefüllte Striche in der Metrikfarbe, leere in ink.4; ein Bereichsziel
/// erscheint als dünne Klammer außen. Größen: 240 (Hero, 60 Striche), 160 (Detail, 44), 40 (Karte, 28);
/// Belastung 160 → 43, 40 → 22. Der Inhalt in der Mitte (Wert, Label, Delta) kommt vom Aufrufer.
///
/// `reveal`: Die Striche füllen sich nacheinander (10 ms je Strich) – nur beim ersten Öffnen am Tag, siehe
/// `VelaDialReveal`. Bei „Bewegung reduzieren“ erscheint der Wert sofort.
struct VelaDial<Center: View>: View {
    /// `nil` = keine Daten: nur leere Striche.
    let value: Double?
    var scale: VelaDialScale = .score
    var diameter: CGFloat = 240
    var color: Color = VelaColor.accentRecovery
    /// Bereichsziel (z. B. Belastung 12–15) als Klammer außen.
    var target: ClosedRange<Double>?
    var targetColor: Color = VelaColor.stateLowText
    var reveal: Bool = false
    /// VoiceOver, z. B. „Erholung 78 von 100, hoch“.
    var accessibilityText: String
    let center: () -> Center

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0
    @State private var didAppear = false

    init(value: Double?, scale: VelaDialScale = .score, diameter: CGFloat = 240, color: Color = VelaColor.accentRecovery,
         target: ClosedRange<Double>? = nil, targetColor: Color = VelaColor.stateLowText, reveal: Bool = false,
         accessibilityText: String, @ViewBuilder center: @escaping () -> Center) {
        self.value = value
        self.scale = scale
        self.diameter = diameter
        self.color = color
        self.target = target
        self.targetColor = targetColor
        self.reveal = reveal
        self.accessibilityText = accessibilityText
        self.center = center
    }

    private var isStrain: Bool { scale == .strain }
    private var tickCount: Int { VelaDialSpec.ticks(diameter: diameter, isStrain: isStrain) }
    private var tickLength: CGFloat { VelaDialSpec.tickLength(diameter: diameter) }

    /// Anzahl gefüllter Striche zum aktuellen Wert.
    private var filled: Double {
        guard let value else { return 0 }
        let clamped = min(max(value, 0), scale.maximum)
        if isStrain {
            let perPoint = Double(tickCount - 1) / scale.maximum
            return (clamped * perPoint).rounded() + (clamped > 0 ? 1 : 0)
        }
        return (clamped / scale.maximum * Double(tickCount)).rounded()
    }

    /// Radius der Strichmitte; mit Zielklammer etwas kleiner, damit die Klammer im Rahmen bleibt.
    private var tickRadius: CGFloat {
        let outerGap = target == nil ? 0 : tickLength * 0.85 + 2
        return diameter / 2 - tickLength / 2 - outerGap
    }

    var body: some View {
        ZStack {
            VelaDialTicks(count: tickCount, filled: Double(tickCount), radius: tickRadius, length: tickLength)
                .fill(VelaColor.dataTickEmpty)
            VelaDialTicks(count: tickCount, filled: shown, radius: tickRadius, length: tickLength)
                .fill(color)
            if let target {
                VelaDialBracket(lower: target.lowerBound / scale.maximum,
                                upper: target.upperBound / scale.maximum,
                                radius: tickRadius + tickLength / 2 + tickLength * 0.85)
                    .stroke(targetColor, style: StrokeStyle(lineWidth: diameter >= 120 ? 2 : 1.5, lineCap: .round))
            }
            center()
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .onAppear {
            guard !didAppear else { return }
            didAppear = true
            if reveal && !reduceMotion {
                shown = 0
                withAnimation(.linear(duration: Double(max(filled, 1)) * VelaMotion.tickStagger)) { shown = filled }
            } else {
                shown = filled
            }
        }
        .onChange(of: filled) { _, newValue in
            if reduceMotion {
                withAnimation(.easeInOut(duration: VelaMotion.fast)) { shown = newValue }
            } else {
                withAnimation(VelaMotion.standard(VelaMotion.slow)) { shown = newValue }
            }
        }
    }
}

extension VelaDial where Center == EmptyView {
    /// Skala ohne Inhalt in der Mitte (z. B. 40er in Metrik-Karten).
    init(value: Double?, scale: VelaDialScale = .score, diameter: CGFloat = 40, color: Color = VelaColor.accentRecovery,
         target: ClosedRange<Double>? = nil, targetColor: Color = VelaColor.stateLowText, reveal: Bool = false,
         accessibilityText: String) {
        self.init(value: value, scale: scale, diameter: diameter, color: color, target: target, targetColor: targetColor,
                  reveal: reveal, accessibilityText: accessibilityText, center: { EmptyView() })
    }
}

/// Teilstriche eines 270°-Bogens. `filled` ist animierbar: Striche mit Index < `filled` werden gezeichnet.
struct VelaDialTicks: Shape {
    let count: Int
    var filled: Double
    let radius: CGFloat
    let length: CGFloat

    var animatableData: Double {
        get { filled }
        set { filled = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard count > 1 else { return path }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let step = VelaDialSpec.sweepDegrees / Double(count - 1)
        // Strichbreite = 24 % des Abstands auf dem Bogen.
        let spacing = radius * CGFloat(step * .pi / 180)
        let width = max(spacing * CGFloat(VelaDialSpec.dashRatio), 1)
        let visible = min(Int(filled.rounded(.down)), count)
        guard visible > 0 else { return path }
        for index in 0..<visible {
            let degrees = 135 + Double(index) * step
            let tick = CGRect(x: radius - length / 2, y: -width / 2, width: length, height: width)
            let transform = CGAffineTransform(translationX: center.x, y: center.y)
                .rotated(by: CGFloat(degrees * .pi / 180))
            path.addPath(Path(tick), transform: transform)
        }
        return path
    }
}

/// Zielklammer außen an der Skala (Anteile 0–1 des Bereichs).
struct VelaDialBracket: Shape {
    let lower: Double
    let upper: Double
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        let start = 135 + VelaDialSpec.sweepDegrees * min(max(lower, 0), 1)
        let end = 135 + VelaDialSpec.sweepDegrees * min(max(upper, 0), 1)
        var path = Path()
        path.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: radius,
                    startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
        return path
    }
}

/// Merkt sich je Skala, ob sie heute schon einmal gefüllt wurde (Reveal nur beim ersten Öffnen am Tag).
enum VelaDialReveal {
    static func shouldReveal(_ key: String, now: Date = Date()) -> Bool {
        let storeKey = "hm.vela.reveal." + key
        let today = Calendar.current.startOfDay(for: now).timeIntervalSince1970
        let last = UserDefaults.standard.double(forKey: storeKey)
        guard last != today else { return false }
        UserDefaults.standard.set(today, forKey: storeKey)
        return true
    }
}

#Preview("Skala") {
    ScrollView {
        VStack(spacing: VelaSpace.s8) {
            VelaDial(value: 78, diameter: 240, reveal: true, accessibilityText: "Erholung 78 von 100, hoch") {
                VStack(spacing: 2) {
                    Text("Erholung").font(VelaFont.label).foregroundStyle(VelaColor.textSecondary)
                    Text("78").font(VelaFont.displayXL).monospacedDigit()
                        .tracking(VelaFont.tracking(forSize: 88))
                        .foregroundStyle(VelaColor.textPrimary)
                    Text("+6 zu Ø 7 Tage").font(VelaFont.label).monospacedDigit().foregroundStyle(VelaColor.textTertiary)
                }
                .padding(.top, 6)
            }
            HStack(spacing: VelaSpace.s4) {
                VelaDial(value: 8.7, scale: .strain, diameter: 160, color: VelaColor.accentStrain, target: 12...15,
                         accessibilityText: "Belastung 8,7 von 21, Ziel 12 bis 15") {
                    VStack(spacing: 2) {
                        Text("8,7").font(VelaFont.displayL).monospacedDigit().foregroundStyle(VelaColor.textPrimary)
                        Text("Ziel 12–15").font(VelaFont.caption).foregroundStyle(VelaColor.textTertiary)
                    }
                }
                VelaDial(value: nil, diameter: 160, accessibilityText: "Keine Daten") {
                    Text("– –").font(VelaFont.displayS).foregroundStyle(VelaColor.textTertiary)
                }
            }
            HStack(spacing: VelaSpace.s5) {
                VelaDial(value: 84, accessibilityText: "Schlaf 84")
                VelaDial(value: 31, color: VelaColor.accentStrain, accessibilityText: "Stress 31")
                VelaDial(value: 8.7, scale: .strain, color: VelaColor.accentStrain, accessibilityText: "Belastung 8,7")
                VelaDial(value: 0.4, scale: .fraction, accessibilityText: "Pause 40 Prozent")
            }
        }
        .padding(VelaLayout.margin)
        .frame(maxWidth: .infinity)
    }
    .background(VelaColor.bgBase)
}
