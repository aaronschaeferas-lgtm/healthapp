import SwiftUI

/// Live-Puls während einer Live-Cardio-Einheit (`WorkoutEntryView`): großer Wert mit Zone, Ø/Max seit dem
/// Start, Verlauf der letzten 10 Minuten und der Verbindungsstatus des Pulsmessers (`HeartRateMonitor`).
struct LiveHeartRateCard: View {
    @ObservedObject var monitor: HeartRateMonitor
    let startedAt: Date
    let maxHeartRate: Double

    private static let chartWindow: TimeInterval = 10 * 60

    var body: some View {
        TimelineView(.periodic(from: startedAt, by: 1)) { context in
            let now = context.date
            let session = monitor.samples(since: startedAt)
            let current = monitor.currentBPM(now: now)
            let zone = current.flatMap { zoneIndex($0) }
            let color = zone.map { WorkoutDetailView.zoneColors[$0] } ?? AppPalette.accentCoral

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(current == nil ? AppPalette.textMuted : AppPalette.accentRed)
                        .symbolEffect(.bounce, value: session.count)
                    Text(current.map(String.init) ?? "–")
                        .font(AppPalette.font(52, .bold))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.textPrimary)
                        .rollingNumber(current)
                    Text("bpm")
                        .font(AppPalette.font(15, .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                    Spacer(minLength: 0)
                    if let zone {
                        Text("Zone \(zone + 1) · \(WorkoutDetailView.zoneNames[zone])")
                            .font(AppPalette.font(12.5, .bold))
                            .foregroundStyle(color)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(color.opacity(0.14), in: Capsule())
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }

                if !session.isEmpty {
                    let values = session.map(\.bpm)
                    HStack(spacing: 18) {
                        stat("Ø", "\(values.reduce(0, +) / values.count)")
                        stat("Max", "\(values.max() ?? 0)")
                    }
                    sparkline(session, now: now, color: color)
                        .frame(height: 64)
                }

                Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
                statusRow
            }
            .padding(18)
            .background(
                LinearGradient(colors: [color.opacity(0.12), Color.white.opacity(0.03)], startPoint: .topLeading, endPoint: .bottomTrailing),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(color.opacity(0.25), lineWidth: 1))
            .animation(.easeInOut(duration: 0.4), value: zone)
        }
    }

    private func zoneIndex(_ bpm: Int) -> Int? {
        guard maxHeartRate > 0, let zone = HeartRateZoneCalculator.zone(forPercentOfMax: Double(bpm) / maxHeartRate) else { return nil }
        return zone.rawValue - 1
    }

    private func stat(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(label)
                .font(AppPalette.font(12.5, .semibold))
                .foregroundStyle(AppPalette.textMuted)
            Text(value)
                .font(AppPalette.font(17, .bold))
                .monospacedDigit()
                .foregroundStyle(AppPalette.textPrimary)
        }
    }

    /// Verlauf der letzten 10 Minuten (bei kürzeren Einheiten seit dem Start).
    private func sparkline(_ samples: [HeartRatePoint], now: Date, color: Color) -> some View {
        let start = max(startedAt, now.addingTimeInterval(-Self.chartWindow))
        let visible = samples.filter { $0.date >= start }
        let span = max(now.timeIntervalSince(start), 60)
        let low = Double((visible.map(\.bpm).min() ?? 60) - 5)
        let high = Double((visible.map(\.bpm).max() ?? 160) + 5)
        return Canvas { context, size in
            guard visible.count > 1 else { return }
            var path = Path()
            for (index, point) in visible.enumerated() {
                let x = size.width * CGFloat(point.date.timeIntervalSince(start) / span)
                let y = size.height * (1 - CGFloat((Double(point.bpm) - low) / max(high - low, 1)))
                if index == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
            }
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }

    // MARK: Verbindung

    @ViewBuilder
    private var statusRow: some View {
        let name = monitor.deviceName ?? "Pulsmesser"
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                switch monitor.state {
                case .connected:
                    Circle().fill(AppPalette.fillSuccess).frame(width: 8, height: 8)
                    statusText("\(name) verbunden")
                    Spacer(minLength: 0)
                    actionButton("Trennen") { monitor.disconnect() }
                case .searching:
                    ProgressView().controlSize(.small).tint(AppPalette.textSecondary)
                    statusText("Suche Pulsmesser …")
                    Spacer(minLength: 0)
                case .connecting:
                    ProgressView().controlSize(.small).tint(AppPalette.textSecondary)
                    statusText("Verbinde mit \(name) …")
                    Spacer(minLength: 0)
                    if monitor.hasSavedDevice {
                        actionButton("Anderes Gerät") { monitor.forgetDevice() }
                    }
                case .notFound:
                    statusText("Kein Pulsmesser gefunden")
                    Spacer(minLength: 0)
                    actionButton("Erneut suchen") { monitor.connect() }
                case .poweredOff:
                    statusText("Bluetooth ist ausgeschaltet")
                    Spacer(minLength: 0)
                    actionButton("Erneut") { monitor.connect() }
                case .unauthorized:
                    statusText("Kein Bluetooth-Zugriff – in den iOS-Einstellungen unter Vela Health erlauben")
                case .unsupported:
                    statusText("Bluetooth ist auf diesem Gerät nicht verfügbar")
                case .idle:
                    statusText("Pulsmesser nicht verbunden")
                    Spacer(minLength: 0)
                    actionButton("Verbinden") { monitor.connect() }
                }
            }
            if [HeartRateMonitor.State.searching, .connecting, .notFound].contains(monitor.state) {
                Text("Fitbit Air: In der Google-Health-App unter Verbindungen › Fitbit Air › „Herzfrequenz teilen“ einschalten. Pulsgurte senden automatisch, sobald du sie trägst.")
                    .font(AppPalette.font(12))
                    .foregroundStyle(AppPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func statusText(_ text: String) -> some View {
        Text(text)
            .font(AppPalette.font(13.5, .semibold))
            .foregroundStyle(AppPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func actionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(AppPalette.font(13.5, .bold))
            .foregroundStyle(AppPalette.accentCoral)
            .padding(.horizontal, 12)
            .frame(height: 34)
            .background(AppPalette.accentCoral.opacity(0.12), in: Capsule())
            .buttonStyle(PlayfulPressStyle())
    }
}
