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
        VStack(alignment: .leading, spacing: 12) {
            Text("Heute")
                .font(AppPalette.body(12.5, weight: .semibold))
                .foregroundStyle(AppPalette.textMuted)

            HStack(spacing: 0) {
                Spacer(minLength: 0)
                ForEach(Array(rings.enumerated()), id: \.offset) { _, ring in
                    VStack(spacing: 4) {
                        ZStack {
                            Circle().stroke(Color.white.opacity(0.08), lineWidth: 5)
                            Circle()
                                .trim(from: 0, to: max(0, min(1, ring.progress)))
                                .stroke(ring.color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Text(ring.value)
                                .font(AppPalette.body(14, weight: .semibold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(width: 56, height: 56)
                        Text(ring.label)
                            .font(AppPalette.body(8.5))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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
