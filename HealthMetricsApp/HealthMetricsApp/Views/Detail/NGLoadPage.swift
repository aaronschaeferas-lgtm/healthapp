import SwiftUI

// Nachtgold · Seite „Belastung“ (design/nachtgold/components/Belastung): wächst aus der Belastungs-Karte auf Heute.
// 1. Erster Bildschirm: Belastung groß in `copper-light`, ein Satz, Kapsel „Ziel 12–15 · Erholung hoch“, darunter der Tag
//    als Kurve 0–24 Uhr mit Zielband, Trainings hell und benannt, Punkt bei jetzt.
// 2. Anspannung über den Tag (E1: Stress lebt hier): Ø-Stufe und 30-Minuten-Streifen, „Details“ öffnet die Stress-Seite.
// 3. Zeit in den Pulszonen. 4. Training und Alltag. 5. Letzte 30 Tage mit Zielkorridor je Tag.
// 6. Rechnung zugeklappt (Sättigungskurve + Regeln). 7. Fußzeile.

struct NGLoadPage: View {
    @ObservedObject var dataStore: HealthKitDataStore
    var googleConnected = false
    let onClose: () -> Void
    var onOpenStress: (() -> Void)?

    private var day: StrainMetrics? { dataStore.todayStrain }
    private var maxHeartRate: Double { dataStore.userProfile.estimatedMaxHeartRate() }

    /// Erholung des Tages, zu dem die Belastung gehört.
    private func recovery(for date: Date) -> Double? {
        dataStore.recoveryHistory.last(where: { Calendar.current.isDate($0.date, inSameDayAs: date) })?.recoveryScore
    }

    private var target: ClosedRange<Double> {
        PremiumInsights.strainTarget(forRecovery: day.flatMap { recovery(for: $0.date) })
    }

