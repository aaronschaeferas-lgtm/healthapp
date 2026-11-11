import SwiftUI

// Nachtgold · Bausteine des Ernährungs-Tabs (bundle.js `MacroTrio`, `MealRow`, `WaterGlasses`, `WeekBars`,
// Gewichtszeile). Ton ist `leaf`; über dem Ziel wird es kupfern, nie rot.

extension MealConfig {
    /// Symbol der Mahlzeit: Frühstück Sonnenaufgang, Mittag Sonne, Abend Mond, Snack Apfel.
    var ngIcon: NGIconName {
        let lower = name.lowercased()
        if lower.contains("früh") || icon.contains("cup") { return .sunrise }
        if lower.contains("mittag") || icon.contains("takeout") { return .sun }
        if lower.contains("abend") || icon.contains("fork") { return .moon }
        if lower.contains("snack") || icon.contains("carrot") { return .apple }
        switch id % 4 {
        case 0: return .sunrise
        case 1: return .sun
        case 2: return .moon
        default: return .apple
        }
    }
}

enum NGNutritionFormat {
    /// „1,5“ bzw. „2“ Liter.
    static func liters(_ ml: Int) -> String {
        if ml % 1000 == 0 { return "\(ml / 1000)" }
        return VelaFormat.decimal(Double(ml) / 1000, 1)
    }
}

// MARK: - Makros

/// Drei Makros nebeneinander: Name, gegessen / Ziel g, dünne Leiste in drei Stufen von `leaf`; über 110 % kupfern.
struct NGMacroTrio: View {
    let totals: NutritionTotals
    let targets: NutritionTargets
    var onPress: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    private struct Macro: Identifiable {
        let id: String
        let label: String
        let value: Double
        let goal: Double
        let color: Color
    }

    private var macros: [Macro] {
        [
            Macro(id: "p", label: "Eiweiß", value: totals.protein, goal: targets.protein, color: NGColor.macroProtein),
            Macro(id: "c", label: "Kohlenhydrate", value: totals.carbs, goal: targets.carbs, color: NGColor.macroCarbs),
            Macro(id: "f", label: "Fett", value: totals.fat, goal: targets.fat, color: NGColor.macroFat)
        ]
    }

    var body: some View {
        Group {
            if let onPress {
                Button {
                    Feedback.ng(.veryLight)
                    onPress()
                } label: {
                    trio
                        .contentShape(Rectangle())
                }
                .buttonStyle(.ngRow)
                .accessibilityHint("Nährwerte öffnen")
            } else {
                trio
            }
        }
        .onAppear {
            guard !ready else { return }
            withAnimation(reduceMotion ? nil : NGMotion.luxe(1).delay(0.3)) { ready = true }
        }
    }

    private var trio: some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(macros) { macro in
                column(macro)
            }
        }
    }

    private func column(_ macro: Macro) -> some View {
        let goal = max(macro.goal, 1)
        let over = macro.value > goal * 1.1
        let share = min(1, macro.value / goal)
        return VStack(alignment: .leading, spacing: 4) {
            Text(macro.label)
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(PremiumFormat.num(macro.value))
                    .font(NGFont.fixed(17, weight: 600))
                    .foregroundStyle(over ? NGColor.copperLight : NGColor.ink)
                Text(" / \(PremiumFormat.num(macro.goal)) g")
                    .font(NGFont.fixed(13, weight: 500))
                    .foregroundStyle(NGColor.inkMuted)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(NGColor.fillSoft)
                    Capsule()
                        .fill(over ? NGColor.copper : macro.color)
                        .frame(width: proxy.size.width * CGFloat(ready ? share : 0))
                }
            }
            .frame(height: 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(macro.label) \(Int(macro.value.rounded())) von \(Int(macro.goal.rounded())) Gramm"
                            + (over ? ", über dem Ziel" : ""))
    }
}

// MARK: - Zeilen

/// Kachel mit Symbol vor einer Zeile (Mahlzeit, Gewicht): `leaf` bei Inhalt, sonst gedämpft.
struct NGRowIconTile: View {
    let icon: NGIconName
    var active = true

    var body: some View {
        NGIcon(name: icon, size: 18)
            .foregroundStyle(active ? NGColor.leafLight : NGColor.inkMuted)
            .frame(width: 38, height: 38)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(active ? NGColor.leaf.opacity(0.16) : NGColor.fillSoft))
            .accessibilityHidden(true)
    }
}

