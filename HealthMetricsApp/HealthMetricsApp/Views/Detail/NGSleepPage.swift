import SwiftUI

// Nachtgold · Seite „Schlaf“ (design/nachtgold/components/Schlaf): wächst aus der Schlaf-Karte auf Heute.
// 1. Erster Bildschirm: „Nacht auf …“, Titel, Schlafdauer groß, ein Satz, Kapsel „Score 86 · gut“, unten die Nacht als
//    Linie, die Phasenleiste und die vier Phasen mit Dauer.
// 2. Was den Wert ausmacht: die vier Bausteine der App-Rechnung (Dauer 45 %, Regelmäßigkeit 20 %, Effizienz 15 %,
//    Qualität 20 %) mit Urteil in Worten; Tief- und REM-Schlaf stehen im Aufklapper von „Qualität“.
// 3. Schlafenszeit der letzten 14 Nächte. 4. Letzte 30 Nächte. 5. Rechnung zugeklappt. 6. Fußzeile.

extension NGScoreZone {
    /// Schlaf: unter 60 Schwach, 60–79 Okay, ab 80 Gut.
    static let sleep: [NGScoreZone] = [
        NGScoreZone(from: 0, to: 60, label: "Schwach", range: "unter 60", color: NGColor.zoneLow),
        NGScoreZone(from: 60, to: 80, label: "Okay", range: "60–79", color: NGColor.zoneMid),
        NGScoreZone(from: 80, to: 100, label: "Gut", range: "ab 80", color: NGColor.zoneHigh)
    ]
}

struct NGSleepPage: View {
    @ObservedObject var dataStore: HealthKitDataStore
    var googleConnected = false
    let onClose: () -> Void

    private var nights: [SleepMetrics] { dataStore.sleepHistory }
    private var night: SleepMetrics? { nights.last }
    private var previous: [SleepMetrics] { Array(nights.dropLast().suffix(30)) }

