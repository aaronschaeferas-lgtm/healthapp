import SwiftUI

/// Nachtgold · Tab „Ernährung“ (bundle.js `NutritionTab`): Kopf mit Tagesauswahl, Kalorien als Ring in `leaf`
/// (Mahlzeiten als Punkte, „kcal noch frei“), Kapseln „Ziel“ und „gegessen“, Karte mit Satz, Makros und der einen
/// goldenen Aktion „Essen erfassen“, danach Mahlzeiten, Wasser, Fasten (nur mit Plan, E12), Diese Woche und Gewicht.
/// Es gilt der logische Tag (Teil 13).
struct NutritionView: View {
    @ObservedObject var store: NutritionStore
    @ObservedObject var goals: NutritionGoals
    let profile: UserProfile
    let weightKg: Double?
    let strainHistory: [StrainMetrics]
    /// Heutiges Training aus Kalender/Wochenplan (für den Satz unter dem Ring).
    let training: PlannerEvent?
    let onOpenTrends: () -> Void
    let onOpenGoals: () -> Void
    /// `nil` = als Tab (Teil 21): kein Zurück-Pfeil.
    let onClose: (() -> Void)?
    /// Teil 21: Abstand des Inhalts zur Tab-Leiste darunter.
    var bottomInset: CGFloat = 0
    /// Erneutes Tippen auf den Tab → zurück zu heute, nach oben.
    var scrollToTopToken = 0
    /// Verlauf mit Gewicht (Veränderung über 30 Tage).
    var recoveryHistory: [RecoveryMetrics] = []
    /// Seite Gewicht; `nil` = keine Gewichtszeile.
    var onOpenWeight: (() -> Void)?

    private struct CaptureRequest: Identifiable {
        let id = UUID()
        let meal: Int
        var start: FoodCaptureView.StartAction? = nil
    }

    @State private var day = NutritionStore.dayKey(for: Date())
    @State private var capture: CaptureRequest?
    @State private var editing: FoodEntry?
    @State private var expandedMeal: Int?
    @State private var toast: NGToastData?
    @State private var removedTrigger = 0
    @State private var savingMeal: MealConfig?
    @State private var savingName = ""
    @State private var fastingSetup = false
    @ObservedObject private var fasting = FastingStore.shared
    @ObservedObject private var water = WaterStore.shared

    private var todayKey: String { NutritionStore.dayKey(for: Date()) }
    private var isToday: Bool { day == todayKey }
    /// Ziele des gewählten Tags (inkl. Trainingstag-Ausgleich).
    private var targets: NutritionTargets { goals.targets(on: day) }
    private var totals: NutritionTotals { store.totals(on: day) }
    /// Urlaub/Eigene Pause: nur protokollieren (gegessen statt „frei“, keine Bewertung).
    private var logOnly: Bool { PauseCenter.caloriesLogOnly(dayKey: day) }

