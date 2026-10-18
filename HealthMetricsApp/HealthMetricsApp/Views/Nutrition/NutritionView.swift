import SwiftUI

/// Teil 16 · Tagesansicht "Ernährung" (`1_tag.png`): Tagesleiste, Hero mit Ring und Makros, AyriAI-Hinweis,
/// Mahlzeiten-Karten mit Wischaktionen (links Löschen mit Rückgängig, rechts Verschieben) und die
/// schwebende Leiste "Essen erfassen". Es gilt der logische Tag (Teil 13).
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
    /// Teil 21: Abstand der Erfassen-Leiste und des Inhalts zur Tab-Leiste darunter.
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
            ScreenGlow(style: .strain)
            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                list
            }
            bottomBar
            if let undo {
                undoBanner(undo)
                    .padding(.bottom, 92 + bottomInset)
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
                    withAnimation(.premium(0.3)) { store.move(entry.id, to: meal.id) }
                    Feedback.play(.tick)
                }
            }
        }
        .task(id: undo?.id) {
            guard undo != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(.premium(0.3)) { undo = nil }
        }
        .appHaptic(.impact(weight: .medium), trigger: removedTrigger)
    }

    // MARK: Kopf

    /// Vela-Kopf: Datum als Untertitel (an anderen Tagen „Zurück zu heute“), Titel, Trends und Ziele (Übergang
    /// bis Phase 4), AyriAI und Profil.
    private var header: some View {
        VelaTabHeader(title: isToday ? "Ernährung" : dayTitle, extras: headerExtras) {
            if isToday {
                Text("Heute, " + dayTitleShort)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
            } else {
                Button {
                    withAnimation(.premium(0.3)) { day = todayKey }
                    Feedback.play(.tick)
                } label: {
                    HStack(spacing: 2) {
                        VelaIcon(name: .chevronLeft, size: 16)
                        Text("Zurück zu heute")
                    }
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .frame(minHeight: 20)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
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

    /// "Gestern" bzw. "Mo, 28. Sep".
    private var dayTitle: String {
        guard let date = CheckInDay.date(day), let today = CheckInDay.date(todayKey) else { return "Ernährung" }
        let diff = Calendar.current.dateComponents([.day], from: date, to: today).day ?? 0
        if diff == 1 { return "Gestern" }
        return "\(PremiumFormat.weekdayShort(date)), \(PremiumFormat.dayMonth(date))"
    }

    // MARK: Liste

    private var list: some View {
        ScrollViewReader { proxy in
            listContent
                // Teil 21: Tab erneut getippt → zurück zu heute und nach oben.
                .onChange(of: scrollToTopToken) { _, _ in
                    withAnimation(.premium(0.4)) {
                        day = todayKey
                        proxy.scrollTo(Self.topRowID, anchor: .top)
                    }
                }
        }
    }

    private static let topRowID = "nutrition-top"

    private var listContent: some View {
        List {
            NutritionWeekStrip(selected: $day, todayKey: todayKey, goal: { goals.targets(on: $0).kcal }) { store.totals(on: $0).kcal }
                .plainNutritionRow(top: 6, bottom: 8)
                .id(Self.topRowID)
            heroCard
                .plainNutritionRow(top: 6, bottom: 6)
            if let hint {
                hintCard(hint)
                    .plainNutritionRow(top: 6, bottom: 6)
            }
            ForEach(store.meals) { meal in
                mealSection(meal)
            }
            if isToday {
                FastingCard(fasting: fasting) { fastingSetup = true }
                    .plainNutritionRow(top: 18, bottom: 6)
            }
            Color.clear
                .frame(height: 110 + bottomInset)
                .plainNutritionRow(top: 0, bottom: 0)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .environment(\.defaultMinListRowHeight, 0)
    }

    // MARK: Hero

    private var heroCard: some View {
        let eaten = totals.kcal
        let target = max(targets.kcal, 1)
        let remaining = targets.kcal - eaten
        // Teil 19: Urlaub/Eigene Pause → nur protokollieren (gegessen statt "übrig", keine Bewertung).
        let logOnly = PauseCenter.caloriesLogOnly(dayKey: day)
        let over = !logOnly && eaten > targets.kcal * 1.05
        let burned = EnergyMath.burned(
            dayKey: day, todayKey: todayKey, weightKg: weightKg ?? 75, profile: profile, strainHistory: strainHistory
        )
        return VStack(spacing: 20) {
            ZStack {
                NutritionRing(fraction: eaten / target, lineWidth: 14)
                    .frame(width: 184, height: 184)
                VStack(spacing: 2) {
                    Text(PremiumFormat.num(logOnly ? eaten : abs(remaining)))
                        .font(AppPalette.font(46, .light))
                        .monospacedDigit()
                        .foregroundStyle(over ? NutritionPalette.over : AppPalette.textPrimary)
                        .rollingNumber(Int((logOnly ? eaten : remaining).rounded()))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(logOnly ? "kcal gegessen" : (remaining >= 0 ? "kcal übrig" : "kcal über dem Ziel"))
                        .font(AppPalette.font(13.5, .bold))
                        .foregroundStyle(remaining >= 0 || logOnly ? AppPalette.textSecondary : NutritionPalette.over)
                    Text(logOnly ? "nur protokolliert" : "Ziel \(PremiumFormat.num(targets.kcal))")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textMuted)
                        .padding(.top, 2)
                }
                .frame(width: 140)
                HStack {
                    sideStat(value: eaten, label: "Gegessen", color: AppPalette.textPrimary, alignment: .leading)
                    Spacer()
                    sideStat(value: burned, label: "Verbraucht", color: AppPalette.accentCoral, alignment: .trailing)
                }
            }
            .frame(height: 196)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(ringLabel(remaining: remaining, eaten: eaten))

            HStack(alignment: .top, spacing: 14) {
                MacroBar(title: "Protein", value: totals.protein, target: targets.protein, color: NutritionPalette.protein)
                MacroBar(title: "Kohlenhydr.", value: totals.carbs, target: targets.carbs, color: NutritionPalette.carbs)
                MacroBar(title: "Fett", value: totals.fat, target: targets.fat, color: NutritionPalette.fat)
            }

            Rectangle()
                .fill(Color.white.opacity(0.07))
                .frame(height: 1)

            HStack(spacing: 8) {
                footStat("Ballaststoffe", totals.fiber, "/ \(PremiumFormat.num(targets.fiber)) g")
                Spacer(minLength: 4)
                footStat("Zucker", totals.sugar, "g")
                Spacer(minLength: 4)
                footStat("Salz", totals.salt, "/ \(PremiumFormat.num(targets.salt)) g")
            }
        }
        .nutritionCard(padding: 20, tint: NutritionPalette.accent)
    }

    private func ringLabel(remaining: Double, eaten: Double) -> String {
        let eatenText = "gegessen \(Int(eaten.rounded())) kcal"
        if remaining >= 0 {
            return "\(Int(remaining.rounded())) kcal übrig von \(Int(targets.kcal)) kcal, " + eatenText
        }
        return "\(Int((-remaining).rounded())) kcal über dem Ziel, " + eatenText
    }

    private func sideStat(value: Double?, label: String, color: Color, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(value.map { PremiumFormat.num($0) } ?? "–")
                .font(AppPalette.number(22, .bold))
                .monospacedDigit()
                .foregroundStyle(color)
                .rollingNumber(Int((value ?? 0).rounded()))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(AppPalette.font(12, .bold))
                .foregroundStyle(AppPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(width: 76, alignment: alignment == .leading ? .leading : .trailing)
    }

    private func footStat(_ title: String, _ value: Double, _ suffix: String) -> some View {
        (Text(title + " ").foregroundColor(AppPalette.textSecondary)
         + Text(NutritionFormat.grams(value)).foregroundColor(AppPalette.textPrimary).bold()
         + Text(" " + suffix).foregroundColor(AppPalette.textSecondary))
            .font(AppPalette.font(12.5))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.75)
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

    private func hintCard(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(AppPalette.fillSuccess)
                .padding(.top, 2)
            Text(PremiumFormat.markdown(text))
                .font(AppPalette.font(14.5))
                .foregroundStyle(AppPalette.textPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .nutritionCard(padding: 18, tint: AppPalette.fillSuccess)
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
                .mealRow(position: index == entries.count - 1 ? .last : .middle)
        }
        if let empty {
            empty
                .mealRow(position: .last)
        }
    }

    private func mealHeader(_ meal: MealConfig, entries: [FoodEntry]) -> some View {
        let sum = NutritionTotals.sum(entries)
        return HStack(spacing: 12) {
            MealIcon(meal: meal, size: 44)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(meal.name)
                        .font(AppPalette.font(18, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .lineLimit(1)
                    if let first = entries.first {
                        Text(PremiumFormat.time(first.ts))
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textMuted)
                    }
                }
                Text(entries.isEmpty ? emptySubtitle(meal) : "P \(NutritionFormat.grams(sum.protein)) · K \(NutritionFormat.grams(sum.carbs)) · F \(NutritionFormat.grams(sum.fat))")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(entries.isEmpty ? "–" : NutritionFormat.kcal(sum.kcal))
                .font(AppPalette.font(18, .heavy))
                .monospacedDigit()
                .foregroundStyle(AppPalette.textPrimary)
                .rollingNumber(Int(sum.kcal.rounded()))
            Button {
                capture = CaptureRequest(meal: meal.id)
                Feedback.play(.press)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(width: 36, height: 36)
                    .background(NutritionPalette.accent, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(PlayfulPressStyle())
            .accessibilityLabel("\(meal.name) erfassen")
        }
        .padding(.vertical, 12)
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
            withAnimation(.premium(0.3)) { self.day = targetKey }
        }
    }

    private func entryRow(_ entry: FoodEntry) -> some View {
        Button {
            editing = entry
            Feedback.play(.tick)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(entry.name)
                            .font(AppPalette.font(16, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                            .lineLimit(1)
                        if let id = entry.foodId, store.isFavorite(id) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(NutritionPalette.estimate)
                        }
                        if entry.source == .ai {
                            Text("Schätzung")
                                .font(AppPalette.font(10.5, .bold))
                                .foregroundStyle(NutritionPalette.estimate)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(NutritionPalette.estimate.opacity(0.12), in: Capsule())
                        }
                    }
                    Text(subtitle(entry))
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(NutritionFormat.kcal(entry.kcal))
                    .font(AppPalette.font(16, .bold))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textPrimary)
            }
            .padding(.vertical, 12)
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
            .tint(AppPalette.accentBlue)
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

    /// Leere Mahlzeit (nur heute): gestrige gleiche Mahlzeit kopieren oder ein Protein-Tipp für Snacks.
    private func emptyRow(_ meal: MealConfig) -> AnyView? {
        guard isToday, store.entries(on: day, meal: meal.id).isEmpty else { return nil }
        if let today = CheckInDay.date(day), let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today) {
            let key = CheckInDay.key(yesterday)
            let previous = store.entries(on: key, meal: meal.id)
            if !previous.isEmpty {
                let kcal = NutritionTotals.sum(previous).kcal
                return AnyView(
                    Button {
                        let count = store.copy(from: key, meal: meal.id, to: day, meal: meal.id)
                        if count > 0 { Feedback.play(.success) }
                    } label: {
                        emptyLabel("Noch frei – **gestriges \(meal.name) kopieren** (\(PremiumFormat.num(kcal)) kcal)")
                    }
                    .buttonStyle(.plain)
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
                emptyLabel("Tipp: Skyr 250 g = \(PremiumFormat.num(portion.kcal)) kcal, \(PremiumFormat.num(portion.protein)) g Protein")
            }
            .buttonStyle(.plain)
        )
    }

    private func emptyLabel(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppPalette.fillSuccess)
                .padding(.top, 1)
            Text(PremiumFormat.markdown(text))
                .font(AppPalette.font(13.5))
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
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
        withAnimation(.premium(0.3)) { undo = UndoState(text: text, entries: entries) }
    }

    private func undoBanner(_ state: UndoState) -> some View {
        HStack(spacing: 12) {
            Text(state.text)
                .font(AppPalette.font(14, .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 8)
            Button {
                for entry in state.entries { store.restore(entry) }
                Feedback.play(.tick)
                withAnimation(.premium(0.3)) { undo = nil }
            } label: {
                Text("Rückgängig")
                    .font(AppPalette.font(14, .heavy))
                    .foregroundStyle(NutritionPalette.accent)
                    .frame(minHeight: 44)
            }
            .buttonStyle(PlayfulPressStyle())
        }
        .padding(.horizontal, 18)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        .padding(.horizontal, 16)
    }

    // MARK: Untere Leiste

    private var bottomBar: some View {
        let meal = isToday ? store.defaultMeal() : max(0, store.meals.count - 1)
        return HStack(spacing: 8) {
            Button {
                capture = CaptureRequest(meal: meal)
                Feedback.play(.press)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "plus")
                        .font(.system(size: 17, weight: .bold))
                    Text("Essen erfassen")
                        .font(AppPalette.headline(14, .bold))
                        .pulseHeadline(14)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .foregroundStyle(AppPalette.onAccent)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(NutritionPalette.accent, in: Capsule())
            }
            .buttonStyle(PlayfulPressStyle())
            barButton("barcode", label: "Barcode scannen", tint: AppPalette.textPrimary) {
                capture = CaptureRequest(meal: meal, start: .scan)
            }
            barButton("camera", label: "Foto erkennen", tint: AppPalette.textPrimary) {
                capture = CaptureRequest(meal: meal, start: .photo)
            }
        }
        .padding(8)
        .background(AppPalette.surface.opacity(0.97), in: Capsule())
        .overlay(Capsule().strokeBorder(AppPalette.border, lineWidth: 1))
        .padding(.horizontal, 20)
        .padding(.bottom, 8 + bottomInset)
    }

    private func barButton(_ icon: String, label: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.play(.press)
            action()
        } label: {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 56, height: 56)
                .background(Color.white.opacity(0.08), in: Circle())
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityLabel(label)
    }
}

// MARK: - Zeilen-Gestaltung

private enum MealRowPosition {
    case single, first, middle, last
}

private extension View {
    /// Zeile ohne eigenen Hintergrund (Leiste, Hero, Hinweis).
    func plainNutritionRow(top: CGFloat, bottom: CGFloat) -> some View {
        listRowInsets(EdgeInsets(top: top, leading: 16, bottom: bottom, trailing: 16))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }

    /// Teil einer Mahlzeiten-Karte: Hintergrund mit oben/unten gerundeten Ecken, Trennlinie zwischen den
    /// Zeilen, Abstand zur nächsten Karte unter der letzten Zeile.
    func mealRow(position: MealRowPosition) -> some View {
        let roundTop = position == .single || position == .first
        let roundBottom = position == .single || position == .last
        let radius: CGFloat = 24
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: roundTop ? radius : 0,
            bottomLeadingRadius: roundBottom ? radius : 0,
            bottomTrailingRadius: roundBottom ? radius : 0,
            topTrailingRadius: roundTop ? radius : 0,
            style: .continuous
        )
        return listRowInsets(EdgeInsets(top: 0, leading: 32, bottom: 0, trailing: 26))
            .listRowSeparator(.hidden)
            .listRowBackground(
                ZStack(alignment: .top) {
                    shape.fill(Color.white.opacity(0.045))
                    if !roundTop {
                        Rectangle()
                            .fill(Color.white.opacity(0.06))
                            .frame(height: 1)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, roundTop ? 12 : 0)
            )
            .padding(.top, roundTop ? 12 : 0)
    }
}
