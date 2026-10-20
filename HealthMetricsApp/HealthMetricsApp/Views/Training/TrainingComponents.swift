import SwiftUI
import UIKit

/// Gemeinsame Bausteine der Trainingsansichten (Teil 14).
enum TrainingStyle {
    /// Zonenfarben und -namen wie in der Workout-Detailansicht (50/60/70/80/90 % der Max-HF).
    static let zoneColors: [Color] = VelaColor.zones
    static let zoneNames = ["Regeneration", "Grundlage", "Aerob", "Schwelle", "Maximal"]

    static func zoneColor(_ index: Int?) -> Color {
        guard let index, zoneColors.indices.contains(index) else { return VelaColor.textTertiary }
        return zoneColors[index]
    }
}

// MARK: - Herz im echten Takt

/// Herz, das im gemessenen Takt schlägt (Dauer 60/bpm s, `.beat` der Vorlage). Ohne Puls oder bei
/// reduzierter Bewegung ruhig.
struct HeartBeatIcon: View {
    let bpm: Int?
    var size: CGFloat = 26
    var color: Color = VelaColor.accentStrain
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let bpm, bpm > 0, !reduceMotion {
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                let period = 60.0 / Double(bpm)
                let phase = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
                icon.scaleEffect(Self.scale(phase))
            }
        } else {
            icon.opacity(bpm == nil ? 0.45 : 1)
        }
    }

    private var icon: some View {
        VelaIcon(name: .heart, size: size)
            .foregroundStyle(color)
    }

    /// `beat`: 0 % → 1, 18 % → 1,22, 40 % → 1, danach Ruhe.
    private static func scale(_ phase: Double) -> CGFloat {
        if phase < 0.18 { return 1 + 0.22 * CGFloat(phase / 0.18) }
        if phase < 0.40 { return 1.22 - 0.22 * CGFloat((phase - 0.18) / 0.22) }
        return 1
    }
}

// MARK: - Zonenleiste

/// 5-Segment-Zonenleiste: alle Zonen neutral, die aktuelle in ihrer Farbe mit Rahmen; optional darunter die
/// Zonennummern, an der aktuellen mit Pulsbereich ("4 · 162–174").
struct ZoneBar: View {
    let bpm: Int?
    let maxHeartRate: Double
    var height: CGFloat = 10
    var showsLabels = false

