import CoreLocation
import MapKit
import SwiftUI

/// Teil 18 · Einstellungen → Training → Trainingserkennung (`5_einstellungen.png`): Hauptschalter, "Wenn
/// erkannt", was erkannt wird, Signale, Meine Orte und Ausnahmen. Berechtigungen erst beim Einschalten.
struct TrainingDetectionSettingsView: View {
    @ObservedObject var store: TrainingDetectionStore
    let onClose: () -> Void

    @ObservedObject private var live = LiveTrainingDetection.shared
    @State private var editingPlace: TrainingPlace?
    @State private var managingRejected = false
    @State private var motionDenied = false

    private static let green = VelaColor.accentRecovery

    private var settings: Binding<DetectionSettings> {
        Binding(get: { store.settings }, set: { store.settings = $0 })
    }

    var body: some View {
        ZStack {
            ScreenGlow(colors: (Self.green.opacity(0.12), VelaColor.accentRecovery.opacity(0.05)))
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    mainSwitch
                    if store.settings.enabled {
                        section("Wenn erkannt")
                        modePicker
                        Text(store.settings.autoStart
                             ? "„Automatisch starten“ zeichnet bei hoher Sicherheit sofort auf und zeigt eine Mitteilung mit „Verwerfen“."
                             : "„Nur fragen“: Die App fragt nach bzw. zeigt eine Karte – gespeichert wird nur mit deiner Zustimmung.")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        section("Was erkennen")
                        group {
                            toggle("figure.run", VelaColor.accentStrain, "Laufen", "ab 5 Min. Laufbewegung", \.detectRun)
                            divider
                            toggle("bicycle", VelaColor.accentStrain, "Radfahren", "ab 10 Min. · Pendelstrecken ausgenommen", \.detectBike)
                            divider
                            toggle("figure.walk", VelaColor.accentStrain, "Zügiges Gehen", "ab 20 Min. und Puls über Zone 1", \.detectWalk)
                            divider
                            toggle("dumbbell.fill", Self.green, "Krafttraining", "im Studio + Puls-Muster aus Sätzen", \.detectStrength)
                        }
                        section("Signale")
                        group {
                            toggle("waveform.path.ecg", VelaColor.accentStrain, "Bewegung", "Bewegungssensor des iPhones", \.useMotion)
                            divider
                            toggle("heart", VelaColor.accentStrain, "Puls", "erhöht über mehrere Minuten", \.useHeartRate)
                            divider
                            toggle("mappin.and.ellipse", VelaColor.accentRecovery, "Orte", "Ankunft an deinen Trainingsorten", \.usePlaces)
                            divider
                            toggle("calendar", AppPalette.age, "Wochenplan", "geplante Einheiten erhöhen die Sicherheit", \.usePlan)
                        }
                        if motionDenied {
                            Text("Bewegung & Fitness ist für Vela Health aus. Ohne diese Erlaubnis erkennt die App nur über Puls, Orte und Wochenplan – einschalten unter Einstellungen → Datenschutz → Bewegung & Fitness.")
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(NutritionPalette.estimate)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        placesSection
                        exceptionsSection
                        Text("Alles bleibt auf deinem Gerät. Orte und Muster gehen nicht an AyriAI. Ohne geöffnete App kommen erkannte Einheiten als Karte beim nächsten Öffnen.")
                            .font(VelaFont.labelRegular)
                            .foregroundStyle(VelaColor.textTertiary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(item: $editingPlace) { place in
            PlaceEditView(place: place, isNew: store.place(place.id) == nil) { saved in
                store.savePlace(saved)
                editingPlace = nil
            } onDelete: {
                store.deletePlace(place.id)
                editingPlace = nil
            } onCancel: {
                editingPlace = nil
            }
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $managingRejected) {
            RejectedPatternsView(store: store) { managingRejected = false }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .task { await checkMotion(request: false) }
    }

    // MARK: Kopf

    private var header: some View {
        ZStack {
            Text("Trainingserkennung")
                .font(VelaFont.titleM)
                .foregroundStyle(VelaColor.textPrimary)
            HStack {
                NutritionHeaderButton(icon: "chevron.left", label: "Zurück", action: onClose)
                Spacer()
            }
        }
    }

    private var mainSwitch: some View {
        HStack(spacing: 14) {
            Image(systemName: "scope")
                .font(.title3)
                .foregroundStyle(Self.green)
                .frame(width: 48, height: 48)
                .background(Self.green.opacity(0.12), in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text("Automatisch erkennen")
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                Text("Fragt nach, wenn es nach Training aussieht – und findet vergessene Einheiten.")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: Binding(get: { store.settings.enabled }, set: { value in
                store.settings.enabled = value
                if value { Task { await checkMotion(request: true) } }
            }))
            .labelsHidden()
            .tint(Self.green)
        }
        .nutritionCard(padding: 18)
    }

    private var modePicker: some View {
        HStack(spacing: 4) {
            ForEach([false, true], id: \.self) { auto in
                Button {
                    withAnimation(.premium(0.25)) { store.settings.autoStart = auto }
                    Feedback.play(.select)
                } label: {
                    Text(auto ? "Automatisch starten" : "Nur fragen")
                        .font(VelaFont.bodyM)
                        .foregroundStyle(store.settings.autoStart == auto ? VelaColor.textPrimary : VelaColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(store.settings.autoStart == auto ? Color.white.opacity(0.1) : .clear, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.white.opacity(0.04), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
    }

    // MARK: Orte

    private var placesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PremiumLabel(text: "Meine Orte")
                Spacer()
                if store.places.count < TrainingDetectionStore.maxPlaces {
                    Button {
                        editingPlace = TrainingPlace(name: "", latitude: 0, longitude: 0)
                    } label: {
                        Label("Ort", systemImage: "plus")
                            .font(VelaFont.bodyM)
                            .foregroundStyle(Self.green)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 8)
            if store.places.isEmpty {
                Text("Lege dein Studio oder deine Laufstrecke an – Ankunft dort macht die Erkennung sicherer.")
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .nutritionCard(padding: 16)
            } else {
                group {
                    ForEach(Array(store.places.enumerated()), id: \.element.id) { index, place in
                        if index > 0 { divider }
                        Button { editingPlace = place } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "mappin.and.ellipse")
                                    .font(.body)
                                    .foregroundStyle(place.kind == .studio ? Self.green : VelaColor.accentRecovery)
                                    .frame(width: 26)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(place.name).font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
                                    Text("\(place.kind.title) · Radius \(Int(place.radius)) m" + (place.hits > 0 ? " · \(place.hits)× erkannt" : ""))
                                        .font(VelaFont.labelRegular)
                                        .foregroundStyle(VelaColor.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.footnote).foregroundStyle(VelaColor.textTertiary)
                            }
                            .padding(.horizontal, 16)
                            .frame(minHeight: 62)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                if store.settings.usePlaces, live.authorization != .authorizedAlways {
                    alwaysHint
                }
            }
        }
    }

    /// Standort "Immer" für Ankunft bei geschlossener App.
    private var alwaysHint: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Damit die App dich auch bei geschlossener App fragen kann, wenn du ankommst, braucht sie den Standort „Immer“. Überwacht werden nur diese Orte.")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                if live.authorization == .notDetermined || live.authorization == .authorizedWhenInUse {
                    Button("Erlauben") { live.requestAlwaysIfNeeded() }
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.bgBase)
                        .padding(.horizontal, 16)
                        .frame(height: 40)
                        .background(Self.green, in: Capsule())
                }
                Button("Einstellungen öffnen") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .font(VelaFont.bodyM)
                .foregroundStyle(Self.green)
                .frame(height: 40)
            }
        }
        .nutritionCard(padding: 16, tint: VelaColor.accentRecovery)
    }

    // MARK: Ausnahmen

    private var exceptionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            PremiumLabel(text: "Ausnahmen").padding(.top, 8)
            group {
                ForEach(store.commutes) { commute in
                    HStack(spacing: 14) {
                        Image(systemName: "bicycle")
                            .font(.body)
                            .foregroundStyle(VelaColor.textSecondary)
                            .frame(width: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Arbeitsweg mit dem Rad").font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
                            Text("\(commute.weekdayText) \(commute.timeText) · gelernt")
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(VelaColor.textSecondary)
                        }
                        Spacer()
                        Button {
                            withAnimation(.premium(0.3)) { store.deletePattern(commute.id) }
                        } label: {
                            Image(systemName: "trash")
                                .font(.subheadline)
                                .foregroundStyle(VelaColor.textTertiary)
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Arbeitsweg entfernen")
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 62)
                    divider
                }
                Button { managingRejected = true } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "xmark")
                            .font(.body)
                            .foregroundStyle(VelaColor.textSecondary)
                            .frame(width: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Als „Kein Training“ markiert").font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
                            Text("\(store.rejectedPatterns.count) Muster · werden nicht mehr vorgeschlagen")
                                .font(VelaFont.labelRegular)
                                .foregroundStyle(VelaColor.textSecondary)
                        }
                        Spacer()
                        Text("Verwalten").font(VelaFont.label).foregroundStyle(VelaColor.textSecondary)
                        Image(systemName: "chevron.right").font(.footnote).foregroundStyle(VelaColor.textTertiary)
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 62)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: Bausteine

    private func section(_ title: String) -> some View {
        PremiumLabel(text: title).padding(.top, 8)
    }

    private func group<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(Color.white.opacity(0.075), lineWidth: 1))
    }

    private var divider: some View {
        Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 56)
    }

    private func toggle(_ icon: String, _ color: Color, _ title: String, _ detail: String, _ key: WritableKeyPath<DetectionSettings, Bool>) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.body)
                .foregroundStyle(color)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
                Text(detail)
                    .font(VelaFont.labelRegular)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle("", isOn: Binding(get: { store.settings[keyPath: key] }, set: { value in
                store.settings[keyPath: key] = value
                if key == \DetectionSettings.useMotion, value { Task { await checkMotion(request: true) } }
            }))
            .labelsHidden()
            .tint(Self.green)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func checkMotion(request: Bool) async {
        guard store.settings.enabled, store.settings.useMotion else { motionDenied = false; return }
        let status = CMMotionStatus.current
        if status == .notDetermined, request {
            _ = await TrainingDetector.requestMotionPermission()
        }
        motionDenied = CMMotionStatus.current == .denied
    }
}

