import SwiftUI

/// "Monatsbudget"-Karte: frei angelegte Kategorien (siehe `BudgetCategory`/`BudgetStore.budgetCategories`)
/// mit geplantem Betrag, visualisiert als Donut-Chart. Bewusst komplett unabhängig vom
/// "Einkaufsbudget" (`BudgetGaugeCard.store.monthlyBudget`/tatsächlich erfasste `PurchaseItem`s) – reine
/// Planungsgröße ohne jede gegenseitige Beeinflussung. Im Grundzustand eingeklappt, ganz oben im
/// Budget-&-Einkauf-Tab.
struct MonthlyBudgetCard: View {
    @ObservedObject var store: BudgetStore
    @State private var isExpanded = false

    private static let categoryColors: [Color] = [
        VelaColor.accentRecovery, VelaColor.actionPrimary, VelaColor.accentStrain,
        VelaColor.accentStrain, VelaColor.stateMid, VelaColor.stateMid,
    ]

    private func color(for index: Int) -> Color {
        Self.categoryColors[index % Self.categoryColors.count]
    }

    private static let currencyFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    private func eur(_ value: Double) -> String {
        (Self.currencyFormatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)) + " €"
    }

    private var segments: [(color: Color, fraction: Double)] {
        guard store.totalAllocated > 0 else { return [] }
        return store.budgetCategories.enumerated().map { index, category in
            (color(for: index), category.amount / store.totalAllocated)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.playful) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.budgetCategories.isEmpty ? "Noch keine Kategorien" : "\(store.budgetCategories.count) Kategorien · \(eur(store.totalAllocated)) verplant")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textTertiary)
                        Text("Monatsbudget")
                            .font(VelaFont.titleM)
                            .foregroundStyle(VelaColor.textPrimary)
                    }
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.textTertiary)
                        .rotationEffect(.degrees(isExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(VelaPlainPressStyle())

            if isExpanded {
                VStack(alignment: .leading, spacing: 18) {
                    BudgetPieChartView(
                        segments: segments,
                        centerValueText: eur(store.totalAllocated),
                        centerLabelText: "VERPLANT / MONAT"
                    )
                    .frame(height: 170)
                    .frame(maxWidth: .infinity)

                    if store.budgetCategories.isEmpty {
                        Text("Noch keine Kategorien angelegt. Leg fest, wieviel Geld monatlich wohin fließen soll.")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textTertiary)
                    } else {
                        VStack(spacing: 8) {
                            ForEach(Array(store.budgetCategories.enumerated()), id: \.element.id) { index, category in
                                CategoryRow(
                                    store: store,
                                    category: category,
                                    color: color(for: index),
                                    share: store.totalAllocated > 0 ? category.amount / store.totalAllocated : 0,
                                    weeklyText: eur(store.weeklyEquivalent(category.amount))
                                )
                                .transition(.scale(scale: 0.9).combined(with: .opacity))
                            }
                        }
                    }

                    Button {
                        withAnimation(.playful) {
                            store.addCategory()
                        }
                    } label: {
                        Text("+ Kategorie")
                            .font(VelaFont.label)
                            .foregroundStyle(VelaColor.accentRecovery)
                    }
                    .buttonStyle(VelaPlainPressStyle())
                }
                .padding(.top, 18)
                .transition(.playfulExpand)
            }
        }
        .playfulCard()
    }
}

/// Eine editierbare Kategorie-Zeile: Farbpunkt (identisch zum Pie-Chart-Segment), Name, Betrag/Monat
/// und Löschen-Button, darunter Prozentanteil am verplanten Budget + Wochenäquivalent.
private struct CategoryRow: View {
    @ObservedObject var store: BudgetStore
    let category: BudgetCategory
    let color: Color
    let share: Double
    let weeklyText: String

