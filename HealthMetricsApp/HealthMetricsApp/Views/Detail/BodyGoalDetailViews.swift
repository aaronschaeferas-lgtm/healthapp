import SwiftUI

// Vela · Gewicht und Schritte (DESIGN.md §6, Referenz `Screen-Gewicht` / `Screen-Schritte`). Ersetzen die alte
// GoalDetailView für diese beiden Ziele. Daten: Tagesverlauf aus `recoveryHistory` (Gewicht) und `strainHistory`
// (Schritte, Distanz), Trendgewicht aus `WeightTrend`, Tempo und Kalorienziel aus `NutritionGoals`.

// MARK: - Gewicht

/// Zeiträume der Gewichtsseite (kein Tag).
enum WeightRange: String, CaseIterable, Identifiable {
    case week, month, quarter, year

    var id: String { rawValue }

    var title: String {
        switch self {
        case .week: return "Woche"
        case .month: return "Monat"
        case .quarter: return "Quartal"
        case .year: return "Jahr"
        }
    }

    var days: Int {
        switch self {
        case .week: return 7
        case .month: return 30
        case .quarter: return 90
        case .year: return 365
        }
    }

    static let storageKey = "hm.detail.range.weight"
}

struct WeightDetailView: View {
    let recoveryHistory: [RecoveryMetrics]
    @ObservedObject var goalsStore: FitnessGoalsStore
    @ObservedObject var nutritionGoals: NutritionGoals
    let parentTitle: String
    let onSaveWeight: (Double) async -> Void
    let onOpenNutritionGoals: () -> Void
    let onClose: () -> Void

    @Environment(\.askAyri) private var askAyri
    @State private var range: WeightRange = WeightRange(rawValue: UserDefaults.standard.string(forKey: WeightRange.storageKey) ?? "") ?? .month
    @State private var showingEntry = false
    @State private var entryText = ""
    @State private var saving = false