/// Kleiner Helfer, damit die Ansicht CoreMotion nicht selbst importieren muss.
enum CMMotionStatus {
    case notDetermined, authorized, denied

    @MainActor static var current: CMMotionStatus { TrainingDetector.motionStatus }
}

// MARK: - Ort bearbeiten

struct PlaceEditView: View {
    let place: TrainingPlace
    let isNew: Bool
    let onSave: (TrainingPlace) -> Void
    let onDelete: () -> Void
    let onCancel: () -> Void

    @State private var name = ""
    @State private var kind: TrainingPlace.Kind = .studio
    @State private var radius = 120.0
    @State private var coordinate: CLLocationCoordinate2D?
    @State private var query = ""
    @State private var results: [MKMapItem] = []
    @State private var locating = false
    @State private var loaded = false
    @State private var note: String?

    private static let green = VelaColor.accentRecovery

    private var canSave: Bool { !name.trimmed.isEmpty && coordinate != nil }

    var body: some View {
        ZStack {
            VelaColor.bgBase.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Button("Abbrechen", action: onCancel)
                            .font(VelaFont.bodyM)
                            .foregroundStyle(VelaColor.textSecondary)
                        Spacer()
                        Text(isNew ? "Neuer Ort" : "Ort bearbeiten")
                            .font(VelaFont.titleS)
                            .foregroundStyle(VelaColor.textPrimary)
                        Spacer()
                        Button("Sichern", action: save)
                            .font(VelaFont.bodyM)
                            .foregroundStyle(Self.green)
                            .disabled(!canSave)
                            .opacity(canSave ? 1 : 0.45)
                    }
                    .frame(minHeight: 44)
                    .padding(.top, 12)

                    TextField("", text: $name, prompt: Text("Name, z. B. Mein Studio").foregroundColor(VelaColor.textTertiary))
                        .font(VelaFont.titleS)
                        .foregroundStyle(VelaColor.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(height: 52)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))