    @State private var amountText: String = ""
    @FocusState private var amountFieldFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)

                TextField("Kategorie", text: Binding(
                    get: { category.name },
                    set: { store.updateCategory(category, name: $0) }
                ))
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textPrimary)

                Spacer()

                HStack(spacing: 3) {
                    // Bewusst ein reines Text-Feld statt `TextField(value:format:)`: Letzteres blendet auf
                    // decimalPad automatisch einen Haken zum Bestätigen des Formats ein, der zwar den Wert
                    // übernimmt, die Tastatur aber nicht schließt (SwiftUI-Eigenheit). Mit eigenem
                    // String-State + manuellem Parsing (wie in BudgetGaugeCard) übernimmt stattdessen
                    // unsere eigene "Fertig"-Taste zuverlässig beides: Wert committen UND Tastatur schließen.
                    TextField("", text: $amountText)
                        .keyboardType(.decimalPad)
                        .focused($amountFieldFocused)
                        .multilineTextAlignment(.trailing)
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.textPrimary)
                        .frame(width: 54)
                    Text("€")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textTertiary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(VelaColor.borderDefault, lineWidth: 0.75))

                Button {
                    withAnimation(.playful) {
                        store.deleteCategory(category)
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                        .frame(width: 22, height: 22)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Kategorie löschen")
                .buttonStyle(VelaPlainPressStyle())
            }

            HStack(spacing: 5) {
                Text("\(Int((share * 100).rounded())) % vom verplanten Budget")
                Text("·")
                Text("≈ \(weeklyText) / Woche")
            }
            .font(VelaFont.caption)
            .foregroundStyle(VelaColor.textTertiary)
            .padding(.leading, 18)
        }
        .padding(12)
        .background(VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).stroke(VelaColor.dataBaseline, lineWidth: 1))
        .onAppear { amountText = plain(category.amount) }
        .onChange(of: amountFieldFocused) { _, isFocused in
            if !isFocused { commitAmount() }
        }
    }

    private func commitAmount() {
        let normalized = amountText.replacingOccurrences(of: ",", with: ".")
        if let value = Double(normalized) {
            store.updateCategory(category, amount: max(0, value))
        }
        // `category` ist ein Snapshot vom letzten Render – nach dem Commit steht der aktuelle Wert nur
        // noch live im Store, daher hier explizit zurücklesen statt `category.amount` erneut zu nutzen.
        let latest = store.budgetCategories.first(where: { $0.id == category.id })?.amount ?? category.amount
        amountText = plain(latest)
    }

    private func plain(_ value: Double) -> String {
        value.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(value)) : String(format: "%.2f", value)
    }
}

/// Donut-Chart der Kategorie-Anteile: Punkt-Sampling statt `Path.addArc` (gleiche Technik wie
/// `BudgetGaugeView`, siehe dort für die Begründung), mit kleinen Lücken zwischen den Segmenten für den
/// "Sticker"-Look. Ohne Kategorien wird ein grauer Vollring mit Platzhaltertext in der Mitte gezeigt.
private struct BudgetPieChartView: View {
    let segments: [(color: Color, fraction: Double)]
    let centerValueText: String
    let centerLabelText: String

    var body: some View {
        ZStack {
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let radius = min(size.width, size.height) / 2
                let lineWidth = radius * 0.34
                let ringRadius = radius - lineWidth / 2

                func point(angleDeg: Double, radius: CGFloat) -> CGPoint {
                    let rad = angleDeg * .pi / 180
                    return CGPoint(x: center.x + radius * CGFloat(sin(rad)), y: center.y - radius * CGFloat(cos(rad)))
                }

                func arcPath(fromDeg: Double, toDeg: Double) -> Path {
                    var path = Path()
                    let steps = max(2, Int((toDeg - fromDeg) / 4))
                    for i in 0...steps {
                        let t = Double(i) / Double(steps)
                        let p = point(angleDeg: fromDeg + (toDeg - fromDeg) * t, radius: ringRadius)
                        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                    }
                    return path
                }

                guard !segments.isEmpty else {
                    context.stroke(arcPath(fromDeg: 0, toDeg: 359.999), with: .color(VelaColor.borderDefault), style: StrokeStyle(lineWidth: lineWidth))
                    return
                }

                let gap = 2.5
                var start = 0.0
                for segment in segments {
                    let sweep = segment.fraction * 360
                    let end = start + sweep
                    if sweep > gap {
                        context.stroke(arcPath(fromDeg: start + gap / 2, toDeg: end - gap / 2), with: .color(segment.color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    } else if sweep > 0 {
                        context.stroke(arcPath(fromDeg: start, toDeg: end), with: .color(segment.color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    }
                    start = end
                }
            }

            VStack(spacing: 2) {
                Text(centerValueText)
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textPrimary)
                Text(centerLabelText)
                    .font(VelaFont.micro)
                    .tracking(0.3)
                    .foregroundStyle(VelaColor.textTertiary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: 100)
        }
    }
}

#Preview {
    MonthlyBudgetCard(store: BudgetStore())
        .padding()
        .background(VelaColor.bgBase)
}
