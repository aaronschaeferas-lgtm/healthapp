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

    private static let green = AppPalette.fillSuccess

    private var settings: Binding<DetectionSettings> {
        Binding(get: { store.settings }, set: { store.settings = $0 })
    }

    var body: some View {
        ZStack {
            ScreenGlow(colors: (Self.green.opacity(0.12), AppPalette.accentBlue.opacity(0.05)))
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
                            .font(AppPalette.font(13))
                            .foregroundStyle(AppPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        section("Was erkennen")
                        group {
                            toggle("figure.run", AppPalette.accentCoral, "Laufen", "ab 5 Min. Laufbewegung", \.detectRun)
                            divider
                            toggle("bicycle", AppPalette.accentCoral, "Radfahren", "ab 10 Min. · Pendelstrecken ausgenommen", \.detectBike)
                            divider
                            toggle("figure.walk", AppPalette.accentCoral, "Zügiges Gehen", "ab 20 Min. und Puls über Zone 1", \.detectWalk)
                            divider
                            toggle("dumbbell.fill", Self.green, "Krafttraining", "im Studio + Puls-Muster aus Sätzen", \.detectStrength)
                        }
                        section("Signale")
                        group {
                            toggle("waveform.path.ecg", AppPalette.accentCoral, "Bewegung", "Bewegungssensor des iPhones", \.useMotion)
                            divider
                            toggle("heart", AppPalette.accentRed, "Puls", "erhöht über mehrere Minuten", \.useHeartRate)
                            divider
                            toggle("mappin.and.ellipse", AppPalette.accentBlue, "Orte", "Ankunft an deinen Trainingsorten", \.usePlaces)
                            divider
                            toggle("calendar", AppPalette.age, "Wochenplan", "geplante Einheiten erhöhen die Sicherheit", \.usePlan)
                        }
                        if motionDenied {
                            Text("Bewegung & Fitness ist für Vela Health aus. Ohne diese Erlaubnis erkennt die App nur über Puls, Orte und Wochenplan – einschalten unter Einstellungen → Datenschutz → Bewegung & Fitness.")
                                .font(AppPalette.font(12.5))
                                .foregroundStyle(NutritionPalette.estimate)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        placesSection
                        exceptionsSection
                        Text("Alles bleibt auf deinem Gerät. Orte und Muster gehen nicht an AyriAI. Ohne geöffnete App kommen erkannte Einheiten als Karte beim nächsten Öffnen.")
                            .font(AppPalette.font(12.5))
                            .foregroundStyle(AppPalette.textMuted)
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
                .font(AppPalette.font(19, .bold))
                .foregroundStyle(AppPalette.textPrimary)
            HStack {
                NutritionHeaderButton(icon: "chevron.left", label: "Zurück", action: onClose)
                Spacer()
            }
        }
    }

    private var mainSwitch: some View {
        HStack(spacing: 14) {
            Image(systemName: "scope")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Self.green)
                .frame(width: 48, height: 48)
                .background(Self.green.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text("Automatisch erkennen")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text("Fragt nach, wenn es nach Training aussieht – und findet vergessene Einheiten.")
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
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
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(store.settings.autoStart == auto ? AppPalette.textPrimary : AppPalette.textSecondary)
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
                            .font(AppPalette.font(15, .bold))
                            .foregroundStyle(Self.green)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 8)
            if store.places.isEmpty {
                Text("Lege dein Studio oder deine Laufstrecke an – Ankunft dort macht die Erkennung sicherer.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .nutritionCard(padding: 16)
            } else {
                group {
                    ForEach(Array(store.places.enumerated()), id: \.element.id) { index, place in
                        if index > 0 { divider }
                        Button { editingPlace = place } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "mappin.and.ellipse")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(place.kind == .studio ? Self.green : AppPalette.accentBlue)
                                    .frame(width: 26)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(place.name).font(AppPalette.font(16, .bold)).foregroundStyle(AppPalette.textPrimary)
                                    Text("\(place.kind.title) · Radius \(Int(place.radius)) m" + (place.hits > 0 ? " · \(place.hits)× erkannt" : ""))
                                        .font(AppPalette.font(13))
                                        .foregroundStyle(AppPalette.textSecondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(AppPalette.textMuted)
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
                .font(AppPalette.font(13))
                .foregroundStyle(AppPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 10) {
                if live.authorization == .notDetermined || live.authorization == .authorizedWhenInUse {
                    Button("Erlauben") { live.requestAlwaysIfNeeded() }
                        .font(AppPalette.font(14.5, .bold))
                        .foregroundStyle(AppPalette.bgApp)
                        .padding(.horizontal, 16)
                        .frame(height: 40)
                        .background(Self.green, in: Capsule())
                }
                Button("Einstellungen öffnen") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                .font(AppPalette.font(14.5, .bold))
                .foregroundStyle(Self.green)
                .frame(height: 40)
            }
        }
        .nutritionCard(padding: 16, tint: AppPalette.accentBlue)
    }

    // MARK: Ausnahmen

    private var exceptionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            PremiumLabel(text: "Ausnahmen").padding(.top, 8)
            group {
                ForEach(store.commutes) { commute in
                    HStack(spacing: 14) {
                        Image(systemName: "bicycle")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppPalette.textSecondary)
                            .frame(width: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Arbeitsweg mit dem Rad").font(AppPalette.font(16, .bold)).foregroundStyle(AppPalette.textPrimary)
                            Text("\(commute.weekdayText) \(commute.timeText) · gelernt")
                                .font(AppPalette.font(13))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        Spacer()
                        Button {
                            withAnimation(.premium(0.3)) { store.deletePattern(commute.id) }
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(AppPalette.textMuted)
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
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(AppPalette.textSecondary)
                            .frame(width: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Als „Kein Training“ markiert").font(AppPalette.font(16, .bold)).foregroundStyle(AppPalette.textPrimary)
                            Text("\(store.rejectedPatterns.count) Muster · werden nicht mehr vorgeschlagen")
                                .font(AppPalette.font(13))
                                .foregroundStyle(AppPalette.textSecondary)
                        }
                        Spacer()
                        Text("Verwalten").font(AppPalette.font(14, .bold)).foregroundStyle(AppPalette.textSecondary)
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(AppPalette.textMuted)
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
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.075), lineWidth: 1))
    }

    private var divider: some View {
        Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).padding(.leading, 56)
    }

    private func toggle(_ icon: String, _ color: Color, _ title: String, _ detail: String, _ key: WritableKeyPath<DetectionSettings, Bool>) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(AppPalette.font(16, .bold)).foregroundStyle(AppPalette.textPrimary)
                Text(detail)
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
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

    private static let green = AppPalette.fillSuccess

    private var canSave: Bool { !name.trimmed.isEmpty && coordinate != nil }

    var body: some View {
        ZStack {
            AppPalette.bgApp.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Button("Abbrechen", action: onCancel)
                            .font(AppPalette.font(16, .bold))
                            .foregroundStyle(AppPalette.textSecondary)
                        Spacer()
                        Text(isNew ? "Neuer Ort" : "Ort bearbeiten")
                            .font(AppPalette.font(17, .bold))
                            .foregroundStyle(AppPalette.textPrimary)
                        Spacer()
                        Button("Sichern", action: save)
                            .font(AppPalette.font(16, .heavy))
                            .foregroundStyle(Self.green)
                            .disabled(!canSave)
                            .opacity(canSave ? 1 : 0.45)
                    }
                    .frame(minHeight: 44)
                    .padding(.top, 12)

                    TextField("", text: $name, prompt: Text("Name, z. B. Mein Studio").foregroundColor(AppPalette.textMuted))
                        .font(AppPalette.font(18, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(height: 52)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))

                    HStack(spacing: 6) {
                        ForEach(TrainingPlace.Kind.allCases, id: \.self) { option in
                            Button { kind = option } label: {
                                Text(option.title)
                                    .font(AppPalette.font(14, .bold))
                                    .foregroundStyle(kind == option ? AppPalette.bgApp : AppPalette.textPrimary)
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
                        .clipShape(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                        .allowsHitTesting(false)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Radius").font(AppPalette.font(15, .bold)).foregroundStyle(AppPalette.textPrimary)
                            Spacer()
                            Text("\(Int(radius)) m").font(AppPalette.font(15, .heavy)).foregroundStyle(Self.green).monospacedDigit()
                        }
                        Slider(value: $radius, in: 50...300, step: 10).tint(Self.green)
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))

                    Button(action: useCurrentLocation) {
                        HStack(spacing: 10) {
                            if locating { ProgressView().tint(Self.green) } else { Image(systemName: "location.fill") }
                            Text("Aktuellen Standort verwenden").font(AppPalette.font(15.5, .bold))
                            Spacer()
                        }
                        .foregroundStyle(Self.green)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 50)
                        .background(Self.green.opacity(0.08), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    }
                    .buttonStyle(PlayfulPressStyle(scale: 0.98))
                    if let note {
                        Text(note).font(AppPalette.font(12.5)).foregroundStyle(NutritionPalette.estimate)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass").foregroundStyle(AppPalette.textSecondary)
                            TextField("", text: $query, prompt: Text("Oder Adresse/Studio suchen").foregroundColor(AppPalette.textMuted))
                                .font(AppPalette.font(15.5))
                                .foregroundStyle(AppPalette.textPrimary)
                                .submitLabel(.search)
                                .onSubmit { Task { await search() } }
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                        ForEach(Array(results.enumerated()), id: \.offset) { _, item in
                            Button {
                                coordinate = item.placemark.coordinate
                                if name.trimmed.isEmpty { name = item.name ?? "" }
                                results = []
                                query = ""
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name ?? "Ort").font(AppPalette.font(15, .bold)).foregroundStyle(AppPalette.textPrimary)
                                    Text(item.placemark.title ?? "").font(AppPalette.font(12.5)).foregroundStyle(AppPalette.textSecondary).lineLimit(1)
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
                                .font(AppPalette.font(15.5, .bold))
                                .foregroundStyle(AppPalette.accentRed)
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
            AppPalette.bgApp.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("„Kein Training“-Muster")
                        .font(AppPalette.font(18, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer()
                    Button("Fertig", action: onClose)
                        .font(AppPalette.font(16, .heavy))
                        .foregroundStyle(AppPalette.fillSuccess)
                }
                .frame(minHeight: 44)
                .padding(.top, 12)
                if store.rejectedPatterns.isEmpty {
                    Text("Noch keine. Wenn du bei einer erkannten Einheit „Kein Training“ wählst, merkt sich die App Art, Wochentag, Uhrzeit und Ort.")
                        .font(AppPalette.font(14))
                        .foregroundStyle(AppPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(store.rejectedPatterns) { pattern in
                            HStack(spacing: 14) {
                                Image(systemName: pattern.type.systemImage)
                                    .foregroundStyle(AppPalette.textSecondary)
                                    .frame(width: 26)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(pattern.type.label).font(AppPalette.font(15.5, .bold)).foregroundStyle(AppPalette.textPrimary)
                                    Text("\(pattern.weekdayText) · um \(pattern.timeText) ± 30 Min." + (store.place(pattern.placeID).map { " · \($0.name)" } ?? ""))
                                        .font(AppPalette.font(13))
                                        .foregroundStyle(AppPalette.textSecondary)
                                }
                                Spacer()
                                Button {
                                    withAnimation(.premium(0.3)) { store.deletePattern(pattern.id) }
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(AppPalette.accentRed)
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
