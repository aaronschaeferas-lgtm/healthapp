import SwiftUI

/// Teil 16 · Foto-Erkennung und "Beschreiben" (`5_foto.png`): AyriAI liefert eine Liste der Posten. Beim
/// Foto zieht währenddessen ein Aurora-Lichtband über das Bild, danach erscheinen gestaffelt Pillen an den
/// erkannten Stellen. Mengen sind antippbar, unsichere Posten tragen ein "?", "+" ergänzt per Beschreibung.
/// Alles wird als Schätzung (`source: .ai`) gespeichert; das Foto selbst nicht.
struct AIFoodReviewView: View {
    enum Input: Hashable {
        case photo(UIImage)
        case text(String)
    }

    @ObservedObject var store: NutritionStore
    let day: String
    let meal: Int
    let input: Input
    let onAdded: (Int) -> Void
    let onCancel: () -> Void

    private enum LoadState: Equatable {
        case loading
        case ready
        case failed(String)
    }

    @State private var items: [AIFoodItem] = []
    @State private var state: LoadState = .loading
    @State private var tagsShown = 0
    @State private var started = false
    @State private var editingID: UUID?
    @State private var gramsText = ""
    @State private var askingMore = false
    @State private var moreText = ""
    @State private var loadingMore = false
    @State private var doneTrigger = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let dotColors: [Color] = [
        NutritionPalette.accent, NutritionPalette.carbs, NutritionPalette.protein,
        NutritionPalette.fat, NGColor.jade, NGColor.copper,
    ]

    private func color(_ index: Int) -> Color { Self.dotColors[index % Self.dotColors.count] }

    private var totals: (kcal: Double, protein: Double, carbs: Double, fat: Double) {
        var sum = (kcal: 0.0, protein: 0.0, carbs: 0.0, fat: 0.0)
        for item in items {
            sum.kcal += item.kcal
            sum.protein += item.protein
            sum.carbs += item.carbs
            sum.fat += item.fat
        }
        return sum
    }

    var body: some View {
        NGNutritionWindow {
            NGWindowHead(title: isPhoto ? "Foto erkannt" : "Erkannt", small: true, onBack: onCancel)
            inputCard
            content
        } dock: {
            NGGoldButton(title: "Zu \(store.meal(meal).name) hinzufügen", icon: .plus, action: addAll)
                .disabled(state != .ready || items.isEmpty)
                .opacity(state != .ready || items.isEmpty ? 0.45 : 1)
        }
        .task {
            guard !started else { return }
            started = true
            await analyze()
        }
        .appHaptic(.success, trigger: doneTrigger)
        .alert("Menge ändern", isPresented: Binding(get: { editingID != nil }, set: { if !$0 { editingID = nil } })) {
            TextField("Menge", text: $gramsText)
                .keyboardType(.numberPad)
            Button("Übernehmen") { applyGrams() }
            Button("Entfernen", role: .destructive) { remove(editingID) }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            if let item = items.first(where: { $0.id == editingID }) {
                Text("\(item.name) – Menge in \(item.unit)")
            }
        }
        .alert("Was fehlt noch?", isPresented: $askingMore) {
            TextField("z. B. ein Glas Apfelschorle", text: $moreText)
            Button("Ergänzen") { Task { await addMore() } }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("AyriAI ergänzt die Liste.")
        }
    }

    private var isPhoto: Bool {
        if case .photo = input { return true }
        return false
    }

    // MARK: Foto / Text

