import WidgetKit
import SwiftUI

struct DailyRingsEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct DailyRingsProvider: TimelineProvider {
    func placeholder(in context: Context) -> DailyRingsEntry {
        DailyRingsEntry(date: Date(), snapshot: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyRingsEntry) -> Void) {
        completion(DailyRingsEntry(date: Date(), snapshot: WidgetSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyRingsEntry>) -> Void) {
        let entry = DailyRingsEntry(date: Date(), snapshot: WidgetSnapshot.load())
        // Feste Wiederholung als Rückfall – die App stößt bei jedem Datenabgleich ohnehin sofort per
        // WidgetCenter.reloadAllTimelines() einen Neuaufbau an (siehe WidgetSyncService).
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }
}

private struct RingSpec {
    let label: String
    let value: String
    let progress: Double
    let color: Color
}

struct DailyRingsWidgetView: View {
    let snapshot: WidgetSnapshot?

    private var rings: [RingSpec] {
        guard let snapshot else { return [] }
        return [
            RingSpec(label: "SCHLAF", value: "\(snapshot.sleepScore)", progress: Double(snapshot.sleepScore) / 100, color: AppPalette.blue),
            RingSpec(label: "ERHOLUNG", value: "\(snapshot.recoveryScore)", progress: Double(snapshot.recoveryScore) / 100, color: AppPalette.teal),
            RingSpec(label: "BELASTUNG", value: String(format: "%.0f", snapshot.strainScore), progress: snapshot.strainScore / 21, color: AppPalette.coral),
        ]
    }

    var body: some View {
        HStack(spacing: 18) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Heute")
                    .font(.system(size: 11.5))
                    .foregroundStyle(AppPalette.textMuted)
                Text(snapshot?.statusText ?? "Noch keine Daten")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if let snapshot {
                    Text("Erholung \(snapshot.recoveryScore) % · \(snapshot.recoveryZoneLabel)")
                        .font(.system(size: 10.5))
                        .foregroundStyle(AppPalette.fillSuccess)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            HStack(spacing: 8) {
                ForEach(Array(rings.enumerated()), id: \.offset) { _, ring in
                    VStack(spacing: 3) {
                        ZStack {
                            Circle().stroke(Color.white.opacity(0.08), lineWidth: 4.5)
                            Circle()
                                .trim(from: 0, to: max(0, min(1, ring.progress)))
                                .stroke(ring.color, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Text(ring.value)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(width: 44, height: 44)
                        Text(ring.label)
                            .font(.system(size: 7.5))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .containerBackground(AppPalette.surface, for: .widget)
    }
}

struct DailyRingsWidget: Widget {
    let kind = "DailyRingsWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DailyRingsProvider()) { entry in
            DailyRingsWidgetView(snapshot: entry.snapshot)
        }
        .configurationDisplayName("Tagesringe")
        .description("Schlaf, Erholung und Belastung von heute auf einen Blick.")
        .supportedFamilies([.systemMedium])
    }
}

#Preview(as: .systemMedium) {
    DailyRingsWidget()
} timeline: {
    DailyRingsEntry(date: Date(), snapshot: nil)
}
