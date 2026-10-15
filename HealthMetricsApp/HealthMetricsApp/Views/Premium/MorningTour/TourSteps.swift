import SwiftUI

// Die sieben Schritte der Morgen-Tour (Teil 7, `Tour-1…7.dc.html`). Jeder Schritt bekommt seine Laufzeit
// `t` und berechnet daraus alle Einblendungen – Zeiten und Größen 1:1 aus der Vorlage.

// MARK: - 1 · Begrüßung

struct TourWelcomeStep: View {
    let t: Double
    let data: MorningTourData
    let paused: Bool

    var body: some View {
        VStack(spacing: 34) {
            AuroraOrb(size: 150, paused: paused)
                .tourPop(t, 0.1)
            VStack(spacing: 10) {
                PremiumLabel(text: data.dateText)
                    .tourIn(t, 0.7)
                Text(data.greeting)
                    .font(AppPalette.font(36, .semibold))
                    .tracking(-1.08)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .tourIn(t, 0.9)
                Text("Dein Tag in 30 Sekunden.")
                    .font(AppPalette.font(15))
                    .foregroundStyle(AppPalette.textSecondary)
                    .tourIn(t, 1.3)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - 2 · Schlaf

struct TourSleepStep: View {
    let t: Double
    let sleep: MorningTourData.Sleep?
    /// Teil 17: Platz für die Frage-Karte unten – ohne Kacheln und Hinweis.
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TourLabel(icon: "moon", text: "Letzte Nacht", color: AppPalette.accentBlue)
                .tourIn(t, 0.2)
            if let sleep {
                let e = TourMotion.ease(t, delay: 0.4, duration: 1.4)
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(String(format: "%d:%02d", Int((Double(sleep.hours) * e).rounded()), Int((Double(sleep.minutes) * e).rounded())))
                        .font(AppPalette.font(104, .ultraLight))
                        .tracking(-6.2)
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(compact ? "Std. · \(sleep.performance)" : "Std.")
                        .font(AppPalette.font(18, .semibold))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                        .fixedSize()
                }
                .padding(.top, 16)
                .tourIn(t, 0.35)

                Text(sleep.headline)
                    .font(AppPalette.font(22, .semibold))
                    .tracking(-0.44)
                    .lineSpacing(4)
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .tourIn(t, 0.8)

                if let start = sleep.start, let end = sleep.end, end > start {
                    VStack(spacing: 8) {
                        TourHypnogram(samples: sleep.samples, start: start, end: end, t: t)
                            .frame(height: 92)
                        HStack {
                            Text(PremiumFormat.time(start))
                            Spacer()
                            Text(PremiumFormat.time(start.addingTimeInterval(end.timeIntervalSince(start) / 2)))
                            Spacer()
                            Text(PremiumFormat.time(end))
                        }
                        .font(AppPalette.font(11))
                        .monospacedDigit()
                        .foregroundStyle(AppPalette.textMuted)
                        .tourIn(t, 1.4)
                    }
                    .padding(.top, compact ? 26 : 34)
                }

                if !compact {
                    HStack(spacing: 8) {
                        TourMiniTile(label: "Leistung", value: sleep.performance, color: AppPalette.accentBlue).tourIn(t, 2.0)
                        TourMiniTile(label: "Tiefschlaf", value: sleep.deep, color: AppPalette.fillSuccess).tourIn(t, 2.12)
                        TourMiniTile(label: "Bedarf", value: sleep.need, color: AppPalette.textPrimary).tourIn(t, 2.24)
                    }
                    .padding(.top, 26)

                    HStack(spacing: 10) {
                        Image(systemName: "moon")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(AppPalette.accentBlue)
                        (Text(sleep.hintPrefix) + Text(sleep.bedtime).bold() + Text(" ins Bett."))
                            .font(AppPalette.font(13.5))
                            .foregroundStyle(AppPalette.textPrimary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(14)
                    .background(AppPalette.accentBlue.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(AppPalette.accentBlue.opacity(0.2), lineWidth: 1))
                    .padding(.top, 18)
                    .tourIn(t, 2.5)
                }
            } else {
                TourEmpty(text: "Für die letzte Nacht liegen noch keine Schlafdaten vor.", t: t)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Hypnogramm als Balken auf vier Ebenen (Wach grau oben, REM lila, Leicht blau, Tief grün unten); die
/// Balken wachsen nacheinander von links (70 ms Versatz ab 1,2 s).
struct TourHypnogram: View {
    let samples: [SleepStageSample]
    let start: Date
    let end: Date
    let t: Double

    private struct Block {
        let stage: SleepStage
        var from: Date
        var to: Date
    }

    private var blocks: [Block] {
        var result: [Block] = []
        for sample in samples.sorted(by: { $0.startDate < $1.startDate }) where sample.stage != .inBed {
            let stage: SleepStage = sample.stage == .unspecified ? .core : sample.stage
            if var last = result.last, last.stage == stage, sample.startDate.timeIntervalSince(last.to) < 90 {
                last.to = max(last.to, sample.endDate)
                result[result.count - 1] = last
            } else {
                result.append(Block(stage: stage, from: sample.startDate, to: sample.endDate))
            }
        }
        return result
    }

    var body: some View {
        Canvas { context, size in
            let blocks = self.blocks
            let total = max(end.timeIntervalSince(start), 1)
            let step = blocks.count > 1 ? min(0.07, 1.05 / Double(blocks.count - 1)) : 0
            for (index, block) in blocks.enumerated() {
                let lane: (y: CGFloat, color: Color, opacity: Double)
                switch block.stage {
                case .awake: lane = (2, AppPalette.sleepAwake, 0.55)
                case .rem: lane = (26, AppPalette.sleepREM, 0.95)
                case .deep: lane = (74, AppPalette.sleepDeep, 0.95)
                default: lane = (50, AppPalette.sleepLight, 0.95)
                }
                let x = size.width * CGFloat(block.from.timeIntervalSince(start) / total)
                let width = max(3.8, size.width * CGFloat(block.to.timeIntervalSince(block.from) / total) - 1.5)
                let grow = TourMotion.ease(t, delay: 1.2 + Double(index) * step, duration: 1.0)
                guard grow > 0 else { continue }
                let rect = CGRect(x: x, y: lane.y, width: width * CGFloat(grow), height: 18)
                context.fill(Path(roundedRect: rect, cornerRadius: min(5, rect.width / 2)), with: .color(lane.color.opacity(lane.opacity)))
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - 3 · Erholung

struct TourRecoveryStep: View {
    let t: Double
    let recovery: MorningTourData.Recovery?
    /// Teil 17: Ring links, drei Werte rechts, ohne Balken – Platz für die Frage-Karte.
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TourLabel(icon: "heart", text: "Erholung", color: AppPalette.fillSuccess)
                .tourIn(t, 0.2)
            if let recovery, compact {
                compactBody(recovery)
            } else if let recovery {
                let e = TourMotion.ease(t, delay: 0.5, duration: 1.8)
                ZStack {
                    Circle()
                        .trim(from: 0, to: 0.75)
                        .stroke(Color.white.opacity(0.08), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                        .rotationEffect(.degrees(135))
                    Circle()
                        .trim(from: 0, to: max(0.001, 0.75 * recovery.score / 100 * e))
                        .stroke(AppPalette.fillSuccess, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                        .rotationEffect(.degrees(135))
                        .shadow(color: AppPalette.fillSuccess.opacity(0.6), radius: 12)
                    VStack(spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text("\(Int((recovery.score * e).rounded()))")
                                .font(AppPalette.font(76, .ultraLight))
                                .tracking(-3.8)
                                .monospacedDigit()
                            Text("%")
                                .font(AppPalette.font(28, .ultraLight))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        .foregroundStyle(AppPalette.textPrimary)
                        PremiumLabel(text: recovery.status, color: AppPalette.fillSuccess)
                    }
                }
                .frame(width: 196, height: 196)
                .frame(width: 230, height: 230)
                .frame(maxWidth: .infinity)
                .padding(.top, 18)
                .tourIn(t, 0.3)

                Text(recovery.headline)
                    .font(AppPalette.font(22, .semibold))
                    .tracking(-0.44)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(AppPalette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 22)
                    .tourIn(t, 1.3)

                VStack(spacing: 18) {
                    ForEach(Array(recovery.factors.enumerated()), id: \.element.id) { index, factor in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                Image(systemName: factor.icon)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(AppPalette.textSecondary)
                                    .frame(width: 18)
                                Text(factor.title)
                                    .font(AppPalette.font(15, .semibold))
                                Spacer()
                                Text(factor.value)
                                    .font(AppPalette.font(15, .bold))
                                    .monospacedDigit()
                            }
                            .foregroundStyle(AppPalette.textPrimary)
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.white.opacity(0.06))
                                    Capsule()
                                        .fill(factor.color)
                                        .frame(width: proxy.size.width * CGFloat(factor.fraction) * CGFloat(TourMotion.ease(t, delay: 1.9 + 0.25 * Double(index), duration: 1.2)))
                                }
                            }
                            .frame(height: 6)
                            Text(factor.verdict)
                                .font(AppPalette.font(12, .semibold))
                                .foregroundStyle(factor.color)
                        }
                        .tourIn(t, 1.7 + 0.25 * Double(index))
                    }
                }
                .padding(.top, 30)
            } else {
                TourEmpty(text: "Für heute liegen noch keine Erholungswerte vor.", t: t)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func compactBody(_ recovery: MorningTourData.Recovery) -> some View {
        let e = TourMotion.ease(t, delay: 0.5, duration: 1.8)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 22) {
                ZStack {
                    Circle()
                        .trim(from: 0, to: 0.75)
                        .stroke(Color.white.opacity(0.08), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(135))
                    Circle()
                        .trim(from: 0, to: max(0.001, 0.75 * recovery.score / 100 * e))
                        .stroke(AppPalette.fillSuccess, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(135))
                        .shadow(color: AppPalette.fillSuccess.opacity(0.6), radius: 10)
                    VStack(spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text("\(Int((recovery.score * e).rounded()))")
                                .font(AppPalette.font(56, .ultraLight))
                                .tracking(-2.6)
                                .monospacedDigit()
                            Text("%")
                                .font(AppPalette.font(22, .ultraLight))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        .foregroundStyle(AppPalette.textPrimary)
                        PremiumLabel(text: recovery.status, color: AppPalette.fillSuccess, size: 9.5)
                    }
                }
                .frame(width: 150, height: 150)
                .tourIn(t, 0.3)

                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(recovery.factors.prefix(3).enumerated()), id: \.element.id) { index, factor in
                        VStack(alignment: .leading, spacing: 3) {
                            PremiumLabel(text: factor.title, size: 9.5)
                            Text(factor.value)
                                .font(AppPalette.font(19, .bold))
                                .monospacedDigit()
                                .foregroundStyle(index == 0 ? factor.color : AppPalette.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .tourIn(t, 1.0 + 0.15 * Double(index))
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.top, 22)

            Text(recovery.headline)
                .font(AppPalette.font(22, .semibold))
                .tracking(-0.44)
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 26)
                .tourIn(t, 1.3)
        }
    }
}

// MARK: - 4 · Vitalzeichen

struct TourVitalsStep: View {
    let t: Double
    let vitals: MorningTourData.Vitals
    /// Teil 17: drei Spalten, kleinere Kacheln – Platz für die Frage-Karte.
    var compact = false

    private static let red = Color(hex: "FF7A7A")

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TourLabel(icon: "heart", text: "Vitalzeichen · letzte Nacht", color: AppPalette.accentBlue)
                .tourIn(t, 0.2)
            Group {
                if vitals.tiles.isEmpty {
                    Text("Noch keine Vitalwerte der letzten Nacht.")
                } else if vitals.normalCount == vitals.tiles.count {
                    Text("Alle Werte im Normalbereich.")
                } else {
                    Text("\(vitals.normalCount) von \(vitals.tiles.count)").foregroundColor(AppPalette.fillSuccess)
                        + Text(" Werten im Normalbereich.")
                }
            }
            .font(AppPalette.font(30, .semibold))
            .tracking(-0.9)
            .lineSpacing(2)
            .foregroundStyle(AppPalette.textPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 14)
            .tourIn(t, 0.35)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: compact ? 8 : 10), count: compact ? 3 : 2), spacing: compact ? 8 : 10) {
                ForEach(Array(vitals.tiles.enumerated()), id: \.element.id) { index, vital in
                    tile(vital)
                        .tourPop(t, 0.9 + 0.14 * Double(index))
                }
            }
            .padding(.top, compact ? 20 : 26)

            if let hint = vitals.hint {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: hint.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Self.red)
                        .frame(width: 18)
                    Text(hint.text)
                        .font(AppPalette.font(13.5))
                        .lineSpacing(3)
                        .foregroundStyle(AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(14)
                .background(Self.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Self.red.opacity(0.22), lineWidth: 1))
                .padding(.top, 18)
                .tourIn(t, 2.0)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func tile(_ vital: MorningTourData.Vital) -> some View {
        if compact { compactTile(vital) } else { fullTile(vital) }
    }

    private func compactTile(_ vital: MorningTourData.Vital) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PremiumLabel(text: vital.label, size: 9)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(vital.value)
                    .font(AppPalette.font(22, .light))
                    .tracking(-0.6)
                    .monospacedDigit()
                    .foregroundStyle(vital.isAbnormal ? Self.red : AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if !vital.unit.isEmpty {
                    Text(vital.unit)
                        .font(AppPalette.font(10.5))
                        .foregroundStyle(AppPalette.textMuted)
                        .lineLimit(1)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(vital.isAbnormal ? Self.red.opacity(0.45) : Color.white.opacity(0.06), lineWidth: 1))
        .shadow(color: vital.isAbnormal ? Self.red.opacity(0.4) : .clear, radius: 12)
    }

    private func fullTile(_ vital: MorningTourData.Vital) -> some View {
        let iconColor: Color = vital.isAbnormal ? Self.red : (vital.state == .typical || vital.state == nil ? AppPalette.fillSuccess : AppPalette.accentBlue)
        let icon = vital.isAbnormal ? (vital.state?.icon ?? "exclamationmark") : "checkmark"
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: vital.label, size: 9.5)
                Spacer()
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(iconColor)
                    .frame(width: 26, height: 26)
                    .background(iconColor.opacity(0.13), in: Circle())
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(vital.value)
                    .font(AppPalette.font(26, .light))
                    .tracking(-0.8)
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textPrimary)
                if !vital.unit.isEmpty {
                    Text(vital.unit)
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textMuted)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(vital.isAbnormal ? Self.red.opacity(0.45) : Color.white.opacity(0.06), lineWidth: 1))
        .shadow(color: vital.isAbnormal ? Self.red.opacity(0.5) : .clear, radius: 15)
    }
}

// MARK: - 5 · Dein Tag

struct TourDayStep: View {
    let t: Double
    let day: MorningTourData.Day

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TourLabel(icon: "sun.max", text: "Dein Tag", color: AppPalette.accentCoral)
                .tourIn(t, 0.2)
            Text(day.headline)
                .font(AppPalette.font(30, .semibold))
                .tracking(-0.9)
                .lineSpacing(2)
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
                .tourIn(t, 0.35)

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    (Text("Belastungsziel ") + Text("\(Int(day.target.lowerBound)) – \(Int(day.target.upperBound))").foregroundColor(AppPalette.accentCoral))
                        .font(AppPalette.font(14, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer()
                    Text("Skala 0–21")
                        .font(AppPalette.font(12))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                GeometryReader { proxy in
                    let lower = CGFloat(day.target.lowerBound / 21)
                    let width = CGFloat((day.target.upperBound - day.target.lowerBound) / 21)
                    let grow = TourMotion.ease(t, delay: 1.1, duration: 1.0)
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.07)).frame(height: 12)
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(AppPalette.accentCoral.opacity(0.28))
                            .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(AppPalette.accentCoral.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                            .frame(width: max(4, proxy.size.width * width * CGFloat(grow)), height: 20)
                            .offset(x: proxy.size.width * lower)
                    }
                    .frame(height: 20)
                }
                .frame(height: 20)
                Text(day.targetNote)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            .padding(.top, 26)
            .tourIn(t, 0.8)

            VStack(spacing: 0) {
                ForEach(Array(day.rows.enumerated()), id: \.element.id) { index, row in
                    HStack(spacing: 14) {
                        Image(systemName: row.icon)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(row.color)
                            .frame(width: 42, height: 42)
                            .background(row.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(row.color.opacity(0.2), lineWidth: 1))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.title)
                                .font(AppPalette.font(15, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                            Text(row.subtitle)
                                .font(AppPalette.font(12.5))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 58)
                    .tourIn(t, 1.3 + 0.2 * Double(index))
                }
            }
            .padding(.top, 16)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 6 · AyriAI-Frage

struct TourAskStep: View {
    let t: Double
    let paused: Bool
    let onYes: () -> Void
    let onNo: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 30) {
                AuroraOrb(size: 132, paused: paused)
                    .tourPop(t, 0.1)
                VStack(spacing: 12) {
                    AyriAIWordmark()
                        .tourIn(t, 0.5)
                    Text("Möchtest du eine Einschätzung für heute?")
                        .font(AppPalette.font(28, .semibold))
                        .tracking(-0.84)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .tourIn(t, 0.7)
                    Text("Auf Basis von Schlaf, Erholung, Vitalwerten, deinem Tag und deinen Angaben.")
                        .font(AppPalette.font(14.5))
                        .lineSpacing(3)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .tourIn(t, 0.9)
                }
            }
            .frame(maxHeight: .infinity)

            VStack(spacing: 10) {
                Button(action: onYes) {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkle").font(.system(size: 15, weight: .bold))
                        Text("Ja, Einschätzung holen").font(AppPalette.font(16, .black))
                    }
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(AppPalette.textPrimary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
                Button(action: onNo) {
                    Text("Nein, danke")
                        .font(AppPalette.font(14, .semibold))
                        .foregroundStyle(AppPalette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                }
                .buttonStyle(.plain)
            }
            .tourIn(t, 1.2)
        }
    }
}

// MARK: - 7 · AyriAI-Einschätzung

enum TourAIState: Equatable {
    case idle
    /// "Nein, danke" – ohne Einschätzung, nur die Kernpunkte und die Auswahl.
    case skipped
    case thinking
    case done(text: String, at: Date, revealedAt: Date)
    case failed(String)
}

struct TourAnswerStep: View {
    let t: Double
    let now: Date
    let paused: Bool
    let state: TourAIState
    let keyPoints: [MorningTourData.KeyPoint]
    /// Teil 17: Antworten aus der Tour ("Deine Angaben").
    let answers: CheckInEntry?
    /// Stand der Morgenroutine (Los-Check) für die Karte "Morgen vorbereiten".
    let routineDone: Int
    let routineTotal: Int
    /// Teil 22: "Tag planen · 1 Min." ersetzt "Zum Dashboard".
    let onPlanDay: () -> Void
    let onDashboard: () -> Void
    let onRegenerate: () -> Void
    /// Teil 17: zurück zur ersten Frage (Schlaf).
    let onEditAnswers: () -> Void

    private static let red = Color(hex: "FF7A7A")
    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE, HH:mm"
        return formatter
    }()

    private var isThinking: Bool { state == .thinking || state == .idle }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.tourIn(t, 0.1)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    answerChips
                    content
                        .padding(.top, 24)
                }
                .padding(.top, 20)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            buttons
        }
    }

    private var header: some View {
        let think = isThinking && !paused ? (1 - cos(2 * .pi * t / 1.4)) / 2 : 0
        return HStack(spacing: 14) {
            AuroraOrb(size: 52, paused: paused)
                .scaleEffect(1 - 0.08 * think)
                .brightness(0.3 * think * 0.5)
            VStack(alignment: .leading, spacing: 2) {
                AyriAIWordmark(size: 15, showsIcon: false)
                Text(subtitle)
                    .font(AppPalette.font(12))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textMuted)
            }
        }
    }

    /// "Deine Angaben": Schlaf, Körper, Kopf, Gestern als Chips.
    @ViewBuilder
    private var answerChips: some View {
        let chips = answers.map { CheckInText.answerChips(for: $0) } ?? []
        if !chips.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                PremiumLabel(text: "Deine Angaben", size: 10.5)
                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(Array(chips.enumerated()), id: \.offset) { _, chip in
                        HStack(spacing: 7) {
                            Image(systemName: chip.icon)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Self.chipColor(chip.color))
                            Text(chip.text)
                                .font(AppPalette.font(13.5, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 13)
                        .frame(height: 36)
                        .background(Color.white.opacity(0.05), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                    }
                }
            }
            .tourIn(t, 0.25)
        }
    }

    private static func chipColor(_ name: String) -> Color {
        switch name {
        case "blue": return AppPalette.accentBlue
        case "green": return AppPalette.fillSuccess
        case "lilac": return AppPalette.lilac
        default: return AppPalette.age
        }
    }

    private var subtitle: String {
        switch state {
        case .done(_, let at, _): return "Einschätzung · \(Self.timeFormatter.string(from: at).replacingOccurrences(of: ".", with: ""))"
        case .failed: return "Einschätzung"
        case .skipped: return "Kernpunkte für heute"
        default: return "denkt nach …"
        }
    }

    @ViewBuilder
    private var content: some View {
        switch state {
        case .idle, .thinking:
            VStack(alignment: .leading, spacing: 12) {
                ShimmerBar(t: t)
                ShimmerBar(t: t + 0.2)
                ShimmerBar(t: t + 0.4, width: 200)
            }
        case .skipped:
            VStack(alignment: .leading, spacing: 8) {
                Text("Alles Wichtige für heute auf einen Blick.")
                    .font(AppPalette.font(20, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 10)
                    .tourIn(t, 0.2)
                keyPointRows(t: t, base: 0.4)
            }
        case .failed(let message):
            VStack(alignment: .leading, spacing: 10) {
                Text("AyriAI ist gerade nicht erreichbar")
                    .font(AppPalette.font(20, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(message)
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .tourIn(t, 0)
        case .done(let text, _, let revealedAt):
            let rt = now.timeIntervalSince(revealedAt)
            let paragraphs = Self.paragraphs(text)
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { index, paragraph in
                    let isLast = index == paragraphs.count - 1
                    let caretOn = Int(rt.rounded(.down)) % 2 == 0
                    (Text(paragraph) + (isLast ? Text(" ▍").foregroundColor(AppPalette.lilac.opacity(caretOn ? 1 : 0)) : Text("")))
                        .font(AppPalette.font(15.5))
                        .lineSpacing(5)
                        .foregroundStyle(AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .tourIn(rt, 0.1 + 0.9 * Double(index))
                }
                let base = 0.1 + 0.9 * Double(paragraphs.count) + 0.1
                keyPointRows(t: rt, base: base)
                .padding(.top, 10)
            }
        }
    }

    private func keyPointRows(t: Double, base: Double) -> some View {
        VStack(spacing: 8) {
            ForEach(Array(keyPoints.enumerated()), id: \.element.id) { index, point in
                HStack(spacing: 12) {
                    Image(systemName: point.icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(point.color)
                        .frame(width: 18)
                    Text(point.text)
                        .font(AppPalette.font(14, .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(point.color.opacity(0.07), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(point.color.opacity(0.18), lineWidth: 1))
                .tourIn(t, base + 0.2 * Double(index))
            }
        }
    }

    /// Ende der Tour (Teil 22): Hauptkarte "Tag planen · 1 Min.", darunter "Später · zum Dashboard" und klein
    /// "Angaben ändern" bzw. "Neu generieren"/"Erneut versuchen".
    @ViewBuilder
    private var buttons: some View {
        switch state {
        case .failed:
            endChoices(extra: ("Erneut versuchen", onRegenerate))
                .padding(.top, 16)
        case .skipped:
            endChoices(extra: nil)
                .padding(.top, 16)
                .tourIn(t, 0.6 + 0.2 * Double(keyPoints.count))
        case .done(let text, _, let revealedAt):
            let rt = now.timeIntervalSince(revealedAt)
            let delay = 0.1 + 0.9 * Double(Self.paragraphs(text).count) + 0.2 + 0.2 * Double(keyPoints.count) + 0.1
            endChoices(extra: ("Neu generieren", onRegenerate))
                .padding(.top, 16)
                .tourIn(rt, delay)
        default:
            GlassDashboardButton(action: onDashboard)
                .padding(.top, 16)
        }
    }

    private func endChoices(extra: (title: String, action: () -> Void)?) -> some View {
        VStack(spacing: 6) {
            RoutineChoiceCard(
                kind: .morning,
                subtitle: "Termine, Top 3, Tagesvorschlag",
                title: "Tag planen · 1 Min.",
                icon: "sun.max",
                action: onPlanDay
            )
            .padding(.bottom, 4)
            Button(action: onDashboard) {
                Text("Später · zum Dashboard")
                    .font(AppPalette.font(15, .semibold))
                    .foregroundStyle(AppPalette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            HStack(spacing: 0) {
                secondaryButton("Angaben ändern", action: onEditAnswers)
                if let extra {
                    secondaryButton(extra.title, action: extra.action)
                }
            }
        }
    }

    private func secondaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppPalette.font(13.5, .semibold))
                .foregroundStyle(AppPalette.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Absätze der Antwort (leere Zeilen trennen; Aufzählungszeichen bleiben erhalten).
    static func paragraphs(_ text: String) -> [String] {
        let parts = text.components(separatedBy: "\n\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        if parts.count > 1 { return parts }
        return text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
}

// MARK: - Bausteine

struct TourLabel: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icon).font(.system(size: 11, weight: .bold))
            PremiumLabel(text: text, color: color)
        }
        .foregroundStyle(color)
    }
}

struct TourMiniTile: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            PremiumLabel(text: label, size: 9)
            Text(value)
                .font(AppPalette.font(17, .semibold))
                .monospacedDigit()
                .foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
    }
}

struct TourEmpty: View {
    let text: String
    let t: Double

    var body: some View {
        Text(text)
            .font(AppPalette.font(17, .semibold))
            .foregroundStyle(AppPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 18)
            .tourIn(t, 0.35)
    }
}