/// Rundes Glas-Plus am Ende einer Zeile.
struct NGRowPlus: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button {
            Feedback.ng(.snap)
            action()
        } label: {
            NGIcon(name: .plus, size: 18, strokeWidth: 2.2)
                .foregroundStyle(NGColor.ink)
                .frame(width: 36, height: 36)
                .ngGlass(in: Circle(), interactive: true)
                .frame(width: NGLayout.hitTarget, height: NGLayout.hitTarget)
                .contentShape(Circle())
        }
        .buttonStyle(.ngGlass)
        .accessibilityLabel(label)
    }
}

/// Wert mit kleiner Einheit („429 kcal“, „77,7 kg“).
struct NGValueUnit: View {
    let value: String
    let unit: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(value)
                .font(NGFont.fixed(17, weight: 600))
                .foregroundStyle(NGColor.ink)
            Text(unit)
                .font(NGFont.fixed(15, weight: 500))
                .foregroundStyle(NGColor.inkMuted)
        }
        .lineLimit(1)
        .fixedSize()
    }
}

/// Mahlzeit als Zeile: Symbol, Name mit Uhrzeit, was drin ist, Kalorien und Plus.
struct NGMealRow: View {
    let meal: MealConfig
    let entries: [FoodEntry]
    var expanded = false
    let onOpen: () -> Void
    let onAdd: () -> Void

    private var hasEntries: Bool { !entries.isEmpty }

    private var preview: String {
        let names = entries.map(\.name)
        if names.count > 2 { return names.prefix(2).joined(separator: ", ") + " und \(names.count - 2) weitere" }
        return names.joined(separator: " und ")
    }

    var body: some View {
        let kcal = NutritionTotals.sum(entries).kcal
        HStack(spacing: 10) {
            Button {
                guard hasEntries else { return }
                Feedback.ng(.veryLight)
                onOpen()
            } label: {
                HStack(spacing: 12) {
                    NGRowIconTile(icon: meal.ngIcon, active: hasEntries)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(meal.name)
                                .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                                .foregroundStyle(hasEntries ? NGColor.ink : NGColor.inkSoft)
                                .lineLimit(1)
                            if let first = entries.first {
                                Text(PremiumFormat.time(first.ts))
                                    .font(NGFont.fixed(13, weight: 500))
                                    .foregroundStyle(NGColor.inkMuted)
                            }
                            if entries.contains(where: { $0.source == .ai }) {
                                NGBadge(text: "Schätzung")
                            }
                        }
                        Text(hasEntries ? preview : "Noch nichts erfasst")
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkMuted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    if hasEntries {
                        NGValueUnit(value: PremiumFormat.num(kcal), unit: "kcal")
                    }
                }
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.ngRow)
            .disabled(!hasEntries)
            .accessibilityElement(children: .combine)
            .accessibilityHint(hasEntries ? (expanded ? "Einträge zuklappen" : "Einträge zeigen") : "")
            NGRowPlus(label: "\(meal.name): Essen erfassen", action: onAdd)
                .padding(.trailing, -4)
        }
    }
}

/// Eintrag unter einer aufgeklappten Mahlzeit: Name, Menge, Kalorien.
struct NGFoodEntryRow: View {
    let entry: FoodEntry
    let subtitle: String
    var favorite = false
    let onOpen: () -> Void

    var body: some View {
        Button {
            Feedback.ng(.veryLight)
            onOpen()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(entry.name)
                            .ngFont(.body)
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(1)
                        if favorite {
                            NGIcon(name: .starFill, size: 12)
                                .foregroundStyle(NGColor.goldLight)
                                .accessibilityLabel("Favorit")
                        }
                        if entry.source == .ai {
                            NGBadge(text: "Schätzung")
                        }
                    }
                    Text(subtitle)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(PremiumFormat.num(entry.kcal) + " kcal")
                    .font(NGFont.fixed(15, weight: 500))
                    .foregroundStyle(NGColor.inkSoft)
            }
            .padding(.leading, 50)
            .padding(.vertical, 8)
            .frame(minHeight: NGLayout.hitTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.ngRow)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Tippen zum Ändern, lange drücken für mehr")
    }
}

/// Gewicht als Zeile: Waage, Veränderung über 30 Tage, Wert und Plus.
struct NGWeightRow: View {
    let kg: Double
    let change30: Double?
    let onOpen: () -> Void
    let onAdd: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button {
                Feedback.ng(.veryLight)
                onOpen()
            } label: {
                HStack(spacing: 12) {
                    NGRowIconTile(icon: .scale)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Gewicht")
                            .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                            .foregroundStyle(NGColor.ink)
                        if let change30 {
                            Text((change30 <= 0 ? "−" : "+") + VelaFormat.decimal(abs(change30), 1) + " kg in 30 Tagen")
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkMuted)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 6)
                    NGValueUnit(value: VelaFormat.decimal(kg, 1), unit: "kg")
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.ngRow)
            .accessibilityElement(children: .combine)
            NGRowPlus(label: "Gewicht eintragen", action: onAdd)
                .padding(.trailing, -4)
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, 12)
        .ngMaterial()
    }
}

