import SwiftUI

// Nachtgold · Seiten der Ernährung (bundle.js `MealPage`, `NutrientsPage`, `HistoryPage`, `WeightForm`): Mahlzeit,
// Nährwerte und Verlauf zoomen aus ihrer Zeile im Tab; „Gewicht eintragen“ ist ein kleines Fenster von unten.

// MARK: - Bausteine

/// Kopfzahl einer Seite: große Zahl mit Einheit, darunter ein Satz (links bündig).
struct NGNutritionHero: View {
    let value: String
    let unit: String
    var lead: String?
    var style: NGTextStyle = .numeralXL

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .ngFont(style)
                    .foregroundStyle(NGColor.ink)
                    .contentTransition(.numericText())
                Text(unit)
                    .font(NGFont.fixed(26, weight: 400, tabular: false))
                    .foregroundStyle(NGColor.inkMuted)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.leading, -5)
            if let lead {
                Text(lead)
                    .font(Font(NGFont.uiFont(size: NGFont.size(.headline), weight: 400, tabular: true)))
                    .lineSpacing(4)
                    .foregroundStyle(NGColor.inkBody)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Karte mit Abschnittstitel und optionaler Aktion rechts.
struct NGNutritionCard<Content: View>: View {
    let title: String
    var detail: String?
    var action: (title: String, run: () -> Void)?
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: NGSpace.s) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .ngFont(.sectionTitle)
                    .foregroundStyle(NGColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if let detail {
                    Text(detail)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                }
                if let action {
                    NGTextButton(action.title, action: action.run)
                }
            }
            .frame(minHeight: 28)
            content()
        }
        .padding(NGSpace.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ngMaterial()
    }
}

/// Makro-Anteil nach Kalorien als gestapelte Leiste, darunter Gramm und Prozent.
struct NGMacroSplit: View {
    let protein: Double
    let carbs: Double
    let fat: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ready = false

    private var parts: [(label: String, grams: Double, kcal: Double, color: Color)] {
        [
            (label: "Eiweiß", grams: protein, kcal: protein * 4, color: NGColor.macroProtein),
            (label: "Kohlenhydrate", grams: carbs, kcal: carbs * 4, color: NGColor.macroCarbs),
            (label: "Fett", grams: fat, kcal: fat * 9, color: NGColor.macroFat)
        ]
    }

