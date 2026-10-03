import SwiftUI
import UIKit

/// Gemeinsame Bausteine der Trainingsansichten (Teil 14).
enum TrainingStyle {
    /// Zonenfarben und -namen wie in der Workout-Detailansicht (50/60/70/80/90 % der Max-HF).
    static let zoneColors: [Color] = ["#8FA6F0", "#8FD4FF", "#5CF0C0", "#FDB27E", "#F59A8F"].map { Color(hex: $0) }
    static let zoneNames = ["Regeneration", "Grundlage", "Aerob", "Schwelle", "Maximal"]

    static func zoneColor(_ index: Int?) -> Color {
        guard let index, zoneColors.indices.contains(index) else { return AppPalette.textMuted }
        return zoneColors[index]
    }
}

// MARK: - Herz im echten Takt

/// Herz, das im gemessenen Takt schlägt (Dauer 60/bpm s, `.beat` der Vorlage). Ohne Puls oder bei
/// reduzierter Bewegung ruhig.
struct HeartBeatIcon: View {
    let bpm: Int?
    var size: CGFloat = 26
    var color: Color = AppPalette.accentRed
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
        Image(systemName: "heart.fill")
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(color)
            .shadow(color: color.opacity(0.45), radius: 8)
    }

    /// `beat`: 0 % → 1, 18 % → 1,22, 40 % → 1, danach Ruhe.
    private static func scale(_ phase: Double) -> CGFloat {
        if phase < 0.18 { return 1 + 0.22 * CGFloat(phase / 0.18) }
        if phase < 0.40 { return 1.22 - 0.22 * CGFloat((phase - 0.18) / 0.22) }
        return 1
    }
}

// MARK: - Zonenleiste

/// 5-Segment-Zonenleiste mit gleitendem Marker (`.zseg`/`.drift`).
struct ZoneBar: View {
    let bpm: Int?
    let maxHeartRate: Double
    var height: CGFloat = 12

    var body: some View {
        let zone = bpm.flatMap { TrainingMath.zoneIndex(bpm: Double($0), maxHeartRate: maxHeartRate) }
        GeometryReader { proxy in
            let spacing: CGFloat = 6
            let width = (proxy.size.width - spacing * 4) / 5
            ZStack(alignment: .leading) {
                HStack(spacing: spacing) {
                    ForEach(0..<5, id: \.self) { index in
                        Capsule()
                            .fill(TrainingStyle.zoneColors[index].opacity(zone == index ? 1 : 0.28))
                            .frame(width: width, height: height)
                    }
                }
                if let bpm {
                    let position = TrainingMath.zoneBarPosition(bpm: Double(bpm), maxHeartRate: maxHeartRate)
                    Capsule()
                        .fill(Color.white)
                        .frame(width: 5, height: height + 12)
                        .shadow(color: .white.opacity(0.6), radius: 6)
                        .offset(x: max(0, min(proxy.size.width - 5, proxy.size.width * position - 2.5)))
                        .animation(.premium(0.9), value: bpm)
                }
            }
            .frame(height: height + 12)
        }
        .frame(height: height + 12)
        .accessibilityHidden(true)
    }
}

// MARK: - Pulslinie

/// Pulsverlauf als Linie (letzte `window` Sekunden oder die ganze Einheit); Lücken über 10 s bleiben offen.
struct HeartRateLine: View {
    let points: [HRPoint]
    var window: TimeInterval?
    var color: Color = AppPalette.accentRed.opacity(0.85)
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
                context.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(AppPalette.fillSuccess.opacity(0.16)))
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
                    let color = zone.map { TrainingStyle.zoneColors[$0] } ?? AppPalette.textSecondary
                    context.stroke(segment, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                }
                if let first = points.first {
                    let rect = CGRect(x: first.x - 6, y: first.y - 6, width: 12, height: 12)
                    context.fill(Path(ellipseIn: rect), with: .color(.white))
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
        context.stroke(grid, with: .color(Color.white.opacity(0.04)), lineWidth: 1)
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
                .fill(AppPalette.accentBlue.opacity(0.22))
                .frame(width: 44, height: 44)
                .scaleEffect(breathe ? 1.15 : 0.85)
            Circle()
                .fill(Color.white)
                .frame(width: 20, height: 20)
            Circle()
                .fill(AppPalette.accentBlue)
                .frame(width: 14, height: 14)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { breathe = true }
        }
    }
}

// MARK: - Kacheln & Pillen