    var body: some View {
        ZStack {
            if onClose != nil {
                NGColor.ground.ignoresSafeArea()
            }
            VelaScreen(compactTitle: "Ernährung", bottomInset: VelaSpace.s6 + bottomInset, scrollToTopToken: scrollToTopToken) {
                header
                    .padding(.leading, NGLayout.margin)
                    .padding(.trailing, onClose == nil ? 0 : NGLayout.margin)
                    .padding(.bottom, NGSpace.xs)
            } content: {
                VStack(spacing: NGSpace.m) {
                    ringSection
                        .velaCascade(1)
                    heroCard
                        .velaCascade(1)
                    mealsCard
                        .velaCascade(2)
                    waterCard
                        .velaCascade(2)
                    if isToday, fasting.settings.enabled {
                        NGFastingRow(fasting: fasting) { fastingSetup = true }
                            .velaCascade(2)
                    }
                    weekCard
                        .velaCascade(3)
                    weightRow
                        .velaCascade(3)
                    Text("Nährwerte aus der Lebensmitteldatenbank, je 100 g geprüft · Verbrauch aus Apple Health")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, NGLayout.margin)
            }
        }
        .ngToast($toast, bottom: NGSpace.l + bottomInset)
        .onChange(of: scrollToTopToken) { _, _ in
            withAnimation(NGMotion.luxe(0.4)) { day = todayKey }
        }
        .onChange(of: day) { _, _ in expandedMeal = nil }
        .sheet(item: $capture) { request in
            FoodCaptureView(store: store, day: day, targets: targets, initialMeal: request.meal, startAction: request.start) { capture = nil }
                .presentationDragIndicator(.visible)
        }
        .sheet(item: $editing) { entry in
            editSheet(entry)
                .presentationDragIndicator(.visible)
        }
        .alert("Mahlzeit speichern", isPresented: Binding(get: { savingMeal != nil }, set: { if !$0 { savingMeal = nil } })) {
            TextField("Name", text: $savingName)
            Button("Speichern") {
                if let meal = savingMeal {
                    let name = savingName.trimmed.isEmpty ? meal.name : savingName.trimmed
                    store.saveMeal(name: name, entries: store.entries(on: day, meal: meal.id))
                    Feedback.ng(.success)
                }
                savingMeal = nil
            }
            Button("Abbrechen", role: .cancel) { savingMeal = nil }
        } message: {
            Text("Unter „Mahlzeiten“ beim Erfassen kannst du sie mit einem Tipp wieder eintragen.")
        }
        .sheet(isPresented: $fastingSetup) {
            FastingSetupView(fasting: fasting) { fastingSetup = false }
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .appHaptic(.impact(weight: .medium), trigger: removedTrigger)
    }

    // MARK: Kopf

    /// Kleine Zeile mit dem gewählten Tag (antippen → zurück zu heute), darunter „Ernährung“; rechts daneben die
    /// kompakte Tagesauswahl (`NGDayStrip`).
    private var header: some View {
        VelaTabHeader(title: "Ernährung", extras: headerExtras, aside: AnyView(dayStrip)) {
            Button {
                guard !isToday else { return }
                withAnimation(NGMotion.luxe(0.4)) { day = todayKey }
                Feedback.ng(.veryLight)
            } label: {
                Text(dayTitle)
                    .frame(minHeight: 22, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isToday ? "" : "Zurück zu heute")
        }
    }

    /// Die letzten vier Wochen bis heute, mit Tagesurteil (90–110 % des Ziels im Ziel).
    private var dayStrip: some View {
        NGDayStrip(days: stripDays, selection: day) { key in
            withAnimation(NGMotion.luxe(0.4)) { day = key }
        }
    }

    private var stripDays: [NGDayStripDay] {
        guard let today = CheckInDay.date(todayKey) else { return [] }
        let calendar = Calendar.current
        return (0..<28).reversed().compactMap { back -> NGDayStripDay? in
            guard let date = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
            let key = CheckInDay.key(date)
            var verdict = NGDayStripDay.Verdict.none
            if !store.entries(on: key).isEmpty {
                let goal = goals.targets(on: key).kcal
                let eaten = store.totals(on: key).kcal
                if goal > 0 {
                    let ratio = eaten / goal
                    verdict = ratio > 1.1 ? .over : (ratio < 0.9 ? .under : .ok)
                }
            }
            return NGDayStripDay(
                key: key,
                weekday: PremiumFormat.weekdayShort(date),
                number: "\(calendar.component(.day, from: date))",
                label: back == 0 ? "Heute" : "\(PremiumFormat.weekdayShort(date)), \(PremiumFormat.dayMonth(date))",
                state: verdict,
                isToday: back == 0
            )
        }
    }

    private var headerExtras: [VelaHeaderExtra] {
        guard let onClose else { return [] }
        return [VelaHeaderExtra(icon: .chevronLeft, label: "Zurück", action: onClose)]
    }

    /// "4. Okt" für gespeicherte Mahlzeiten.
    private var dayTitleShort: String {
        CheckInDay.date(day).map { PremiumFormat.dayMonth($0) } ?? ""
    }

    /// "Heute, 18. Okt.", "Gestern, 17. Okt." bzw. "Mo, 28. Sep".
    private var dayTitle: String {
        guard let date = CheckInDay.date(day), let today = CheckInDay.date(todayKey) else { return "Heute" }
        let diff = Calendar.current.dateComponents([.day], from: date, to: today).day ?? 0
        if diff == 0 { return "Heute, " + PremiumFormat.dayMonth(date) }
        if diff == 1 { return "Gestern, " + PremiumFormat.dayMonth(date) }
        return "\(PremiumFormat.weekdayShort(date)), \(PremiumFormat.dayMonth(date))"
    }

    // MARK: Ring

    /// Kalorien als Ring: Striche in `leaf` bis zum Gegessenen (heute über dem Ziel kupfern), Mahlzeiten als Punkte
    /// an ihrer Summe; darunter die Kapseln „Ziel“ (öffnet Ziele) und „gegessen“.
    private var ringSection: some View {
        let goal = targets.kcal
        let eaten = totals.kcal
        let rest = goal - eaten
        let live = isToday && !logOnly
        let over = live && rest < 0
        let value = PremiumFormat.num(live ? abs(rest) : eaten)
        var label = "kcal gegessen"
        if live { label = over ? "kcal über dem Ziel" : "kcal noch frei" }
        var tickTone: ((Double) -> Color)?
        if over { tickTone = { _ in NGColor.copper } }
        var subTone: NGTone?
        if over {
            subTone = .copper
        } else if live {
            subTone = .leaf
        }
        var accessibility = "Kalorien: \(PremiumFormat.num(eaten)) von \(PremiumFormat.num(goal)) gegessen"
        if live { accessibility += over ? ", \(PremiumFormat.num(-rest)) über dem Ziel" : ", \(PremiumFormat.num(rest)) frei" }
        return VStack(spacing: NGSpace.s) {
            NGTabDial(
                fill: goal > 0 ? min(1, eaten / goal) : 0, tone: .leaf, tickTone: tickTone,
                markTone: over ? NGTone.copper : NGTone.leaf, points: mealPoints(goal: goal),
                label: "Kalorien", labelTone: .leaf, value: value, numberSize: value.count >= 5 ? 72 : 92,
                sub: label, subTone: subTone, accessibilityText: accessibility
            )
            .padding(.top, 12)
            .frame(maxWidth: .infinity)
            HStack(spacing: NGSpace.xs) {
                Button {
                    Feedback.ng(.veryLight)
                    onOpenGoals()
                } label: {
                    HStack(spacing: 6) {
                        NGIcon(name: .sliders, size: 15, strokeWidth: 2.1)
                        Text(logOnly ? "Nur protokolliert" : "Ziel " + PremiumFormat.num(goal))
                            .ngFont(.callout)
                    }
                    .foregroundStyle(NGColor.goldLight)
                    .padding(.horizontal, 14)
                    .frame(height: 34)
                    .background(Capsule(style: .continuous).fill(NGColor.scrimPill))
                    .frame(minHeight: NGLayout.hitTarget)
                    .contentShape(Capsule())
                }
                .buttonStyle(.ngGlass)
                .accessibilityHint("Ziele öffnen")
                if isToday {
                    Text(PremiumFormat.num(eaten) + " gegessen")
                        .ngFont(.callout)
                        .foregroundStyle(NGColor.ink)
                        .padding(.horizontal, 14)
                        .frame(height: 34)
                        .background(Capsule(style: .continuous).fill(NGColor.scrimPill))
                }
            }
            .padding(.top, -4)
        }
    }

    private func mealPoints(goal: Double) -> [NGDialPoint] {
        guard goal > 0 else { return [] }
        var sum = 0.0
        var points: [NGDialPoint] = []
        for meal in store.meals {
            let kcal = NutritionTotals.sum(store.entries(on: day, meal: meal.id)).kcal
            guard kcal > 0 else { continue }
            sum += kcal
            points.append(NGDialPoint(at: min(1, sum / goal), state: .done, tone: .leaf))
        }
        return points
    }

    // MARK: Karte mit Makros

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: NGSpace.s) {
            Text(lead)
                .ngFont(.body)
                .foregroundStyle(NGColor.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 2)
            NGMacroTrio(totals: totals, targets: targets)
            NGGoldButton(title: isToday ? "Essen erfassen" : "Essen nachtragen", icon: .plus) {
                capture = CaptureRequest(meal: isToday ? store.defaultMeal() : max(0, store.meals.count - 1))
            }
            .padding(.top, 4)
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    /// Ein Satz zum Tag: was frei ist und was eingerechnet ist bzw. das Urteil eines vergangenen Tags.
    private var lead: String {
        let goal = targets.kcal
        let eaten = totals.kcal
        let pause = PauseCenter.pause(onDayKey: day)
        if logOnly {
            let title = pause?.title ?? "Pause"
            return "\(title): nur protokollieren – ohne Tagesziel und ohne Bewertung."
        }
        guard isToday else {
            guard eaten > 0 else { return "Für diesen Tag ist nichts erfasst." }
            let ratio = goal > 0 ? eaten / goal : 1
            if ratio > 1.1 { return "\(PremiumFormat.num(eaten - goal)) über dem Ziel von \(PremiumFormat.num(goal))." }
            if ratio < 0.9 { return "\(PremiumFormat.num(goal - eaten)) unter dem Ziel von \(PremiumFormat.num(goal))." }
            return "Im Ziel von \(PremiumFormat.num(goal))."
        }
        if eaten > goal {
            return "Mehr als geplant. Ein Tag darüber gleicht sich meist von selbst aus."
        }
        var text = "Bis zum Ziel von " + PremiumFormat.num(goal)
        if let pause, pause.effects.calorieGoal, pause.type == .weekend {
            text += " – am Wochenende zählt der Wochenschnitt"
        } else if let pause, pause.effects.calorieGoal, pause.type == .sick {
            text += " – heute Erhaltung statt Defizit"
        } else if goals.trainingExtra(on: day) >= 10 {
            if let training {
                text += " – \(training.title) um \(PremiumFormat.time(training.start)) ist eingerechnet"
            } else {
                text += " – das Training ist eingerechnet"
            }
        }
        return text + "."
    }

    // MARK: Mahlzeiten

    private var mealsCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Mahlzeiten")
                .ngFont(.sectionTitle)
                .foregroundStyle(NGColor.ink)
                .accessibilityAddTraits(.isHeader)
                .frame(minHeight: 28)
                .padding(.bottom, 4)
            ForEach(Array(store.meals.enumerated()), id: \.element.id) { index, meal in
                let entries = store.entries(on: day, meal: meal.id)
                VStack(spacing: 0) {
                    if index > 0 {
                        Rectangle().fill(NGColor.hairline).frame(height: 0.5)
                    }
                    NGMealRow(meal: meal, entries: entries, expanded: expandedMeal == meal.id) {
                        withAnimation(NGMotion.luxe(0.4)) {
                            expandedMeal = expandedMeal == meal.id ? nil : meal.id
                        }
                    } onAdd: {
                        capture = CaptureRequest(meal: meal.id)
                    }
                    .contextMenu { mealMenu(meal, entries: entries) }
                    if expandedMeal == meal.id, !entries.isEmpty {
                        VStack(spacing: 0) {
                            ForEach(entries) { entry in
                                NGFoodEntryRow(entry: entry, subtitle: subtitle(entry),
                                               favorite: entry.foodId.map { store.isFavorite($0) } ?? false) {
                                    editing = entry
                                }
                                .contextMenu { entryMenu(entry) }
                            }
                        }
                        .padding(.bottom, 6)
                        .transition(.opacity)
                    }
                }
            }
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    @ViewBuilder
    private func entryMenu(_ entry: FoodEntry) -> some View {
        Button {
            editing = entry
        } label: {
            Label("Ändern", systemImage: "pencil")
        }
        Menu {
            ForEach(store.meals.filter { $0.id != entry.meal }) { meal in
                Button(meal.name) {
                    withAnimation(NGMotion.luxe(0.4)) { store.move(entry.id, to: meal.id) }
                    Feedback.ng(.veryLight)
                }
            }
        } label: {
            Label("Verschieben nach …", systemImage: "arrow.left.arrow.right")
        }
        Button(role: .destructive) {
            if let removed = store.delete(entry.id) {
                showUndo("„\(removed.name)“ gelöscht", [removed])
            }
        } label: {
            Label("Löschen", systemImage: "trash")
        }
    }

    @ViewBuilder
    private func mealMenu(_ meal: MealConfig, entries: [FoodEntry]) -> some View {
        Button {
            capture = CaptureRequest(meal: meal.id)
        } label: {
            Label("Essen hinzufügen", systemImage: "plus")
        }
        if entries.isEmpty {
            if isToday, let previous = yesterdayEntries(meal), !previous.isEmpty {
                Button {
                    copyYesterday(meal)
                } label: {
                    Label("Wie gestern (\(PremiumFormat.num(NutritionTotals.sum(previous).kcal)) kcal)", systemImage: "arrow.uturn.backward")
                }
            }
        } else {
            Button {
                savingName = "\(meal.name) \(dayTitleShort)"
                savingMeal = meal
            } label: {
                Label("Mahlzeit speichern", systemImage: "square.and.arrow.down")
            }
            Menu {
                copyTargets(meal, dayOffset: 0, title: "Heute")
                copyTargets(meal, dayOffset: 1, title: "Morgen")
            } label: {
                Label("Kopieren nach …", systemImage: "doc.on.doc")
            }
            Button(role: .destructive) {
                let removed = store.deleteAll(day: day, meal: meal.id)
                showUndo("\(meal.name) gelöscht", removed)
            } label: {
                Label("Alle löschen", systemImage: "trash")
            }
        }
    }

    private func yesterdayEntries(_ meal: MealConfig) -> [FoodEntry]? {
        guard let today = CheckInDay.date(day), let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today) else { return nil }
        return store.entries(on: CheckInDay.key(yesterday), meal: meal.id)
    }

    private func copyYesterday(_ meal: MealConfig) {
        guard let today = CheckInDay.date(day), let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today) else { return }
        let count = store.copy(from: CheckInDay.key(yesterday), meal: meal.id, to: day, meal: meal.id)
        if count > 0 { Feedback.ng(.success) }
    }

