import SwiftUI

/// Vela · Tab "Ernährung": Kopf mit Datum ‹ ›, „Noch übrig“ groß mit Strich-Meter, drei Makro-Meter (über Ziel →
/// Ember), Erfassen-Leiste (Suche · Barcode · Kamera), AyriAI-Zeile, Mahlzeiten als gruppierte Liste mit Wischaktionen
/// (links Verschieben, rechts Löschen mit Rückgängig) und die Fasten-Karte. Es gilt der logische Tag (Teil 13).
struct NutritionView: View {
    @ObservedObject var store: NutritionStore
    @ObservedObject var goals: NutritionGoals
    let profile: UserProfile
    let weightKg: Double?
    let strainHistory: [StrainMetrics]
    /// Heutiges Training aus Kalender/Wochenplan (für den Hinweis).
    let training: PlannerEvent?
    let onOpenTrends: () -> Void
    let onOpenGoals: () -> Void
    /// `nil` = als Tab (Teil 21): kein Zurück-Pfeil.
    let onClose: (() -> Void)?
    /// Teil 21: Abstand des Inhalts zur Tab-Leiste darunter.
    var bottomInset: CGFloat = 0
    /// Erneutes Tippen auf den Tab → zurück zu heute, nach oben.
    var scrollToTopToken = 0

    private struct CaptureRequest: Identifiable {
        let id = UUID()
        let meal: Int
        var start: FoodCaptureView.StartAction? = nil
    }

    private struct UndoState: Identifiable {
        let id = UUID()
        let text: String
        let entries: [FoodEntry]
    }

    @State private var day = NutritionStore.dayKey(for: Date())
    @State private var capture: CaptureRequest?
    @State private var editing: FoodEntry?
    @State private var moving: FoodEntry?
    @State private var undo: UndoState?
    @State private var removedTrigger = 0
    @State private var savingMeal: MealConfig?
    @State private var savingName = ""
    @State private var fastingSetup = false
    @ObservedObject private var fasting = FastingStore.shared

    private var todayKey: String { NutritionStore.dayKey(for: Date()) }
    private var isToday: Bool { day == todayKey }
    /// Ziele des gewählten Tags (inkl. Trainingstag-Ausgleich, Etappe 3).
    private var targets: NutritionTargets { goals.targets(on: day) }
    private var totals: NutritionTotals { store.totals(on: day) }

