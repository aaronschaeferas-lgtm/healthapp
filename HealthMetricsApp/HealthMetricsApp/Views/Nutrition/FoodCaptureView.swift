import PhotosUI
import SwiftUI

/// Nachtgold · Fenster „Essen erfassen“ (bundle.js `LogWindow`): Kopf mit Tag, Mahlzeit (nach Uhrzeit vorgewählt),
/// Suche über eigene Einträge, Grundnahrungsmittel und Open Food Facts, vier Wege (Foto, Barcode, Sprechen, Schnell)
/// und drei Listen (Zuletzt, Favoriten, Meine Gerichte). Plus nimmt die übliche Portion, ein zweites Tippen nimmt sie
/// wieder heraus; Tippen auf die Zeile öffnet die Portion. Unten sammelt eine Leiste, was dazukam („Fertig“).
/// Beim Schließen meldet das Fenster die neuen Einträge (`onFinished`) – der Aufrufer zeigt „Rückgängig“.
struct FoodCaptureView: View {
    @ObservedObject var store: NutritionStore
    let day: String
    let targets: NutritionTargets
    let initialMeal: Int
    /// Direkt mit Scanner bzw. Foto starten.
    var startAction: StartAction? = nil
    let onClose: () -> Void
    /// Neue Einträge dieses Fensters (beim Schließen, auch per Wischen).
    var onFinished: (([FoodEntry]) -> Void)? = nil

    enum StartAction {
        case scan, photo
    }

    enum Route: Hashable {
        case food(FoodItem)
        case quick
        case speak
        case review(AIFoodReviewView.Input)
        case custom(String)
        /// Rezept bearbeiten (nil = neu).
        case recipe(String?)
    }

    @State private var meal = 0
    @State private var loaded = false
    @State private var path: [Route] = []
    @State private var query = ""
    @State private var remote: [FoodItem] = []
    @State private var searching = false
    @State private var offline = false
    @State private var initialIDs: Set<UUID> = []
    /// Per Plus hinzugefügt: Schlüssel der Zeile → neue Einträge (zweites Tippen nimmt sie heraus).
    @State private var added: [String: [UUID]] = [:]
    @State private var reported = false
    @State private var showAllRecent = false
    @State private var scanning = false
    @State private var photoChoice = false
    @State private var cameraShown = false
    @State private var libraryShown = false
    @State private var photoItem: PhotosPickerItem?
    @FocusState private var searchFocused: Bool