                    HStack(spacing: 6) {
                        ForEach(TrainingPlace.Kind.allCases, id: \.self) { option in
                            Button { kind = option } label: {
                                Text(option.title)
                                    .font(VelaFont.label)
                                    .foregroundStyle(kind == option ? VelaColor.bgBase : VelaColor.textPrimary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 40)
                                    .background(kind == option ? Self.green : Color.white.opacity(0.06), in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if let coordinate {
                        Map(initialPosition: .region(MKCoordinateRegion(center: coordinate, latitudinalMeters: radius * 5, longitudinalMeters: radius * 5))) {
                            MapCircle(center: coordinate, radius: radius)
                                .foregroundStyle(Self.green.opacity(0.2))
                                .stroke(Self.green, lineWidth: 2)
                            Marker(name.isEmpty ? "Ort" : name, coordinate: coordinate)
                                .tint(Self.green)
                        }
                        .id("\(coordinate.latitude),\(coordinate.longitude),\(Int(radius))")
                        .frame(height: 180)
                        .clipShape(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
                        .allowsHitTesting(false)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Radius").font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
                            Spacer()
                            Text("\(Int(radius)) m").font(VelaFont.bodyM).foregroundStyle(Self.green).monospacedDigit()
                        }
                        Slider(value: $radius, in: 50...300, step: 10).tint(Self.green)
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))

                    Button(action: useCurrentLocation) {
                        HStack(spacing: 10) {
                            if locating { ProgressView().tint(Self.green) } else { Image(systemName: "location.fill") }
                            Text("Aktuellen Standort verwenden").font(VelaFont.bodyM)
                            Spacer()
                        }
                        .foregroundStyle(Self.green)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 50)
                        .background(Self.green.opacity(0.08), in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                    }
                    .buttonStyle(VelaPlainPressStyle())
                    if let note {
                        Text(note).font(VelaFont.labelRegular).foregroundStyle(NutritionPalette.estimate)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass").foregroundStyle(VelaColor.textSecondary)
                            TextField("", text: $query, prompt: Text("Oder Adresse/Studio suchen").foregroundColor(VelaColor.textTertiary))
                                .font(VelaFont.bodyM)
                                .foregroundStyle(VelaColor.textPrimary)
                                .submitLabel(.search)
                                .onSubmit { Task { await search() } }
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: VelaRadius.md, style: .continuous))
                        ForEach(Array(results.enumerated()), id: \.offset) { _, item in
                            Button {
                                coordinate = item.placemark.coordinate
                                if name.trimmed.isEmpty { name = item.name ?? "" }
                                results = []
                                query = ""
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name ?? "Ort").font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
                                    Text(item.placemark.title ?? "").font(VelaFont.labelRegular).foregroundStyle(VelaColor.textSecondary).lineLimit(1)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 8)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    if !isNew {
                        Button(role: .destructive, action: onDelete) {
                            Text("Ort entfernen")
                                .font(VelaFont.bodyM)
                                .foregroundStyle(VelaColor.accentStrain)
                                .frame(maxWidth: .infinity, minHeight: 48)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            name = place.name
            kind = place.kind
            radius = place.radius
            if place.latitude != 0 || place.longitude != 0 { coordinate = place.coordinate }
        }
    }

    private func useCurrentLocation() {
        locating = true
        note = nil
        Task {
            let location = await PlaceLocator.shared.current()
            locating = false
            if let location {
                coordinate = location.coordinate
            } else {
                note = "Standort nicht verfügbar – bitte den Zugriff in den Einstellungen erlauben oder den Ort suchen."
            }
        }
    }

    private func search() async {
        let text = query.trimmed
        guard text.count >= 3 else { return }
        results = await PlaceLocator.search(text, near: PlaceLocator.shared.lastKnown)
    }

    private func save() {
        guard let coordinate, canSave else { return }
        var updated = place
        updated.name = name.trimmed
        updated.kind = kind
        updated.radius = radius
        updated.latitude = coordinate.latitude
        updated.longitude = coordinate.longitude
        Feedback.play(.success)
        onSave(updated)
    }
}

// MARK: - Abgelehnte Muster

struct RejectedPatternsView: View {
    @ObservedObject var store: TrainingDetectionStore
    let onClose: () -> Void

    var body: some View {
        ZStack {
            VelaColor.bgBase.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("„Kein Training“-Muster")
                        .font(VelaFont.titleS)
                        .foregroundStyle(VelaColor.textPrimary)
                    Spacer()
                    Button("Fertig", action: onClose)
                        .font(VelaFont.bodyM)
                        .foregroundStyle(VelaColor.accentRecovery)
                }
                .frame(minHeight: 44)
                .padding(.top, 12)
                if store.rejectedPatterns.isEmpty {
                    Text("Noch keine. Wenn du bei einer erkannten Einheit „Kein Training“ wählst, merkt sich die App Art, Wochentag, Uhrzeit und Ort.")
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(store.rejectedPatterns) { pattern in
                            HStack(spacing: 14) {
                                Image(systemName: pattern.type.systemImage)
                                    .foregroundStyle(VelaColor.textSecondary)
                                    .frame(width: 26)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(pattern.type.label).font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
                                    Text("\(pattern.weekdayText) · um \(pattern.timeText) ± 30 Min." + (store.place(pattern.placeID).map { " · \($0.name)" } ?? ""))
                                        .font(VelaFont.labelRegular)
                                        .foregroundStyle(VelaColor.textSecondary)
                                }
                                Spacer()
                                Button {
                                    withAnimation(.premium(0.3)) { store.deletePattern(pattern.id) }
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(VelaColor.accentStrain)
                                        .frame(width: 44, height: 44)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Muster löschen")
                            }
                            .frame(minHeight: 58)
                            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }
}