    var body: some View {
        ZStack(alignment: .bottom) {
            // Als Tab liegt die Ernährung auf dem Plasma der Shell.
            if onClose != nil {
                VelaColor.bgBase.ignoresSafeArea()
            }
            VStack(spacing: 0) {
                header
                    .padding(.leading, VelaLayout.margin)
                    .padding(.trailing, onClose == nil ? 0 : VelaLayout.margin)
                    .padding(.bottom, VelaSpace.s2)
                list
            }
            if let undo {
                undoToast(undo)
                    .padding(.bottom, VelaSpace.s4 + bottomInset)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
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
                    Feedback.play(.success)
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
        .confirmationDialog("Verschieben nach", isPresented: Binding(get: { moving != nil }, set: { if !$0 { moving = nil } }), presenting: moving) { entry in
            ForEach(store.meals.filter { $0.id != entry.meal }) { meal in
                Button(meal.name) {
                    withAnimation(VelaMotion.standard) { store.move(entry.id, to: meal.id) }
                    Feedback.play(.tick)
                }
            }
        }
        .task(id: undo?.id) {
            guard undo != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(VelaMotion.standard) { undo = nil }
        }
        .appHaptic(.impact(weight: .medium), trigger: removedTrigger)
    }

    // MARK: Kopf

    /// Nachtgold-Kopf: kleine Zeile mit dem gewählten Tag (antippen → zurück zu heute), darunter „Ernährung“; rechts
    /// daneben die kompakte Tagesauswahl (`NGDayStrip`). Die Wochenleiste unter dem Titel entfällt.
    private var header: some View {
        VelaTabHeader(title: "Ernährung", extras: headerExtras, aside: AnyView(dayStrip)) {
            Button {
                guard !isToday else { return }
                withAnimation(VelaMotion.standard) { day = todayKey }
                Feedback.play(.tick)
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
            withAnimation(VelaMotion.standard) { day = key }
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

    private func shiftDay(_ offset: Int) {
        guard let date = CheckInDay.date(day), let target = Calendar.current.date(byAdding: .day, value: offset, to: date) else { return }
        let key = CheckInDay.key(target)
        guard key <= todayKey else { return }
        withAnimation(VelaMotion.standard) { day = key }
        Feedback.play(.tick)
    }

    private var headerExtras: [VelaHeaderExtra] {
        var extras = [
            VelaHeaderExtra(icon: .trends, label: "Trends", action: onOpenTrends),
            VelaHeaderExtra(icon: .settings, label: "Ziele", action: onOpenGoals)
        ]
        if let onClose {
            extras.insert(VelaHeaderExtra(icon: .chevronLeft, label: "Zurück", action: onClose), at: 0)
        }
        return extras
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

    // MARK: Liste

    private var list: some View {
        ScrollViewReader { proxy in
            listContent
                // Teil 21: Tab erneut getippt → zurück zu heute und nach oben.
                .onChange(of: scrollToTopToken) { _, _ in
                    withAnimation(VelaMotion.standard(VelaMotion.slow)) {
                        day = todayKey
                        proxy.scrollTo(Self.topRowID, anchor: .top)
                    }
                }
        }
    }

    private static let topRowID = "nutrition-top"

    private var listContent: some View {
        List {
            focusBlock
                .plainNutritionRow(top: VelaSpace.s2, bottom: VelaSpace.s4)
                .id(Self.topRowID)
            macroRow
                .plainNutritionRow(top: 0, bottom: VelaSpace.s5)
            captureBar
                .plainNutritionRow(top: 0, bottom: VelaSpace.s2)
            if let hint {
                hintRow(hint)
                    .plainNutritionRow(top: VelaSpace.s2, bottom: 0)
            }
            ForEach(store.meals) { meal in
                mealSection(meal)
            }
            if isToday {
                FastingCard(fasting: fasting) { fastingSetup = true }
                    .plainNutritionRow(top: VelaSpace.s5, bottom: 0)
            }
            Color.clear
                .frame(height: VelaSpace.s8 + bottomInset)
                .plainNutritionRow(top: 0, bottom: 0)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
    }

    // MARK: Fokus

    /// „Noch übrig“ groß, Strich-Meter gegessen/Ziel, darunter gegessen · verbraucht und Ziel · Trainingstag.
    private var focusBlock: some View {
        let eaten = totals.kcal
        let remaining = targets.kcal - eaten
        // Teil 19: Urlaub/Eigene Pause → nur protokollieren (gegessen statt "übrig", keine Bewertung).
        let logOnly = PauseCenter.caloriesLogOnly(dayKey: day)
        let over = !logOnly && eaten > targets.kcal * 1.05
        let burned = EnergyMath.burned(
            dayKey: day, todayKey: todayKey, weightKg: weightKg ?? 75, profile: profile, strainHistory: strainHistory
        )
        let extra = goals.trainingExtra(on: day)
        var goalText = logOnly ? "nur protokolliert" : "Ziel " + PremiumFormat.num(targets.kcal)
        if !logOnly, extra >= 10 { goalText += " · Trainingstag +" + PremiumFormat.num(extra) }
        var eatenText = PremiumFormat.num(eaten) + " gegessen"
        if let burned { eatenText += " · " + PremiumFormat.num(burned) + " verbraucht" }
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            Text(logOnly ? "Gegessen" : (remaining >= 0 ? "Noch übrig" : "Über dem Ziel"))
                .font(VelaFont.bodyL)
                .foregroundStyle(over ? VelaColor.stateLowText : VelaColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: VelaSpace.s2) {
                Text(PremiumFormat.num(logOnly ? eaten : abs(remaining)))
                    .font(VelaFont.displayXL)
                    .monospacedDigit()
                    .foregroundStyle(over ? VelaColor.stateLowText : VelaColor.textPrimary)
                    .rollingNumber(Int((logOnly ? eaten : remaining).rounded()))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("kcal")
                    .font(VelaFont.titleM)
                    .foregroundStyle(VelaColor.textSecondary)
            }
            VelaMeter(value: eaten, goal: max(targets.kcal, 1), ticks: 30, color: VelaColor.textPrimary,
                      overflowColor: VelaColor.accentStrain, height: 20, gap: 3,
                      accessibilityText: ringLabel(remaining: remaining, eaten: eaten))
                .padding(.top, VelaSpace.s2)
            HStack(alignment: .firstTextBaseline) {
                Text(eatenText)
                Spacer(minLength: VelaSpace.s2)
                Text(goalText)
            }
            .font(VelaFont.labelRegular)
            .monospacedDigit()
            .foregroundStyle(VelaColor.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .combine)
    }

    private func ringLabel(remaining: Double, eaten: Double) -> String {
        let eatenText = "gegessen \(Int(eaten.rounded())) kcal"
        if remaining >= 0 {
            return "\(Int(remaining.rounded())) kcal übrig von \(Int(targets.kcal)) kcal, " + eatenText
        }
        return "\(Int((-remaining).rounded())) kcal über dem Ziel, " + eatenText
    }

    /// Drei Makros (Wert / Ziel g, dünner Balken in Chalk; über Ziel → Wert in Ember) und Ballaststoffe, Zucker, Salz.
    private var macroRow: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(alignment: .top, spacing: VelaSpace.s5) {
                macro("Protein", value: totals.protein, target: targets.protein)
                macro("Kohlenhydrate", value: totals.carbs, target: targets.carbs)
                macro("Fett", value: totals.fat, target: targets.fat)
            }
            Text("Ballaststoffe \(NutritionFormat.grams(totals.fiber)) / \(PremiumFormat.num(targets.fiber)) g · Zucker \(NutritionFormat.grams(totals.sugar)) g · Salz \(NutritionFormat.grams(totals.salt)) / \(PremiumFormat.num(targets.salt)) g")
                .font(VelaFont.caption)
                .monospacedDigit()
                .foregroundStyle(VelaColor.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func macro(_ title: String, value: Double, target: Double) -> some View {
        let over = target > 0 && value > target * 1.05
        let share = target > 0 ? min(value / target, 1) : 0
        return VStack(alignment: .leading, spacing: VelaSpace.s1) {
            Text(title)
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(PremiumFormat.num(value))
                    .font(VelaFont.titleM)
                    .monospacedDigit()
                    .foregroundStyle(over ? VelaColor.stateLowText : VelaColor.textPrimary)
                Text("/ \(PremiumFormat.num(target)) g")
                    .font(VelaFont.caption)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(VelaColor.bgPressed)
                    Capsule()
                        .fill(over ? VelaColor.accentStrain : VelaColor.textPrimary)
                        .frame(width: proxy.size.width * CGFloat(share))
                }
            }
            .frame(height: 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title) \(Int(value.rounded())) von \(Int(target.rounded())) Gramm" + (over ? ", über dem Ziel" : ""))
    }

    // MARK: Erfassen

    /// Suchfeld-Knopf „Essen erfassen“, Barcode (Secondary) und Kamera (Primary).
    private var captureBar: some View {
        let meal = isToday ? store.defaultMeal() : max(0, store.meals.count - 1)
        return HStack(spacing: VelaSpace.s2) {
            Button {
                capture = CaptureRequest(meal: meal)
                Feedback.play(.press)
            } label: {
                HStack(spacing: VelaSpace.s3) {
                    VelaIcon(name: .search, size: 20)
                    Text("Essen erfassen")
                        .font(VelaFont.bodyL)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(VelaColor.textSecondary)
                .padding(.horizontal, VelaSpace.s4)
                .frame(height: 44)
                .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.lg, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.lg, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(VelaPlainPressStyle())
            Button {
                Feedback.play(.press)
                capture = CaptureRequest(meal: meal, start: .scan)
            } label: {
                VelaIcon(name: .barcode, size: 22)
            }
            .buttonStyle(VelaButtonStyle(.secondary, size: .icon))
            .accessibilityLabel("Barcode scannen")
            Button {
                Feedback.play(.press)
                capture = CaptureRequest(meal: meal, start: .photo)
            } label: {
                VelaIcon(name: .camera, size: 22)
            }
            .buttonStyle(VelaButtonStyle(.primary, size: .icon))
            .accessibilityLabel("Foto erkennen")
        }
    }

    // MARK: AyriAI-Hinweis (lokal)

    /// Nur für heute: Protein-Lücke und Vorschlag fürs nächste Essen, bei geplantem Training mit Bezug.
    private var hint: String? {
        if let pause = PauseCenter.pause(onDayKey: day), pause.effects.calorieGoal {
            switch pause.type {
            case .weekend:
                return "Wochenende: **Der Wochenschnitt zählt** – das Tagesziel ist heute nur ein Richtwert."
            case .vacation, .custom:
                return "\(pause.title): **nur protokollieren** – heute ohne Tagesziel und ohne Bewertung."
            case .sick:
                return "Gute Besserung: **Erhaltung statt Defizit** – iss genug und achte auf Protein (\(PremiumFormat.num(targets.protein)) g)."
            }
        }
        guard isToday, !store.entries(on: day).isEmpty else { return nil }
        let remaining = targets.kcal - totals.kcal
        let proteinGap = targets.protein - totals.protein
        if remaining < -targets.kcal * 0.05 {
            return "Heute **\(PremiumFormat.num(-remaining)) kcal über dem Ziel** – kein Grund zur Sorge, ein Tag zählt wenig. Morgen geht's normal weiter."
        }
        let now = Date()
        let nextMeal = store.meals
            .filter { $0.id >= store.defaultMeal(at: now) && store.entries(on: day, meal: $0.id).isEmpty }
            .first { $0.id != store.meals.last?.id || store.meals.count == 1 }
        var text = ""
        if proteinGap >= 15 {
            text = "Dir fehlen noch **\(PremiumFormat.num(proteinGap)) g Protein**."
        } else if remaining > 0 {
            text = "Protein-Ziel fast erreicht – noch **\(PremiumFormat.num(remaining)) kcal** frei."
        } else {
            return "Tagesziel erreicht – Kalorien und Protein passen heute."
        }
        guard let nextMeal, remaining > 150 else {
            if proteinGap >= 15 { text += " Ein Skyr (250 g) bringt etwa 28 g Protein bei 158 kcal." }
            return text
        }
        let mealKcal = (min(remaining, max(250, remaining * 0.8)) / 50).rounded() * 50
        let mealProtein = (min(max(proteinGap, 0), 60) / 5).rounded() * 5
        let mealName = nextMeal.name
        if let training, training.end > now.addingTimeInterval(-3 * 3600) {
            let timing = training.start > now ? "Nach dem \(training.title) um \(PremiumFormat.time(training.start))" : "Nach dem \(training.title)"
            text += " \(timing) passt ein \(mealName) mit ca. \(PremiumFormat.num(mealKcal)) kcal"
        } else {
            text += " Fürs \(mealName) bleiben ca. \(PremiumFormat.num(mealKcal)) kcal"
        }
        if mealProtein >= 15 {
            text += " und \(PremiumFormat.num(mealProtein)) g Protein – z. B. Lachs mit Reis oder 500 g Skyr mit Beeren."
        } else {
            text += "."
        }
        return text
    }

    private func hintRow(_ text: String) -> some View {
        HStack(alignment: .top, spacing: VelaSpace.s3) {
            VelaIcon(name: .orbit, size: 18)
                .foregroundStyle(VelaColor.accentRecovery)
                .padding(.top, 2)
                .accessibilityHidden(true)
            Text(PremiumFormat.markdown(text))
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, VelaSpace.s2)
    }

    // MARK: Mahlzeiten

    @ViewBuilder
    private func mealSection(_ meal: MealConfig) -> some View {
        let entries = store.entries(on: day, meal: meal.id)
        let empty = emptyRow(meal)
        mealHeader(meal, entries: entries)
            .mealRow(position: entries.isEmpty && empty == nil ? .single : .first)
        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
            entryRow(entry)
                .mealRow(position: index == entries.count - 1 && empty == nil ? .last : .middle)
        }
        if let empty {
            empty
                .mealRow(position: .last)
        }
    }

    /// Kopf einer Mahlzeit: Name (+ „Schätzung“), Uhrzeit bzw. Vorschlag, kcal und „+“ zum Erfassen.
    private func mealHeader(_ meal: MealConfig, entries: [FoodEntry]) -> some View {
        let sum = NutritionTotals.sum(entries)
        let estimated = entries.contains { $0.source == .ai }
        var detail = entries.isEmpty ? emptySubtitle(meal) : "P \(NutritionFormat.grams(sum.protein)) · K \(NutritionFormat.grams(sum.carbs)) · F \(NutritionFormat.grams(sum.fat))"
        if let first = entries.first { detail = PremiumFormat.time(first.ts) + " · " + detail }
        return HStack(spacing: VelaSpace.s3) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: VelaSpace.s2) {
                    Text(meal.name)
                        .font(VelaFont.bodyL)
                        .foregroundStyle(VelaColor.textPrimary)
                        .lineLimit(1)
                    if estimated {
                        VelaBadge(.label("Schätzung"))
                    }
                }
                Text(detail)
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textSecondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            Spacer(minLength: VelaSpace.s2)
            Text(entries.isEmpty ? "–" : NutritionFormat.kcal(sum.kcal))
                .font(VelaFont.bodyL)
                .monospacedDigit()
                .foregroundStyle(entries.isEmpty ? VelaColor.textTertiary : VelaColor.textPrimary)
                .rollingNumber(Int(sum.kcal.rounded()))
            Button {
                capture = CaptureRequest(meal: meal.id)
                Feedback.play(.press)
            } label: {
                VelaIcon(name: .add, size: 18)
                    .foregroundStyle(VelaColor.textPrimary)
                    .frame(width: 32, height: 32)
                    .background(VelaColor.bgRaised, in: Circle())
                    .overlay(Circle().strokeBorder(VelaColor.borderDefault, lineWidth: 1))
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(VelaPlainPressStyle())
            .accessibilityLabel("\(meal.name) erfassen")
        }
        .padding(.vertical, VelaSpace.s2)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .contextMenu { mealMenu(meal, entries: entries) }
    }

    /// "Vorschlag: ~700 kcal" für heute noch offene Mahlzeiten, sonst "noch nichts".
    private func emptySubtitle(_ meal: MealConfig) -> String {
        guard isToday, meal.id >= store.defaultMeal(), meal.id != store.meals.last?.id || store.meals.count == 1 else { return "noch nichts" }
        let open = store.meals.filter { $0.id >= meal.id && store.entries(on: day, meal: $0.id).isEmpty }
        let shareSum = open.reduce(0) { $0 + $1.share }
        let remaining = targets.kcal - totals.kcal
        guard remaining > 100, shareSum > 0 else { return "noch nichts" }
        let value = (remaining * meal.share / shareSum / 50).rounded() * 50
        return "Vorschlag: ~\(PremiumFormat.num(value)) kcal"
    }

    @ViewBuilder
    private func mealMenu(_ meal: MealConfig, entries: [FoodEntry]) -> some View {
        Button {
            capture = CaptureRequest(meal: meal.id)
        } label: {
            Label("Essen hinzufügen", systemImage: "plus")
        }
        if !entries.isEmpty {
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
        Feedback.play(.success)
        if targetKey != day, dayOffset == 0 {
            withAnimation(VelaMotion.standard) { self.day = targetKey }
        }
    }

    private func entryRow(_ entry: FoodEntry) -> some View {
        Button {
            editing = entry
            Feedback.play(.tick)
        } label: {
            HStack(spacing: VelaSpace.s3) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: VelaSpace.s2) {
                        Text(entry.name)
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.textPrimary)
                            .lineLimit(1)
                        if let id = entry.foodId, store.isFavorite(id) {
                            Text("★")
                                .font(VelaFont.caption)
                                .foregroundStyle(VelaColor.textSecondary)
                                .accessibilityLabel("Favorit")
                        }
                        if entry.source == .ai {
                            VelaBadge(.label("Schätzung"))
                        }
                    }
                    Text(subtitle(entry))
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: VelaSpace.s2)
                Text(NutritionFormat.kcal(entry.kcal))
                    .font(VelaFont.bodyM)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textSecondary)
            }
            .padding(.vertical, VelaSpace.s3)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(entry.name), \(subtitle(entry)), \(Int(entry.kcal.rounded())) kcal")
        .accessibilityHint("Tippen zum Ändern")
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button(role: .destructive) {
                if let removed = store.delete(entry.id) {
                    showUndo("„\(removed.name)“ gelöscht", [removed])
                }
            } label: {
                Label("Löschen", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            Button {
                moving = entry
            } label: {
                Label("Verschieben", systemImage: "arrow.left.arrow.right")
            }
            .tint(VelaColor.bgOverlay)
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

    /// Leere Mahlzeit (nur heute): „Noch frei“ mit „Gestern kopieren“ oder ein Protein-Tipp für Snacks.
    private func emptyRow(_ meal: MealConfig) -> AnyView? {
        guard isToday, store.entries(on: day, meal: meal.id).isEmpty else { return nil }
        if let today = CheckInDay.date(day), let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today) {
            let key = CheckInDay.key(yesterday)
            let previous = store.entries(on: key, meal: meal.id)
            if !previous.isEmpty {
                let kcal = NutritionTotals.sum(previous).kcal
                return AnyView(
                    HStack(spacing: VelaSpace.s3) {
                        Text("Gestern: \(previous.map(\.name).prefix(3).joined(separator: ", ")) · \(PremiumFormat.num(kcal)) kcal")
                            .font(VelaFont.caption)
                            .foregroundStyle(VelaColor.textTertiary)
                            .lineLimit(2)
                        Spacer(minLength: VelaSpace.s2)
                        Button("Gestern kopieren") {
                            let count = store.copy(from: key, meal: meal.id, to: day, meal: meal.id)
                            if count > 0 { Feedback.play(.success) }
                        }
                        .buttonStyle(VelaButtonStyle(.secondary, size: .small))
                    }
                    .padding(.vertical, VelaSpace.s2)
                )
            }
        }
        guard meal.id == store.meals.last?.id, store.meals.count > 1,
              let skyr = BaseFoods.byID["base:skyr"], targets.protein - totals.protein >= 15 else { return nil }
        let portion = skyr.nutrients(grams: 250)
        return AnyView(
            Button {
                capture = CaptureRequest(meal: meal.id)
            } label: {
                HStack(alignment: .top, spacing: VelaSpace.s2) {
                    VelaIcon(name: .orbit, size: 16)
                        .foregroundStyle(VelaColor.accentRecovery)
                        .padding(.top, 1)
                    Text("Tipp: Skyr 250 g = \(PremiumFormat.num(portion.kcal)) kcal, \(PremiumFormat.num(portion.protein)) g Protein")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.vertical, VelaSpace.s3)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        )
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

    private func showUndo(_ text: String, _ entries: [FoodEntry]) {
        guard !entries.isEmpty else { return }
        removedTrigger += 1
        withAnimation(VelaMotion.standard) { undo = UndoState(text: text, entries: entries) }
    }

    private func undoToast(_ state: UndoState) -> some View {
        HStack(spacing: VelaSpace.s3) {
            Text(state.text)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
                .lineLimit(1)
            Spacer(minLength: VelaSpace.s2)
            Button {
                for entry in state.entries { store.restore(entry) }
                Feedback.play(.tick)
                withAnimation(VelaMotion.standard) { undo = nil }
            } label: {
                Text("Rückgängig")
                    .font(VelaFont.label)
                    .foregroundStyle(VelaColor.stateHighText)
                    .frame(minHeight: VelaLayout.hitTarget)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, VelaSpace.s4)
        .background(VelaColor.bgOverlay, in: RoundedRectangle(cornerRadius: VelaRadius.lg, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: VelaRadius.lg, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        .padding(.horizontal, VelaLayout.margin)
    }
}

// MARK: - Zeilen-Gestaltung

private enum MealRowPosition {
    case single, first, middle, last
}

private extension View {
    /// Zeile ohne eigenen Hintergrund (Fokus, Makros, Leiste, Hinweis).
    func plainNutritionRow(top: CGFloat, bottom: CGFloat) -> some View {
        listRowInsets(EdgeInsets(top: top, leading: VelaLayout.margin, bottom: bottom, trailing: VelaLayout.margin))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    /// Teil einer Mahlzeiten-Gruppe (Ebene 1): oben/unten gerundet, Trennlinie zwischen den Zeilen, Abstand zur
    /// nächsten Gruppe über der ersten Zeile.
    func mealRow(position: MealRowPosition) -> some View {
        let roundTop = position == .single || position == .first
        let roundBottom = position == .single || position == .last
        let radius = VelaRadius.xl
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: roundTop ? radius : 0,
            bottomLeadingRadius: roundBottom ? radius : 0,
            bottomTrailingRadius: roundBottom ? radius : 0,
            topTrailingRadius: roundTop ? radius : 0,
            style: .continuous
        )
        return listRowInsets(EdgeInsets(top: 0, leading: VelaLayout.margin + VelaSpace.s4, bottom: 0, trailing: VelaLayout.margin + VelaSpace.s2))
            .listRowSeparator(.hidden)
            .listRowBackground(
                ZStack(alignment: .top) {
                    shape.fill(VelaColor.bgSurface)
                    if !roundTop {
                        Rectangle()
                            .fill(VelaColor.borderSubtle)
                            .frame(height: 1)
                            .padding(.leading, VelaSpace.s4)
                    }
                }
                .padding(.horizontal, VelaLayout.margin)
                .padding(.top, roundTop ? VelaSpace.s3 : 0)
            )
            .padding(.top, roundTop ? VelaSpace.s3 : 0)
    }
}