    var body: some View {
        let items = parts
        let sum = max(1, items.reduce(0) { $0 + $1.kcal })
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { proxy in
                let width = max(0, proxy.size.width - 4)
                HStack(spacing: 2) {
                    ForEach(Array(items.enumerated()), id: \.offset) { item in
                        Rectangle()
                            .fill(item.element.color)
                            .frame(width: width * CGFloat(item.element.kcal / sum))
                    }
                }
                .clipShape(Capsule(style: .continuous))
                .scaleEffect(x: ready ? 1 : 0, y: 1, anchor: .leading)
            }
            .frame(height: 10)
            HStack(alignment: .top, spacing: 10) {
                ForEach(Array(items.enumerated()), id: \.offset) { item in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Circle().fill(item.element.color).frame(width: 7, height: 7)
                            Text(item.element.label)
                                .ngFont(.meta)
                                .foregroundStyle(NGColor.inkMuted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text(PremiumFormat.num(item.element.grams) + " g")
                                .font(NGFont.fixed(16, weight: 600))
                                .foregroundStyle(NGColor.ink)
                            Text(" · \(Int((item.element.kcal / sum * 100).rounded())) %")
                                .font(NGFont.fixed(13, weight: 500))
                                .foregroundStyle(NGColor.inkMuted)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .onAppear {
            guard !ready else { return }
            withAnimation(reduceMotion ? nil : NGMotion.luxe(1).delay(0.3)) { ready = true }
        }
    }
}

/// Zeile „Name · Wert / Ziel“ mit Leiste; für Makros und weitere Nährwerte.
struct NGNutrientRow: View {
    let label: String
    let value: String
    let goalText: String
    let share: Double
    var tone: Color = NGColor.inkSoft
    var valueTone: Color = NGColor.ink
    var thick = false
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                    .font(Font(NGFont.uiFont(size: NGFont.size(.body), weight: 600, tabular: false)))
                    .foregroundStyle(NGColor.ink)
                Spacer(minLength: 8)
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(value)
                        .font(NGFont.fixed(16, weight: 600))
                        .foregroundStyle(valueTone)
                    Text(goalText)
                        .font(NGFont.fixed(13, weight: 500))
                        .foregroundStyle(NGColor.inkMuted)
                }
                .lineLimit(1)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(NGColor.fillSoft)
                    Capsule().fill(tone).frame(width: proxy.size.width * CGFloat(min(1, max(0, share))))
                }
            }
            .frame(height: thick ? 6 : 4)
            if let note {
                Text(note)
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

/// Verweis-Zeile in einer Karte („Als Gericht sichern“, „Ziele ändern“); `danger` färbt rot (Leeren).
struct NGNutritionLinkRow: View {
    let title: String
    let icon: NGIconName
    var danger = false
    let action: () -> Void

    var body: some View {
        Button {
            Feedback.ng(.veryLight)
            action()
        } label: {
            HStack {
                Text(title)
                    .font(Font(NGFont.uiFont(size: NGFont.size(.body), weight: 600, tabular: false)))
                Spacer()
                NGIcon(name: icon, size: 16)
            }
            .foregroundStyle(danger ? NGColor.alertLight : NGColor.ink)
            .padding(.vertical, 14)
            .frame(minHeight: NGLayout.hitTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.ngRow)
    }
}

/// Eintrag ändern: Portion (bzw. Schnell erfasst) im eigenen Blatt.
struct NGFoodEntryEditor: View {
    @ObservedObject var store: NutritionStore
    let entry: FoodEntry
    let targets: NutritionTargets
    let onDone: () -> Void

    var body: some View {
        if let food = store.food(entry.foodId) ?? Self.fallbackFood(entry) {
            FoodDetailView(
                store: store, food: food, day: entry.day, targets: targets, entry: entry, initialMeal: entry.meal,
                onDone: { _ in onDone() },
                onBack: { onDone() }
            )
        } else {
            QuickAddView(store: store, day: entry.day, meal: entry.meal, entry: entry) {
                onDone()
            } onBack: {
                onDone()
            }
        }
    }

    /// Lebensmittel nicht mehr bekannt (z. B. KI-Schätzung) → aus dem Eintrag zurückrechnen.
    static func fallbackFood(_ entry: FoodEntry) -> FoodItem? {
        guard entry.grams > 0, entry.source != .quick else { return nil }
        let factor = 100 / entry.grams
        let isLiquid = entry.unit == "ml"
        var units: [FoodUnit] = []
        if entry.unit != "g", entry.unit != "ml", entry.amount > 0 {
            units = [FoodUnit(name: entry.unit, grams: entry.grams / entry.amount)]
        }
        return FoodItem(
            id: entry.foodId ?? "custom:" + entry.id.uuidString, name: entry.name, brand: entry.brand, source: entry.source,
            kcal: entry.kcal * factor, protein: entry.protein * factor, carbs: entry.carbs * factor, fat: entry.fat * factor,
            fiber: entry.fiber.map { $0 * factor }, sugar: entry.sugar.map { $0 * factor },
            satFat: entry.satFat.map { $0 * factor }, salt: entry.salt.map { $0 * factor },
            units: units, isLiquid: isLiquid
        )
    }

    /// Menge bzw. Herkunft eines Eintrags für die Zeile.
    static func subtitle(_ entry: FoodEntry) -> String {
        guard entry.source == .quick else { return entry.amountText }
        if entry.imported == true { return "frühere Ernährungs-App" }
        if entry.protein + entry.carbs + entry.fat > 0 {
            return "P \(NutritionFormat.grams(entry.protein)) · K \(NutritionFormat.grams(entry.carbs)) · F \(NutritionFormat.grams(entry.fat))"
        }
        return "Schnell erfasst"
    }
}

enum NGNutritionUndo {
    /// Bestätigung nach dem Erfassen: „„Skyr“ hinzugefügt“ bzw. „3 Einträge in Mittagessen“ mit „Rückgängig“.
    @MainActor
    static func added(_ entries: [FoodEntry], store: NutritionStore) -> NGToastData? {
        guard let first = entries.first else { return nil }
        var text = entries.count == 1 ? "„\(first.name)“ hinzugefügt" : "\(entries.count) Einträge hinzugefügt"
        let meals = Set(entries.map(\.meal))
        if entries.count > 1, meals.count == 1 { text = "\(entries.count) Einträge in \(store.meal(first.meal).name)" }
        let ids = entries.map(\.id)
        return NGToastData(text: text, icon: .check, tone: .leaf, actionTitle: "Rückgängig") {
            for id in ids { _ = store.delete(id) }
            Feedback.ng(.veryLight)
        }
    }
}

enum NGNutritionDay {
    /// „Heute“, „Gestern“ bzw. „Mo, 28. Sep“.
    static func label(_ day: String) -> String {
        let todayKey = NutritionStore.dayKey(for: Date())
        guard let date = CheckInDay.date(day), let today = CheckInDay.date(todayKey) else { return "Heute" }
        let diff = Calendar.current.dateComponents([.day], from: date, to: today).day ?? 0
        if diff == 0 { return "Heute" }
        if diff == 1 { return "Gestern" }
        return "\(PremiumFormat.weekdayShort(date)), \(PremiumFormat.dayMonth(date))"
    }
}

// MARK: - Mahlzeit

/// Eine Mahlzeit: Kalorien, Anteil am Tag, Makros, Einträge ändern oder entfernen, hinzufügen, als Gericht sichern,
/// auf heute kopieren (vergangene Tage) und leeren mit Rückfrage.
struct NGMealPage: View {
    @ObservedObject var store: NutritionStore
    @ObservedObject var goals: NutritionGoals
    let day: String
    let mealID: Int
    let onClose: () -> Void

    @State private var capturing = false
    @State private var editing: FoodEntry?
    @State private var saving = false
    @State private var savingName = ""
    @State private var confirmClear = false
    @State private var copiedNote: String?
    @State private var toast: NGToastData?

    private var todayKey: String { NutritionStore.dayKey(for: Date()) }
    private var meal: MealConfig? { store.meals.first { $0.id == mealID } }
    private var entries: [FoodEntry] { store.entries(on: day, meal: mealID) }
    private var targets: NutritionTargets { goals.targets(on: day) }

    var body: some View {
        let list = entries
        let total = NutritionTotals.sum(list)
        let name = meal?.name ?? "Mahlzeit"
        var kicker = NGNutritionDay.label(day)
        if let first = list.first { kicker += " · " + PremiumFormat.time(first.ts) }
        return NGAreaPage(kicker: kicker, title: name, onClose: onClose) { _ in
            VStack(alignment: .leading, spacing: NGSpace.m) {
                if !list.isEmpty {
                    let share = targets.kcal > 0 ? Int((total.kcal / targets.kcal * 100).rounded()) : 0
                    NGNutritionHero(value: PremiumFormat.num(total.kcal), unit: "kcal",
                                    lead: "\(PremiumFormat.num(total.protein)) g Eiweiß · \(share) % vom Tagesziel")
                    NGNutritionCard(title: "Makros") {
                        NGMacroSplit(protein: total.protein, carbs: total.carbs, fat: total.fat)
                    }
                }
                entriesCard(list, name: name)
                NGGoldButton(title: "Hinzufügen", icon: .plus) { capturing = true }
                if !list.isEmpty {
                    links(list, name: name)
                }
                if let copiedNote {
                    Text(copiedNote)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.leafLight)
                        .frame(maxWidth: .infinity)
                }
            }
        } rest: {
            EmptyView()
        }
        .ngToast($toast, bottom: NGSpace.l)
        .sheet(isPresented: $capturing) {
            FoodCaptureView(store: store, day: day, targets: targets, initialMeal: mealID,
                            onClose: { capturing = false }, onFinished: { toast = NGNutritionUndo.added($0, store: store) })
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $editing) { entry in
            NGFoodEntryEditor(store: store, entry: entry, targets: targets) { editing = nil }
                .presentationDragIndicator(.visible)
        }
        .alert("Als Gericht sichern", isPresented: $saving) {
            TextField("Name", text: $savingName)
            Button("Sichern") {
                let title = savingName.trimmed.isEmpty ? name : savingName.trimmed
                store.saveMeal(name: title, entries: entries)
                Feedback.ng(.success)
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Unter „Meine Gerichte“ beim Erfassen trägst du es mit einem Tipp wieder ein.")
        }
        .confirmationDialog("\(name) leeren?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("\(name) leeren", role: .destructive) {
                _ = store.deleteAll(day: day, meal: mealID)
                Feedback.ng(.snap)
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text(list.count == 1 ? "Der Eintrag wird entfernt." : "Alle \(list.count) Einträge werden entfernt.")
        }
    }

    private func entriesCard(_ list: [FoodEntry], name: String) -> some View {
        NGNutritionCard(title: list.count == 1 ? "1 Eintrag" : "\(list.count) Einträge") {
            if list.isEmpty {
                VStack(spacing: 8) {
                    NGIcon(name: meal?.ngIcon ?? .apple, size: 22)
                        .foregroundStyle(NGColor.inkMuted)
                    Text("Noch nichts erfasst")
                        .ngFont(.headline)
                        .foregroundStyle(NGColor.ink)
                    Text("Mit Foto, Barcode oder Suche hinzufügen.")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(list.enumerated()), id: \.element.id) { index, entry in
                        if index > 0 {
                            Rectangle().fill(NGColor.hairline).frame(height: 0.5)
                        }
                        foodRow(entry)
                    }
                }
            }
        }
    }

    private func foodRow(_ entry: FoodEntry) -> some View {
        Button {
            Feedback.ng(.veryLight)
            editing = entry
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(entry.name)
                            .font(Font(NGFont.uiFont(size: 16, weight: 600, tabular: false)))
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(1)
                        if entry.source == .ai {
                            NGBadge(text: "Schätzung")
                        }
                    }
                    Text(NGFoodEntryEditor.subtitle(entry) + (entry.source == .ai ? " · per Foto" : ""))
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                NGValueUnit(value: PremiumFormat.num(entry.kcal), unit: "kcal")
            }
            .padding(.vertical, 10)
            .frame(minHeight: NGLayout.hitTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.ngRow)
        .accessibilityHint("Tippen zum Ändern")
        .contextMenu {
            Menu {
                ForEach(store.meals.filter { $0.id != entry.meal }) { option in
                    Button(option.name) {
                        withAnimation(NGMotion.luxe(0.4)) { store.move(entry.id, to: option.id) }
                        Feedback.ng(.veryLight)
                    }
                }
            } label: {
                Label("Verschieben nach …", systemImage: "arrow.left.arrow.right")
            }
            Button(role: .destructive) {
                withAnimation(NGMotion.luxe(0.4)) { _ = store.delete(entry.id) }
                Feedback.ng(.snap)
            } label: {
                Label("Entfernen", systemImage: "trash")
            }
        }
    }

    private func links(_ list: [FoodEntry], name: String) -> some View {
        let canSave = list.count >= 2 && !list.contains { $0.source == .quick }
        return VStack(spacing: 0) {
            if canSave {
                NGNutritionLinkRow(title: "Als Gericht sichern", icon: .bookmark) {
                    savingName = "\(name) \(CheckInDay.date(day).map { PremiumFormat.dayMonth($0) } ?? "")"
                    saving = true
                }
            }
            if day < todayKey {
                NGNutritionLinkRow(title: "Auf heute kopieren", icon: .copy) {
                    let count = store.copy(from: day, meal: mealID, to: todayKey, meal: mealID)
                    guard count > 0 else { return }
                    Feedback.ng(.success)
                    withAnimation(NGMotion.luxe(0.4)) {
                        copiedNote = count == 1 ? "1 Eintrag auf heute kopiert" : "\(count) Einträge auf heute kopiert"
                    }
                }
            }
            NGNutritionLinkRow(title: "\(name) leeren", icon: .trash, danger: true) { confirmClear = true }
        }
        .padding(.horizontal, NGSpace.l)
        .padding(.vertical, 4)
        .ngMaterial()
    }
}

// MARK: - Nährwerte

/// Nährwerte eines Tages: Eiweiß vorn, Makros mit Anteil an den Kalorien, Ballaststoffe, Zucker, gesättigte Fette,
/// Salz und Wasser gegen Richtwerte; aufklappbar, wie die Ziele entstehen.
struct NGNutrientsPage: View {
    @ObservedObject var store: NutritionStore
    @ObservedObject var goals: NutritionGoals
    @ObservedObject var water: WaterStore
    let day: String
    let onGoals: () -> Void
    let onClose: () -> Void