    var body: some View {
        NGAreaPage(kicker: kicker, title: "Belastung", foot: foot, onClose: onClose, zoomKey: "strain") { available in
            firstScreen(available)
                .frame(height: available)
        } rest: {
            if let day {
                stressSection
                NGLoadZones(minutes: zoneMinutes(day.zoneDurations), maxHeartRate: maxHeartRate,
                            estimated: dataStore.userProfile.maxHeartRateOverride == nil)
                if !day.workouts.isEmpty {
                    NGLoadSplit(load: StrainScoreCalculator.load(forZoneDurations: day.zoneDurations), workouts: workouts(day))
                }
                if history.count > 1 {
                    NGLoadHistory(values: history.map(\.strainScore),
                                  targets: history.map { PremiumInsights.strainTarget(forRecovery: recovery(for: $0.date)) },
                                  labels: history.map { Calendar.current.isDateInToday($0.date) ? "Heute" : PremiumFormat.dayMonth($0.date) },
                                  partialToday: Calendar.current.isDateInToday(day.date))
                }
            }
            NGDisclosure("So wird die Belastung berechnet") {
                Text("Jede Minute mit erhöhtem Puls bringt Punkte, je höher die Zone, desto mehr. Die Summe ist deine Tageslast; eine Kurve macht daraus die Belastung von 0 bis 21.")
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkBody)
                    .fixedSize(horizontal: false, vertical: true)
                NGLoadCurve(load: day.map { StrainScoreCalculator.load(forZoneDurations: $0.zoneDurations) } ?? 0,
                            target: target)
                    .padding(.vertical, 12)
                NGExplainRules(rules: Self.rules, bullet: NGColor.copper)
            }
        }
    }

    // MARK: - Erster Bildschirm

    private var kicker: String? {
        guard let day else { return nil }
        return Calendar.current.isDateInToday(day.date) ? "Heute, " + PremiumFormat.headerDate(day.date)
            : PremiumFormat.headerDate(day.date)
    }

    private var points: [(date: Date, strain: Double)] {
        guard let day else { return [] }
        return StrainScoreCalculator.cumulative(samples: day.heartRateSamples, maxHeartRate: maxHeartRate)
    }

    private func firstScreen(_ available: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: NGSpace.m) {
            if let day {
                VStack(alignment: .leading, spacing: 10) {
                    Text(VelaFormat.decimal(day.strainScore, 1))
                        .ngFont(.numeralXL)
                        .foregroundStyle(NGColor.copperLight)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .ngZoomTarget("strain.value")
                    Text(lead(day))
                        .font(Font(NGFont.uiFont(size: NGFont.size(.headline), weight: 400, tabular: false)))
                        .lineSpacing(4)
                        .foregroundStyle(NGColor.inkBody)
                        .fixedSize(horizontal: false, vertical: true)
                        .ngZoomRest(2)
                    targetPill(day)
                        .ngZoomTarget("strain.caption")
                }
                .padding(.horizontal, 4)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                NGLoadDay(points: points, day: day.date, now: Date(), target: target, workouts: workouts(day),
                          height: min(280, max(180, available - 260)))
                    .ngZoomRest(3)
            } else {
                Spacer(minLength: 0)
                Text("Für heute liegen noch keine Pulswerte vor. Sobald deine Uhr Daten liefert, steht hier deine Belastung.")
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkSoft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            }
        }
    }

    private func targetPill(_ day: StrainMetrics) -> some View {
        let recoveryValue = recovery(for: day.date)
        let level: String
        if let recoveryValue {
            level = recoveryValue >= 67 ? "Erholung hoch" : (recoveryValue >= 34 ? "Erholung mittel" : "Erholung niedrig")
        } else {
            level = "ohne Erholungswert"
        }
        return HStack(spacing: 7) {
            NGDot(color: NGColor.copper)
            Text("Ziel \(VelaFormat.range(target)) · \(level)")
                .ngFont(.callout)
                .foregroundStyle(NGColor.ink)
        }
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(Capsule().fill(NGColor.fill))
        .overlay(Capsule().strokeBorder(NGColor.hairlineStrong, lineWidth: 0.5))
    }

    private func lead(_ day: StrainMetrics) -> String {
        let value = day.strainScore
        let today = Calendar.current.isDateInToday(day.date)
        if value > target.upperBound {
            return today ? "Du liegst über deinem Ziel. Für heute reicht es." : "Der Tag lag über deinem Ziel."
        }
        if value >= target.lowerBound {
            return today ? "Du bist im Ziel für heute." : "Der Tag lag im Ziel."
        }
        let gap = target.lowerBound - value
        if today {
            return gap < 2 ? "Fast im Ziel. Ein ruhiger Spaziergang reicht." : "Noch unter deinem Ziel. Heute ist Platz für Training."
        }
        return "Der Tag blieb unter deinem Ziel."
    }

    // MARK: - Daten

    private func zoneMinutes(_ durations: [HeartRateZoneDuration]) -> [Double] {
        HeartRateZone.allCases.map { zone in
            durations.filter { $0.zone == zone }.reduce(0) { $0 + $1.duration } / 60
        }
    }

    private func workouts(_ day: StrainMetrics) -> [NGLoadWorkout] {
        day.workouts.map { workout in
            NGLoadWorkout(id: workout.id, label: workout.activityName, start: workout.startDate, end: workout.endDate,
                          zoneMinutes: zoneMinutes(workout.zoneDurations), strain: workout.strainContribution)
        }
    }

    private var history: [StrainMetrics] { Array(dataStore.strainHistory.suffix(30)) }

    // MARK: - Anspannung

    @ViewBuilder
    private var stressSection: some View {
        if let stress = dataStore.todayStress, let average = stress.average {
            NGStressStrip(day: stress, average: average, now: Date(), onDetails: onOpenStress)
        }
    }

    static let rules = [
        "Gezählt wird jede Minute ab 50 % deines Maximalpulses, im Training wie im Alltag.",
        "Zone 1 zählt 0,5 Punkte je Minute, Zone 2 einen, Zone 3 zwei, Zone 4 3,5 und Zone 5 fünf.",
        "Lücken über 15 Minuten zwischen zwei Pulswerten zählen nicht.",
        "Die Kurve sättigt: Die ersten Punkte heben die Belastung schnell, später braucht es viel mehr für dasselbe Stück.",
        "Die Skala reicht von 0 bis 21; über 18 ist ein Tag sehr hart.",
        "Dein Ziel kommt aus der Erholung: ab 67 % 12–15, ab 34 % 8–12, darunter bis 8.",
        "Die Belastung von gestern fließt in deinen Schlafbedarf für die nächste Nacht ein."
    ]

    private var foot: String? {
        guard day != nil else { return nil }
        let source = googleConnected ? "Google Health" : "Apple Health"
        let base = dataStore.userProfile.maxHeartRateOverride == nil ? "Maximalpuls geschätzt" : "Maximalpuls eingetragen"
        return "\(source) · \(base) (\(VelaFormat.integer(maxHeartRate)) bpm) · Stand \(PremiumFormat.time(Date()))"
    }
}