    var body: some View {
        NavigationStack(path: $path) {
            root
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .food(let food):
                        FoodDetailView(
                            store: store, food: food, day: day, targets: targets, initialMeal: meal,
                            onDone: { _ in path.removeAll() },
                            onBack: { path.removeLast() }
                        )
                        .toolbar(.hidden, for: .navigationBar)
                    case .quick:
                        QuickAddView(store: store, day: day, meal: meal) {
                            path.removeAll()
                        } onBack: {
                            path.removeLast()
                        }
                        .toolbar(.hidden, for: .navigationBar)
                    case .speak:
                        NGTextLogView { text in
                            path.append(.review(.text(text)))
                        } onBack: {
                            path.removeLast()
                        }
                        .toolbar(.hidden, for: .navigationBar)
                    case .review(let input):
                        AIFoodReviewView(
                            store: store, day: day, meal: meal, input: input,
                            onAdded: { _ in path.removeAll() },
                            onCancel: { path.removeLast() }
                        )
                        .toolbar(.hidden, for: .navigationBar)
                    case .recipe(let id):
                        RecipeEditorView(store: store, recipeID: id) { path.removeLast() }
                            .toolbar(.hidden, for: .navigationBar)
                    case .custom(let name):
                        CustomFoodView(draft: CustomFoodView.Draft(name: name)) { food in
                            store.remember(food)
                            path.removeLast()
                            path.append(.food(food))
                        } onCancel: {
                            path.removeLast()
                        }
                        .toolbar(.hidden, for: .navigationBar)
                    }
                }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            meal = initialMeal
            initialIDs = Set(store.entries(on: day).map(\.id))
            if let startAction {
                // Erst nach dem Hochfahren des Fensters.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    switch startAction {
                    case .scan: scanning = true
                    case .photo: photoChoice = true
                    }
                }
            }
        }
        .onDisappear {
            guard !reported else { return }
            reported = true
            let entries = sessionEntries
            if !entries.isEmpty { onFinished?(entries) }
        }
        .fullScreenCover(isPresented: $scanning) {
            BarcodeScanView(store: store, day: day, meal: meal, targets: targets) { _ in
            } onClose: {
                scanning = false
            }
        }
        .fullScreenCover(isPresented: $cameraShown) {
            CameraPicker { image in
                cameraShown = false
                if let image { path.append(.review(.photo(NutritionAI.downscaled(image)))) }
            }
            .ignoresSafeArea()
        }
        .photosPicker(isPresented: $libraryShown, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = NutritionAI.downscaledImage(data: data) {
                    path.append(.review(.photo(image)))
                }
                photoItem = nil
            }
        }
        .confirmationDialog("Foto für AyriAI", isPresented: $photoChoice, titleVisibility: .visible) {
            if CameraPicker.isAvailable {
                Button("Foto aufnehmen") { cameraShown = true }
            }
            Button("Aus Mediathek wählen") { libraryShown = true }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("AyriAI erkennt die Lebensmittel und schätzt die Mengen. Das Foto wird nicht gespeichert.")
        }
    }

    /// Einträge, die seit dem Öffnen dazukamen (über alle Wege).
    private var sessionEntries: [FoodEntry] {
        guard loaded else { return [] }
        return store.entries(on: day).filter { !initialIDs.contains($0.id) }
    }

    // MARK: Fenster

    private var root: some View {
        let session = sessionEntries
        return ZStack(alignment: .bottom) {
            NGTrainingBackdrop(tone: .leaf)
            ScrollView {
                VStack(alignment: .leading, spacing: NGSpace.m) {
                    NGWindowHead(kicker: dayLabel, title: "Essen erfassen", onClose: onClose)
                    NGSegmented(options: store.meals.map { (value: $0.id, label: Self.shortName($0.name)) },
                                selection: $meal, accessibilityLabel: "Mahlzeit")
                    searchField
                    if query.trimmed.isEmpty {
                        methodTiles
                        copyYesterdayCard
                        recentCard
                        favoritesCard
                        dishesCard
                    } else {
                        searchResults
                    }
                }
                .padding(.horizontal, NGLayout.margin)
                .padding(.top, NGSpace.l)
                .padding(.bottom, session.isEmpty ? 40 : 150)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            if !session.isEmpty {
                dock(session)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(NGMotion.luxe(0.52), value: session.isEmpty)
        .task(id: query) { await searchRemote() }
    }

    /// „Mittagessen“ → „Mittag“ für die Mahlzeit-Wahl.
    static func shortName(_ name: String) -> String {
        let short = name.replacingOccurrences(of: "essen", with: "")
        return short.isEmpty ? name : short
    }

    private var dayLabel: String {
        guard let date = CheckInDay.date(day) else { return "" }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Heute" }
        if calendar.isDateInYesterday(date) { return "Gestern" }
        return "\(PremiumFormat.weekdayShort(date)), \(PremiumFormat.dayMonth(date))"
    }

    private var searchField: some View {
        HStack(spacing: NGSpace.s) {
            NGIcon(name: .search, size: 18)
                .foregroundStyle(NGColor.inkMuted)
            TextField("", text: $query, prompt: Text("Lebensmittel oder Gericht suchen").foregroundStyle(NGColor.inkMuted))
                .ngFont(.body)
                .foregroundStyle(NGColor.ink)
                .tint(NGColor.gold)
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !query.isEmpty {
                NGTextButton("Leeren") { query = "" }
            }
        }
        .padding(.leading, NGSpace.l)
        .padding(.trailing, NGSpace.xs)
        .frame(height: 50)
        .ngMaterial(radius: 18)
        .ngFocusRing(searchFocused, radius: 18)
        .accessibilityLabel("Suchen")
    }

    // MARK: Wege

    private var methodTiles: some View {
        HStack(spacing: NGSpace.xs) {
            methodTile(title: "Foto", icon: .camera) {
                searchFocused = false
                photoChoice = true
            }
            methodTile(title: "Barcode", icon: .barcode) {
                searchFocused = false
                scanning = true
            }
            methodTile(title: "Sprechen", icon: .mic) {
                searchFocused = false
                path.append(.speak)
            }
            methodTile(title: "Schnell", icon: .bolt) {
                path.append(.quick)
            }
        }
    }

    private func methodTile(title: String, icon: NGIconName, action: @escaping () -> Void) -> some View {
        Button {
            Feedback.ng(.snap)
            action()
        } label: {
            VStack(spacing: 8) {
                NGIcon(name: icon, size: 20)
                    .foregroundStyle(NGColor.leafLight)
                    .frame(width: 42, height: 42)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(NGColor.leaf.opacity(0.16)))
                Text(title)
                    .font(Font(NGFont.uiFont(size: 14, weight: 600, tabular: false)))
                    .foregroundStyle(NGColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.top, 14)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .ngMaterial(radius: 20)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.ngCard)
        .accessibilityLabel(title)
    }

    // MARK: Listen

    /// „Wie gestern“: dieselbe Mahlzeit vom Vortag mit einem Plus.
    @ViewBuilder
    private var copyYesterdayCard: some View {
        if let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: CheckInDay.date(day) ?? Date()) {
            let key = CheckInDay.key(yesterday)
            let previous = store.entries(on: key, meal: meal)
            if !previous.isEmpty {
                let currentMeal = meal
                VStack(spacing: 0) {
                    foodRow(key: "yesterday-\(currentMeal)", title: "\(store.meal(currentMeal).name) wie gestern",
                            sub: previous.prefix(3).map(\.name).joined(separator: ", "),
                            kcal: NutritionTotals.sum(previous).kcal, onOpen: nil) {
                        _ = store.copy(from: key, meal: currentMeal, to: day, meal: currentMeal)
                    }
                }
                .padding(.horizontal, NGSpace.l)
                .padding(.vertical, 4)
                .ngMaterial()
            }
        }
    }

    private var recentCard: some View {
        let foods = store.recentFoods()
        let shown = showAllRecent ? foods : Array(foods.prefix(6))
        return NGNutritionCard(title: "Zuletzt") {
            if foods.isEmpty {
                emptyNote("Noch nichts erfasst. Such oben nach einem Lebensmittel – es landet danach hier.")
            } else {
                foodList(shown)
                if foods.count > shown.count {
                    NGTextButton("Alle \(foods.count) zeigen") {
                        withAnimation(NGMotion.luxe(0.4)) { showAllRecent = true }
                    }
                }
            }
        }
    }

    private var favoritesCard: some View {
        NGNutritionCard(title: "Favoriten") {
            if store.favoriteFoods.isEmpty {
                emptyNote("Noch keine Favoriten. Stern in einem Lebensmittel antippen.")
            } else {
                foodList(store.favoriteFoods)
            }
        }
    }

    /// Eigene Gerichte (Rezepte) und gesicherte Mahlzeiten.
    private var dishesCard: some View {
        NGNutritionCard(title: "Meine Gerichte", action: (title: "Neu", run: { path.append(.recipe(nil)) })) {
            if store.recipeFoods.isEmpty && store.savedMeals.isEmpty {
                emptyNote("Noch keine Gerichte. Leg eins an oder sichere eine Mahlzeit als Gericht.")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(store.recipeFoods.enumerated()), id: \.element.id) { index, food in
                        if index > 0 { divider }
                        row(food)
                    }
                    ForEach(Array(store.savedMeals.enumerated()), id: \.element.id) { index, saved in
                        if index > 0 || !store.recipeFoods.isEmpty { divider }
                        savedMealRow(saved)
                    }
                }
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(NGColor.hairline).frame(height: 0.5)
    }

    private func emptyNote(_ text: String) -> some View {
        Text(text)
            .ngFont(.meta)
            .foregroundStyle(NGColor.inkMuted)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 4)
    }

    private func foodList(_ foods: [FoodItem]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(foods.enumerated()), id: \.element.id) { index, food in
                if index > 0 { divider }
                row(food)
            }
        }
    }

    /// Lebensmittel: Name (Gericht, Schätzung), übliche Portion, Kalorien, Plus.
    private func row(_ food: FoodItem) -> some View {
        let last = store.lastAmount(for: food)
        let nutrients = food.nutrients(grams: last.amount * last.unit.grams)
        var badges: [String] = []
        if food.source == .recipe { badges.append("Gericht") }
        if food.source == .ai { badges.append("Schätzung") }
        let currentMeal = meal
        return foodRow(key: food.id, title: food.name, badges: badges, favorite: store.isFavorite(food.id),
                       sub: Self.subtitle(food, amount: last.amount, unit: last.unit), kcal: nutrients.kcal,
                       onOpen: { path.append(.food(food)) }) {
            _ = store.add(food: food, amount: last.amount, unit: last.unit, meal: currentMeal, day: day)
        }
        .contextMenu {
            if food.source == .recipe {
                Button { path.append(.recipe(food.id)) } label: { Label("Gericht bearbeiten", systemImage: "pencil") }
                Button(role: .destructive) { store.deleteRecipe(food.id) } label: { Label("Gericht löschen", systemImage: "trash") }
            } else {
                Button { store.toggleFavorite(food) } label: {
                    Label(store.isFavorite(food.id) ? "Kein Favorit mehr" : "Favorit", systemImage: store.isFavorite(food.id) ? "star.slash" : "star")
                }
            }
        }
    }

    private func savedMealRow(_ saved: SavedMeal) -> some View {
        let currentMeal = meal
        return foodRow(key: "saved-" + saved.id.uuidString, title: saved.name, badges: ["Mahlzeit"],
                       sub: saved.items.prefix(3).map(\.name).joined(separator: ", "), kcal: saved.totals.kcal,
                       onOpen: nil) {
            _ = store.add(savedMeal: saved, meal: currentMeal, day: day)
        }
        .contextMenu {
            Button(role: .destructive) { store.deleteSavedMeal(saved.id) } label: {
                Label("Mahlzeit löschen", systemImage: "trash")
            }
        }
    }

    /// Zeile mit Plus: das Plus fügt hinzu (Haken), ein zweites Tippen nimmt es wieder heraus.
    private func foodRow(key: String, title: String, badges: [String] = [], favorite: Bool = false, sub: String,
                         kcal: Double, onOpen: (() -> Void)?, onAdd: @escaping () -> Void) -> some View {
        let isAdded = added[key] != nil
        return HStack(spacing: 10) {
            Button {
                guard let onOpen else { return }
                searchFocused = false
                onOpen()
            } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(title)
                                .font(Font(NGFont.uiFont(size: 15, weight: 600, tabular: false)))
                                .foregroundStyle(NGColor.ink)
                                .lineLimit(1)
                            if favorite {
                                NGIcon(name: .starFill, size: 11)
                                    .foregroundStyle(NGColor.goldLight)
                                    .accessibilityLabel("Favorit")
                            }
                            ForEach(badges, id: \.self) { badge in
                                NGBadge(text: badge)
                            }
                        }
                        Text(sub)
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkMuted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(PremiumFormat.num(kcal))
                            .font(NGFont.fixed(16, weight: 600))
                            .foregroundStyle(NGColor.ink)
                        Text("kcal")
                            .font(NGFont.fixed(15, weight: 500))
                            .foregroundStyle(NGColor.inkMuted)
                    }
                    .fixedSize()
                }
                .padding(.vertical, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(.ngRow)
            .disabled(onOpen == nil)
            .accessibilityElement(children: .combine)
            .accessibilityHint(onOpen == nil ? "" : "Portion wählen")
            Button {
                toggleAdd(key: key, onAdd: onAdd)
            } label: {
                NGIcon(name: isAdded ? .check : .plus, size: 18, strokeWidth: 2.2)
                    .foregroundStyle(isAdded ? NGColor.onGold : NGColor.ink)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(isAdded ? NGColor.leaf : NGColor.fillSoft))
                    .scaleEffect(isAdded ? 1.06 : 1)
                    .frame(width: NGLayout.hitTarget, height: NGLayout.hitTarget)
                    .contentShape(Circle())
            }
            .buttonStyle(.ngGlass)
            .accessibilityLabel(isAdded ? "\(title) hinzugefügt, zum Entfernen tippen" : "\(title) hinzufügen")
            .padding(.trailing, -5)
        }
    }

    private func toggleAdd(key: String, onAdd: () -> Void) {
        if let ids = added[key] {
            for id in ids { _ = store.delete(id) }
            Feedback.ng(.veryLight)
            withAnimation(NGMotion.luxe(0.38)) { added[key] = nil }
            return
        }
        let before = Set(store.entries(on: day).map(\.id))
        onAdd()
        let new = store.entries(on: day).map(\.id).filter { !before.contains($0) }
        guard !new.isEmpty else { return }
        if new.count > 1 { Feedback.ng(.doubleShort) } else { Feedback.ng(.snap) }
        withAnimation(NGMotion.luxe(0.38)) { added[key] = new }
    }

    /// Leiste unten: was dazukam, und „Fertig“.
    private func dock(_ session: [FoodEntry]) -> some View {
        let kcal = NutritionTotals.sum(session).kcal
        let meals = Set(session.map(\.meal))
        var status = session.count == 1 ? "1 Eintrag" : "\(session.count) Einträge"
        if meals.count == 1, let only = meals.first { status += " in " + store.meal(only).name }
        status += " · " + PremiumFormat.num(kcal) + " kcal"
        return VStack(spacing: 10) {
            Text(status)
                .ngFont(.meta)
                .foregroundStyle(NGColor.inkSoft)
                .contentTransition(.numericText())
            NGGoldButton(title: "Fertig", action: onClose)
        }
        .padding(.horizontal, NGLayout.margin)
        .padding(.top, 28)
        .padding(.bottom, NGSpace.s)
        .background(
            LinearGradient(colors: [NGColor.ground.opacity(0), NGColor.ground.opacity(0.92), NGColor.ground],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        )
    }

    // MARK: Suche

    /// Mehrere Wörter, Zahlen oder Kommas → eher eine Beschreibung als ein Suchbegriff.
    private var looksLikeDescription: Bool {
        let text = query.trimmed
        let words = text.split(separator: " ").count
        return words >= 3 || text.contains(",") || (words >= 2 && text.contains(where: \.isNumber))
    }

    private var describeCard: some View {
        Button {
            searchFocused = false
            path.append(.review(.text(query.trimmed)))
        } label: {
            HStack(spacing: 12) {
                NGAiOrb(size: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Mit AyriAI erfassen")
                        .font(Font(NGFont.uiFont(size: 15, weight: 600, tabular: false)))
                        .foregroundStyle(NGColor.ink)
                    Text("„\(query.trimmed)“")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(2)
                }
                Spacer(minLength: 6)
                NGIcon(name: .chevron, size: 16)
                    .foregroundStyle(NGColor.inkMuted)
            }
            .padding(NGSpace.l)
            .ngMaterial()
            .contentShape(Rectangle())
        }
        .buttonStyle(.ngCard)
    }

    private var searchResults: some View {
        let local = store.searchLocal(query)
        let localIDs = Set(local.map(\.id))
        let online = remote.filter { !localIDs.contains($0.id) }
        let nothing = local.isEmpty && online.isEmpty && !searching
        return VStack(alignment: .leading, spacing: NGSpace.m) {
            if looksLikeDescription {
                describeCard
            }
            if !local.isEmpty {
                NGNutritionCard(title: "Eigene & Grundnahrungsmittel") {
                    foodList(local)
                }
            }
            if offline || searching || !online.isEmpty {
                NGNutritionCard(title: "Markenprodukte") {
                    if offline {
                        emptyNote("Wird gesucht, sobald du online bist.")
                    } else if online.isEmpty {
                        ProgressView()
                            .controlSize(.small)
                            .tint(NGColor.inkSoft)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                    } else {
                        foodList(online)
                        Text("Produktdaten: Open Food Facts (ODbL)")
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkMuted)
                    }
                }
            }
            if nothing {
                VStack(spacing: 8) {
                    NGIcon(name: .search, size: 22)
                        .foregroundStyle(NGColor.inkMuted)
                    Text("Nichts gefunden")
                        .ngFont(.headline)
                        .foregroundStyle(NGColor.ink)
                    Text("Barcode scannen, AyriAI beschreiben lassen oder selbst anlegen.")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
            }
            if !looksLikeDescription, query.trimmed.count >= 2 {
                describeCard
            }
            VStack(spacing: 0) {
                NGNutritionLinkRow(title: "Eigenes Lebensmittel anlegen", icon: .plus) {
                    searchFocused = false
                    path.append(.custom(query.trimmed))
                }
                divider
                NGNutritionLinkRow(title: "Gericht anlegen", icon: .plus) {
                    searchFocused = false
                    path.append(.recipe(nil))
                }
            }
            .padding(.horizontal, NGSpace.l)
            .padding(.vertical, 4)
            .ngMaterial()
        }
    }

    private func searchRemote() async {
        let text = query.trimmed
        remote = []
        offline = false
        guard text.count >= 3 else { searching = false; return }
        try? await Task.sleep(for: .milliseconds(450))
        guard !Task.isCancelled else { return }
        searching = true
        defer { if !Task.isCancelled { searching = false } }
        do {
            let items = try await OpenFoodFactsService.shared.search(text)
            guard !Task.isCancelled else { return }
            remote = items
        } catch OpenFoodFactsService.LookupError.offline {
            offline = true
        } catch {
            remote = []
        }
    }

    /// "250 g · Milbona", "1 Stück (120 g)", "180 g · gekocht".
    static func subtitle(_ food: FoodItem, amount: Double, unit: FoodUnit) -> String {
        var text = unit.isBase
            ? "\(NutritionFormat.amount(amount)) \(unit.name)"
            : "\(NutritionFormat.amount(amount)) \(unit.name)" + (unit.name.contains("(") ? "" : " (\(NutritionFormat.amount(amount * unit.grams)) g)")
        if let brand = food.brand, !brand.isEmpty { text += " · \(brand)" } else if let note = food.note { text += " · \(note)" }
        return text
    }
}