    private var isToday: Bool { day == NutritionStore.dayKey(for: Date()) }

    var body: some View {
        let totals = store.totals(on: day)
        let targets = goals.targets(on: day)
        let left = max(0, targets.protein - totals.protein)
        var lead: String
        if isToday {
            lead = left >= 1 ? "Von \(PremiumFormat.num(targets.protein)) g. Noch \(PremiumFormat.num(left)) g bis zum Ziel."
                             : "Ziel von \(PremiumFormat.num(targets.protein)) g erreicht."
        } else {
            lead = totals.protein >= targets.protein * 0.9 ? "Ziel von \(PremiumFormat.num(targets.protein)) g erreicht."
                                                           : "Ziel war \(PremiumFormat.num(targets.protein)) g."
        }
        if store.entries(on: day).isEmpty { lead = "Für diesen Tag ist nichts erfasst." }
        return NGAreaPage(kicker: NGNutritionDay.label(day), title: "Nährwerte",
                          foot: "Werte aus der Lebensmitteldatenbank · Richtwerte der DGE", onClose: onClose) { _ in
            VStack(alignment: .leading, spacing: NGSpace.m) {
                NGNutritionHero(value: PremiumFormat.num(totals.protein), unit: "g Eiweiß", lead: lead)
                NGNutritionCard(title: "Makros") {
                    macroRows(totals, targets: targets)
                }
                NGNutritionCard(title: "Weitere Nährwerte") {
                    moreRows(totals, targets: targets)
                }
                NGDisclosure("So entstehen deine Ziele") {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Bei \(PremiumFormat.num(targets.kcal)) kcal ergibt das \(PremiumFormat.num(targets.protein)) g Eiweiß, "
                             + "\(PremiumFormat.num(targets.carbs)) g Kohlenhydrate und \(PremiumFormat.num(targets.fat)) g Fett. "
                             + "Eiweiß und Fett richten sich nach deinem Gewicht, die Kohlenhydrate füllen den Rest.")
                        Text("Zucker, Salz und gesättigte Fette sind Obergrenzen nach den Empfehlungen der DGE, Ballaststoffe und Wasser Mindestmengen.")
                    }
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                }
                .padding(.horizontal, NGSpace.l)
                .padding(.vertical, 6)
                .ngMaterial()
                NGNutritionLinkRow(title: "Ziele ändern", icon: .chevron, action: onGoals)
                    .padding(.horizontal, NGSpace.l)
                    .ngMaterial()
            }
        } rest: {
            EmptyView()
        }
    }

    private func macroRows(_ totals: NutritionTotals, targets: NutritionTargets) -> some View {
        let kcal = max(1, totals.protein * 4 + totals.carbs * 4 + totals.fat * 9)
        let rows: [(label: String, value: Double, goal: Double, kcal: Double, color: Color)] = [
            (label: "Eiweiß", value: totals.protein, goal: targets.protein, kcal: 4, color: NGColor.macroProtein),
            (label: "Kohlenhydrate", value: totals.carbs, goal: targets.carbs, kcal: 4, color: NGColor.macroCarbs),
            (label: "Fett", value: totals.fat, goal: targets.fat, kcal: 9, color: NGColor.macroFat)
        ]
        return VStack(spacing: 4) {
            ForEach(Array(rows.enumerated()), id: \.offset) { item in
                let row = item.element
                let goal = max(row.goal, 1)
                let over = row.value > goal * 1.1
                let percent = Int((row.value * row.kcal / kcal * 100).rounded())
                let rest = row.value >= goal ? "Ziel erreicht" : "noch \(PremiumFormat.num(goal - row.value)) g"
                NGNutrientRow(label: row.label, value: PremiumFormat.num(row.value),
                              goalText: " / \(PremiumFormat.num(row.goal)) g", share: row.value / goal,
                              tone: over ? NGColor.copper : row.color, valueTone: over ? NGColor.copperLight : NGColor.ink,
                              thick: true, note: "\(percent) % der Kalorien · \(rest)")
            }
        }
    }

    private func moreRows(_ totals: NutritionTotals, targets: NutritionTargets) -> some View {
        let satMax = (targets.kcal * 0.1 / 9).rounded()
        let liters = Double(water.ml(on: day)) / 1000
        let waterGoal = Double(water.goalMl) / 1000
        let rows: [(label: String, value: Double, goal: Double, minimum: Bool, unit: String, decimals: Int)] = [
            (label: "Ballaststoffe", value: totals.fiber, goal: targets.fiber, minimum: true, unit: "g", decimals: 0),
            (label: "Zucker", value: totals.sugar, goal: targets.sugarMax, minimum: false, unit: "g", decimals: 0),
            (label: "Gesättigte Fettsäuren", value: totals.satFat, goal: satMax, minimum: false, unit: "g", decimals: 0),
            (label: "Salz", value: totals.salt, goal: targets.salt, minimum: false, unit: "g", decimals: 1),
            (label: "Wasser", value: liters, goal: waterGoal, minimum: true, unit: "l", decimals: 1)
        ]
        return VStack(spacing: 4) {
            ForEach(Array(rows.enumerated()), id: \.offset) { item in
                let row = item.element
                let share = row.goal > 0 ? row.value / row.goal : 0
                let bad = !row.minimum && share > 1
                let good = row.minimum && share >= 1
                NGNutrientRow(label: row.label, value: Self.number(row.value, row.decimals),
                              goalText: (row.minimum ? " / mind. " : " / höchstens ") + Self.number(row.goal, row.decimals) + " " + row.unit,
                              share: share, tone: Self.tone(bad: bad, good: good), valueTone: bad ? NGColor.copperLight : NGColor.ink)
            }
        }
    }

    private static func tone(bad: Bool, good: Bool) -> Color {
        if bad { return NGColor.copper }
        if good { return NGColor.leaf }
        return NGColor.inkSoft
    }

    private static func number(_ value: Double, _ decimals: Int) -> String {
        decimals == 0 ? PremiumFormat.num(value) : VelaFormat.decimal(value, decimals)
    }
}

