import PhotosUI
import SwiftUI

/// Vela · Sheet „Erfassen“ (Teil 16): Titel mit Mahlzeit-Wahl, Suche (live: eigene Einträge und
/// Favoriten zuerst, dann Grundnahrungsmittel, dann Open Food Facts), den Aktionen Scannen/Foto/Schnell,
/// "Beschreiben" über AyriAI, "Gestriges … kopieren" und den Tabs Zuletzt/Favoriten. "+" übernimmt die letzte Menge direkt (Haken, Haptik, Zähler
/// im Fertig-Button), ein Tipp auf den Namen öffnet das Detail. Mehrere Einträge hintereinander, erst
/// "Fertig" schließt.
struct FoodCaptureView: View {
    @ObservedObject var store: NutritionStore
    let day: String
    let targets: NutritionTargets
    let initialMeal: Int
    /// Direkt mit Scanner bzw. Foto starten (Knöpfe der Tagesansicht).
    var startAction: StartAction? = nil
    let onClose: () -> Void

    enum StartAction {
        case scan, photo
    }

    enum Route: Hashable {
        case food(FoodItem)
        case quick
        case review(AIFoodReviewView.Input)
        case custom(String)
        /// Rezept bearbeiten (nil = neu).
        case recipe(String?)
    }

    enum Tab: String, CaseIterable {
        case recent = "Zuletzt"
        case favorites = "Favoriten"
        case recipes = "Rezepte"
        case meals = "Mahlzeiten"
    }