    @ViewBuilder
    private func copyTargets(_ meal: MealConfig, dayOffset: Int, title: String) -> some View {
        if let today = CheckInDay.date(todayKey), let target = Calendar.current.date(byAdding: .day, value: dayOffset, to: today) {
            let targetKey = CheckInDay.key(target)
            Section(title) {
                ForEach(store.meals.filter { targetKey != day || $0.id != meal.id }) { option in
                    Button(option.name) { copy(meal, to: targetKey, meal: option.id, dayOffset: dayOffset) }
                }
            }
        }
    }

    private func copy(_ meal: MealConfig, to targetKey: String, meal targetMeal: Int, dayOffset: Int) {
        // Uhrzeit wie jetzt, am Zieltag.
        let date = Date().addingTimeInterval(Double(dayOffset) * 86_400)
        let count = store.copy(from: day, meal: meal.id, to: targetKey, meal: targetMeal, at: date)
        guard count > 0 else { return }
        Feedback.ng(.success)
        if targetKey != day, dayOffset == 0 {
            withAnimation(NGMotion.luxe(0.4)) { self.day = targetKey }
        }
    }

    private func subtitle(_ entry: FoodEntry) -> String {
        guard entry.source == .quick else { return entry.amountText }
        if entry.imported == true { return "frühere Ernährungs-App" }
        if entry.protein + entry.carbs + entry.fat > 0 {
            return "P \(NutritionFormat.grams(entry.protein)) · K \(NutritionFormat.grams(entry.carbs)) · F \(NutritionFormat.grams(entry.fat))"
        }
        return "nur Kalorien"
    }