// MARK: - Verlauf

/// Verlauf: 1 Woche, 4 Wochen, 3 Monate – Ø Kalorien, Tage im Ziel, Balken je Tag, Makros im Schnitt, Gewicht,
/// Wasser, der aus Essen und Gewicht errechnete Verbrauch und die größten Kalorienquellen. Ohne den laufenden Tag.
struct NGNutritionHistoryPage: View {
    @ObservedObject var store: NutritionStore
    @ObservedObject var goals: NutritionGoals
    @ObservedObject var water: WaterStore
    let recoveryHistory: [RecoveryMetrics]
    let lastWeightKg: Double?
    let onSaveWeight: (Double, Date) async -> Void
    let onClose: () -> Void

    enum Period: Int, CaseIterable {
        case week = 7, month = 28, quarter = 89

        var label: String {
            switch self {
            case .week: return "1 W"
            case .month: return "4 W"
            case .quarter: return "3 M"
            }
        }

        var phrase: String {
            switch self {
            case .week: return "diese Woche"
            case .month: return "in 4 Wochen"
            case .quarter: return "in 3 Monaten"
            }
        }
    }

    private struct Day {
        let key: String
        let date: Date
        let totals: NutritionTotals
        let goal: Double
        let tracked: Bool
        let state: NGWeekBarDay.State
    }