// MARK: - Schnell erfassen

/// Nachtgold · „Schnell“ (bundle.js `QuickAdd`): Kalorien groß mit Plus/Minus (Halten wiederholt), Makros freiwillig,
/// Name freiwillig. Bestehender Eintrag: Mahlzeit wählbar, „Entfernen“ und „Sichern“.
struct QuickAddView: View {
    @ObservedObject var store: NutritionStore
    let day: String
    let meal: Int
    /// Bestehender Schnell-Eintrag (Bearbeiten).
    var entry: FoodEntry? = nil
    let onDone: () -> Void
    let onBack: () -> Void

    @State private var name = ""
    @State private var kcal: Double = 300
    @State private var protein: Double = 0
    @State private var carbs: Double = 0
    @State private var fat: Double = 0
    @State private var selectedMeal = 0
    @State private var loaded = false
    @State private var typingKcal = false
    @State private var kcalText = ""

    var body: some View {
        NGNutritionWindow {
            NGWindowHead(title: entry == nil ? "Schnell" : "Schnell erfasst", small: true, onBack: onBack)
            NGStepper(accessibilityName: "Kalorien", canDecrement: kcal > 10, onStep: { direction in
                kcal = max(10, kcal + Double(direction) * 10)
                Feedback.ng(.veryLight)
            }) {
                Button {
                    kcalText = String(Int(kcal))
                    typingKcal = true
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(PremiumFormat.num(kcal))
                            .ngFont(.numeralL)
                            .foregroundStyle(NGColor.ink)
                            .contentTransition(.numericText())
                        Text("kcal")
                            .font(NGFont.fixed(26, weight: 400, tabular: false))
                            .foregroundStyle(NGColor.inkMuted)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Kalorien \(Int(kcal)), eintippen")
            }
            .padding(NGSpace.l)
            .ngMaterial()
            NGNutritionCard(title: "Makros") {
                macroRow("Eiweiß", value: $protein)
                macroRow("Kohlenhydrate", value: $carbs)
                macroRow("Fett", value: $fat)
                Text("Freiwillig. Ohne Makros zählt der Eintrag nur zu den Kalorien.")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
            }
            NGNutritionField(label: "Name", placeholder: "Zum Beispiel: Kuchen beim Bäcker", text: $name)
            if entry != nil {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Mahlzeit")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                    NGSegmented(options: store.meals.map { (value: $0.id, label: FoodCaptureView.shortName($0.name)) },
                                selection: $selectedMeal, small: true, accessibilityLabel: "Mahlzeit")
                }
            }
        } dock: {
            if let entry {
                HStack(spacing: NGSpace.s) {
                    NGTextButton("Entfernen", role: .danger, icon: .trash) {
                        _ = store.delete(entry.id)
                        Feedback.ng(.snap)
                        onDone()
                    }
                    NGGoldButton(title: "Sichern", action: save)
                }
            } else {
                NGGoldButton(title: "Zu \(store.meal(selectedMeal).name) hinzufügen", icon: .plus, action: save)
            }
        }
        .alert("Kalorien", isPresented: $typingKcal) {
            TextField("kcal", text: $kcalText)
                .keyboardType(.numberPad)
            Button("Übernehmen") {
                if let value = Double(kcalText.trimmed), value > 0 { kcal = min(value, 9999) }
            }
            Button("Abbrechen", role: .cancel) {}
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            selectedMeal = entry?.meal ?? meal
            if let entry {
                name = entry.name == "Schnell erfasst" ? "" : entry.name
                kcal = max(10, entry.kcal.rounded())
                protein = entry.protein.rounded()
                carbs = entry.carbs.rounded()
                fat = entry.fat.rounded()
            }
        }
    }

    private func macroRow(_ label: String, value: Binding<Double>) -> some View {
        NGOptionRow(label: label) {
            NGStepper(accessibilityName: label, canDecrement: value.wrappedValue > 0, compact: true, onStep: { direction in
                value.wrappedValue = max(0, value.wrappedValue + Double(direction) * 5)
                Feedback.ng(.veryLight)
            }) {
                Text(PremiumFormat.num(value.wrappedValue) + " g")
                    .font(NGFont.fixed(16, weight: 600))
                    .foregroundStyle(NGColor.ink)
            }
        }
    }

    private static func optional(_ value: Double) -> Double? {
        guard value > 0 else { return nil }
        return value
    }

    private func save() {
        if let entry {
            _ = store.delete(entry.id)
        }
        _ = store.addQuick(name: name.trimmed.isEmpty ? nil : name.trimmed, kcal: kcal,
                           protein: Self.optional(protein), carbs: Self.optional(carbs), fat: Self.optional(fat),
                           meal: selectedMeal, day: day, at: entry?.ts ?? Date())
        Feedback.ng(.snap)
        onDone()
    }
}