    var body: some View {
        let zone = bpm.flatMap { TrainingMath.zoneIndex(bpm: Double($0), maxHeartRate: maxHeartRate) }
        VStack(spacing: VelaSpace.s2) {
            HStack(spacing: VelaSpace.s1) {
                ForEach(0..<5, id: \.self) { index in
                    Capsule()
                        .fill(zone == index ? TrainingStyle.zoneColors[index] : VelaColor.bgPressed)
                        .frame(height: height)
                        .padding(zone == index ? 3 : 0)
                        .overlay {
                            if zone == index {
                                Capsule().strokeBorder(TrainingStyle.zoneColors[index], lineWidth: 1)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: height + 6)
                        .animation(VelaMotion.standard, value: zone)
                }
            }
            if showsLabels {
                HStack(spacing: VelaSpace.s1) {
                    ForEach(0..<5, id: \.self) { index in
                        Text(zone == index ? "\(index + 1) · \(rangeText(index))" : "\(index + 1)")
                            .font(zone == index ? VelaFont.label : VelaFont.labelRegular)
                            .monospacedDigit()
                            .foregroundStyle(zone == index ? VelaColor.textPrimary : VelaColor.textTertiary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func rangeText(_ index: Int) -> String {
        let lower = TrainingMath.zoneLower(index, maxHeartRate: maxHeartRate)
        let upper = index == 4 ? Int(maxHeartRate) : TrainingMath.zoneLower(index + 1, maxHeartRate: maxHeartRate) - 1
        return "\(lower)–\(upper)"
    }
}

// MARK: - Pulslinie

/// Pulsverlauf als Linie (letzte `window` Sekunden oder die ganze Einheit); Lücken über 10 s bleiben offen.
struct HeartRateLine: View {
    let points: [HRPoint]
    var window: TimeInterval?
    var color: Color = VelaColor.accentStrain
    var lineWidth: CGFloat = 2.5
    /// Grüne Felder (Sätze) im Hintergrund.
    var spans: [(start: Date, end: Date)] = []
    var now: Date = Date()

    var body: some View {
        Canvas { context, size in
            let end = window == nil ? (points.last?.t ?? now) : now
            let start = window.map { end.addingTimeInterval(-$0) } ?? (points.first?.t ?? end.addingTimeInterval(-60))
            let span = max(end.timeIntervalSince(start), 30)
            var visible = points.filter { $0.t >= start }
            // Mehr Punkte als Pixel bringen nichts – ausdünnen (z. B. 7.000 Werte aus Google Health).
            var gapLimit = TrainingMath.maxGap
            if visible.count > 400 {
                let step = Int((Double(visible.count) / 400).rounded(.up))
                visible = stride(from: 0, to: visible.count, by: step).map { visible[$0] }
                gapLimit *= Double(step)
            }
            for item in spans where item.end > start {
                let x0 = size.width * CGFloat(max(0, item.start.timeIntervalSince(start)) / span)
                let x1 = size.width * CGFloat(min(span, item.end.timeIntervalSince(start)) / span)
                let rect = CGRect(x: x0, y: 0, width: max(4, x1 - x0), height: size.height)
                context.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(VelaColor.stateHighTint))
            }
            guard visible.count > 1 else { return }
            let low = Double((visible.map(\.bpm).min() ?? 60) - 6)
            let high = Double((visible.map(\.bpm).max() ?? 160) + 6)
            var path = Path()
            var previous: HRPoint?
            for point in visible {
                let x = size.width * CGFloat(point.t.timeIntervalSince(start) / span)
                let y = size.height * (1 - CGFloat((Double(point.bpm) - low) / max(high - low, 1)))
                if let previous, point.t.timeIntervalSince(previous.t) <= gapLimit {
                    path.addLine(to: CGPoint(x: x, y: y))
                } else {
                    path.move(to: CGPoint(x: x, y: y))
                }
                previous = point
            }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Route

/// Route nach Pulszonen gefärbt, auf einem dunklen Raster (wie in der Vorlage). `progress` < 1 zeichnet
/// nur den Anfang (Abschluss: Segment für Segment); `showPosition` setzt einen pulsierenden Punkt ans Ende.
struct RouteCanvas: View {
    let route: [RoutePoint]
    let maxHeartRate: Double
    var progress: Double = 1
    var showPosition = false
    var lineWidth: CGFloat = 4

    var body: some View {
        ZStack {
            Canvas { context, size in
                drawGrid(context, size)
                let points = projected(size)
                guard points.count > 1 else { return }
                let count = max(2, Int((Double(points.count - 1) * min(max(progress, 0), 1)).rounded()) + 1)
                for index in 1..<min(count, points.count) {
                    var segment = Path()
                    segment.move(to: points[index - 1])
                    segment.addLine(to: points[index])
                    let zone = route[index].bpm.flatMap { TrainingMath.zoneIndex(bpm: Double($0), maxHeartRate: maxHeartRate) }
                    let color = zone.map { TrainingStyle.zoneColors[$0] } ?? VelaColor.textSecondary
                    context.stroke(segment, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                }
                if let first = points.first {
                    let rect = CGRect(x: first.x - 6, y: first.y - 6, width: 12, height: 12)
                    context.fill(Path(ellipseIn: rect), with: .color(VelaColor.textPrimary))
                }
            }
            if showPosition {
                GeometryReader { proxy in
                    if let last = projected(proxy.size).last {
                        LocationDot()
                            .position(last)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func drawGrid(_ context: GraphicsContext, _ size: CGSize) {
        var grid = Path()
        stride(from: CGFloat(0), through: size.width, by: 36).forEach { x in
            grid.move(to: CGPoint(x: x, y: 0))
            grid.addLine(to: CGPoint(x: x, y: size.height))
        }
        stride(from: CGFloat(0), through: size.height, by: 36).forEach { y in
            grid.move(to: CGPoint(x: 0, y: y))
            grid.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.stroke(grid, with: .color(VelaColor.dataGrid), lineWidth: 1)
    }

    /// Einfache Projektion (Längengrad mit cos(Breite) gestaucht), eingepasst mit Rand.
    private func projected(_ size: CGSize) -> [CGPoint] {
        guard let first = route.first else { return [] }
        let latScale = cos(first.lat * .pi / 180)
        let xs = route.map { $0.lon * latScale }
        let ys = route.map { $0.lat }
        guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else { return [] }
        let inset: CGFloat = 22
        let width = max(size.width - inset * 2, 1), height = max(size.height - inset * 2, 1)
        let spanX = max(maxX - minX, 1e-6), spanY = max(maxY - minY, 1e-6)
        let scale = min(width / CGFloat(spanX), height / CGFloat(spanY))
        let offsetX = inset + (width - CGFloat(spanX) * scale) / 2
        let offsetY = inset + (height - CGFloat(spanY) * scale) / 2
        return zip(xs, ys).map { x, y in
            CGPoint(x: offsetX + CGFloat(x - minX) * scale, y: offsetY + CGFloat(maxY - y) * scale)
        }
    }
}

/// Eigene Position: blauer Punkt mit atmendem Hof.
struct LocationDot: View {
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .fill(VelaColor.stateHighTint)
                .frame(width: 44, height: 44)
                .scaleEffect(breathe ? 1.15 : 0.85)
            Circle()
                .fill(VelaColor.textPrimary)
                .frame(width: 20, height: 20)
            Circle()
                .fill(VelaColor.accentRecovery)
                .frame(width: 14, height: 14)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { breathe = true }
        }
    }
}

// MARK: - Kacheln & Pillen

/// Wert "Gesamtzeit 23:41" (Label klein, Wert groß, Einheit grau) – ohne Fläche, für die OLED-Live-Ansicht.
struct TrainingStatTile: View {
    let label: String
    let value: String
    var unit: String? = nil
    var color: Color = VelaColor.textPrimary
    var valueSize: CGFloat = 36

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s1) {
            Text(label)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .lineLimit(1)
            HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s1) {
                Text(value)
                    .font(.custom(VelaFontName.light, size: valueSize, relativeTo: .title))
                    .monospacedDigit()
                    .foregroundStyle(color)
                    .rollingNumber(value)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unit {
                    Text(unit)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, VelaSpace.s1)
        .accessibilityElement(children: .combine)
    }
}

/// Status-Pille mit (pulsierendem) Punkt: "Puls verbunden · 74", "GPS bereit".
struct TrainingStatusPill: View {
    let text: String
    var icon: String? = nil
    var color: Color = VelaColor.textPrimary
    var dot: Color? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        let label = HStack(spacing: VelaSpace.s2) {
            if let dot { Circle().fill(dot).frame(width: 7, height: 7) }
            if let icon {
                Image(systemName: icon).font(.footnote).foregroundStyle(color)
            }
            Text(text)
                .font(VelaFont.label)
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .padding(.horizontal, VelaSpace.s3)
        .frame(minHeight: 36)
        .background(VelaColor.bgRaised, in: Capsule())
        .overlay(Capsule().strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        if let action {
            Button(action: action) { label.frame(minHeight: VelaLayout.hitTarget) }.buttonStyle(VelaPlainPressStyle())
        } else {
            label
        }
    }
}

/// Puls-Pille für Auswahl/Setup/Live: verbunden (Wert), getrennt (bernstein) oder nicht verbunden.
struct HeartRatePill: View {
    @ObservedObject var monitor: HeartRateMonitor
    var lost = false
    var onTap: (() -> Void)? = nil

    var body: some View {
        TimelineView(.periodic(from: .now, by: 2)) { context in
            if let bpm = monitor.currentBPM(now: context.date) {
                TrainingStatusPill(text: "Puls verbunden · \(bpm)", dot: VelaColor.accentStrain, action: onTap)
            } else if lost {
                TrainingStatusPill(text: "Puls getrennt – verbinde neu …", color: VelaColor.stateLowText, dot: VelaColor.stateLowText, action: onTap)
            } else if monitor.state == .connecting || monitor.state == .searching || monitor.state == .connected {
                TrainingStatusPill(text: "Puls verbindet …", color: VelaColor.textSecondary, dot: VelaColor.textTertiary, action: onTap)
            } else {
                TrainingStatusPill(text: "Puls nicht verbunden", icon: "heart.slash", color: VelaColor.stateLowText, action: onTap)
            }
        }
    }
}

// MARK: - Beenden per Halten

/// "Halten" (0,8 s): Ein Ring füllt sich auf dem Knopf (Stopp-Symbol), dann Haptik und `onComplete`. Die Beschriftung
/// setzt der Aufrufer darunter.
struct HoldToEndButton: View {
    var size: CGFloat = 64
    let onComplete: () -> Void

    @State private var progress: CGFloat = 0
    @State private var holding = false
    @State private var completeTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Circle()
                .fill(VelaColor.bgSurface)
            Circle()
                .strokeBorder(VelaColor.borderDefault, lineWidth: 1)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(VelaColor.statusCritical, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(2)
            VelaIcon(name: .stop, size: size * 0.3)
                .foregroundStyle(VelaColor.textPrimary)
        }
        .frame(width: size, height: size)
        .scaleEffect(holding ? 0.94 : 1)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    guard !holding else { return }
                    holding = true
                    withAnimation(.linear(duration: 0.8)) { progress = 1 }
                    completeTask = Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(800))
                        guard !Task.isCancelled, holding else { return }
                        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                        holding = false
                        progress = 0
                        onComplete()
                    }
                }
                .onEnded { _ in
                    completeTask?.cancel()
                    holding = false
                    withAnimation(.easeOut(duration: 0.2)) { progress = 0 }
                }
        )
        .accessibilityLabel("Beenden – gedrückt halten")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onComplete() }
    }
}

// MARK: - Puls verbinden

/// Bestehende Verbindung zum Pulsmesser (Status, Verbinden/Trennen, Hinweis zur Fitbit Air).
struct HeartRateConnectSheet: View {
    @ObservedObject var monitor: HeartRateMonitor
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Puls verbinden")
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer()
                IconCircleButton(systemImage: "xmark", accessibilityLabel: "Schließen") { dismiss() }
            }
            TimelineView(.periodic(from: .now, by: 1)) { context in
                HStack(spacing: 14) {
                    HeartBeatIcon(bpm: monitor.currentBPM(now: context.date), size: 30)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(monitor.currentBPM(now: context.date).map { "\($0) bpm" } ?? "– –")
                            .font(VelaFont.displayS)
                            .monospacedDigit()
                            .foregroundStyle(VelaColor.textPrimary)
                        Text(statusText)
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                    }
                    Spacer()
                }
            }
            HStack(spacing: 10) {
                switch monitor.state {
                case .connected:
                    action("Trennen") { monitor.disconnect() }
                    action("Anderes Gerät") { monitor.forgetDevice() }
                case .searching, .connecting:
                    VelaSpinner(size: 20, color: VelaColor.textSecondary)
                    if monitor.hasSavedDevice { action("Anderes Gerät") { monitor.forgetDevice() } }
                case .unauthorized, .unsupported:
                    EmptyView()
                default:
                    action(monitor.state == .notFound ? "Erneut suchen" : "Verbinden") { monitor.connect() }
                }
            }
            Text("Fitbit Air: In der Google-Health-App unter Verbindungen › Fitbit Air › „Herzfrequenz teilen“ einschalten. Pulsgurte senden automatisch, sobald du sie trägst.")
                .font(VelaFont.caption)
                .foregroundStyle(VelaColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(VelaSpace.s5)
        .background(VelaColor.bgOverlay.ignoresSafeArea())
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private var statusText: String {
        let name = monitor.deviceName ?? "Pulsmesser"
        switch monitor.state {
        case .connected: return "\(name) verbunden"
        case .searching: return "Suche Pulsmesser …"
        case .connecting: return "Verbinde mit \(name) …"
        case .notFound: return "Kein Pulsmesser gefunden"
        case .poweredOff: return "Bluetooth ist ausgeschaltet"
        case .unauthorized: return "Kein Bluetooth-Zugriff – in den iOS-Einstellungen erlauben"
        case .unsupported: return "Bluetooth ist nicht verfügbar"
        case .idle: return "Nicht verbunden"
        }
    }

    private func action(_ title: String, perform: @escaping () -> Void) -> some View {
        Button(title, action: perform)
            .buttonStyle(VelaButtonStyle(.secondary, size: .medium))
    }
}