    @State private var period: Period = .month
    @State private var weighing = false

    private var todayKey: String { NutritionStore.dayKey(for: Date()) }

    /// Tage des Zeitraums: für „1 W“ die laufende Woche ab Montag (heute ohne Wertung), sonst die Tage vor heute.
    private var days: [Day] {
        guard let today = CheckInDay.date(todayKey) else { return [] }
        let calendar = Calendar.current
        var dates: [Date] = []
        if period == .week {
            let sinceMonday = (calendar.component(.weekday, from: today) + 5) % 7
            guard let monday = calendar.date(byAdding: .day, value: -sinceMonday, to: today) else { return [] }
            dates = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: monday) }
        } else {
            dates = (1...period.rawValue).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        }
        return dates.map { date in
            let key = CheckInDay.key(date)
            let totals = store.totals(on: key)
            let goal = goals.targets(on: key).kcal
            let tracked = !store.entries(on: key).isEmpty
            var state = NGWeekBarDay.State.ok
            if key > todayKey {
                state = .later
            } else if key == todayKey {
                state = .today
            } else if !tracked {
                state = .empty
            } else if goal > 0 {
                let ratio = totals.kcal / goal
                state = ratio > 1.1 ? .over : (ratio < 0.9 ? .under : .ok)
            }
            return Day(key: key, date: date, totals: totals, goal: goal, tracked: tracked, state: state)
        }
    }

    var body: some View {
        let list = days
        let done = list.filter { $0.tracked && $0.key < todayKey }
        let average = done.isEmpty ? 0 : done.reduce(0) { $0 + $1.totals.kcal } / Double(done.count)
        let averageGoal = done.isEmpty ? 0 : done.reduce(0) { $0 + $1.goal } / Double(done.count)
        let inGoal = done.filter { $0.state == .ok }.count
        return NGAreaPage(kicker: "Ernährung", title: "Verlauf",
                          foot: "Ohne den laufenden Tag · Gewicht aus Apple Health und eigenen Einträgen", onClose: onClose) { _ in
            VStack(alignment: .leading, spacing: NGSpace.m) {
                NGSegmented(options: Period.allCases.map { (value: $0, label: $0.label) }, selection: $period,
                            accessibilityLabel: "Zeitraum")
                NGNutritionHero(value: PremiumFormat.num(average), unit: "kcal",
                                lead: "Ø am Tag · im Ziel an \(inGoal) von \(done.count) Tagen")
                NGNutritionCard(title: "Kalorien je Tag", detail: done.isEmpty ? nil : "Ziel Ø " + PremiumFormat.num(averageGoal)) {
                    bars(list)
                }
                NGNutritionCard(title: "Makros im Schnitt") {
                    if done.isEmpty {
                        emptyText
                    } else {
                        let count = Double(done.count)
                        NGMacroSplit(protein: done.reduce(0) { $0 + $1.totals.protein } / count,
                                     carbs: done.reduce(0) { $0 + $1.totals.carbs } / count,
                                     fat: done.reduce(0) { $0 + $1.totals.fat } / count)
                            .id(period)
                    }
                }
                weightCard
                waterCard(list)
                expenditureCard
                sourcesCard(list)
            }
        } rest: {
            EmptyView()
        }
        .sheet(isPresented: $weighing) {
            NGWeightForm(lastKg: lastWeightKg, onSave: onSaveWeight) { weighing = false }
                .presentationDetents([.medium])
        }
    }

    private var emptyText: some View {
        Text("Noch kein ganzer Tag erfasst.")
            .ngFont(.meta)
            .foregroundStyle(NGColor.inkMuted)
    }

    private func bars(_ list: [Day]) -> some View {
        let items = list.map { day in
            NGWeekBarDay(id: day.key, label: PremiumFormat.weekdayShort(day.date), eaten: day.totals.kcal,
                         goal: day.goal, state: day.state)
        }
        var ends: (start: String, end: String)?
        if period != .week, let first = list.first, let last = list.last {
            ends = (start: PremiumFormat.dayMonth(first.date), end: PremiumFormat.dayMonth(last.date))
        }
        return NGWeekBars(days: items, height: 96, ends: ends)
            .id(period)
            .padding(.top, 8)
    }

    private var weightCard: some View {
        let points = WeightTrend.series(recoveryHistory)
        let start = Calendar.current.date(byAdding: .day, value: -period.rawValue, to: Calendar.current.startOfDay(for: Date())) ?? Date()
        let window = points.filter { $0.date >= start }
        return NGNutritionCard(title: "Gewicht", action: (title: "Eintragen", run: { weighing = true })) {
            if let last = window.last, let first = window.first {
                let delta = last.trend - first.trend
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(VelaFormat.decimal(last.actual ?? last.trend, 1))
                            .ngFont(.metricL)
                            .foregroundStyle(NGColor.ink)
                        Text("kg")
                            .font(NGFont.fixed(15, weight: 500))
                            .foregroundStyle(NGColor.inkMuted)
                    }
                    Text((delta <= 0 ? "−" : "+") + VelaFormat.decimal(abs(delta), 1) + " kg " + period.phrase)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                }
                if window.count >= 2 {
                    NGTrendChart(values: window.map(\.trend), tone: .leaf, height: 120,
                                 accessibilityText: "Trendgewicht " + period.phrase)
                        .id(period)
                }
            } else {
                Text("Noch kein Gewicht in diesem Zeitraum.")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
        }
    }

    private func waterCard(_ list: [Day]) -> some View {
        let past = list.filter { $0.key < todayKey }
        let amounts = past.map { water.ml(on: $0.key) }
        let tracked = amounts.filter { $0 > 0 }
        let average = tracked.isEmpty ? 0 : Double(tracked.reduce(0, +)) / Double(tracked.count) / 1000
        let reached = amounts.filter { $0 >= water.goalMl }.count
        return NGNutritionCard(title: "Wasser") {
            NGKeyStats(items: [
                NGKeyStat(label: "Ø am Tag", value: VelaFormat.decimal(average, 1), unit: "l"),
                NGKeyStat(label: "Ziel erreicht", value: "\(reached) von \(past.count)", unit: "Tagen")
            ])
        }
    }

    /// Verbrauch aus Essen und Gewichtstrend der letzten 14 Tage (Smart-Anpassung).
    private var expenditureCard: some View {
        let today = Calendar.current.startOfDay(for: Date())
        let estimate = goals.estimate(endingBefore: today)
        let value = estimate.value ?? (goals.settings.smartAdjust ? goals.settings.learnedExpenditure : nil)
        var sentence: String
        if goals.settings.smartAdjust, let note = goals.settings.adjustmentNote, value != nil {
            sentence = note
        } else if estimate.value == nil {
            sentence = "Für eine Berechnung brauche ich in 14 Tagen mindestens 10 erfasste Tage und 6 Gewichtsmessungen – "
                + "bisher \(estimate.trackedDays) und \(estimate.weighIns)."
        } else {
            sentence = "Nach deinem Essen und dem Gewichtstrend liegt dein Verbrauch bei etwa \(PremiumFormat.num(value ?? 0)) kcal am Tag."
        }
        sentence = sentence.replacingOccurrences(of: "**", with: "")
        return NGNutritionCard(title: "Dein Verbrauch") {
            if let value {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    NGValueUnit(value: PremiumFormat.num((value / 10).rounded() * 10), unit: "kcal am Tag")
                    if let plan = goals.plan {
                        Text("berechnet waren \(PremiumFormat.num(plan.computedExpenditure))")
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkMuted)
                    }
                }
            }
            Text(sentence)
                .ngFont(.body)
                .foregroundStyle(NGColor.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func sourcesCard(_ list: [Day]) -> some View {
        var sums: [String: (name: String, kcal: Double)] = [:]
        var total = 0.0
        for day in list where day.key < todayKey {
            for entry in store.entries(on: day.key) where entry.imported != true {
                let key = entry.foodId ?? entry.name.lowercased()
                sums[key, default: (name: entry.name, kcal: 0)].kcal += entry.kcal
                total += entry.kcal
            }
        }
        let top = Array(sums.values.sorted { $0.kcal > $1.kcal }.prefix(5))
        return NGNutritionCard(title: "Größte Kalorienquellen") {
            if top.isEmpty {
                emptyText
            }
            VStack(spacing: 0) {
                ForEach(Array(top.enumerated()), id: \.offset) { index, item in
                    if index > 0 {
                        Rectangle().fill(NGColor.hairline).frame(height: 0.5)
                    }
                    HStack(spacing: 12) {
                        Text("\(index + 1)")
                            .font(NGFont.fixed(13, weight: 600))
                            .foregroundStyle(NGColor.inkMuted)
                            .frame(width: 16)
                        Text(item.name)
                            .ngFont(.body)
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(2)
                        Spacer(minLength: 8)
                        Text("\(PremiumFormat.num(item.kcal)) kcal")
                            .font(NGFont.fixed(15, weight: 500))
                            .foregroundStyle(NGColor.inkSoft)
                        Text("\(Int((item.kcal / max(total, 1) * 100).rounded())) %")
                            .font(NGFont.fixed(13, weight: 500))
                            .foregroundStyle(NGColor.inkMuted)
                            .frame(width: 40, alignment: .trailing)
                    }
                    .padding(.vertical, 10)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

// MARK: - Gewicht eintragen

/// Fenster „Gewicht“: heute oder gestern, Menge in 0,1-kg-Schritten (halten wiederholt), goldenes „Eintragen“.
struct NGWeightForm: View {
    let lastKg: Double?
    let onSave: (Double, Date) async -> Void
    let onClose: () -> Void

    private enum When: Hashable { case today, yesterday }

    @State private var kg: Double
    @State private var when: When = .today
    @State private var saving = false

    init(lastKg: Double?, onSave: @escaping (Double, Date) async -> Void, onClose: @escaping () -> Void) {
        self.lastKg = lastKg
        self.onSave = onSave
        self.onClose = onClose
        _kg = State(initialValue: ((lastKg ?? 75) * 10).rounded() / 10)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: NGSpace.m) {
            NGWindowHead(title: "Gewicht", small: true, onClose: onClose)
            NGSegmented(options: [(value: When.today, label: "Heute"), (value: When.yesterday, label: "Gestern")],
                        selection: $when, accessibilityLabel: "Tag")
            VStack(spacing: 10) {
                NGStepper(accessibilityName: "Gewicht", canDecrement: kg > 30, canIncrement: kg < 250) { direction in
                    kg = ((kg + Double(direction) * 0.1) * 10).rounded() / 10
                    Feedback.ng(.veryLight)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(VelaFormat.decimal(kg, 1))
                            .ngFont(.numeralL)
                            .foregroundStyle(NGColor.ink)
                            .contentTransition(.numericText())
                        Text("kg")
                            .font(NGFont.fixed(26, weight: 400, tabular: false))
                            .foregroundStyle(NGColor.inkMuted)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(VelaFormat.decimal(kg, 1) + " Kilogramm")
                }
                Text((lastKg.map { "Zuletzt " + VelaFormat.decimal($0, 1) + " kg · " } ?? "") + "am besten morgens vor dem Frühstück")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                    .multilineTextAlignment(.center)
            }
            .padding(NGSpace.l)
            .frame(maxWidth: .infinity)
            .ngMaterial()
            Spacer(minLength: 0)
            NGGoldButton(title: saving ? "Wird eingetragen …" : "Eintragen") {
                guard !saving else { return }
                saving = true
                let value = kg
                var date = Date()
                if when == .yesterday {
                    let calendar = Calendar.current
                    let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: date)) ?? date
                    date = calendar.date(byAdding: .hour, value: 8, to: yesterday) ?? yesterday
                }
                let target = date
                Task {
                    await onSave(value, target)
                    saving = false
                    Feedback.ng(.success)
                    onClose()
                }
            }
        }
        .padding(.horizontal, NGLayout.margin)
        .padding(.top, NGSpace.l)
        .padding(.bottom, NGSpace.s)
        .ngSheetBackground()
    }
}

// MARK: - Fenster

/// Gerüst der Ernährungs-Fenster: Leaf-Plasma, scrollender Inhalt, unten eine Leiste mit der goldenen Aktion.
struct NGNutritionWindow<Content: View, Dock: View>: View {
    @ViewBuilder var content: () -> Content
    @ViewBuilder var dock: () -> Dock

    var body: some View {
        ZStack(alignment: .bottom) {
            NGTrainingBackdrop(tone: .leaf)
            ScrollView {
                VStack(alignment: .leading, spacing: NGSpace.m) {
                    content()
                }
                .padding(.horizontal, NGLayout.margin)
                .padding(.top, NGSpace.l)
                .padding(.bottom, 130)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            dock()
                .padding(.horizontal, NGLayout.margin)
                .padding(.top, 28)
                .padding(.bottom, NGSpace.s)
                .background(
                    LinearGradient(colors: [NGColor.ground.opacity(0), NGColor.ground.opacity(0.92), NGColor.ground],
                                   startPoint: .top, endPoint: .bottom)
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                )
        }
    }
}

/// Eingabefeld im Nachtgold-Stil mit kleiner Beschriftung darüber.
struct NGNutritionField: View {
    let label: String
    var placeholder = ""
    @Binding var text: String
    var keyboard: UIKeyboardType = .default

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkMuted)
            TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(NGColor.inkMuted))
                .keyboardType(keyboard)
                .ngFont(.body)
                .foregroundStyle(NGColor.ink)
                .tint(NGColor.gold)
                .padding(.horizontal, NGSpace.l)
                .frame(height: 50)
                .ngMaterial(radius: 16)
        }
    }
}

