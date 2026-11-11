import SwiftUI

/// Teil 16 · Barcode-Scan (`4_barcode.png`): Kamera mit Rahmen und Laser-Linie. Bei einem Treffer zieht
/// sich der Rahmen auf den Barcode zusammen und wird grün, ein Haken springt ein (Haptik `success`), dann
/// gleitet das Ergebnis hoch. Unbekannte Produkte: Nährwerttabelle fotografieren (AyriAI liest aus) oder
/// manuell anlegen – gespeichert als eigenes Produkt mit diesem Barcode. Nach dem Hinzufügen bleibt die
/// Kamera offen (Mehrfach-Scan).
struct BarcodeScanView: View {
    @ObservedObject var store: NutritionStore
    let day: String
    let meal: Int
    let targets: NutritionTargets
    let onAdded: (Int) -> Void
    let onClose: () -> Void
    /// Auswahl-Modus (Rezept-Zutat): Treffer wird übergeben statt eingetragen.
    var onPick: ((FoodItem) -> Void)? = nil

    private enum Phase: Equatable {
        case scanning
        case looking(String)
        case found(FoodItem)
        case notFound(String)
        case reading(String)
        case failed(String, String)
    }

    private enum Sheet: Identifiable {
        case detail(FoodItem)
        case custom(CustomFoodView.Draft)

        var id: String {
            switch self {
            case .detail(let food): return "detail-" + food.id
            case .custom(let draft): return "custom-" + draft.id.uuidString
            }
        }
    }