    private static let shortDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d.M."
        return formatter
    }()

    private static let startDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMM"
        return formatter
    }()

    // MARK: Werte

    private var series: [WeightTrend.Point] { WeightTrend.series(recoveryHistory) }

    private var today: Date { Calendar.current.startOfDay(for: Date()) }

    private func daysAgo(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -days, to: today) ?? today
    }

    private var target: Double { goalsStore.targetWeightKg }

    private var ayriAction: (() -> Void)? {
        guard let askAyri else { return nil }
        return { askAyri() }
    }

    /// Geplantes Tempo in kg/Woche (negativ = abnehmen).
    private var planWeekly: Double {
        switch nutritionGoals.settings.goal {
        case .lose: return -nutritionGoals.settings.paceKg
        case .gain: return nutritionGoals.settings.paceKg
        case .maintain: return 0
        }
    }

    var body: some View {
        let points = series
        let trendToday = points.last?.trend
        let window = points.filter { $0.date >= daysAgo(range.days - 1) }
        let reference = WeightTrend.value(points, at: daysAgo(range.days))
        let delta = trendToday.flatMap { now in reference.map { now - $0 } }
        let fourWeeks = WeightTrend.value(points, at: daysAgo(28))
        let weekly = trendToday.flatMap { now in fourWeeks.map { (now - $0) / 4 } }
        let startPoint = points.first { $0.date >= daysAgo(90) } ?? points.first
        let eta = estimatedArrival(trend: trendToday, weekly: weekly)
        let scale = recoveryHistory.last(where: { $0.bodyWeightKg != nil })

        VStack(spacing: 0) {
            VelaCompactHeader(
                title: "Gewicht", showsTitle: false, backTitle: parentTitle, onBack: onClose,
                onAyri: ayriAction, showsDivider: false,
                trailingIcon: .add, trailingLabel: "Gewicht eintragen",
                onTrailing: {
                    entryText = scale?.bodyWeightKg.map { VelaFormat.decimal($0, 1) } ?? ""
                    showingEntry = true
                }
            )
            ScrollView {
                VStack(alignment: .leading, spacing: VelaSpace.s4) {
                    Text("Gewicht")
                        .font(VelaFont.titleL)
                        .tracking(VelaFont.tracking(forSize: 30))
                        .foregroundStyle(VelaColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .velaCascade(0)
                    VelaSegmented(items: WeightRange.allCases, selection: rangeBinding, title: { $0.title })
                        .velaCascade(1)
                    readout(trend: trendToday, delta: delta, scale: scale)
                        .velaCascade(2)
                    VStack(alignment: .leading, spacing: VelaSpace.s3) {
                        WeightTrendChart(points: window, target: target, eta: eta, trendToday: trendToday)
                            .frame(height: 220)
                            .id(range)
                            .transition(.opacity)
                        axisLabels(start: window.first?.date, eta: eta)
                        legend
                    }
                    .velaCascade(3)
                    goalCard(current: trendToday, start: startPoint, weekly: weekly)
                        .padding(.top, VelaSpace.s2)
                        .velaCascade(4)
                    nutritionRow
                }
                .padding(.horizontal, VelaLayout.margin)
                .padding(.bottom, VelaSpace.s10)
            }
            .scrollIndicators(.hidden)
        }
        .background(VelaColor.bgBase.ignoresSafeArea())
        .alert("Gewicht eintragen", isPresented: $showingEntry) {
            TextField("kg", text: $entryText)
                .keyboardType(.decimalPad)
            Button("Abbrechen", role: .cancel) {}
            Button("Speichern") { saveEntry() }
        } message: {
            Text("Wird in Apple Health gespeichert.")
        }
    }

    private var rangeBinding: Binding<WeightRange> {
        Binding(
            get: { range },
            set: { newValue in
                withAnimation(VelaMotion.standard(VelaMotion.slow)) { range = newValue }
                UserDefaults.standard.set(newValue.rawValue, forKey: WeightRange.storageKey)
            }
        )
    }

    /// Ankunft am Ziel: aus dem Ernährungsplan, sonst aus dem echten Tempo (nur wenn es zum Ziel führt).
    private func estimatedArrival(trend: Double?, weekly: Double?) -> Date? {
        guard let trend, abs(trend - target) >= 0.1 else { return nil }
        if let eta = nutritionGoals.plan?.eta, eta > Date() { return eta }
        guard let weekly, abs(weekly) >= 0.05, (target - trend) * weekly > 0 else { return nil }
        let weeks = abs(target - trend) / abs(weekly)
        guard weeks <= 104 else { return nil }
        return Calendar.current.date(byAdding: .day, value: Int((weeks * 7).rounded()), to: today)
    }

    // MARK: Bausteine

    private func readout(trend: Double?, delta: Double?, scale: RecoveryMetrics?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Trendgewicht · heute")
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s1) {
                Text(trend.map { VelaFormat.decimal($0, 1) } ?? "–")
                    .font(VelaFont.displayL)
                    .tracking(VelaFont.tracking(forSize: 64))
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textPrimary)
                    .contentTransition(.numericText())
                Text("kg")
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textSecondary)
            }
            HStack(spacing: VelaSpace.s4) {
                if let delta, let trend {
                    let towardGoal = (target - trend) * delta >= 0 || abs(trend - target) < 0.1
                    HStack(spacing: 4) {
                        if abs(delta) >= 0.05 {
                            VelaIcon(name: delta < 0 ? .arrowDown : .arrowUp, size: 16)
                        }
                        Text(abs(delta) < 0.05 ? "stabil in \(range.days) Tagen"
                             : VelaFormat.decimal(abs(delta), 1) + " kg in \(range.days) Tagen")
                    }
                    .foregroundStyle(towardGoal ? VelaColor.accentRecovery : VelaColor.textSecondary)
                }
                if let scale, let kg = scale.bodyWeightKg {
                    Text((Calendar.current.isDateInToday(scale.date) ? "Waage heute " : "Waage zuletzt ") + VelaFormat.decimal(kg, 1))
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
            .font(VelaFont.bodyM)
            .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private func axisLabels(start: Date?, eta: Date?) -> some View {
        GeometryReader { proxy in
            let pastWidth = proxy.size.width * WeightTrendChart.pastFraction(hasForecast: eta != nil)
            ZStack(alignment: .topLeading) {
                if let start {
                    Text(Self.shortDate.string(from: start))
                        .foregroundStyle(VelaColor.textTertiary)
                }
                Text("Heute")
                    .foregroundStyle(VelaColor.textPrimary)
                    .fixedSize()
                    .frame(width: 60)
                    .position(x: pastWidth, y: 8)
                if let eta {
                    Text("~" + Self.shortDate.string(from: eta))
                        .foregroundStyle(VelaColor.stateHighText)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .padding(.trailing, WeightTrendChart.labelWidth)
                }
            }
        }
        .font(VelaFont.caption)
        .monospacedDigit()
        .frame(height: 16)
    }

    private var legend: some View {
        HStack(spacing: VelaSpace.s4) {
            HStack(spacing: 6) {
                Circle().fill(VelaColor.dataNeutral).frame(width: 6, height: 6)
                Text("Messung")
            }
            HStack(spacing: 6) {
                Capsule().fill(VelaColor.textPrimary).frame(width: 14, height: 2)
                Text("Trend")
            }
            HStack(spacing: 6) {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 1))
                    path.addLine(to: CGPoint(x: 14, y: 1))
                }
                .stroke(VelaColor.accentRecovery, style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
                .frame(width: 14, height: 2)
                Text("Ziel " + VelaFormat.decimal(target, target.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 1) + " kg")
            }
        }
        .font(VelaFont.caption)
        .foregroundStyle(VelaColor.textTertiary)
        .accessibilityHidden(true)
    }

    private func goalCard(current: Double?, start: WeightTrend.Point?, weekly: Double?) -> some View {
        let startValue = start?.trend ?? current ?? target
        let now = current ?? startValue
        let span = startValue - target
        let progress = abs(span) < 0.05 ? (abs(now - target) < 0.1 ? 1 : 0) : min(1, max(0, (startValue - now) / span))
        let remaining = abs(now - target)
        return VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text("Ziel " + VelaFormat.decimal(target, 1) + " kg")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                Spacer(minLength: VelaSpace.s2)
                (Text(remaining < 0.1 ? "erreicht" : "noch " + VelaFormat.decimal(remaining, 1) + " kg")
                    .font(VelaFont.titleS)
                    .foregroundColor(VelaColor.textPrimary)
                 + Text(" · " + VelaFormat.integer(progress * 100) + " %")
                    .font(VelaFont.bodyM)
                    .foregroundColor(VelaColor.textTertiary))
                    .monospacedDigit()
            }
            VelaMeter(value: progress * 20, goal: 20, ticks: 20, height: 22, gap: 4, segmented: true,
                      accessibilityText: "Fortschritt zum Ziel " + VelaFormat.integer(progress * 100) + " Prozent")
            HStack(alignment: .firstTextBaseline) {
                if let start {
                    Text("Start " + VelaFormat.decimal(startValue, 1) + " · " + Self.startDate.string(from: start.date))
                }
                Spacer(minLength: VelaSpace.s2)
                Text(tempoText(weekly))
                    .multilineTextAlignment(.trailing)
            }
            .font(VelaFont.caption)
            .monospacedDigit()
            .foregroundStyle(VelaColor.textTertiary)
        }
        .padding(VelaSpace.s5)
        .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderSubtle, lineWidth: 1))
    }

    private func tempoText(_ weekly: Double?) -> String {
        var parts: [String] = []
        if let weekly {
            parts.append("Tempo " + VelaFormat.signed(weekly, 1) + " kg/Woche")
        }
        if planWeekly != 0 {
            parts.append("Plan " + VelaFormat.signed(planWeekly, 1))
        }
        return parts.joined(separator: " · ")
    }

    private var nutritionRow: some View {
        Button(action: onOpenNutritionGoals) {
            HStack(spacing: VelaSpace.s3) {
                Text("Ernährungsziel & Tempo")
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textPrimary)
                Spacer(minLength: VelaSpace.s2)
                if let kcal = nutritionGoals.plan?.target {
                    Text(VelaFormat.integer(kcal) + " kcal")
                        .font(VelaFont.bodyM)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                }
                VelaIcon(name: .chevronRight, size: 18)
                    .foregroundStyle(VelaColor.textTertiary)
            }
            .padding(.horizontal, VelaSpace.s5)
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(VelaCardButtonStyle(compact: true))
    }

    /// Plausibilität 20–300 kg (Tippfehler wie „725“ landen nicht in Health).
    private func saveEntry() {
        let normalized = entryText.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let value = Double(normalized), value >= 20, value <= 300, !saving else { return }
        saving = true
        Task {
            await onSaveWeight(value)
            saving = false
        }
    }
}