// MARK: - Wasser

/// Becher-Umriss im 24 × 30-Raster.
private struct NGCupLine: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24, sy = rect.height / 30
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var path = Path()
        path.move(to: p(4, 4))
        path.addLine(to: p(20, 4))
        path.addLine(to: p(18.1, 25.3))
        path.addQuadCurve(to: p(16.1, 27), control: p(17.9, 27))
        path.addLine(to: p(7.9, 27))
        path.addQuadCurve(to: p(5.9, 25.3), control: p(6.1, 27))
        path.closeSubpath()
        return path
    }
}

/// Wasserstand im Becher.
private struct NGCupFill: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24, sy = rect.height / 30
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * sx, y: rect.minY + y * sy) }
        var path = Path()
        path.move(to: p(5.4, 11))
        path.addLine(to: p(18.6, 11))
        path.addLine(to: p(17.3, 25.2))
        path.addQuadCurve(to: p(15.3, 27), control: p(17.1, 27))
        path.addLine(to: p(8.7, 27))
        path.addQuadCurve(to: p(6.7, 25.2), control: p(6.9, 27))
        path.closeSubpath()
        return path
    }
}

/// Wasser: ein Glas je 250 ml. Tippen füllt das nächste, das letzte volle leert sich wieder.
struct NGWaterGlasses: View {
    let count: Int
    let goal: Int
    let glassMl: Int
    let onDrink: () -> Void
    let onUndo: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let total = max(goal, count + 1)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 20), spacing: 2), count: 10), spacing: 4) {
            ForEach(0..<total, id: \.self) { index in
                cup(index)
            }
        }
        .padding(.horizontal, -4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Wasser")
    }

    private func cup(_ index: Int) -> some View {
        let full = index < count
        let next = index == count
        let last = index == count - 1
        return Button {
            if last {
                Feedback.ng(.veryLight)
                onUndo()
            } else if index >= count {
                Feedback.ng(.light)
                onDrink()
            }
        } label: {
            ZStack {
                NGCupFill()
                    .fill(NGColor.leaf)
                    .scaleEffect(x: 1, y: full ? 1 : 0, anchor: .bottom)
                NGCupLine()
                    .stroke(full ? NGColor.leafLight : (next ? NGColor.inkSoft : NGColor.inkMuted),
                            style: StrokeStyle(lineWidth: 1.6, lineJoin: .round, dash: next ? [3, 2.4] : []))
            }
            .frame(width: 22, height: 28)
            .frame(maxWidth: .infinity)
            .frame(height: NGLayout.hitTarget)
            .contentShape(Rectangle())
            .animation(reduceMotion ? nil : NGMotion.luxe(0.52), value: full)
        }
        .buttonStyle(NGCupPressStyle())
        .accessibilityLabel(full ? (last ? "Ein Glas zurücknehmen" : NGNutritionFormat.liters((index + 1) * glassMl) + " Liter")
                                 : "Ein Glas trinken")
    }
}

private struct NGCupPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.86 : 1)
            .animation(configuration.isPressed ? .easeOut(duration: 0.1) : NGMotion.luxe(0.38), value: configuration.isPressed)
    }
}

// MARK: - Woche

struct NGWeekBarDay: Identifiable {
    enum State { case ok, under, over, today, empty, later }

    let id: String
    let label: String
    let eaten: Double
    let goal: Double
    let state: State
}