    @ViewBuilder
    private var inputCard: some View {
        switch input {
        case .photo(let image):
            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                    if state == .loading {
                        AuroraSweep(height: proxy.size.height, reduceMotion: reduceMotion)
                            .transition(.opacity)
                    }
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        if index < tagsShown, let point = position(item, in: proxy.size, imageSize: image.size) {
                            tag(item, color: color(index))
                                .position(point)
                                .transition(.scale(scale: 0.6).combined(with: .opacity))
                        }
                    }
                }
            }
            .frame(height: 280)
            .clipShape(RoundedRectangle(cornerRadius: NGRadius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: NGRadius.card, style: .continuous).strokeBorder(NGColor.hairlineStrong, lineWidth: 0.5))
        case .text(let text):
            Text("„\(text)“")
                .ngFont(.body)
                .foregroundStyle(NGColor.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
    }

    /// Lage im Bild → Punkt in der Karte (Bild ist zugeschnitten, `scaledToFill`).
    private func position(_ item: AIFoodItem, in size: CGSize, imageSize: CGSize) -> CGPoint? {
        guard let x = item.x, let y = item.y, imageSize.width > 0, imageSize.height > 0 else { return nil }
        let scale = max(size.width / imageSize.width, size.height / imageSize.height)
        let width = imageSize.width * scale
        let height = imageSize.height * scale
        let px = (size.width - width) / 2 + x * width
        let py = (size.height - height) / 2 + y * height
        return CGPoint(x: min(max(px, 80), size.width - 80), y: min(max(py, 24), size.height - 24))
    }

    private func tag(_ item: AIFoodItem, color: Color) -> some View {
        HStack(spacing: 7) {
            TagPulseDot(color: color, reduceMotion: reduceMotion)
            Text("\(item.label)\(item.isUncertain ? "?" : "") · ~\(PremiumFormat.num(item.grams)) \(item.unit)")
                .font(NGFont.fixed(13, weight: 600, tabular: true))
                .foregroundStyle(NGColor.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .frame(height: 32)
        .ngGlassCapsule()
    }

    // MARK: Inhalt

    @ViewBuilder
    private var content: some View {
        switch state {
        case .loading:
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    VelaOrb(state: .searching, size: .inline, tint: NGColor.leafLight)
                    Text(isPhoto ? "AyriAI erkennt den Teller …" : "AyriAI liest mit …")
                        .ngFont(.callout)
                        .foregroundStyle(NGColor.inkSoft)
                }
                ForEach(0..<3, id: \.self) { index in
                    SkeletonRow(delay: Double(index) * 0.15, reduceMotion: reduceMotion)
                }
            }
            .padding(NGSpace.l)
            .ngMaterial()
        case .failed(let message):
            VStack(alignment: .leading, spacing: 10) {
                Text(message)
                    .ngFont(.body)
                    .foregroundStyle(NGColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                NGTextButton("Erneut versuchen") {
                    Task { await analyze() }
                }
            }
            .padding(NGSpace.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .ngMaterial()
        case .ready:
            let sum = totals
            NGNutritionHero(value: PremiumFormat.num(sum.kcal), unit: "kcal",
                            lead: "\(PremiumFormat.num(sum.protein)) g Eiweiß · \(PremiumFormat.num(sum.carbs)) g Kohlenhydrate · \(PremiumFormat.num(sum.fat)) g Fett",
                            style: .numeralL)
            if items.isEmpty {
                Text("AyriAI hat nichts Essbares erkannt. Mit „Etwas fehlt“ beschreibst du, was es gab.")
                    .ngFont(.body)
                    .foregroundStyle(NGColor.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(NGSpace.l)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .ngMaterial()
            } else {
                list
            }
            let unsure = items.filter(\.isUncertain)
            if !unsure.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    NGAiOrb(size: 20)
                    Text(unsure.map(\.name).joined(separator: " und ") + (unsure.count == 1 ? " ist" : " sind")
                         + " geschätzt. Stimmt die Menge nicht, kurz anpassen.")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 4)
            }
            NGTextButton("Etwas fehlt", icon: .plus) {
                moreText = ""
                askingMore = true
            }
        }
    }

    private var list: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Rectangle().fill(NGColor.hairline).frame(height: 0.5)
                }
                row(item, color: color(index))
            }
            if loadingMore {
                Rectangle().fill(NGColor.hairline).frame(height: 0.5)
                HStack(spacing: 10) {
                    VelaOrb(state: .composing, size: .inline, tint: NGColor.leafLight)
                    Text("AyriAI ergänzt …")
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                    Spacer()
                }
                .frame(height: 54)
            }
        }
        .padding(.horizontal, NGSpace.l)
        .padding(.vertical, 4)
        .ngMaterial()
    }

    private func row(_ item: AIFoodItem, color: Color) -> some View {
        let byWeight = item.unit == "g" || item.unit == "ml"
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Circle().fill(color).frame(width: 7, height: 7)
                    Text(item.name)
                        .font(Font(NGFont.uiFont(size: 15, weight: 600, tabular: false)))
                        .foregroundStyle(NGColor.ink)
                        .lineLimit(2)
                    if item.isUncertain {
                        NGBadge(text: "prüfen", tone: .copper)
                    }
                }
                Text("\(PremiumFormat.num(item.kcal)) kcal")
                    .ngFont(.meta)
                    .foregroundStyle(NGColor.inkMuted)
                    .monospacedDigit()
            }
            Spacer(minLength: 6)
            NGStepper(accessibilityName: item.name, canDecrement: item.grams > (byWeight ? 5 : 0.5), compact: true) { direction in
                guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
                let step = byWeight ? 10.0 : 0.5
                let next = max(byWeight ? 5 : 0.5, item.grams + Double(direction) * step)
                withAnimation(NGMotion.luxe(0.3)) { items[index].setGrams(next) }
                Feedback.ng(.veryLight)
            } label: {
                Button {
                    gramsText = PremiumFormat.num(item.grams).replacingOccurrences(of: ".", with: "")
                    editingID = item.id
                } label: {
                    Text("\(PremiumFormat.num(item.grams)) \(item.unit)")
                        .font(NGFont.fixed(15, weight: 600))
                        .foregroundStyle(NGColor.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Menge von \(item.name) eintippen")
            }
            Button {
                remove(item.id)
            } label: {
                NGIcon(name: .close, size: 15, strokeWidth: 2.2)
                    .foregroundStyle(NGColor.inkSoft)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(NGColor.fillSoft))
                    .frame(width: 36, height: NGLayout.hitTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.ngGlass)
            .accessibilityLabel("\(item.name) entfernen")
        }
        .padding(.vertical, 8)
        .contextMenu {
            Button(role: .destructive) { remove(item.id) } label: { Label("Entfernen", systemImage: "trash") }
        }
    }

    // MARK: Ablauf

    private func analyze() async {
        withAnimation(.premium(0.3)) {
            state = .loading
            tagsShown = 0
        }
        do {
            let result: [AIFoodItem]
            switch input {
            case .photo(let image): result = try await NutritionAI.recognize(image: image)
            case .text(let text): result = try await NutritionAI.describe(text)
            }
            withAnimation(.premium(0.45)) {
                items = result
                state = .ready
            }
            doneTrigger += 1
            await revealTags(from: 0)
        } catch {
            withAnimation(.premium(0.3)) {
                state = .failed((error as? LocalizedError)?.errorDescription ?? "AyriAI konnte nichts erkennen.")
            }
        }
    }

    private func revealTags(from start: Int) async {
        guard items.count > start else { return }
        for index in start..<items.count {
            if !reduceMotion { try? await Task.sleep(for: .milliseconds(160)) }
            withAnimation(reduceMotion ? nil : VelaMotion.sheet) { tagsShown = index + 1 }
        }
    }

    private func addMore() async {
        let text = moreText.trimmed
        guard !text.isEmpty else { return }
        withAnimation(.premium(0.3)) { loadingMore = true }
        defer { withAnimation(.premium(0.3)) { loadingMore = false } }
        do {
            let extra = try await NutritionAI.describe(text)
            let start = items.count
            withAnimation(.premium(0.4)) { items.append(contentsOf: extra) }
            await revealTags(from: start)
        } catch {
            moreText = ""
        }
    }

    private func applyGrams() {
        guard let id = editingID, let value = Double(gramsText.trimmed.replacingOccurrences(of: ",", with: ".")), value > 0,
              let index = items.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(.premium(0.3)) { items[index].setGrams(value) }
    }

    private func remove(_ id: UUID?) {
        guard let id, let index = items.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(.premium(0.3)) {
            items.remove(at: index)
            tagsShown = min(tagsShown, items.count)
        }
    }

    private func addAll() {
        guard !items.isEmpty else { return }
        for item in items {
            if item.grams > 0 {
                let food = item.food
                store.add(food: food, amount: item.grams, unit: food.baseUnit, meal: meal, day: day)
            } else {
                store.addQuick(name: item.name, kcal: item.kcal, protein: item.protein, carbs: item.carbs, fat: item.fat, meal: meal, day: day)
            }
        }
        Feedback.ng(items.count > 1 ? .doubleShort : .snap)
        onAdded(items.count)
    }
}

// MARK: - Animationen

/// Aurora-Lichtband (Lila/Blau), das über das Foto zieht, solange AyriAI arbeitet.
private struct AuroraSweep: View {
    let height: CGFloat
    let reduceMotion: Bool
    @State private var run = false

    var body: some View {
        LinearGradient(
            colors: [.clear, NGColor.copper.opacity(0.35), NGColor.jade.opacity(0.25), .clear],
            startPoint: .top, endPoint: .bottom
        )
        .frame(height: 140)
        .blendMode(.screen)
        .offset(y: reduceMotion ? height / 2 - 70 : (run ? height : -140))
        .opacity(reduceMotion ? 0.6 : 1)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: false)) { run = true }
        }
        .allowsHitTesting(false)
    }
}

private struct TagPulseDot: View {
    let color: Color
    let reduceMotion: Bool
    @State private var dim = false

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 9, height: 9)
            .opacity(dim ? 0.35 : 1)
    }
}

private struct SkeletonRow: View {
    let delay: Double
    let reduceMotion: Bool
    @State private var dim = false

    var body: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill((dim ? NGColor.fillSoft : NGColor.fill))
            .frame(height: 44)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true).delay(delay)) { dim = true }
            }
    }
}