// MARK: - Sprechen

/// „Sprechen“ (bundle.js `TextLog`): sagen oder schreiben, was es gab; „Erkennen“ übergibt den Text an AyriAI.
struct NGTextLogView: View {
    let onRecognize: (String) -> Void
    let onBack: () -> Void

    @StateObject private var dictation = SpeechDictation()
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        NGNutritionWindow {
            NGWindowHead(title: "Sprechen", small: true, onBack: onBack)
            Text("Sag oder schreib, was es gab – mit Mengen, wenn du sie weißt.")
                .ngFont(.body)
                .foregroundStyle(NGColor.inkSoft)
                .padding(.horizontal, 4)
            VStack(alignment: .leading, spacing: NGSpace.s) {
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("Zum Beispiel: zwei Eier und ein Vollkornbrot")
                            .ngFont(.body)
                            .foregroundStyle(NGColor.inkMuted)
                            .padding(.top, 8)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: $text)
                        .ngFont(.body)
                        .foregroundStyle(NGColor.ink)
                        .tint(NGColor.gold)
                        .scrollContentBackground(.hidden)
                        .focused($focused)
                        .frame(minHeight: 110)
                        .accessibilityLabel("Was hast du gegessen?")
                }
                if dictation.isAvailable {
                    Button {
                        focused = false
                        Feedback.ng(dictation.isRecording ? .veryLight : .snap)
                        dictation.toggle()
                    } label: {
                        HStack(spacing: 10) {
                            if dictation.isRecording {
                                VelaOrb(state: .listening, size: .inline, tint: NGColor.leafLight)
                            } else {
                                NGIcon(name: .mic, size: 22)
                            }
                            Text(dictation.isRecording ? "Hört zu … tippen zum Beenden" : "Zum Sprechen tippen")
                                .ngFont(.callout)
                        }
                        .foregroundStyle(dictation.isRecording ? NGColor.leafLight : NGColor.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Capsule(style: .continuous).fill(dictation.isRecording ? NGColor.leaf.opacity(0.16) : NGColor.fill))
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.ngCard)
                    .accessibilityLabel(dictation.isRecording ? "Hört zu" : "Sprechen")
                }
            }
            .padding(NGSpace.l)
            .ngMaterial()
        } dock: {
            NGGoldButton(title: "Erkennen") {
                if dictation.isRecording { dictation.stop() }
                onRecognize(text.trimmed)
            }
            .disabled(text.trimmed.count < 4 || dictation.isRecording)
            .opacity(text.trimmed.count < 4 || dictation.isRecording ? 0.45 : 1)
        }
        .onChange(of: dictation.transcript) { _, value in
            if dictation.isRecording, !value.isEmpty { text = value }
        }
        .onDisappear { if dictation.isRecording { dictation.stop() } }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { focused = true }
        }
    }
}