/// Kachel "ZEIT 23:41" (Label klein, Wert groß, Einheit grau).
struct TrainingStatTile: View {
    let label: String
    let value: String
    var unit: String? = nil
    var color: Color = AppPalette.textPrimary
    var valueSize: CGFloat = 30

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PremiumLabel(text: label, color: AppPalette.textMuted, size: 10.5)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(AppPalette.font(valueSize, .medium))
                    .monospacedDigit()
                    .foregroundStyle(color)
                    .rollingNumber(value)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if let unit {
                    Text(unit)
                        .font(AppPalette.font(valueSize * 0.5, .bold))
                        .foregroundStyle(AppPalette.textMuted)
                        .lineLimit(1)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
    }
}

/// Status-Pille mit (pulsierendem) Punkt: "Puls verbunden · 74", "GPS bereit".
struct TrainingStatusPill: View {
    let text: String
    var icon: String? = nil
    var color: Color = AppPalette.textPrimary
    var dot: Color? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        let label = HStack(spacing: 8) {
            if let dot { PulsingDot(color: dot, size: 7) }
            if let icon {
                Image(systemName: icon).font(.system(size: 13, weight: .semibold)).foregroundStyle(color)
            }
            Text(text)
                .font(AppPalette.font(14, .bold))
                .foregroundStyle(color)
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .frame(height: 38)
        .background(color.opacity(0.08), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.18), lineWidth: 1))
        if let action {
            Button(action: action) { label }.buttonStyle(PlayfulPressStyle())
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
                TrainingStatusPill(text: "Puls verbunden · \(bpm)", dot: AppPalette.accentRed, action: onTap)
            } else if lost {
                TrainingStatusPill(text: "Puls getrennt – verbinde neu …", color: AppPalette.gold, dot: AppPalette.gold, action: onTap)
            } else if monitor.state == .connecting || monitor.state == .searching || monitor.state == .connected {
                TrainingStatusPill(text: "Puls verbindet …", color: AppPalette.textSecondary, dot: AppPalette.textMuted, action: onTap)
            } else {
                TrainingStatusPill(text: "Puls nicht verbunden", icon: "heart.slash", color: AppPalette.gold, action: onTap)
            }
        }
    }
}

// MARK: - Beenden per Halten

/// "Halten" (0,8 s): Ein Ring füllt sich auf dem Knopf, dann Haptik und `onComplete`.
struct HoldToEndButton: View {
    var size: CGFloat = 64
    let onComplete: () -> Void

    @State private var progress: CGFloat = 0
    @State private var holding = false
    @State private var completeTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Circle()
                .fill(AppPalette.accentRed.opacity(0.14))
            Circle()
                .strokeBorder(AppPalette.accentRed.opacity(0.35), lineWidth: 1.5)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(AppPalette.accentRed, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(3)
            VStack(spacing: 3) {
                Image(systemName: "stop")
                    .font(.system(size: 15, weight: .bold))
                Text("Halten")
                    .font(AppPalette.font(12, .bold))
            }
            .foregroundStyle(AppPalette.accentRed)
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
                    .font(AppPalette.font(20, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                IconCircleButton(systemImage: "xmark", accessibilityLabel: "Schließen") { dismiss() }
            }
            TimelineView(.periodic(from: .now, by: 1)) { context in
                HStack(spacing: 14) {
                    HeartBeatIcon(bpm: monitor.currentBPM(now: context.date), size: 30)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(monitor.currentBPM(now: context.date).map { "\($0) bpm" } ?? "–")
                            .font(AppPalette.font(28, .medium))
                            .monospacedDigit()
                            .foregroundStyle(AppPalette.textPrimary)
                        Text(statusText)
                            .font(AppPalette.font(13.5, .semibold))
                            .foregroundStyle(AppPalette.textSecondary)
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
                    ProgressView().tint(AppPalette.textSecondary)
                    if monitor.hasSavedDevice { action("Anderes Gerät") { monitor.forgetDevice() } }
                case .unauthorized, .unsupported:
                    EmptyView()
                default:
                    action(monitor.state == .notFound ? "Erneut suchen" : "Verbinden") { monitor.connect() }
                }
            }
            Text("Fitbit Air: In der Google-Health-App unter Verbindungen › Fitbit Air › „Herzfrequenz teilen“ einschalten. Pulsgurte senden automatisch, sobald du sie trägst.")
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(22)
        .background(AppPalette.bgApp.ignoresSafeArea())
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
            .font(AppPalette.font(14.5, .bold))
            .foregroundStyle(AppPalette.accentCoral)
            .padding(.horizontal, 16)
            .frame(height: 42)
            .background(AppPalette.accentCoral.opacity(0.12), in: Capsule())
            .buttonStyle(PlayfulPressStyle())
    }
}
