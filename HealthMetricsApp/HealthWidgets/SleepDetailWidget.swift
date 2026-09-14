import WidgetKit
import SwiftUI

struct SleepDetailEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

struct SleepDetailProvider: TimelineProvider {
    func placeholder(in context: Context) -> SleepDetailEntry {
        SleepDetailEntry(date: Date(), snapshot: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (SleepDetailEntry) -> Void) {
        completion(SleepDetailEntry(date: Date(), snapshot: WidgetSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SleepDetailEntry>) -> Void) {
        let entry = SleepDetailEntry(date: Date(), snapshot: WidgetSnapshot.load())
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }
}

struct SleepDetailWidgetView: View {
    let snapshot: WidgetSnapshot?

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Schlaf")
                    .font(AppPalette.body(11))
                    .foregroundStyle(AppPalette.textMuted)
                Spacer()
                Text("🌙").font(AppPalette.body(14))
            }

            if let snapshot {
                Text("\(snapshot.sleepHours):\(String(format: "%02d", snapshot.sleepMinutes))")
                    .font(AppPalette.display(26, weight: .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(timeRangeText(snapshot))
                    .font(AppPalette.body(10.5))
                    .foregroundStyle(AppPalette.textMuted)

                stageBar(snapshot)

                VStack(alignment: .leading, spacing: 4) {
                    statLine(value: snapshot.sleepPerformancePercent, label: "SCHLAFLEISTUNG", color: AppPalette.fillSuccess)
                    statLine(value: snapshot.deepSleepPercent, label: "TIEFSCHLAF", color: AppPalette.textPrimary)
                }
            } else {
                Spacer(minLength: 0)
                Text("Noch keine Schlafdaten")
                    .font(AppPalette.body(12))
                    .foregroundStyle(AppPalette.textMuted)
                Spacer(minLength: 0)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(AppPalette.surface, for: .widget)
    }

    private func timeRangeText(_ snapshot: WidgetSnapshot) -> String {
        guard let bedTime = snapshot.bedTime, let wakeTime = snapshot.wakeTime else { return "–" }
        return "\(Self.timeFormatter.string(from: bedTime)) – \(Self.timeFormatter.string(from: wakeTime))"
    }

    // GeometryReader ist hier unproblematisch (anders als in der scrollbaren Haupt-App-Ansicht, siehe
    // die Kommentare dort): ein Widget hat keine umgebende ScrollView, deren Höhenberechnung dadurch
    // durcheinandergeraten könnte – der Rahmen hier ist ohnehin von WidgetKit fest vorgegeben.
    @ViewBuilder
    private func stageBar(_ snapshot: WidgetSnapshot) -> some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                Rectangle().fill(AppPalette.textMuted).frame(width: proxy.size.width * snapshot.awakePercent)
                Rectangle().fill(AppPalette.blue).frame(width: proxy.size.width * snapshot.lightPercent)
                Rectangle().fill(AppPalette.teal).frame(width: proxy.size.width * snapshot.deepPercent)
                Rectangle().fill(AppPalette.purple).frame(width: proxy.size.width * snapshot.remPercent)
            }
        }
        .frame(height: 7)
        .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
    }

    private func statLine(value: Int, label: String, color: Color) -> some View {
        (
            Text("\(value)% ").font(AppPalette.body(12, weight: .semibold)).foregroundStyle(color)
            + Text(label).font(AppPalette.body(8)).foregroundStyle(AppPalette.textMuted)
        )
    }
}

struct SleepDetailWidget: Widget {
    let kind = "SleepDetailWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SleepDetailProvider()) { entry in
            SleepDetailWidgetView(snapshot: entry.snapshot)
        }
        .configurationDisplayName("Schlaf im Detail")
        .description("Schlafdauer, -zeiten und -phasen der letzten Nacht.")
        .supportedFamilies([.systemSmall])
    }
}

#Preview(as: .systemSmall) {
    SleepDetailWidget()
} timeline: {
    SleepDetailEntry(date: Date(), snapshot: nil)
}
