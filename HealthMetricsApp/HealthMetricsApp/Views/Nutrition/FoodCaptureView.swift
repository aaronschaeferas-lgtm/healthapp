import PhotosUI
import SwiftUI

/// Teil 16 · Essen erfassen (`2_erfassen.png`): Sheet mit Mahlzeit-Wahl, Suche (live: eigene Einträge und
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
            ScreenGlow(style: .strain)
            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        searchField
                        if query.trimmed.isEmpty {
                            actionTiles
                            describeHint
                            tabs
                            copyYesterdayRow
                            tabContent
                        } else {
                            searchResults
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 40)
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

    private var topBar: some View {
        HStack {
            Button("Abbrechen", action: onClose)
                .font(AppPalette.font(16, .bold))
                .foregroundStyle(AppPalette.textSecondary)
                .frame(minHeight: 44)
            Spacer()
            Menu {
                ForEach(store.meals) { option in
                    Button {
                        meal = option.id
                    } label: {
                        Label(option.name, systemImage: option.icon)
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: store.meal(meal).icon).foregroundStyle(store.meal(meal).color)
                    Text(store.meal(meal).name).foregroundStyle(AppPalette.textPrimary)
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold)).foregroundStyle(AppPalette.textSecondary)
                }
                .font(AppPalette.font(16, .bold))
                .padding(.horizontal, 16)
                .frame(height: 40)
                .background(Color.white.opacity(0.07), in: Capsule())
            }
            Spacer()
            Button(action: onClose) {
                Text(addedCount > 0 ? "Fertig (\(addedCount))" : "Fertig")
                    .font(AppPalette.font(16, .heavy))
                    .foregroundStyle(NutritionPalette.accent)
                    .contentTransition(.numericText())
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .animation(.premium(0.3), value: addedCount)
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppPalette.textSecondary)
            TextField("", text: $query, prompt: Text("Lebensmittel, Marke oder Gericht").foregroundColor(AppPalette.textMuted))
                .font(AppPalette.font(16))
                .foregroundStyle(AppPalette.textPrimary)
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(AppPalette.textMuted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Suche leeren")
            }
            if dictation.isAvailable {
                Button {
                    searchFocused = false
                    dictation.toggle()
                } label: {
                    Image(systemName: dictation.isRecording ? "mic.fill" : "mic")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(dictation.isRecording ? AppPalette.accentRed : AppPalette.textSecondary)
                        .frame(width: 38, height: 38)
                        .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(dictation.isRecording ? "Diktieren beenden" : "Diktieren")
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .frame(height: 54)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }

    private var actionTiles: some View {
        HStack(spacing: 10) {
            actionTile(icon: "barcode", title: "Scannen", subtitle: "Barcode", tint: NutritionPalette.accent) {
                searchFocused = false
                scanning = true
            }
            actionTile(icon: "camera", title: "Foto", subtitle: "AyriAI erkennt", tint: AppPalette.fillSuccess) {
                searchFocused = false
                photoChoice = true
            }
            actionTile(icon: "bolt", title: "Schnell", subtitle: "nur kcal & Makros", tint: AppPalette.age) {
                path.append(.quick)
            }
        }
    }

    private func actionTile(icon: String, title: String, subtitle: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(height: 26)
                    .padding(.bottom, 6)
                Text(title)
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text(subtitle)
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
            .background(tint.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(tint.opacity(0.22), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.97))
    }

    /// "Oder einfach beschreiben …" – Tipp setzt den Fokus ins Suchfeld.
    private var describeHint: some View {
        Button {
            searchFocused = true
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .padding(.top, 1)
                (Text("Oder einfach beschreiben: ").foregroundColor(AppPalette.textSecondary)
                 + Text("„2 Eier, Toast mit Butter und ein Cappuccino“").italic().foregroundColor(AppPalette.textPrimary))
                    .font(AppPalette.font(14.5))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(AppPalette.fillSuccess.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
                    .strokeBorder(AppPalette.fillSuccess.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }

    /// Mehrere Wörter, Zahlen oder Kommas → eher eine Beschreibung als ein Suchbegriff.
    private var looksLikeDescription: Bool {
        let text = query.trimmed
        let words = text.split(separator: " ").count
        return words >= 3 || text.contains(",") || (words >= 2 && text.contains(where: \.isNumber))
    }

    private var describeRow: some View {
        Button {
            searchFocused = false
            path.append(.review(.text(query.trimmed)))
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .frame(width: 38, height: 38)
                    .background(AppPalette.fillSuccess.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("Mit AyriAI erfassen")
                        .font(AppPalette.font(15.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text("„\(query.trimmed)“")
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(AppPalette.textMuted)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 62)
            .background(AppPalette.fillSuccess.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.fillSuccess.opacity(0.25), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }

    private var customRow: some View {
        Button {
            searchFocused = false
            path.append(.custom(query.trimmed))
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "square.and.pencil").foregroundStyle(NutritionPalette.accent)
                Text("Eigenes Lebensmittel anlegen")
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 50)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }

    private var tabs: some View {
        HStack(spacing: 4) {
            ForEach(Tab.allCases, id: \.self) { option in
                Button {
                    withAnimation(.premium(0.25)) { tab = option }
                } label: {
                    Text(option.rawValue)
                        .font(AppPalette.font(14, .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(tab == option ? AppPalette.textPrimary : AppPalette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(tab == option ? Color.white.opacity(0.1) : .clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.white.opacity(0.04), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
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
                HStack(spacing: 10) {
                    Image(systemName: "plus").font(.system(size: 15, weight: .bold))
                    Text("Rezept erstellen").font(AppPalette.font(15.5, .bold))
                    Spacer()
                }
                .foregroundStyle(NutritionPalette.accent)
                .padding(.horizontal, 16)
                .frame(minHeight: 54)
                .background(NutritionPalette.accent.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(NutritionPalette.accent.opacity(0.25), lineWidth: 1))
                .contentShape(Rectangle())
            }
            .buttonStyle(PlayfulPressStyle(scale: 0.98))
            list(store.recipeFoods, emptyText: emptyText)
        case .meals:
            savedMealsList
        }
    }

    private var savedMealsList: some View {
        Group {
            if store.savedMeals.isEmpty {
                Text(emptyText)
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(store.savedMeals.enumerated()), id: \.element.id) { index, saved in
                        if index > 0 {
                            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 16)
                        }
                        savedMealRow(saved)
                    }
                }
                .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
            }
        }
    }

    private func savedMealRow(_ saved: SavedMeal) -> some View {
        let added = justAdded.contains(saved.id.uuidString)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(saved.name)
                    .font(AppPalette.font(15.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                Text(saved.items.prefix(4).map(\.name).joined(separator: ", "))
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(PremiumFormat.num(saved.totals.kcal)) kcal")
                .font(AppPalette.font(14.5, .bold))
                .monospacedDigit()
                .foregroundStyle(AppPalette.textSecondary)
            Button {
                let count = store.add(savedMeal: saved, meal: meal, day: day)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                addedCount += count
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { _ = justAdded.insert(saved.id.uuidString) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    withAnimation(.easeOut(duration: 0.25)) { _ = justAdded.remove(saved.id.uuidString) }
                }
            } label: {
                Image(systemName: added ? "checkmark" : "plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(added ? AppPalette.bgApp : NutritionPalette.accent)
                    .frame(width: 40, height: 40)
                    .background(added ? AppPalette.fillSuccess : NutritionPalette.accent.opacity(0.14), in: Circle())
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(saved.name) hinzufügen")
        }
        .padding(.leading, 16)
        .padding(.trailing, 10)
        .frame(minHeight: 66)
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
                Button {
                    let count = store.copy(from: key, meal: meal, to: day, meal: meal)
                    addedCount += count
                    Feedback.play(.success)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(NutritionPalette.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Gestriges \(store.meal(meal).name) kopieren")
                                .font(AppPalette.font(15.5, .bold))
                                .foregroundStyle(AppPalette.textPrimary)
                            Text(previous.prefix(3).map(\.name).joined(separator: ", ") + " · \(PremiumFormat.num(NutritionTotals.sum(previous).kcal)) kcal")
                                .font(AppPalette.font(12.5))
                                .foregroundStyle(AppPalette.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "plus").font(.system(size: 16, weight: .bold)).foregroundStyle(NutritionPalette.accent)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 62)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PlayfulPressStyle(scale: 0.98))
            }
        }
    }

    // MARK: Suche

    private var searchResults: some View {
        let local = store.searchLocal(query)
        let localIDs = Set(local.map(\.id))
        let online = remote.filter { !localIDs.contains($0.id) }
        return VStack(alignment: .leading, spacing: 14) {
            if looksLikeDescription {
                describeRow
            }
            if !local.isEmpty {
                list(local, emptyText: "")
            }
            HStack(spacing: 8) {
                PremiumLabel(text: "Markenprodukte", size: 10.5)
                if searching { ProgressView().controlSize(.small).tint(AppPalette.textSecondary) }
                Spacer()
                Text("Open Food Facts").font(AppPalette.font(11.5)).foregroundStyle(AppPalette.textMuted)
            }
            .padding(.top, 4)
            if offline {
                Text("Wird gesucht, sobald du online bist.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
            } else if !online.isEmpty {
                list(online, emptyText: "")
            } else if !searching {
                Text(local.isEmpty ? "Nichts gefunden. Probier einen anderen Begriff, beschreib es AyriAI oder leg es selbst an." : "Keine weiteren Markenprodukte.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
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
                Text(emptyText)
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 8)
            }
        } else {
            VStack(spacing: 0) {
                ForEach(Array(foods.enumerated()), id: \.element.id) { index, food in
                    if index > 0 {
                        Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 16)
                    }
                    row(food)
                }
            }
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
        }
    }

    private func row(_ food: FoodItem) -> some View {
        let last = store.lastAmount(for: food)
        let kcal = food.nutrients(grams: last.amount * last.unit.grams).kcal
        let added = justAdded.contains(food.id)
        return HStack(spacing: 12) {
            Button { path.append(.food(food)) } label: {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(food.name)
                            .font(AppPalette.font(15.5, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                            .lineLimit(1)
                        if store.isFavorite(food.id) {
                            Image(systemName: "star").font(.system(size: 11, weight: .bold)).foregroundStyle(AppPalette.gold)
                        }
                        if food.source == .ai {
                            Image(systemName: "sparkle").font(.system(size: 10, weight: .bold)).foregroundStyle(NutritionPalette.estimate)
                        }
                        if food.source == .recipe {
                            Image(systemName: "fork.knife").font(.system(size: 10, weight: .bold)).foregroundStyle(NutritionPalette.accent)
                        }
                    }
                    Text(Self.subtitle(food, amount: last.amount, unit: last.unit))
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Text("\(PremiumFormat.num(kcal)) kcal")
                .font(AppPalette.font(14.5, .bold))
                .monospacedDigit()
                .foregroundStyle(AppPalette.textSecondary)
            Button {
                store.add(food: food, amount: last.amount, unit: last.unit, meal: meal, day: day)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                addedCount += 1
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { _ = justAdded.insert(food.id) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    withAnimation(.easeOut(duration: 0.25)) { _ = justAdded.remove(food.id) }
                }
            } label: {
                Image(systemName: added ? "checkmark" : "plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(added ? AppPalette.bgApp : NutritionPalette.accent)
                    .frame(width: 40, height: 40)
                    .background(added ? AppPalette.fillSuccess : NutritionPalette.accent.opacity(0.14), in: Circle())
                    .scaleEffect(added ? 1.08 : 1)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(food.name) hinzufügen")
        }
        .padding(.leading, 16)
        .padding(.trailing, 10)
        .frame(minHeight: 66)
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
            ScreenGlow(style: .strain)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        NutritionHeaderButton(icon: "chevron.left", label: "Zurück", action: onBack)
                        Spacer()
                        Text(entry == nil ? "Schnell erfassen" : "Eintrag bearbeiten")
                            .font(AppPalette.font(18, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Spacer()
                        Color.clear.frame(width: 44, height: 44)
                    }
                    .padding(.top, 6)
                    VStack(alignment: .leading, spacing: 12) {
                        field("Name (optional)", text: $name, keyboard: .default)
                        field("Kalorien (kcal)", text: $kcal, keyboard: .numberPad)
                            .focused($kcalFocused)
                        HStack(spacing: 8) {
                            field("Protein g", text: $protein, keyboard: .decimalPad)
                            field("Kohlenh. g", text: $carbs, keyboard: .decimalPad)
                            field("Fett g", text: $fat, keyboard: .decimalPad)
                        }
                    }
                    .nutritionCard()
                    HStack(spacing: 6) {
                        ForEach(store.meals) { option in
                            Button { selectedMeal = option.id } label: {
                                Text(option.name)
                                    .font(AppPalette.font(13, .bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                    .foregroundStyle(selectedMeal == option.id ? AppPalette.textPrimary : AppPalette.textSecondary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 40)
                                    .background(Color.white.opacity(selectedMeal == option.id ? 0.12 : 0.05), in: Capsule())
                            }
                            .buttonStyle(PlayfulPressStyle())
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 120)
            }
            .scrollDismissesKeyboard(.interactively)

            HStack(spacing: 10) {
                if let entry {
                    Button {
                        store.delete(entry.id)
                        onDone()
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(AppPalette.accentRed)
                            .frame(width: 58, height: 58)
                            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                    }
                    .buttonStyle(PlayfulPressStyle())
                    .accessibilityLabel("Löschen")
                }
                Button(action: save) {
                    Text(entry == nil ? "Hinzufügen" : "Speichern")
                        .font(AppPalette.font(16.5, .heavy))
                        .foregroundStyle(AppPalette.bgApp)
                        .frame(maxWidth: .infinity)
                        .frame(height: 58)
                        .background(NutritionPalette.accent, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                }
                .buttonStyle(PlayfulPressStyle())
                .disabled((value(kcal) ?? 0) <= 0)
                .opacity((value(kcal) ?? 0) > 0 ? 1 : 0.45)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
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
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(AppPalette.font(12, .bold)).foregroundStyle(AppPalette.textSecondary)
            TextField("", text: text)
                .keyboardType(keyboard)
                .font(AppPalette.font(17, .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.horizontal, 12)
                .frame(height: 46)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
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