    var body: some View {
        NGAreaPage(kicker: kicker, title: "Schlaf", foot: foot, onClose: onClose, zoomKey: "sleep") { available in
            firstScreen(available)
                .frame(height: available)
        } rest: {
            if let night {
                breakdown(night)
                if windows.count > 1 {
                    NGSleepWindows(nights: windows, delay: 0.9)
                }
                if nights.count > 1 {
                    NGScoreHistory(title: "Letzte 30 Nächte", values: historyValues, labels: historyLabels,
                                   zones: NGScoreZone.sleep, normal: averageScore.rounded(), normalLabel: "Ø",
                                   unitLabel: "Nächten", averageLabel: "Ø 30 Nächte", delay: 1.0)
                }
            }
            NGDisclosure("So wird der Schlafscore berechnet") {
                Text("Der Schlafscore beschreibt, wie gut und wie ausreichend du geschlafen hast. Er setzt sich aus vier Bausteinen zusammen und geht mit 30 % in deine Erholung ein.")
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkBody)
                    .fixedSize(horizontal: false, vertical: true)
                NGExplainRules(rules: Self.rules, bullet: NGColor.moon)
            }
        }
    }

    // MARK: - Erster Bildschirm

    private var kicker: String? {
        guard let night else { return nil }
        return "Nacht auf " + PremiumFormat.headerDate(night.date)
    }

    private var zone: NGScoreZone {
        NGScoreZone.zone(for: night?.sleepPerformanceScore ?? 0, in: NGScoreZone.sleep)
    }

    private func firstScreen(_ available: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: NGSpace.m) {
            if let night {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(PremiumFormat.duration(night.timeAsleep))
                            .ngFont(.numeralXL)
                            .foregroundStyle(NGColor.moonLight)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                            .ngZoomTarget("sleep.value")
                        Text("h")
                            .font(NGFont.fixed(34, weight: 300, tabular: false))
                            .foregroundStyle(NGColor.inkSoft)
                            .ngZoomTarget("sleep.unit")
                    }
                    Text(lead(night))
                        .font(Font(NGFont.uiFont(size: NGFont.size(.headline), weight: 400, tabular: false)))
                        .lineSpacing(4)
                        .foregroundStyle(NGColor.inkBody)
                        .fixedSize(horizontal: false, vertical: true)
                        .ngZoomRest(2)
                    HStack(spacing: 6) {
                        NGDot(color: zone.color)
                        Text("Score \(Int(night.sleepPerformanceScore.rounded()))")
                            .ngFont(.callout)
                            .foregroundStyle(NGColor.ink)
                        Text("· " + zone.label.lowercased())
                            .ngFont(.callout)
                            .foregroundStyle(NGColor.inkMuted)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(Capsule().fill(NGColor.scrimPill))
                    .accessibilityElement(children: .combine)
                    .ngZoomTarget("sleep.caption")
                }
                .padding(.horizontal, 4)
                Spacer(minLength: NGSpace.l)
                nightBlock(night, curveHeight: min(300, max(140, available - 330)))
                    .ngZoomRest(3)
            } else {
                Spacer(minLength: 0)
                NGPageLead(text: "Für die letzte Nacht liegen keine Schlafdaten vor. Trag die Uhr beim Schlafen.")
                    .frame(maxWidth: .infinity)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func nightBlock(_ night: SleepMetrics, curveHeight: CGFloat) -> some View {
        let parts = NGNight.segments(night.stageSamples)
        VStack(alignment: .leading, spacing: 14) {
            if let start = parts.start, parts.segments.count > 1 {
                NGNightCurve(start: start, segments: parts.segments, height: curveHeight, delay: 0.7)
            }
            NGStageBar(stages: DashboardView.sleepStages(night), height: 8, delay: 0.9)
            HStack(alignment: .top, spacing: 0) {
                phase("Tief", NGColor.stageDeep, night.deepDuration)
                phase("Kern", NGColor.stageCore, night.coreDuration)
                phase("REM", NGColor.stageRem, night.remDuration)
                phase("Wach", NGColor.stageAwake, night.awakeDuration)
            }
        }
    }

    private func phase(_ label: String, _ color: Color, _ duration: TimeInterval) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                NGDot(color: color, size: 8)
                Text(label)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkBody)
            }
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(PremiumFormat.duration(duration))
                    .ngFont(.headline)
                    .monospacedDigit()
                    .foregroundStyle(NGColor.ink)
                Text("h")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// Bettzeit heute gegen den Schnitt der Nächte davor (Minuten, positiv = später).
    private func bedtimeShift(_ night: SleepMetrics) -> Int? {
        guard let bed = night.bedTime else { return nil }
        let earlier = previous.suffix(14).compactMap(\.bedTime).map { DateHelpers.minutesFromNoonReference($0) }
        guard earlier.count >= 3 else { return nil }
        return Int((DateHelpers.minutesFromNoonReference(bed) - Statistics.mean(earlier)).rounded())
    }

    private func lead(_ night: SleepMetrics) -> String {
        let deep = night.deepPercentage >= 0.15
        let calm = night.sleepEfficiency >= 90
        var first: String
        if night.sleepSufficiencyScore < 80 {
            first = "Kürzer geschlafen als du brauchst"
        } else if deep && calm {
            first = "Tief und ruhig geschlafen"
        } else if calm {
            first = "Ruhig geschlafen"
        } else if deep {
            first = "Genug Tiefschlaf, aber unruhig"
        } else {
            first = "Ausreichend geschlafen"
        }
        if let shift = bedtimeShift(night) {
            if shift >= 20 { return first + ", nur später ins Bett als sonst." }
            if shift <= -20 { return first + ", früher ins Bett als sonst." }
        }
        first += "."
        return first
    }

    // MARK: - Bausteine

    private static func band(_ values: [Double]) -> ClosedRange<Double>? {
        guard values.count >= 5 else { return nil }
        let mean = Statistics.mean(values)
        let sd = Statistics.standardDeviation(values)
        return max(0, mean - sd)...min(100, mean + sd)
    }

    private func labels(_ items: [SleepMetrics]) -> [String] {
        let calendar = Calendar.current
        return items.map { calendar.isDateInToday($0.date) ? "Heute" : PremiumFormat.dayMonth($0.date) }
    }

    private func breakdown(_ night: SleepMetrics) -> some View {
        let weights = SleepScoreWeights.default
        let last30 = Array(nights.suffix(30))
        let dayLabels = labels(last30)

        let sufficiency = last30.map(\.sleepSufficiencyScore)
        let need = PremiumFormat.duration(night.sleepNeed)
        let durationVerdict: (text: String, color: Color?)
        if night.sleepSufficiencyScore >= 97 { durationVerdict = (text: "Bedarf erreicht", color: nil) }
        else if night.sleepSufficiencyScore >= 85 { durationVerdict = (text: "knapp unter Bedarf", color: nil) }
        else { durationVerdict = (text: "deutlich unter Bedarf", color: NGColor.copperLight) }

        let consistency = last30.map(\.sleepConsistencyScore)
        let shift = bedtimeShift(night)
        let rhythmVerdict: (text: String, color: Color?)
        if let shift, shift >= 20 { rhythmVerdict = (text: "später als sonst", color: NGColor.copperLight) }
        else if let shift, shift <= -20 { rhythmVerdict = (text: "früher als sonst", color: nil) }
        else if night.sleepConsistencyScore >= 70 { rhythmVerdict = (text: "wie sonst", color: nil) }
        else { rhythmVerdict = (text: "unregelmäßig", color: NGColor.copperLight) }

        let efficiency = last30.map(\.sleepEfficiency)
        let awakeMinutes = Int((night.awakeDuration / 60).rounded())
        let efficiencyVerdict: (text: String, color: Color?)
        if night.sleepEfficiency >= 92 { efficiencyVerdict = (text: "kaum wach", color: nil) }
        else if night.sleepEfficiency >= 85 { efficiencyVerdict = (text: "etwas unruhig", color: nil) }
        else { efficiencyVerdict = (text: "oft wach", color: NGColor.copperLight) }

        let quality = last30.map(\.sleepQualityScore)
        let qualityVerdict: (text: String, color: Color?)
        if night.sleepQualityScore >= 75 { qualityVerdict = (text: "viel Tief- und REM-Schlaf", color: nil) }
        else if night.sleepQualityScore >= 55 { qualityVerdict = (text: "normale Phasen", color: nil) }
        else { qualityVerdict = (text: "wenig Tiefschlaf", color: NGColor.copperLight) }
        let deepPercent = Int((night.deepPercentage * 100).rounded())
        let remPercent = Int((night.remPercentage * 100).rounded())

        let parts = [
            NGBreakdownPart(
                id: "duration", label: "Dauer", color: NGColor.stageCore, weight: weights.sufficiency,
                score: night.sleepSufficiencyScore, verdict: durationVerdict.text, verdictColor: durationVerdict.color,
                gauge: .score(night.sleepSufficiencyScore, normal: Self.average(sufficiency)),
                detail: "Du hast \(PremiumFormat.duration(night.timeAsleep)) h geschlafen, dein Bedarf lag bei \(need) h. Der Bedarf wächst nach harten Tagen und mit einem Schlafdefizit.",
                series: sufficiency, labels: dayLabels, band: Self.band(sufficiency), average: Self.average(sufficiency), tone: .moon
            ),
            NGBreakdownPart(
                id: "rhythm", label: "Regelmäßigkeit", color: NGColor.stageDeep, weight: weights.consistency,
                score: night.sleepConsistencyScore, verdict: rhythmVerdict.text, verdictColor: rhythmVerdict.color,
                gauge: .score(night.sleepConsistencyScore, normal: Self.average(consistency)),
                detail: "Wie ähnlich deine Zeiten fürs Einschlafen und Aufstehen in den letzten vier Nächten waren. Ein fester Rhythmus macht den Schlaf erholsamer.",
                series: consistency, labels: dayLabels, band: Self.band(consistency), average: Self.average(consistency), tone: .moon
            ),
            NGBreakdownPart(
                id: "efficiency", label: "Effizienz", color: NGColor.stageRem, weight: weights.efficiency,
                score: night.sleepEfficiency, verdict: efficiencyVerdict.text, verdictColor: efficiencyVerdict.color,
                gauge: .score(night.sleepEfficiency, normal: Self.average(efficiency)),
                detail: "Von deiner Zeit im Bett hast du \(Int(night.sleepEfficiency.rounded())) % geschlafen, wach warst du \(awakeMinutes) Minuten.",
                series: efficiency, labels: dayLabels, band: Self.band(efficiency), average: Self.average(efficiency), tone: .moon
            ),
            NGBreakdownPart(
                id: "quality", label: "Qualität", color: NGColor.moonLight, weight: weights.quality,
                score: night.sleepQualityScore, verdict: qualityVerdict.text, verdictColor: qualityVerdict.color,
                gauge: .score(night.sleepQualityScore, normal: Self.average(quality)),
                detail: "Tiefschlaf \(deepPercent) % (gut sind etwa 17 %), REM-Schlaf \(remPercent) % (gut sind etwa 22 %), dazu wie oft du wach wurdest.",
                series: quality, labels: dayLabels, band: Self.band(quality), average: Self.average(quality), tone: .moon
            )
        ]
        return NGScoreBreakdown(
            summary: summary(parts),
            parts: parts,
            total: night.sleepPerformanceScore,
            normal: averageScore.rounded(),
            normalLabel: "Ø",
            delay: 0.6
        )
    }

    private static func average(_ values: [Double]) -> Double {
        values.isEmpty ? 70 : Statistics.mean(values)
    }

    private func summary(_ parts: [NGBreakdownPart]) -> String {
        let weakest = parts.min { $0.score < $1.score }
        guard let weakest else { return "" }
        let strongest = parts.max { $0.score * $0.weight < $1.score * $1.weight }
        var text = "Am meisten zählt die Dauer"
        if let strongest, strongest.id != "duration" {
            text += ", heute trägt vor allem die " + strongest.label
        }
        text += "."
        if weakest.score < 70 {
            text += " Punkte kostet vor allem " + (weakest.id == "rhythm" ? "die Regelmäßigkeit" : (weakest.id == "efficiency" ? "die Effizienz" : (weakest.id == "quality" ? "die Qualität" : "die Dauer"))) + "."
        }
        return text
    }

    // MARK: - Schlafenszeit und Verlauf

    private var windows: [NGSleepWindow] {
        let calendar = Calendar.current
        let recent = nights.suffix(14).filter { $0.bedTime != nil && $0.wakeTime != nil }
        return recent.enumerated().compactMap { index, item in
            guard let bed = item.bedTime, let wake = item.wakeTime else { return nil }
            let label = calendar.isDateInToday(item.date) ? "Heute" : PremiumFormat.weekdayShort(item.date)
            return NGSleepWindow(id: index, label: label, bed: bed, wake: wake)
        }
    }

    private var historyValues: [Double] { nights.suffix(30).map(\.sleepPerformanceScore) }

    private var historyLabels: [String] { labels(Array(nights.suffix(30))) }

    private var averageScore: Double {
        let values = previous.map(\.sleepPerformanceScore)
        return values.isEmpty ? 80 : Statistics.mean(values)
    }

    static let rules = [
        "Dauer zählt 45 %: wie viel du gegen deinen Bedarf geschlafen hast. Der Bedarf wächst mit einem Schlafdefizit und nach harten Tagen.",
        "Regelmäßigkeit zählt 20 %: wie stark deine Zeiten für Einschlafen und Aufstehen in den letzten vier Nächten schwanken.",
        "Effizienz zählt 15 %: wie viel deiner Zeit im Bett du wirklich geschlafen hast.",
        "Qualität zählt 20 %: Anteil von Tief- und REM-Schlaf und wie oft du wach wurdest.",
        "Ab 80 ist eine Nacht gut, unter 60 schwach.",
        "Der Schlafscore geht mit 30 % in deine Erholung ein."
    ]

    private var foot: String? {
        guard night != nil else { return nil }
        return (googleConnected ? "Google Health" : "Apple Health") + " · Bedarf aus deinem Grundbedarf, Defizit und gestriger Belastung"
    }
}