    // MARK: Wasser

    private var waterCard: some View {
        let count = water.glasses(on: day)
        return VStack(alignment: .leading, spacing: NGSpace.s) {
            HStack(alignment: .firstTextBaseline) {
                Text("Wasser")
                    .ngFont(.sectionTitle)
                    .foregroundStyle(NGColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(NGNutritionFormat.liters(water.ml(on: day)) + " von " + NGNutritionFormat.liters(water.goalMl) + " l")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkSoft)
            }
            NGWaterGlasses(count: count, goal: water.goalGlasses, glassMl: WaterStore.glassMl,
                           onDrink: { water.addGlass(on: day) },
                           onUndo: { water.removeGlass(on: day) })
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    // MARK: Diese Woche

    private var weekDays: [NGWeekBarDay] {
        guard let today = CheckInDay.date(todayKey) else { return [] }
        let calendar = Calendar.current
        let sinceMonday = (calendar.component(.weekday, from: today) + 5) % 7
        guard let monday = calendar.date(byAdding: .day, value: -sinceMonday, to: today) else { return [] }
        return (0..<7).compactMap { offset -> NGWeekBarDay? in
            guard let date = calendar.date(byAdding: .day, value: offset, to: monday) else { return nil }
            let key = CheckInDay.key(date)
            let goal = goals.targets(on: key).kcal
            let eaten = store.totals(on: key).kcal
            var state = NGWeekBarDay.State.ok
            if key > todayKey {
                state = .later
            } else if key == todayKey {
                state = .today
            } else if store.entries(on: key).isEmpty {
                state = .empty
            } else if goal > 0 {
                let ratio = eaten / goal
                state = ratio > 1.1 ? .over : (ratio < 0.9 ? .under : .ok)
            }
            return NGWeekBarDay(id: key, label: PremiumFormat.weekdayShort(date), eaten: eaten, goal: goal, state: state)
        }
    }

    private var weekCard: some View {
        let days = weekDays
        let done = days.filter { $0.state == .ok || $0.state == .over || $0.state == .under }
        let inGoal = done.filter { $0.state == .ok }.count
        let average = done.isEmpty ? 0 : done.reduce(0) { $0 + $1.eaten } / Double(done.count)
        return VStack(alignment: .leading, spacing: NGSpace.s) {
            HStack {
                Text("Diese Woche")
                    .ngFont(.sectionTitle)
                    .foregroundStyle(NGColor.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                NGTextButton("Verlauf", action: onOpenTrends)
            }
            .frame(minHeight: 28)
            NGWeekBars(days: days)
                .padding(.top, 8)
            Text(done.isEmpty ? "Noch kein ganzer Tag erfasst"
                              : "Im Ziel an \(inGoal) von \(done.count) Tagen · Ø \(PremiumFormat.num(average)) kcal")
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkSoft)
                .padding(.top, 2)
        }
        .padding(NGSpace.l)
        .ngMaterial()
    }

    // MARK: Gewicht

    @ViewBuilder
    private var weightRow: some View {
        if let onOpenWeight, let kg = weightKg {
            let points = WeightTrend.series(recoveryHistory)
            let monthAgo = Calendar.current.date(byAdding: .day, value: -30, to: Calendar.current.startOfDay(for: Date())) ?? Date()
            let change = points.last.flatMap { last in WeightTrend.value(points, at: monthAgo).map { last.trend - $0 } }
            NGWeightRow(kg: kg, change30: change, onOpen: onOpenWeight, onAdd: onOpenWeight)
        }
    }

    // MARK: Bearbeiten

    @ViewBuilder
    private func editSheet(_ entry: FoodEntry) -> some View {
        if let food = store.food(entry.foodId) ?? Self.fallbackFood(entry) {
            FoodDetailView(
                store: store, food: food, day: entry.day, targets: targets, entry: entry, initialMeal: entry.meal,
                onDone: { _ in editing = nil },
                onBack: { editing = nil }
            )
        } else {
            QuickAddView(store: store, day: entry.day, meal: entry.meal, entry: entry) {
                editing = nil
            } onBack: {
                editing = nil
            }
        }
    }

    /// Lebensmittel nicht mehr bekannt (z.B. KI-Schätzung) → aus dem Eintrag zurückrechnen.
    private static func fallbackFood(_ entry: FoodEntry) -> FoodItem? {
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

    // MARK: Rückgängig

    /// Bestätigung mit „Rückgängig“ (4,6 s) über der Tab-Leiste.
    private func showUndo(_ text: String, _ entries: [FoodEntry]) {
        guard !entries.isEmpty else { return }
        removedTrigger += 1
        let model = store
        toast = NGToastData(text: text, icon: .trash, tone: .copper, actionTitle: "Rückgängig") {
            for entry in entries { model.restore(entry) }
            Feedback.ng(.veryLight)
        }
    }
}