    @StateObject private var dictation = SpeechDictation()
    @State private var meal = 0
    @State private var loaded = false
    @State private var path: [Route] = []
    @State private var query = ""
    @State private var remote: [FoodItem] = []
    @State private var searching = false
    @State private var offline = false
    @State private var tab: Tab = .recent
    @State private var addedCount = 0
    @State private var justAdded: Set<String> = []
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
                            onDone: { added in
                                if added { addedCount += 1 }
                                path.removeAll()
                            },
                            onBack: { path.removeLast() }
                        )
                        .toolbar(.hidden, for: .navigationBar)
                    case .quick:
                        QuickAddView(store: store, day: day, meal: meal) {
                            addedCount += 1
                            path.removeAll()
                        } onBack: {
                            path.removeLast()
                        }
                        .toolbar(.hidden, for: .navigationBar)
                    case .review(let input):
                        AIFoodReviewView(
                            store: store, day: day, meal: meal, input: input,
                            onAdded: { count in
                                addedCount += count
                                path.removeAll()
                            },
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
            if let startAction {
                // Erst nach dem Hochfahren des Sheets.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                    switch startAction {
                    case .scan: scanning = true
                    case .photo: photoChoice = true
                    }
                }
            }
        }
        .onDisappear { if dictation.isRecording { dictation.stop() } }
        .fullScreenCover(isPresented: $scanning) {
            BarcodeScanView(store: store, day: day, meal: meal, targets: targets) { count in
                addedCount += count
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

    // MARK: Hauptseite

    private var root: some View {
        ZStack {
            VelaColor.bgRaised.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, VelaLayout.margin)
                    .padding(.top, VelaSpace.s5)
                ScrollView {
                    VStack(alignment: .leading, spacing: VelaSpace.s4) {
                        searchField
                        if query.trimmed.isEmpty {
                            actionTiles
                            describeHint
                            VelaSegmented(items: Tab.allCases, selection: $tab, title: { $0.rawValue })
                                .padding(.top, VelaSpace.s2)
                            copyYesterdayRow
                            tabContent
                        } else {
                            searchResults
                        }
                    }
                    .padding(.horizontal, VelaLayout.margin)
                    .padding(.top, VelaSpace.s4)
                    .padding(.bottom, VelaSpace.s10)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
        }
        .onChange(of: dictation.transcript) { _, value in
            if dictation.isRecording, !value.isEmpty { query = value }
        }
        .task(id: query) { await searchRemote() }
    }

    /// „Erfassen“ mit Mahlzeit-Wahl („zu Abendessen · heute ˅“), rechts Schließen bzw. „Fertig (n)“.
    private var topBar: some View {
        HStack(alignment: .top, spacing: VelaSpace.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Erfassen")
                    .font(VelaFont.titleL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Menu {
                    ForEach(store.meals) { option in
                        Button {
                            meal = option.id
                        } label: {
                            Label(option.name, systemImage: option.icon)
                        }
                    }
                } label: {
                    HStack(spacing: VelaSpace.s1) {
                        Text("zu \(store.meal(meal).name) · \(dayLabel)")
                        VelaIcon(name: .chevronRight, size: 14).rotationEffect(.degrees(90))
                    }
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .frame(minHeight: 28)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Mahlzeit: \(store.meal(meal).name)")
            }
            Spacer(minLength: VelaSpace.s2)
            if addedCount > 0 {
                Button(action: onClose) {
                    Text("Fertig (\(addedCount))")
                        .contentTransition(.numericText())
                }
                .buttonStyle(VelaButtonStyle(.primary, size: .medium))
                .animation(VelaMotion.standard, value: addedCount)
            } else {
                VelaIconButton(icon: .close, label: "Schließen", action: onClose)
            }
        }
    }

    private var dayLabel: String {
        guard let date = CheckInDay.date(day) else { return "" }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "heute" }
        if calendar.isDateInYesterday(date) { return "gestern" }
        return PremiumFormat.dayMonth(date)
    }

    private var searchField: some View {
        HStack(spacing: VelaSpace.s3) {
            VelaIcon(name: .search, size: 20)
                .foregroundStyle(VelaColor.textSecondary)
            TextField("", text: $query, prompt: Text("Lebensmittel, Marke oder Gericht").foregroundStyle(VelaColor.textTertiary))
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textPrimary)
                .tint(VelaColor.focusRing)
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    VelaIcon(name: .close, size: 16)
                        .foregroundStyle(VelaColor.textSecondary)
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Suche leeren")
            }
        }
        .padding(.leading, VelaSpace.s4)
        .padding(.trailing, VelaSpace.s2)
        .frame(height: 52)
        .background(VelaColor.bgBase, in: RoundedRectangle(cornerRadius: VelaRadius.lg, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: VelaRadius.lg, style: .continuous)
                .strokeBorder(searchFocused ? VelaColor.focusRing : VelaColor.borderDefault, lineWidth: searchFocused ? 1.5 : 1)
        )
        .animation(.easeOut(duration: VelaMotion.fast), value: searchFocused)
    }

    /// Vier gleiche Kacheln: Barcode · Foto · Beschreiben (Diktat) · Schnell (kcal).
    private var actionTiles: some View {
        HStack(spacing: VelaSpace.s2) {
            actionTile(title: "Barcode", label: "Barcode scannen") {
                VelaIcon(name: .barcode, size: 22)
            } action: {
                searchFocused = false
                scanning = true
            }
            actionTile(title: "Foto", label: "Foto erkennen") {
                VelaIcon(name: .camera, size: 22)
            } action: {
                searchFocused = false
                photoChoice = true
            }
            actionTile(title: dictation.isRecording ? "Stopp" : "Beschreiben",
                       label: dictation.isRecording ? "Diktieren beenden" : "Beschreiben") {
                VelaIcon(name: dictation.isRecording ? .stop : .mic, size: 22)
                    .foregroundStyle(dictation.isRecording ? VelaColor.accentStrain : VelaColor.textPrimary)
            } action: {
                if dictation.isAvailable {
                    searchFocused = false
                    dictation.toggle()
                } else {
                    searchFocused = true
                }
            }
            actionTile(title: "Schnell", label: "Schnell erfassen, nur kcal und Makros") {
                Text("kcal").font(VelaFont.titleS)
            } action: {
                path.append(.quick)
            }
        }
    }

    private func actionTile<Icon: View>(title: String, label: String, @ViewBuilder icon: () -> Icon,
                                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: VelaSpace.s2) {
                icon()
                    .frame(height: 26)
                Text(title)
                    .font(VelaFont.labelRegular)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(VelaColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(VelaColor.bgSurface, in: RoundedRectangle(cornerRadius: VelaRadius.lg, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.lg, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(VelaPlainPressStyle())
        .accessibilityLabel(label)
    }

    /// "Oder einfach beschreiben …" – Tipp setzt den Fokus ins Suchfeld.
    private var describeHint: some View {
        Button {
            searchFocused = true
        } label: {
            HStack(alignment: .top, spacing: VelaSpace.s3) {
                VelaIcon(name: .orbit, size: 18)
                    .foregroundStyle(VelaColor.accentRecovery)
                    .padding(.top, 1)
                Text("Oder einfach beschreiben: „2 Eier, Toast mit Butter und ein Cappuccino“ – AyriAI schätzt die Werte.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.vertical, VelaSpace.s1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Mehrere Wörter, Zahlen oder Kommas → eher eine Beschreibung als ein Suchbegriff.
    private var looksLikeDescription: Bool {
        let text = query.trimmed
        let words = text.split(separator: " ").count
        return words >= 3 || text.contains(",") || (words >= 2 && text.contains(where: \.isNumber))
    }

    private var describeRow: some View {
        VelaListGroup {
            VelaListRow("Mit AyriAI erfassen", subtitle: "„\(query.trimmed)“", icon: .orbit, iconColor: VelaColor.accentRecovery,
                        accessory: .chevron) {
                searchFocused = false
                path.append(.review(.text(query.trimmed)))
            }
        }
    }

    private var customRow: some View {
        VelaListGroup {
            VelaListRow("Eigenes Lebensmittel anlegen", icon: .add, accessory: .chevron) {
                searchFocused = false
                path.append(.custom(query.trimmed))
            }
        }
    }

    private var emptyText: String {
        switch tab {
        case .recent: return "Noch nichts erfasst. Such oben nach einem Lebensmittel – es landet danach hier."
        case .favorites: return "Noch keine Favoriten. Tipp im Detail eines Lebensmittels auf den Stern."
        case .recipes: return "Noch keine Rezepte. Leg eins an – die Werte pro Portion rechnet die App aus."
        case .meals: return "Noch keine Mahlzeiten. Halte in der Tagesansicht eine Mahlzeit gedrückt → „Mahlzeit speichern“."
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        switch tab {
        case .recent:
            list(store.recentFoods(), emptyText: emptyText)
        case .favorites:
            list(store.favoriteFoods, emptyText: emptyText)
        case .recipes:
            Button {
                path.append(.recipe(nil))
            } label: {
                HStack(spacing: VelaSpace.s2) {
                    VelaIcon(name: .add, size: 18)
                    Text("Rezept erstellen")
                }
            }
            .buttonStyle(VelaButtonStyle(.secondary, fullWidth: true))
            list(store.recipeFoods, emptyText: emptyText)
        case .meals:
            savedMealsList
        }
    }

    private var savedMealsList: some View {
        Group {
            if store.savedMeals.isEmpty {
                emptyNote(emptyText)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(store.savedMeals.enumerated()), id: \.element.id) { index, saved in
                        if index > 0 { VelaListDivider() }
                        savedMealRow(saved)
                    }
                }
                .velaSurface()
            }
        }
    }

    private func emptyNote(_ text: String) -> some View {
        Text(text)
            .font(VelaFont.bodyM)
            .foregroundStyle(VelaColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, VelaSpace.s2)
    }

    /// „+“ rechts: Secondary, nach dem Tippen kurz Primary mit Haken.
    private func addButton(added: Bool, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VelaIcon(name: added ? .check : .add, size: 20)
                .foregroundStyle(added ? VelaColor.textInverse : VelaColor.textPrimary)
                .frame(width: 44, height: 44)
                .background(added ? VelaColor.actionPrimary : VelaColor.bgRaised, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).strokeBorder(added ? .clear : VelaColor.borderDefault, lineWidth: 1))
                .scaleEffect(added ? 1.05 : 1)
        }
        .buttonStyle(VelaPlainPressStyle())
        .accessibilityLabel(label)
    }

    private func savedMealRow(_ saved: SavedMeal) -> some View {
        let added = justAdded.contains(saved.id.uuidString)
        return HStack(spacing: VelaSpace.s3) {
            VStack(alignment: .leading, spacing: 2) {
                Text(saved.name)
                    .font(VelaFont.bodyL)
                    .foregroundStyle(VelaColor.textPrimary)
                    .lineLimit(1)
                Text(saved.items.prefix(4).map(\.name).joined(separator: ", ") + " · \(PremiumFormat.num(saved.totals.kcal)) kcal")
                    .font(VelaFont.caption)
                    .monospacedDigit()
                    .foregroundStyle(VelaColor.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            addButton(added: added, label: "\(saved.name) hinzufügen") {
                let count = store.add(savedMeal: saved, meal: meal, day: day)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                addedCount += count
                withAnimation(VelaMotion.standard) { _ = justAdded.insert(saved.id.uuidString) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    withAnimation(.easeOut(duration: VelaMotion.base)) { _ = justAdded.remove(saved.id.uuidString) }
                }
            }
        }
        .padding(.leading, VelaSpace.s4)
        .padding(.trailing, VelaSpace.s3)
        .frame(minHeight: 68)
        .contentShape(Rectangle())
        .contextMenu {
            Button(role: .destructive) { store.deleteSavedMeal(saved.id) } label: {
                Label("Mahlzeit löschen", systemImage: "trash")
            }
        }
    }

    /// "Gestriges Abendessen kopieren" – gleiche Mahlzeit vom Vortag.
    @ViewBuilder
    private var copyYesterdayRow: some View {
        if let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: CheckInDay.date(day) ?? Date()) {
            let key = CheckInDay.key(yesterday)
            let previous = store.entries(on: key, meal: meal)
            if !previous.isEmpty {
                VelaListGroup {
                    VelaListRow("Gestriges \(store.meal(meal).name) kopieren",
                                subtitle: previous.prefix(3).map(\.name).joined(separator: ", ") + " · \(PremiumFormat.num(NutritionTotals.sum(previous).kcal)) kcal",
                                icon: .add) {
                        let count = store.copy(from: key, meal: meal, to: day, meal: meal)
                        addedCount += count
                        Feedback.play(.success)
                    }
                }
            }
        }
    }

    // MARK: Suche

    private var searchResults: some View {
        let local = store.searchLocal(query)
        let localIDs = Set(local.map(\.id))
        let online = remote.filter { !localIDs.contains($0.id) }
        return VStack(alignment: .leading, spacing: VelaSpace.s4) {
            if looksLikeDescription {
                describeRow
            }
            if !local.isEmpty {
                VStack(alignment: .leading, spacing: VelaSpace.s2) {
                    VelaSectionTitle(title: "Eigene & Grundnahrungsmittel")
                    list(local, emptyText: "")
                }
            }
            VStack(alignment: .leading, spacing: VelaSpace.s2) {
                HStack(spacing: VelaSpace.s2) {
                    Text("Markenprodukte")
                        .font(VelaFont.label)
                        .foregroundStyle(VelaColor.textSecondary)
                    if searching { VelaSpinner(size: 14, color: VelaColor.textSecondary) }
                    Spacer()
                }
                if offline {
                    emptyNote("Wird gesucht, sobald du online bist.")
                } else if !online.isEmpty {
                    list(online, emptyText: "")
                    Text("Produktdaten: Open Food Facts (ODbL)")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                } else if !searching {
                    emptyNote(local.isEmpty ? "Nichts gefunden. Probier einen anderen Begriff, beschreib es AyriAI oder leg es selbst an." : "Keine weiteren Markenprodukte.")
                }
            }
            if !looksLikeDescription, query.trimmed.count >= 2 {
                describeRow
            }
            customRow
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

    // MARK: Liste

    @ViewBuilder
    private func list(_ foods: [FoodItem], emptyText: String) -> some View {
        if foods.isEmpty {
            if !emptyText.isEmpty {
                emptyNote(emptyText)
            }
        } else {
            VStack(spacing: 0) {
                ForEach(Array(foods.enumerated()), id: \.element.id) { index, food in
                    if index > 0 { VelaListDivider() }
                    row(food)
                }
            }
            .velaSurface()
        }
    }

    /// Name (★ Favorit, Schätzung, Rezept), „250 g · 158 kcal · 27 g Protein“, „+“ übernimmt die letzte Menge.
    private func row(_ food: FoodItem) -> some View {
        let last = store.lastAmount(for: food)
        let nutrients = food.nutrients(grams: last.amount * last.unit.grams)
        let added = justAdded.contains(food.id)
        return HStack(spacing: VelaSpace.s3) {
            Button { path.append(.food(food)) } label: {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: VelaSpace.s2) {
                        Text(food.name)
                            .font(VelaFont.bodyL)
                            .foregroundStyle(VelaColor.textPrimary)
                            .lineLimit(1)
                        if store.isFavorite(food.id) {
                            Text("★").font(VelaFont.caption).foregroundStyle(VelaColor.textSecondary)
                        }
                        if food.source == .ai {
                            VelaBadge(.label("Schätzung"))
                        }
                        if food.source == .recipe {
                            VelaBadge(.label("Rezept"))
                        }
                    }
                    Text(Self.subtitle(food, amount: last.amount, unit: last.unit)
                         + " · \(PremiumFormat.num(nutrients.kcal)) kcal · \(NutritionFormat.grams(nutrients.protein)) g Protein")
                        .font(VelaFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            addButton(added: added, label: "\(food.name) hinzufügen") {
                store.add(food: food, amount: last.amount, unit: last.unit, meal: meal, day: day)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                addedCount += 1
                withAnimation(VelaMotion.standard) { _ = justAdded.insert(food.id) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    withAnimation(.easeOut(duration: VelaMotion.base)) { _ = justAdded.remove(food.id) }
                }
            }
        }
        .padding(.leading, VelaSpace.s4)
        .padding(.trailing, VelaSpace.s3)
        .frame(minHeight: 68)
        .contextMenu {
            if food.source == .recipe {
                Button { path.append(.recipe(food.id)) } label: { Label("Rezept bearbeiten", systemImage: "pencil") }
                Button(role: .destructive) { store.deleteRecipe(food.id) } label: { Label("Rezept löschen", systemImage: "trash") }
            } else {
                Button { store.toggleFavorite(food) } label: {
                    Label(store.isFavorite(food.id) ? "Kein Favorit mehr" : "Favorit", systemImage: store.isFavorite(food.id) ? "star.slash" : "star")
                }
            }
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

/// Name optional, kcal Pflicht, Makros optional – z. B. fürs Restaurant.
struct QuickAddView: View {
    @ObservedObject var store: NutritionStore
    let day: String
    let meal: Int
    /// Bestehender Schnell-Eintrag (Bearbeiten).
    var entry: FoodEntry? = nil
    let onDone: () -> Void
    let onBack: () -> Void

    @State private var name = ""
    @State private var kcal = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var fat = ""
    @State private var selectedMeal = 0
    @State private var loaded = false
    @FocusState private var kcalFocused: Bool

    private func value(_ text: String) -> Double? { Double(text.replacingOccurrences(of: ",", with: ".")) }

    var body: some View {
        ZStack(alignment: .bottom) {
            VelaColor.bgRaised.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: VelaSpace.s5) {
                    VelaCompactHeader(title: entry == nil ? "Schnell erfassen" : "Eintrag bearbeiten", backTitle: "Zurück", onBack: onBack,
                                      showsDivider: false)
                        .padding(.horizontal, -VelaLayout.margin)
                    Text(entry == nil ? "Schnell erfassen" : "Eintrag bearbeiten")
                        .font(VelaFont.titleL)
                        .foregroundStyle(VelaColor.textPrimary)
                    VStack(alignment: .leading, spacing: VelaSpace.s3) {
                        field("Name (optional)", text: $name, keyboard: .default)
                        field("Kalorien (kcal)", text: $kcal, keyboard: .numberPad)
                            .focused($kcalFocused)
                        HStack(spacing: VelaSpace.s2) {
                            field("Protein g", text: $protein, keyboard: .decimalPad)
                            field("Kohlenh. g", text: $carbs, keyboard: .decimalPad)
                            field("Fett g", text: $fat, keyboard: .decimalPad)
                        }
                    }
                    VStack(alignment: .leading, spacing: VelaSpace.s2) {
                        Text("Mahlzeit")
                            .font(VelaFont.label)
                            .foregroundStyle(VelaColor.textSecondary)
                        VelaSegmented(items: store.meals.map(\.id), selection: $selectedMeal, title: { store.meal($0).name })
                    }
                }
                .padding(.horizontal, VelaLayout.margin)
                .padding(.bottom, 120)
            }
            .scrollDismissesKeyboard(.interactively)

            HStack(spacing: VelaSpace.s3) {
                if let entry {
                    VelaIconButton(icon: .close, label: "Löschen", kind: .destructive) {
                        store.delete(entry.id)
                        onDone()
                    }
                }
                Button(entry == nil ? "Hinzufügen" : "Speichern", action: save)
                    .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
                    .disabled((value(kcal) ?? 0) <= 0)
            }
            .padding(.horizontal, VelaLayout.margin)
            .padding(.bottom, VelaSpace.s3)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            selectedMeal = entry?.meal ?? meal
            if let entry {
                name = entry.name == "Schnell erfasst" ? "" : entry.name
                kcal = String(Int(entry.kcal.rounded()))
                protein = entry.protein > 0 ? NutritionFormat.amount(entry.protein) : ""
                carbs = entry.carbs > 0 ? NutritionFormat.amount(entry.carbs) : ""
                fat = entry.fat > 0 ? NutritionFormat.amount(entry.fat) : ""
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { kcalFocused = true }
            }
        }
    }

    private func field(_ title: String, text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            Text(title).font(VelaFont.label).foregroundStyle(VelaColor.textSecondary).lineLimit(1).minimumScaleFactor(0.8)
            TextField("", text: text)
                .keyboardType(keyboard)
                .font(VelaFont.bodyL)
                .foregroundStyle(VelaColor.textPrimary)
                .tint(VelaColor.focusRing)
                .padding(.horizontal, VelaSpace.s3)
                .frame(height: 52)
                .background(VelaColor.bgBase, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        }
    }

    private func save() {
        guard let calories = value(kcal), calories > 0 else { return }
        if let entry {
            store.delete(entry.id)
        }
        store.addQuick(name: name, kcal: calories, protein: value(protein), carbs: value(carbs), fat: value(fat), meal: selectedMeal, day: day, at: entry?.ts ?? Date())
        Feedback.play(.success)
        onDone()
    }
}