// MARK: - Anspannung über den Tag

/// Stress des Tages ab 6 Uhr in 30-Minuten-Stücken: Ruhe leise, niedrig/mittel in Zonenfarben, hoch in `copper-light`.
/// Leere Stücke (Bewegung, keine Werte) bleiben Rille.
struct NGStressStrip: View {
    let day: StressDay
    let average: Double
    let now: Date
    var onDetails: (() -> Void)?

    @State private var ready = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var level: StressLevel { StressLevel(value: average) }

    /// 30-Minuten-Stücke von 6 bis 24 Uhr (36), Mittel der beiden Viertelstunden.
    private var segments: [Double?] {
        let buckets = day.buckets(until: Calendar.current.isDate(day.date, inSameDayAs: now) ? now : day.date.addingTimeInterval(86_400))
        var result: [Double?] = []
        var index = 0
        while index < 72 {
            let pair = [index, index + 1].compactMap { buckets.indices.contains($0) ? buckets[$0].value : nil }
            result.append(pair.isEmpty ? nil : pair.reduce(0, +) / Double(pair.count))
            index += 2
        }
        return result
    }

    private func color(_ value: Double) -> Color {
        switch StressLevel(value: value) {
        case .calm: return NGColor.fillStrong
        case .low: return NGColor.pulseZones[1]
        case .medium: return NGColor.pulseZones[2]
        case .high: return NGColor.copperLight
        }
    }

    var body: some View {
        let parts = segments
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Anspannung über den Tag")
                        .ngFont(.sectionTitle)
                        .foregroundStyle(NGColor.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text("Im Schnitt \(level.label.lowercased()) (\(VelaFormat.decimal(average, 1)) von 3).")
                        .ngFont(.body)
                        .foregroundStyle(NGColor.inkBody)
                }
                Spacer()
                if let onDetails {
                    NGTextButton("Details", icon: .chevron, action: onDetails)
                }
            }
            HStack(spacing: 2) {
                ForEach(Array(parts.enumerated()), id: \.offset) { index, value in
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(value.map { color($0) } ?? NGColor.rangeGroove)
                        .frame(height: 22)
                        .opacity(ready ? 1 : 0)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.3).delay(Double(index) * 0.012), value: ready)
                }
            }
            HStack {
                Text("6")
                Spacer()
                Text("12")
                Spacer()
                Text("18")
                Spacer()
                Text("24")
            }
            .font(NGFont.fixed(11, weight: 600))
            .foregroundStyle(NGColor.inkMuted)
            .padding(.top, -6)
            HStack(spacing: 14) {
                legend("Ruhe", NGColor.fillStrong)
                legend("Niedrig", NGColor.pulseZones[1])
                legend("Mittel", NGColor.pulseZones[2])
                legend("Hoch", NGColor.copperLight)
            }
        }
        .padding(18)
        .ngMaterial()
        .ngReady($ready, delay: 0.3)
        .accessibilityElement(children: .combine)
    }

    private func legend(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            NGDot(color: color)
            Text(title)
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkMuted)
        }
    }
}