/// Messungen als neutrale Punkte, Trend als Chalk-Linie, Ziel gestrichelt in Tide, Prognose gestrichelt bis zum
/// Zieldatum in einem leicht abgesetzten Zukunftsbereich; Werte-Achse rechts.
private struct WeightTrendChart: View {
    let points: [WeightTrend.Point]
    let target: Double
    let eta: Date?
    let trendToday: Double?

    static let labelWidth: CGFloat = 34

    static func pastFraction(hasForecast: Bool) -> CGFloat { hasForecast ? 0.68 : 1 }

    var body: some View {
        Canvas { context, size in
            let plotWidth = size.width - Self.labelWidth
            let pastWidth = plotWidth * Self.pastFraction(hasForecast: eta != nil)
            var values = points.map(\.trend) + points.compactMap(\.actual) + [target]
            if let trendToday { values.append(trendToday) }
            guard let low = values.min(), let high = values.max() else { return }
            let ticks = Self.ticks(low: low, high: high)
            let minY = min(low, ticks.first ?? low) - 0.3
            let maxY = max(high, ticks.last ?? high) + 0.3
            let topPad: CGFloat = 8
            let bottomPad: CGFloat = 8
            func y(_ value: Double) -> CGFloat {
                let f = (value - minY) / max(maxY - minY, 0.1)
                return topPad + (size.height - topPad - bottomPad) * (1 - CGFloat(f))
            }
            let start = points.first?.date ?? Date()
            let end = Calendar.current.startOfDay(for: Date())
            let span = max(end.timeIntervalSince(start), 86_400)
            func x(_ date: Date) -> CGFloat {
                pastWidth * CGFloat(min(1, max(0, date.timeIntervalSince(start) / span)))
            }

            // Zukunftsbereich
            if eta != nil {
                context.fill(Path(CGRect(x: pastWidth, y: 0, width: plotWidth - pastWidth, height: size.height)),
                             with: .color(VelaColor.bgSurface))
            }
            // Raster und Werte-Achse
            for tick in ticks {
                var line = Path()
                line.move(to: CGPoint(x: 0, y: y(tick)))
                line.addLine(to: CGPoint(x: plotWidth, y: y(tick)))
                context.stroke(line, with: .color(VelaColor.dataGrid), lineWidth: 1)
                context.draw(Text(VelaFormat.integer(tick)).font(VelaFont.caption).foregroundColor(VelaColor.textTertiary),
                             at: CGPoint(x: plotWidth + 8, y: y(tick)), anchor: .leading)
            }
            // Ziel
            var goal = Path()
            goal.move(to: CGPoint(x: 0, y: y(target)))
            goal.addLine(to: CGPoint(x: plotWidth, y: y(target)))
            context.stroke(goal, with: .color(VelaColor.accentRecovery.opacity(0.6)), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            // Messungen
            for point in points {
                guard let actual = point.actual else { continue }
                let dot = CGRect(x: x(point.date) - 2.5, y: y(actual) - 2.5, width: 5, height: 5)
                context.fill(Path(ellipseIn: dot), with: .color(VelaColor.dataNeutral))
            }
            // Trend
            if points.count > 1 {
                var trend = Path()
                for (index, point) in points.enumerated() {
                    let p = CGPoint(x: x(point.date), y: y(point.trend))
                    if index == 0 { trend.move(to: p) } else { trend.addLine(to: p) }
                }
                context.stroke(trend, with: .color(VelaColor.textPrimary), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            // Heute + Prognose
            if let trendToday {
                let now = CGPoint(x: pastWidth, y: y(trendToday))
                if eta != nil {
                    var forecast = Path()
                    forecast.move(to: now)
                    forecast.addLine(to: CGPoint(x: plotWidth, y: y(target)))
                    context.stroke(forecast, with: .color(VelaColor.textTertiary), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                    let ring = CGRect(x: plotWidth - 5, y: y(target) - 5, width: 10, height: 10)
                    context.fill(Path(ellipseIn: ring), with: .color(VelaColor.bgBase))
                    context.stroke(Path(ellipseIn: ring), with: .color(VelaColor.accentRecovery), lineWidth: 2)
                }
                context.fill(Path(ellipseIn: CGRect(x: now.x - 5, y: now.y - 5, width: 10, height: 10)),
                             with: .color(VelaColor.textPrimary))
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Gewichtsverlauf")
        .accessibilityValue(trendToday.map { "Trend " + VelaFormat.decimal($0, 1) + " Kilogramm, Ziel " + VelaFormat.decimal(target, 1) } ?? "Keine Daten")
    }

    /// Drei runde Achsenwerte über den Bereich.
    static func ticks(low: Double, high: Double) -> [Double] {
        let span = max(high - low, 1)
        let step: Double = span <= 3 ? 1 : (span <= 6 ? 2 : (span <= 15 ? 5 : 10))
        let first = (low / step).rounded(.down) * step
        var values: [Double] = []
        var value = first
        while value <= high + step * 0.5 && values.count < 5 {
            values.append(value)
            value += step
        }
        return values
    }
}

// MARK: - Schritte

struct StepsDetailView: View {
    let strainHistory: [StrainMetrics]
    @ObservedObject var goalsStore: FitnessGoalsStore
    let parentTitle: String
    let onClose: () -> Void

    @Environment(\.askAyri) private var askAyri
    @State private var range: VelaRange = VelaRange.stored("steps")
    @State private var hourly: [(hour: Int, steps: Double)] = []
    @State private var showingGoal = false

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d.M."
        return formatter
    }()

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "MMMMM"
        return formatter
    }()

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "de_DE")
        calendar.firstWeekday = 2
        return calendar
    }

    private var goal: Double { Double(goalsStore.targetSteps) }

    private var ayriAction: (() -> Void)? {
        guard let askAyri else { return nil }
        return { askAyri() }
    }

    private var todaySteps: Double? {
        strainHistory.last.flatMap { calendar.isDateInToday($0.date) ? $0.steps : nil }
    }

    private func steps(on day: Date) -> Double? {
        strainHistory.last { calendar.isDate($0.date, inSameDayAs: day) }?.steps
    }

    var body: some View {
        VStack(spacing: 0) {
            VelaCompactHeader(
                title: "Schritte", showsTitle: false, backTitle: parentTitle, onBack: onClose,
                onAyri: ayriAction, showsDivider: false,
                trailingTitle: "Ziel", trailingLabel: "Schrittziel ändern",
                onTrailing: { showingGoal = true }
            )
            ScrollView {
                VStack(alignment: .leading, spacing: VelaSpace.s4) {
                    Text("Schritte")
                        .font(VelaFont.titleL)
                        .tracking(VelaFont.tracking(forSize: 30))
                        .foregroundStyle(VelaColor.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .velaCascade(0)
                    VelaSegmented(items: VelaRange.allCases, selection: rangeBinding, title: { $0.label(nightly: false) })
                        .velaCascade(1)
                    readout
                        .velaCascade(2)
                    mainChart
                        .frame(height: range == .day ? 140 : 250)
                        .id(range)
                        .transition(.opacity)
                        .velaCascade(3)
                    stats
                        .velaCascade(4)
                    if range != .day {
                        dayDistribution
                    }
                }
                .padding(.horizontal, VelaLayout.margin)
                .padding(.bottom, VelaSpace.s10)
            }
            .scrollIndicators(.hidden)
        }
        .background(VelaColor.bgBase.ignoresSafeArea())
        .task {
            hourly = (try? await HealthKitManager.shared.fetchHourlySteps(for: Date())) ?? []
        }
        .velaSheet(isPresented: $showingGoal, detents: [.height(300)]) {
            StepGoalSheet(goalsStore: goalsStore) { showingGoal = false }
        }
    }

    private var rangeBinding: Binding<VelaRange> {
        Binding(
            get: { range },
            set: { newValue in
                withAnimation(VelaMotion.standard(VelaMotion.slow)) { range = newValue }
                VelaRange.store(newValue, key: "steps")
            }
        )
    }

    // MARK: Readout

    private var readout: some View {
        let value = todaySteps ?? 0
        let remaining = goal - value
        let weekend = calendar.isDateInWeekend(Date())
        return VStack(alignment: .leading, spacing: 2) {
            Text("Heute · Stand " + Self.timeFormatter.string(from: Date()))
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
            Text(todaySteps.map { VelaFormat.integer($0) } ?? "–")
                .font(VelaFont.displayL)
                .tracking(VelaFont.tracking(forSize: 64))
                .monospacedDigit()
                .foregroundStyle(VelaColor.textPrimary)
                .contentTransition(.numericText())
            HStack(spacing: VelaSpace.s4) {
                if remaining > 0 {
                    Text("noch " + VelaFormat.integer(remaining) + " bis " + VelaFormat.integer(goal))
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.textPrimary)
                } else {
                    Text("Ziel erreicht")
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.accentRecovery)
                }
                if weekend {
                    Text("Wochenende · Richtwert")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
            .monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Diagramm

    private struct Bar: Identifiable {
        let id: Int
        let value: Double?
        let label: String
        let isToday: Bool
    }

    private var bars: [Bar] {
        let today = calendar.startOfDay(for: Date())
        switch range {
        case .day:
            return (0..<24).map { hour in
                let value = hourly.first { $0.hour == hour }?.steps
                return Bar(id: hour, value: value, label: hour % 6 == 0 ? "\(hour)" : "", isToday: false)
            }
        case .week:
            let start = calendar.dateInterval(of: .weekOfYear, for: today)?.start ?? today
            let names = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]
            return (0..<7).map { offset in
                let day = calendar.date(byAdding: .day, value: offset, to: start) ?? start
                let isFuture = day > today
                return Bar(id: offset, value: isFuture ? nil : steps(on: day), label: names[offset], isToday: calendar.isDate(day, inSameDayAs: today))
            }
        case .month:
            return (0..<30).map { offset in
                let day = calendar.date(byAdding: .day, value: offset - 29, to: today) ?? today
                let label = offset % 7 == 1 ? Self.dayFormatter.string(from: day) : ""
                return Bar(id: offset, value: steps(on: day), label: label, isToday: offset == 29)
            }
        case .year:
            return (0..<12).map { offset in
                let monthDate = calendar.date(byAdding: .month, value: offset - 11, to: today) ?? today
                let interval = calendar.dateInterval(of: .month, for: monthDate)
                let values = strainHistory.filter { entry in interval.map { $0.contains(entry.date) } ?? false }.compactMap(\.steps)
                let average = values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
                return Bar(id: offset, value: average, label: Self.monthFormatter.string(from: monthDate), isToday: offset == 11)
            }
        }
    }

    private func color(for bar: Bar) -> Color {
        if range == .day { return VelaColor.dataNeutral }
        if bar.isToday { return VelaColor.textPrimary }
        if let value = bar.value, value >= goal { return VelaColor.accentRecovery }
        return VelaColor.dataNeutral
    }

    private var mainChart: some View {
        let items = bars
        let peak = max(items.compactMap(\.value).max() ?? 0, range == .day ? 1 : goal * 1.15)
        let showsGoal = range != .day
        return VStack(spacing: VelaSpace.s2) {
            GeometryReader { proxy in
                let labelWidth: CGFloat = 36
                let plotWidth = proxy.size.width - labelWidth
                let height = proxy.size.height
                let spacing: CGFloat = items.count > 12 ? 3 : (items.count > 7 ? 6 : 12)
                ZStack(alignment: .bottomLeading) {
                    Rectangle().fill(VelaColor.dataBaseline).frame(width: plotWidth, height: 1)
                    HStack(alignment: .bottom, spacing: spacing) {
                        ForEach(items) { bar in
                            let fraction = CGFloat((bar.value ?? 0) / peak)
                            RoundedRectangle(cornerRadius: items.count > 12 ? 2 : 8, style: .continuous)
                                .fill(color(for: bar))
                                .frame(height: bar.value == nil ? 0 : max(3, height * fraction))
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(width: plotWidth, height: height, alignment: .bottom)
                    if showsGoal {
                        let goalY = height * (1 - CGFloat(goal / peak))
                        Path { path in
                            path.move(to: CGPoint(x: 0, y: goalY))
                            path.addLine(to: CGPoint(x: plotWidth, y: goalY))
                        }
                        .stroke(VelaColor.textTertiary, style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                        Text(VelaFormat.integer(goal / 1000) + " T")
                            .font(VelaFont.caption)
                            .foregroundStyle(VelaColor.textTertiary)
                            .position(x: plotWidth + labelWidth / 2 + 4, y: goalY)
                    }
                    Text("0")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                        .position(x: plotWidth + labelWidth / 2 + 4, y: height)
                }
            }
            HStack(spacing: 0) {
                ForEach(items) { bar in
                    Text(bar.label)
                        .font(VelaFont.caption)
                        .fontWeight(bar.isToday && range == .week ? .semibold : .regular)
                        .foregroundStyle(bar.isToday && range == .week ? VelaColor.textPrimary : VelaColor.textTertiary)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(maxWidth: .infinity)
                }
                Color.clear.frame(width: 36)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Schritte " + range.label(nightly: false))
        .accessibilityValue(items.compactMap { bar in bar.value.map { (bar.label.isEmpty ? "" : bar.label + " ") + VelaFormat.integer($0) } }.joined(separator: ", "))
    }

    // MARK: Kennzahlen

    private var stats: some View {
        let today = calendar.startOfDay(for: Date())
        let lastSeven = (0..<7).compactMap { offset -> Double? in
            calendar.date(byAdding: .day, value: -offset, to: today).flatMap { steps(on: $0) }
        }
        let average = lastSeven.isEmpty ? nil : lastSeven.reduce(0, +) / Double(lastSeven.count)
        let reached = lastSeven.filter { $0 >= goal }.count
        let distance = strainHistory.last.flatMap { calendar.isDateInToday($0.date) ? $0.totalDistance : nil }
        return VStack(spacing: 0) {
            Rectangle().fill(VelaColor.borderSubtle).frame(height: 1)
            HStack(alignment: .top, spacing: VelaSpace.s3) {
                stat(title: "Ø Woche", value: average.map { VelaFormat.integer($0) } ?? "–", unit: nil)
                stat(title: "Ziel erreicht", value: "\(reached)", unit: "von 7")
                stat(title: "Distanz heute", value: distance.map { VelaFormat.decimal($0 / 1000, 1) } ?? "–", unit: "km")
            }
            .padding(.vertical, VelaSpace.s4)
            Rectangle().fill(VelaColor.borderSubtle).frame(height: 1)
        }
    }

    private func stat(title: String, value: String, unit: String?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .font(VelaFont.titleM)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textPrimary)
                if let unit {
                    Text(unit)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Über den Tag

    private var dayDistribution: some View {
        let values = (0..<24).map { hour in hourly.first { $0.hour == hour }?.steps ?? 0 }
        let peak = max(values.max() ?? 0, 1)
        let peakHour = values.firstIndex(of: values.max() ?? 0)
        return VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(alignment: .firstTextBaseline) {
                Text("Über den Tag")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                Spacer(minLength: VelaSpace.s2)
                if let peakHour, (values.max() ?? 0) > 0 {
                    Text("aktivste Stunde \(peakHour)–\(peakHour + 1) Uhr")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(0..<24, id: \.self) { hour in
                    let value = values[hour]
                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                        .fill(hour == peakHour && value > 0 ? VelaColor.textPrimary : (value > 0 ? VelaColor.dataNeutral : VelaColor.bgOverlay))
                        .frame(height: value > 0 ? max(4, 52 * CGFloat(value / peak)) : 3)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 56, alignment: .bottom)
            HStack {
                Text("0")
                Spacer()
                Text("6")
                Spacer()
                Text("12")
                Spacer()
                Text("18")
                Spacer()
                Text("24 Uhr")
            }
            .font(VelaFont.caption)
            .foregroundStyle(VelaColor.textTertiary)
        }
        .padding(.top, VelaSpace.s2)
        .accessibilityElement(children: .combine)
    }
}

/// Schrittziel in 500er-Schritten (wie bisher in den Einstellungen).
private struct StepGoalSheet: View {
    @ObservedObject var goalsStore: FitnessGoalsStore
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: VelaSpace.s5) {
            Text("Schrittziel")
                .font(VelaFont.titleM)
                .foregroundStyle(VelaColor.textPrimary)
            HStack(spacing: VelaSpace.s6) {
                VelaIconButton(icon: .minus, label: "500 weniger", kind: .secondary) { goalsStore.adjustTargetSteps(by: -500) }
                Text(VelaFormat.integer(Double(goalsStore.targetSteps)))
                    .font(VelaFont.displayS)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textPrimary)
                    .contentTransition(.numericText())
                    .frame(minWidth: 140)
                VelaIconButton(icon: .add, label: "500 mehr", kind: .secondary) { goalsStore.adjustTargetSteps(by: 500) }
            }
            Text("Am Wochenende gilt das Ziel als Richtwert.")
                .font(VelaFont.caption)
                .foregroundStyle(VelaColor.textTertiary)
            Button("Fertig", action: onDone)
                .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
        }
        .padding(VelaLayout.margin)
        .animation(VelaMotion.standard(VelaMotion.fast), value: goalsStore.targetSteps)
    }
}
