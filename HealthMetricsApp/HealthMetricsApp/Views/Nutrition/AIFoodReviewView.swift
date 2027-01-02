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
        NutritionPalette.fat, AppPalette.accentBlue, AppPalette.lilac,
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
        ZStack(alignment: .bottom) {
            ScreenGlow(style: .stress)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    topBar
                    inputCard
                    content
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 120)
            }
            .scrollIndicators(.hidden)
            if state == .ready {
                bottomBar
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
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

    // MARK: Kopf

    private var topBar: some View {
        HStack(spacing: 18) {
            Button("Abbrechen", action: onCancel)
                .font(AppPalette.font(16, .bold))
                .foregroundStyle(AppPalette.textSecondary)
                .frame(minHeight: 44)
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .foregroundStyle(AppPalette.fillSuccess)
                    .symbolEffect(.pulse, isActive: state == .loading || loadingMore)
                Text("AyriAI erkennt")
                    .foregroundStyle(AppPalette.textPrimary)
            }
            .font(AppPalette.font(17, .bold))
            Spacer()
        }
        .padding(.top, 6)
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
            .frame(height: 330)
            .clipShape(RoundedRectangle(cornerRadius: AppPalette.radiusSheet, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSheet, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
        case .text(let text):
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "text.quote")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppPalette.fillSuccess)
                    .padding(.top, 2)
                Text("„\(text)“")
                    .font(AppPalette.font(16).italic())
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .nutritionCard(padding: 18, tint: AppPalette.fillSuccess)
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
                .font(AppPalette.font(13, .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .frame(height: 32)
        .background(Color.black.opacity(0.6), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.5), lineWidth: 1))
    }

    // MARK: Inhalt

    @ViewBuilder
    private var content: some View {
        switch state {
        case .loading:
            VStack(alignment: .leading, spacing: 10) {
                PremiumLabel(text: "Erkennt …")
                ForEach(0..<3, id: \.self) { index in
                    SkeletonRow(delay: Double(index) * 0.15, reduceMotion: reduceMotion)
                }
            }
        case .failed(let message):
            VStack(alignment: .leading, spacing: 14) {
                Text(message)
                    .font(AppPalette.font(15, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    Task { await analyze() }
                } label: {
                    Text("Erneut versuchen")
                        .font(AppPalette.font(15.5, .bold))
                        .foregroundStyle(AppPalette.bgApp)
                        .padding(.horizontal, 20)
                        .frame(height: 48)
                        .background(NutritionPalette.accent, in: Capsule())
                }
                .buttonStyle(PlayfulPressStyle())
            }
            .nutritionCard(padding: 18, tint: NutritionPalette.over)
        case .ready:
            if items.isEmpty {
                Text("AyriAI hat nichts Essbares erkannt. Mit „+“ kannst du beschreiben, was du gegessen hast.")
                    .font(AppPalette.font(14.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .nutritionCard(padding: 18)
            } else {
                list
            }
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                PremiumLabel(text: "Erkannt")
                Spacer()
                Text("Mengen geschätzt · bitte prüfen")
                    .font(AppPalette.font(12.5))
                    .foregroundStyle(AppPalette.textMuted)
            }
            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    if index > 0 {
                        Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
                    }
                    row(item, color: color(index))
                }
                if loadingMore {
                    Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
                    HStack(spacing: 10) {
                        ProgressView().tint(AppPalette.fillSuccess)
                        Text("AyriAI ergänzt …").font(AppPalette.font(14)).foregroundStyle(AppPalette.textSecondary)
                        Spacer()
                    }
                    .padding(.horizontal, 18)
                    .frame(height: 58)
                }
            }
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))

            let sum = totals
            HStack {
                Text("Gesamt")
                    .font(AppPalette.font(14.5))
                    .foregroundStyle(AppPalette.textSecondary)
                Spacer()
                (Text("\(PremiumFormat.num(sum.kcal)) kcal").foregroundColor(AppPalette.textPrimary).bold()
                 + Text(" · P \(PremiumFormat.num(sum.protein)) · K \(PremiumFormat.num(sum.carbs)) · F \(PremiumFormat.num(sum.fat))")
                    .foregroundColor(AppPalette.textSecondary))
                    .font(AppPalette.font(14.5))
                    .monospacedDigit()
                    .rollingNumber(Int(sum.kcal.rounded()))
            }
            .padding(.horizontal, 4)
        }
    }

    private func row(_ item: AIFoodItem, color: Color) -> some View {
        HStack(spacing: 12) {
            Circle().fill(color).frame(width: 9, height: 9)
            Text(item.name + (item.isUncertain ? " ?" : ""))
                .font(AppPalette.font(15.5, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(2)
            Spacer(minLength: 6)
            Button {
                gramsText = PremiumFormat.num(item.grams).replacingOccurrences(of: ".", with: "")
                editingID = item.id
            } label: {
                Text("\(PremiumFormat.num(item.grams)) \(item.unit)")
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .monospacedDigit()
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .accessibilityLabel("Menge von \(item.name) ändern")
            Text(PremiumFormat.num(item.kcal))
                .font(AppPalette.font(15.5, .bold))
                .foregroundStyle(AppPalette.textSecondary)
                .monospacedDigit()
                .frame(minWidth: 40, alignment: .trailing)
        }
        .padding(.leading, 18)
        .padding(.trailing, 16)
        .frame(minHeight: 58)
        .contentShape(Rectangle())
        .contextMenu {
            Button(role: .destructive) { remove(item.id) } label: { Label("Entfernen", systemImage: "trash") }
        }
    }

    // MARK: Untere Leiste

    private var bottomBar: some View {
        HStack(spacing: 10) {
            Button {
                moreText = ""
                askingMore = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .frame(width: 58, height: 58)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .accessibilityLabel("Posten ergänzen")
            Button(action: addAll) {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark").font(.system(size: 16, weight: .bold))
                    Text(items.count == 1 ? "1 Eintrag hinzufügen" : "\(items.count) Einträge hinzufügen")
                        .font(AppPalette.font(16.5, .heavy))
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(NutritionPalette.accent, in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .disabled(items.isEmpty)
            .opacity(items.isEmpty ? 0.45 : 1)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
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
            withAnimation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.6)) { tagsShown = index + 1 }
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
        Feedback.play(.success)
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
            colors: [.clear, AppPalette.lilac.opacity(0.35), AppPalette.accentBlue.opacity(0.25), .clear],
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
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { dim = true }
            }
    }
}

private struct SkeletonRow: View {
    let delay: Double
    let reduceMotion: Bool
    @State private var dim = false

    var body: some View {
        RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
            .fill(Color.white.opacity(dim ? 0.03 : 0.07))
            .frame(height: 58)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true).delay(delay)) { dim = true }
            }
    }
}