    @StateObject private var camera = BarcodeCamera()
    @State private var phase: Phase = .scanning
    @State private var hitRect: CGRect?
    @State private var hit = false
    @State private var hitTrigger = 0
    @State private var sheet: Sheet?
    @State private var labelCode: String?
    @State private var added = 0
    @State private var toast: String?
    @State private var enteringCode = false
    @State private var codeText = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let green = NGColor.leaf

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            CameraPreview(camera: camera)
                .ignoresSafeArea()
                .onTapGesture {
                    if case .found = phase { resumeScanning() }
                    if case .notFound = phase { resumeScanning() }
                }
            GeometryReader { proxy in
                overlay(in: proxy.size)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                topBar
                if let toast {
                    Text(toast)
                        .font(VelaFont.label)
                        .foregroundStyle(NGColor.ink)
                        .padding(.horizontal, 16)
                        .frame(height: 38)
                        .background(NGColor.scrimPill, in: Capsule())
                        .padding(.top, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                Spacer()
                statusMessage
                if phase == .scanning {
                    Button {
                        codeText = ""
                        enteringCode = true
                    } label: {
                        HStack(spacing: 8) {
                            NGIcon(name: .edit, size: 16)
                            Text("Nummer eingeben")
                                .ngFont(.callout)
                        }
                        .foregroundStyle(NGColor.ink)
                        .padding(.horizontal, 18)
                        .frame(height: 44)
                        .ngGlassCapsule(interactive: true)
                    }
                    .buttonStyle(.ngGlass)
                    .padding(.bottom, 36)
                    .transition(.opacity)
                }
                panel
            }
        }
        .preferredColorScheme(.dark)
        .task {
            camera.onDetect = { code, rect in detected(code, rect: rect) }
            await camera.start()
        }
        .onDisappear {
            camera.stop()
            // Rückruf lösen, sonst halten sich Kamera und Ansicht gegenseitig im Speicher.
            camera.onDetect = nil
        }
        .task(id: toast) {
            guard toast != nil else { return }
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            withAnimation(.premium(0.3)) { toast = nil }
        }
        .appHaptic(.success, trigger: hitTrigger)
        .alert("Nummer eingeben", isPresented: $enteringCode) {
            TextField("Barcode", text: $codeText)
                .keyboardType(.numberPad)
            Button("Suchen") { lookupTyped() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Die Ziffern unter dem Strichcode, meist 8 oder 13 Stellen.")
        }
        .sheet(item: $sheet) { item in
            switch item {
            case .detail(let food):
                FoodDetailView(
                    store: store, food: food, day: day, targets: targets, initialMeal: meal,
                    onDone: { didAdd in
                        sheet = nil
                        if didAdd { confirmAdded(food.name) }
                        resumeScanning()
                    },
                    onBack: { sheet = nil }
                )
            case .custom(let draft):
                CustomFoodView(draft: draft) { food in
                    store.remember(food)
                    withAnimation(.premium(0.4)) { phase = .found(food) }
                    if let onPick {
                        sheet = nil
                        onPick(food)
                        return
                    }
                    sheet = .detail(food)
                } onCancel: {
                    sheet = nil
                }
            }
        }
        .fullScreenCover(isPresented: Binding(get: { labelCode != nil }, set: { if !$0 { labelCode = nil } })) {
            CameraPicker { image in
                let code = labelCode
                labelCode = nil
                Task { await camera.start() }
                guard let image, let code else { return }
                readLabel(image, code: code)
            }
            .ignoresSafeArea()
        }
    }

    // MARK: Rahmen

    private func defaultFrame(in size: CGSize) -> CGRect {
        let width = min(size.width - 92, 300)
        return CGRect(x: (size.width - width) / 2, y: size.height * 0.42 - 80, width: width, height: 160)
    }

    /// Barcode-Rahmen mit etwas Luft und Mindestgröße.
    private func expanded(_ rect: CGRect) -> CGRect {
        var result = rect.insetBy(dx: -16, dy: -16)
        if result.height < 80 { result = result.insetBy(dx: 0, dy: -(80 - result.height) / 2) }
        if result.width < 140 { result = result.insetBy(dx: -(140 - result.width) / 2, dy: 0) }
        return result
    }

    @ViewBuilder
    private func overlay(in size: CGSize) -> some View {
        let base = defaultFrame(in: size)
        let rect = hit ? (hitRect.map(expanded) ?? base) : base
        ZStack {
            ScanCorners()
                .stroke(hit ? Self.green : Color.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
            if !hit, camera.status == .running {
                LaserLine(width: rect.width - 28, travel: rect.height - 28, reduceMotion: reduceMotion)
                    .position(x: rect.midX, y: rect.midY)
                    .transition(.opacity)
                Text("Barcode in den Rahmen halten")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(.white.opacity(0.9))
                    .position(x: size.width / 2, y: base.maxY + 50)
            }
            if hit {
                Image(systemName: "checkmark")
                    .font(.subheadline.weight(.heavy))
                    .foregroundStyle(NGColor.onGold)
                    .frame(width: 34, height: 34)
                    .background(Self.green, in: Circle())
                    .position(x: rect.maxX, y: rect.minY)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
    }

    // MARK: Kopf

    private var topBar: some View {
        HStack {
            roundButton("xmark", label: "Schließen", action: onClose)
            Spacer()
            HStack(spacing: 8) {
                Image(systemName: "barcode")
                    .foregroundStyle(NutritionPalette.accent)
                Text(added > 0 ? "\(added) hinzugefügt" : "Barcode scannen")
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())
            }
            .font(VelaFont.bodyM)
            .padding(.horizontal, 18)
            .frame(height: 44)
            .ngGlassCapsule()
            Spacer()
            if camera.hasTorch {
                roundButton(camera.torchOn ? "bolt.fill" : "bolt", label: camera.torchOn ? "Licht aus" : "Licht an") {
                    camera.setTorch(!camera.torchOn)
                    Feedback.ng(.veryLight)
                }
            } else {
                Color.clear.frame(width: 44, height: 44)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }

    private func roundButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(NGColor.ink)
                .frame(width: 44, height: 44)
                .ngGlass(in: Circle(), interactive: true)
        }
        .buttonStyle(.ngGlass)
        .accessibilityLabel(label)
    }

    // MARK: Status

    @ViewBuilder
    private var statusMessage: some View {
        switch camera.status {
        case .denied:
            messageCard(
                icon: "camera.fill", title: "Kein Kamerazugriff",
                text: "Erlaube den Zugriff in den Einstellungen, um Barcodes zu scannen.",
                button: "Einstellungen öffnen"
            ) {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
        case .unavailable:
            messageCard(icon: "camera.fill", title: "Kamera nicht verfügbar", text: "Auf diesem Gerät kann nicht gescannt werden.", button: nil) {}
        default:
            if case .looking = phase {
                HStack(spacing: 10) {
                    ProgressView().tint(.white)
                    Text("Produkt wird gesucht …")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 18)
                .frame(height: 44)
                .background(NGColor.scrimPill, in: Capsule())
                .padding(.bottom, 40)
                .transition(.opacity)
            }
        }
    }

    private func messageCard(icon: String, title: String, text: String, button: String?, action: @escaping () -> Void) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.title).foregroundStyle(NutritionPalette.accent)
            Text(title).font(VelaFont.titleS).foregroundStyle(.white)
            Text(text)
                .font(VelaFont.labelRegular)
                .foregroundStyle(NGColor.inkSoft)
                .multilineTextAlignment(.center)
            if let button {
                Button(button, action: action)
                    .font(VelaFont.bodyM)
                    .foregroundStyle(NutritionPalette.accent)
                    .frame(minHeight: 44)
            }
        }
        .padding(22)
        .background(NGColor.surface, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
        .padding(.horizontal, 24)
        .padding(.bottom, 160)
    }

    // MARK: Ergebnis

    @ViewBuilder
    private var panel: some View {
        switch phase {
        case .found(let food):
            panelContainer { foundContent(food) }
        case .notFound(let code):
            panelContainer { notFoundContent(code) }
        case .reading:
            panelContainer {
                HStack(spacing: 14) {
                    ProgressView().tint(NGColor.gold)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("AyriAI liest die Tabelle …")
                            .font(VelaFont.titleS)
                            .foregroundStyle(NGColor.ink)
                        Text("Einen Moment – die Werte erscheinen gleich zum Prüfen.")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(NGColor.inkSoft)
                    }
                }
                .padding(.vertical, 8)
            }
        case .failed(let code, let message):
            panelContainer {
                VStack(alignment: .leading, spacing: 14) {
                    Text(message)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(NGColor.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        secondaryButton("Weiter scannen") { resumeScanning() }
                        primaryButton("Erneut versuchen") {
                            withAnimation(.premium(0.3)) { phase = .looking(code) }
                            Task { await lookup(code) }
                        }
                    }
                }
            }
        default:
            EmptyView()
        }
    }

    private func panelContainer<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Capsule()
                .fill(NGColor.fillStrong)
                .frame(width: 40, height: 5)
                .frame(maxWidth: .infinity)
            content()
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous)
                .fill(NGColor.ground)
                .overlay(
                    UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous)
                        .stroke(NGColor.hairlineStrong, lineWidth: 0.5)
                )
                .ignoresSafeArea(edges: .bottom)
        )
        .gesture(
            DragGesture(minimumDistance: 12)
                .onEnded { value in
                    if value.translation.height > 60 { resumeScanning() }
                }
        )
        .transition(.move(edge: .bottom))
    }

    private func amountLabel(_ amount: Double, _ unit: FoodUnit) -> String {
        let name = unit.isBase ? unit.name : (unit.name.components(separatedBy: " (").first ?? unit.name)
        return "\(NutritionFormat.amount(amount)) \(name)"
    }

    private func foundContent(_ food: FoodItem) -> some View {
        let last = store.lastAmount(for: food)
        let amount = amountLabel(last.amount, last.unit)
        let values = food.nutrients(grams: last.amount * last.unit.grams)
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 14) {
                Text(initials(food))
                    .font(VelaFont.bodyM)
                    .foregroundStyle(NGColor.onGold)
                    .frame(width: 56, height: 56)
                    .background(NGColor.leafLight, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(food.name)
                            .font(VelaFont.titleM)
                            .foregroundStyle(NGColor.ink)
                            .lineLimit(2)
                        if food.source == .off || food.source == .custom {
                            Image(systemName: "checkmark.seal")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Self.green)
                        }
                    }
                    Text([food.brand, "\(PremiumFormat.num(food.kcal)) kcal / 100 \(food.isLiquid ? "ml" : "g")"].compactMap { $0 }.joined(separator: " · "))
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(NGColor.inkSoft)
                        .lineLimit(1)
                }
            }
            HStack(spacing: 8) {
                tile(PremiumFormat.num(values.kcal), "kcal · \(amount)", NutritionPalette.accent)
                tile("\(NutritionFormat.grams(values.protein)) g", "Protein", NutritionPalette.protein)
                tile("\(NutritionFormat.grams(values.carbs)) g", "Kohlenhydr.", NutritionPalette.carbs)
                tile("\(NutritionFormat.grams(values.fat)) g", "Fett", NutritionPalette.fat)
            }
            if let onPick {
                primaryButton("Als Zutat übernehmen") {
                    store.remember(food)
                    onPick(food)
                }
            } else {
                HStack(spacing: 10) {
                    secondaryButton("Menge ändern") { sheet = .detail(food) }
                    primaryButton("+ \(amount) hinzufügen") {
                        store.add(food: food, amount: last.amount, unit: last.unit, meal: meal, day: day)
                        confirmAdded(food.name)
                        resumeScanning()
                    }
                }
            }
        }
    }

    private func notFoundContent(_ code: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Produkt nicht gefunden")
                    .font(VelaFont.titleM)
                    .foregroundStyle(NGColor.ink)
                Text("Barcode \(code) ist bei Open Food Facts noch nicht eingetragen.")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(NGColor.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            optionRow(icon: "camera.viewfinder", title: "Nährwerttabelle fotografieren", subtitle: "AyriAI liest die Werte aus", tint: NGColor.gold) {
                camera.stop()
                labelCode = code
            }
            optionRow(icon: "square.and.pencil", title: "Manuell anlegen", subtitle: "Name und Werte je 100 g", tint: NutritionPalette.accent) {
                sheet = .custom(CustomFoodView.Draft(barcode: code))
            }
            Button("Weiter scannen") { resumeScanning() }
                .font(VelaFont.bodyM)
                .foregroundStyle(NGColor.inkSoft)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
    }

    private func optionRow(icon: String, title: String, subtitle: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(width: 42, height: 42)
                    .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(VelaFont.bodyM).foregroundStyle(NGColor.ink)
                    Text(subtitle).font(VelaFont.labelRegular).foregroundStyle(NGColor.inkSoft)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(NGColor.inkMuted)
            }
            .padding(12)
            .background(NGColor.fillSoft, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.ngCard)
    }

    private func tile(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(VelaFont.titleM)
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(VelaFont.caption)
                .foregroundStyle(NGColor.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NGColor.fillSoft, in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
    }

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(VelaFont.bodyM)
                .foregroundStyle(NGColor.onGold)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(Capsule(style: .continuous).fill(NGColor.gold))
        }
        .buttonStyle(.ngCard)
    }

    private func secondaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(VelaFont.bodyM)
                .foregroundStyle(NGColor.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 16)
                .frame(height: 54)
                .background(Capsule(style: .continuous).fill(NGColor.fill))
        }
        .buttonStyle(.ngCard)
    }

    private func initials(_ food: FoodItem) -> String {
        let source = food.brand?.isEmpty == false ? food.brand! : food.name
        return String(source.prefix(4)).uppercased()
    }

    // MARK: Ablauf

    /// Eingetippter Barcode: wie ein Treffer nachschlagen.
    private func lookupTyped() {
        let code = codeText.filter(\.isNumber)
        guard code.count >= 6 else { return }
        Feedback.ng(.doubleShort)
        withAnimation(reduceMotion ? nil : NGMotion.luxe(0.4)) {
            hitRect = nil
            hit = false
            phase = .looking(code)
        }
        Task { await lookup(code) }
    }

    private func detected(_ code: String, rect: CGRect?) {
        guard phase == .scanning else { return }
        hitTrigger += 1
        withAnimation(reduceMotion ? nil : VelaMotion.standard(VelaMotion.slow)) {
            hitRect = rect
            hit = true
            phase = .looking(code)
        }
        Task { await lookup(code) }
    }

    private func lookup(_ code: String) async {
        let started = Date()
        let next: Phase
        if let known = store.food(barcode: code) {
            next = .found(known)
        } else {
            do {
                next = .found(try await OpenFoodFactsService.shared.product(barcode: code))
            } catch OpenFoodFactsService.LookupError.notFound {
                next = .notFound(code)
            } catch OpenFoodFactsService.LookupError.offline {
                next = .failed(code, "Keine Verbindung – der Barcode lässt sich erst online nachschlagen.")
            } catch {
                next = .failed(code, "Open Food Facts antwortet gerade nicht.")
            }
        }
        // Treffer-Animation erst ausspielen lassen.
        let elapsed = Date().timeIntervalSince(started)
        if elapsed < 0.5 { try? await Task.sleep(for: .seconds(0.5 - elapsed)) }
        guard phase == .looking(code) else { return }
        withAnimation(reduceMotion ? .easeInOut(duration: VelaMotion.fast) : VelaMotion.standard(VelaMotion.slow)) { phase = next }
    }

    private func readLabel(_ image: UIImage, code: String) {
        withAnimation(.premium(0.3)) { phase = .reading(code) }
        Task {
            do {
                let reading = try await NutritionAI.readLabel(image: image)
                withAnimation(.premium(0.3)) { phase = .notFound(code) }
                sheet = .custom(CustomFoodView.Draft(barcode: code, reading: reading))
            } catch {
                withAnimation(.premium(0.3)) { phase = .notFound(code) }
                showToast((error as? LocalizedError)?.errorDescription ?? "AyriAI konnte die Tabelle nicht lesen.")
            }
        }
    }

    private func confirmAdded(_ name: String) {
        added += 1
        onAdded(1)
        Feedback.play(.success)
        showToast("\(name) hinzugefügt")
    }

    private func showToast(_ text: String) {
        withAnimation(.premium(0.3)) { toast = text }
    }

    /// Zurück zum Scannen; die Kamera meldet erst nach einer kurzen Pause wieder Treffer (sonst wird
    /// dasselbe Produkt sofort erneut erkannt).
    private func resumeScanning() {
        withAnimation(.premium(0.4)) {
            phase = .scanning
            hit = false
            hitRect = nil
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            if phase == .scanning { camera.resume() }
        }
    }
}

/// Laser-Linie, die im Rahmen auf und ab läuft.
private struct LaserLine: View {
    let width: CGFloat
    let travel: CGFloat
    let reduceMotion: Bool
    @State private var down = false

    var body: some View {
        Capsule()
            .fill(NutritionPalette.accent)
            .frame(width: max(0, width), height: 2)
            .offset(y: reduceMotion ? 0 : (down ? travel / 2 : -travel / 2))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { down = true }
            }
    }
}