/// Woche als Balken je Tag, gemessen am Ziel des Tages (gestrichelt = 100 %); heute gestreift, über dem Ziel kupfern.
struct NGWeekBars: View {
    let days: [NGWeekBarDay]
    var height: CGFloat = 64

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    var body: some View {
        let goalY = height * 0.77
        VStack(spacing: 6) {
            ZStack(alignment: .bottom) {
                Line()
                    .stroke(NGColor.hairlineStrong, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    .frame(height: 1)
                    .offset(y: -goalY)
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(Array(days.enumerated()), id: \.element.id) { index, day in
                        bar(day, index: index, goalY: goalY)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .frame(height: height, alignment: .bottom)
            HStack(spacing: 8) {
                ForEach(days) { day in
                    Text(day.label)
                        .ngFont(.meta)
                        .foregroundStyle(day.state == .today ? NGColor.ink : NGColor.inkMuted)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Kalorien je Tag, gemessen am Ziel")
        .accessibilityValue(accessibilityText)
        .onAppear {
            guard !ready else { return }
            withAnimation(reduceMotion ? nil : NGMotion.luxe(0.9).delay(0.3)) { ready = true }
        }
    }

    @ViewBuilder
    private func bar(_ day: NGWeekBarDay, index: Int, goalY: CGFloat) -> some View {
        if day.state == .later {
            Capsule().fill(NGColor.fillSoft)
                .frame(maxWidth: 30)
                .frame(height: 4)
        } else {
            let ratio = day.goal > 0 ? day.eaten / day.goal : 0
            let barHeight = max(3, CGFloat(min(1.3, ratio)) * goalY)
            let shape = UnevenRoundedRectangle(topLeadingRadius: 7, bottomLeadingRadius: 3, bottomTrailingRadius: 3,
                                               topTrailingRadius: 7, style: .continuous)
            fill(day.state)
                .clipShape(shape)
                .frame(maxWidth: 30)
                .frame(height: barHeight)
                .scaleEffect(x: 1, y: ready ? 1 : 0, anchor: .bottom)
                .animation(reduceMotion ? nil : NGMotion.luxe(0.9).delay(Double(index) * 0.05), value: ready)
        }
    }

    @ViewBuilder
    private func fill(_ state: NGWeekBarDay.State) -> some View {
        switch state {
        case .ok: NGColor.leaf
        case .under: NGColor.leaf.opacity(0.5)
        case .over: NGColor.copper
        case .today: NGHatch(color: NGColor.leaf, gap: NGColor.leaf.opacity(0.55), stripe: 4, period: 8)
        case .empty, .later: NGColor.fillSoft
        }
    }

    private var accessibilityText: String {
        days.compactMap { day -> String? in
            switch day.state {
            case .later: return nil
            case .empty: return day.label + " nichts erfasst"
            case .today: return day.label + " heute, " + PremiumFormat.num(day.eaten) + " kcal"
            case .ok: return day.label + " im Ziel, " + PremiumFormat.num(day.eaten) + " kcal"
            case .under: return day.label + " unter dem Ziel, " + PremiumFormat.num(day.eaten) + " kcal"
            case .over: return day.label + " über dem Ziel, " + PremiumFormat.num(day.eaten) + " kcal"
            }
        }
        .joined(separator: ", ")
    }

    private struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.midY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return path
        }
    }
}

// MARK: - Fasten (E12)

/// Schmale Zeile unter Wasser, nur bei aktivem Fastenplan: Plan, Status, Starten/Beenden; Tippen öffnet die Einstellungen.
struct NGFastingRow: View {
    @ObservedObject var fasting: FastingStore
    let onSettings: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            row(now: context.date)
        }
    }

    private func row(now: Date) -> some View {
        let settings = fasting.settings
        let goal = Double(settings.fastHours) * 3600
        let since = settings.fastStart
        let elapsed = since.map { now.timeIntervalSince($0) } ?? 0
        let reached = since != nil && elapsed >= goal
        let status: String
        if since != nil {
            status = reached ? "Ziel erreicht · " + Self.duration(elapsed) : "Fastet seit " + Self.duration(elapsed)
        } else if settings.isInWindow(now) {
            status = "Essensfenster bis " + PremiumFormat.time(settings.windowEnd(after: now))
        } else {
            status = "Essensfenster ab " + WeekPlan.timeText(settings.windowStartMinutes)
        }
        return HStack(spacing: 10) {
            Button {
                Feedback.ng(.veryLight)
                onSettings()
            } label: {
                HStack(spacing: 12) {
                    NGRowIconTile(icon: .clock, active: since != nil)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Fasten " + settings.planTitle)
                            .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                            .foregroundStyle(NGColor.ink)
                        Text(status)
                            .ngFont(.meta)
                            .foregroundStyle(reached ? NGColor.leafLight : NGColor.inkMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    Spacer(minLength: 6)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.ngRow)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Fasten einstellen")
            NGTextButton(since != nil ? "Beenden" : "Starten") {
                Feedback.ng(since != nil && reached ? .success : .snap)
                if since != nil { fasting.stop() } else { fasting.start() }
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 10)
        .ngMaterial()
    }

    private static func duration(_ seconds: TimeInterval) -> String {
        let minutes = max(0, Int(seconds / 60))
        return "\(minutes / 60):" + String(format: "%02d", minutes % 60) + " h"
    }
}
