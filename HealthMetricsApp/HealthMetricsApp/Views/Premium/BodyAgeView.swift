import SwiftUI

/// Vela · Seite „AyriAge“: biologisches Alter groß mit Abstand zum Kalenderalter und Maßstab, Alterungstempo und größter
/// Hebel nebeneinander, „Was wäre, wenn …“, „Was dein Alter bestimmt“ (Gruppen aufklappbar) und Verlauf. Reihenfolge
/// der Bereiche über die Layout-Seite „age“ (Langdruck). Einmal je Aktualisierung (montags) die Enthüllung.
/// Alles aus echten Daten (`BodyAgeCalculator`); ohne Geburtsdatum bzw. mit weniger als 4 Wochen Daten ein Leerzustand.
struct BodyAgeView: View {
    @ObservedObject var dataStore: HealthKitDataStore
    @ObservedObject var preferences: PremiumPreferences
    let strengthDates: [Date]
    let scrollToTopToken: Int
    /// Bereich gerade sichtbar (für die Enthüllung beim ersten Öffnen am Tag).
    var isActive = true
    /// Enthüllung läuft.
    var onRevealChange: (Bool) -> Void = { _ in }
    let onToast: (String) -> Void
    var onRefresh: (() async -> Void)? = nil
    var onClose: (() -> Void)? = nil
    var parentTitle = "Körper"

    /// Aktualisierung ("yyyy-MM-dd" des Stichtags, montags), die zuletzt enthüllt wurde.
    @AppStorage("hm.ageRevealDate") private var ageRevealDate = ""
    @State private var revealStart: Date?
    @State private var showRest = true
    @State private var revealToken = 0

    /// Manuell eingetragenes Geburtsdatum (Sekunden seit 1970, 0 = keins) – hat Vorrang vor Apple Health.
    @AppStorage("hm.birthDate") private var storedBirthDate: Double = 0
    @State private var showingBirthDatePicker = false
    @State private var showingInfo = false
    @State private var showingLever = false
    @State private var memo = BodyAgeMemo()
    @ObservedObject private var layouts = LayoutStore.shared
    @Environment(\.askAyri) private var askAyri

    private var birthDate: Date? {
        storedBirthDate > 0 ? Date(timeIntervalSince1970: storedBirthDate) : dataStore.userProfile.dateOfBirth
    }

    private var sex: UserProfile.BiologicalSex { dataStore.userProfile.biologicalSex }

    private var ayriAction: (() -> Void)? {
        guard let action = askAyri else { return nil }
        return { action(.ayriAge) }
    }

    var body: some View {
        let values = ageValues
        let result = values.result
        VStack(spacing: 0) {
            if let onClose {
                VelaCompactHeader(
                    title: "AyriAge", showsTitle: false, backTitle: parentTitle, onBack: onClose,
                    onAyri: ayriAction,
                    onInfo: { showingInfo = true },
                    showsDivider: false
                )
                .opacity(showRest ? 1 : 0)
                .animation(VelaMotion.standard(VelaMotion.slow), value: showRest)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: VelaSpace.s6) {
                        Color.clear.frame(height: 0).id("age-top")
                        if let result {
                            ForEach(sectionOrder, id: \.self) { key in
                                section(key, result: result, values: values)
                            }
                        } else {
                            emptyState(available: values.available, hasBirthDate: birthDate != nil)
                        }
                    }
                    .padding(.horizontal, VelaLayout.margin)
                    .padding(.bottom, onClose == nil ? 104 : VelaSpace.s10)
                }
                .scrollIndicators(.hidden)
                .modifier(OptionalRefresh(action: showRest ? onRefresh : nil))
                .onChange(of: scrollToTopToken) { _, _ in
                    withAnimation(VelaMotion.standard(VelaMotion.slow)) { proxy.scrollTo("age-top", anchor: .top) }
                }
            }
            // Langes Drücken → Bereiche anpassen (nicht während der Enthüllung/im Leerzustand).
            .modifier(LayoutEditPress(page: .age, active: showRest && result != nil))
        }
        .background(VelaColor.bgBase.ignoresSafeArea())
        .contentShape(Rectangle())
        // Antippen während der Enthüllung springt zum Endzustand.
        .simultaneousGesture(TapGesture().onEnded { if !showRest { skipReveal() } })
        .velaSheet(isPresented: $showingBirthDatePicker, detents: [.medium]) { birthDateSheet }
        .velaSheet(isPresented: $showingInfo) {
            ScrollView {
                VStack(alignment: .leading, spacing: VelaSpace.s5) {
                    MetricInfoSheet(info: .ayriAge, values: infoValues(result))
                    BirthDateRow(fallback: dataStore.userProfile.dateOfBirth)
                        .padding(.horizontal, VelaLayout.margin)
                }
                .padding(.bottom, VelaSpace.s8)
            }
        }
        .velaSheet(isPresented: $showingLever) {
            if let factor = lever(values) {
                leverSheet(factor)
            }
        }
        .onAppear { startRevealIfNeeded() }
        .onChange(of: isActive) { _, _ in startRevealIfNeeded() }
    }

    /// Während der Enthüllung nur der Kopfbereich, danach alle Bereiche in der eigenen Reihenfolge.
    private var sectionOrder: [String] {
        showRest ? layouts.order(.age) : ["ayriage"]
    }

    @ViewBuilder
    private func section(_ key: String, result: BodyAgeCalculator.Result, values: AgeValues) -> some View {
        switch key {
        case "ayriage":
            VStack(alignment: .leading, spacing: VelaSpace.s5) {
                if let revealStart {
                    AyriAgeRevealHero(bodyAge: result.bodyAge, calendarAge: result.calendarAge,
                                      weekDelta: weekDelta(values.history), start: revealStart)
                } else {
                    hero(result)
                }
                if showRest {
                    HStack(alignment: .top, spacing: VelaLayout.gutter) {
                        tempoCard(result, history: values.history)
                        leverCard(values)
                    }
                }
            }
        case "verlauf":
            BodyAgeHistorySection(history: values.history)
        case "einfluesse":
            BodyAgeInfluencesSection(result: result)
        case "hebel":
            BodyAgeSimulator(result: result, sex: sex)
        default:
            EmptyView()
        }
    }

    // MARK: - Kopfwert

    private func hero(_ result: BodyAgeCalculator.Result) -> some View {
        let difference = result.bodyAge - result.calendarAge
        let magnitude = abs(difference)
        let younger = difference < 0
        let low = (result.calendarAge - 12).rounded()
        let high = (result.calendarAge + 13).rounded()
        return VStack(alignment: .leading, spacing: VelaSpace.s2) {
            Text("AyriAge · biologisches Alter")
                .font(VelaFont.labelRegular)
                .foregroundStyle(VelaColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(VelaFormat.decimal(result.bodyAge, 1))
                    .font(VelaFont.displayXL)
                    .monospacedDigit()
                    .tracking(VelaFont.tracking(forSize: 88))
                    .foregroundStyle(VelaColor.textPrimary)
                    .contentTransition(.numericText())
                Text("Jahre").font(VelaFont.bodyL).foregroundStyle(VelaColor.textSecondary)
            }
            Group {
                if magnitude < 0.05 {
                    Text("Genau dein Kalenderalter").foregroundStyle(VelaColor.textSecondary)
                } else {
                    Text(VelaFormat.decimal(magnitude, 1) + " Jahre " + (younger ? "jünger" : "älter"))
                        .foregroundStyle(younger ? VelaColor.stateHighText : VelaColor.stateLowText)
                    + Text(" als dein Kalenderalter").foregroundStyle(VelaColor.textSecondary)
                }
            }
            .font(VelaFont.bodyL)
            VelaScaleStrip(
                range: low...high,
                markers: [
                    VelaScaleMarker(value: result.bodyAge, label: VelaFormat.decimal(result.bodyAge, 1), color: VelaColor.accentRecovery),
                    VelaScaleMarker(value: result.calendarAge, label: "\(Int(result.calendarAge))", color: VelaColor.stateMid, emphasized: false),
                ],
                tickCount: 26,
                accessibilityText: "AyriAge \(VelaFormat.decimal(result.bodyAge, 1)), Kalenderalter \(Int(result.calendarAge))"
            )
            .padding(.top, VelaSpace.s3)
        }
    }

    // MARK: - Alterungstempo & Hebel

    private func tempoCard(_ result: BodyAgeCalculator.Result, history: [BodyAgeCalculator.HistoryPoint]) -> some View {
        let now = BodyAgeCalculator.pace(history: history, at: result.cutoff)
        let monthAgo = BodyAgeCalculator.pace(history: history, at: result.cutoff.addingTimeInterval(-30 * 86400))
        return VelaCard {
            VStack(alignment: .leading, spacing: VelaSpace.s2) {
                Text("Alterungstempo").font(VelaFont.labelRegular).foregroundStyle(VelaColor.textSecondary)
                Text(now.map { VelaFormat.decimal($0, 2) } ?? "– –")
                    .font(VelaFont.displayS)
                    .monospacedDigit()
                    .foregroundStyle(now == nil ? VelaColor.textTertiary : VelaColor.textPrimary)
                Text(tempoSentence(now))
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let now, let monthAgo {
                    let better = now < monthAgo - 0.05
                    let worse = now > monthAgo + 0.05
                    Text(better ? "besser als vor 30 Tagen" : (worse ? "schlechter als vor 30 Tagen" : "stabil seit 30 Tagen"))
                        .font(VelaFont.caption)
                        .foregroundStyle(better ? VelaColor.stateHighText : (worse ? VelaColor.stateLowText : VelaColor.textTertiary))
                }
            }
        }
    }

    private func tempoSentence(_ pace: Double?) -> String {
        guard let pace else { return "Für das Tempo braucht es mindestens 8 Wochen Verlauf." }
        let months = Int((pace * 12).rounded())
        return "ein Jahr fühlt sich an wie \(months) Monat\(months == 1 ? "" : "e")"
    }

    private func lever(_ values: AgeValues) -> BodyAgeCalculator.Factor? {
        values.leverFactors
            .filter { $0.effect - $0.bestEffect > 0.05 }
            .max { ($0.effect - $0.bestEffect) < ($1.effect - $1.bestEffect) }
    }

    @ViewBuilder
    private func leverCard(_ values: AgeValues) -> some View {
        if let factor = lever(values) {
            let text = leverText(factor)
            Button { showingLever = true } label: {
                VStack(alignment: .leading, spacing: VelaSpace.s2) {
                    Text("Größter Hebel").font(VelaFont.labelRegular).foregroundStyle(VelaColor.stateHighText)
                    Text(text.focus)
                        .font(VelaFont.titleS)
                        .foregroundStyle(VelaColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("bis zu −\(VelaFormat.decimal(factor.effect - factor.bestEffect, 1)) Jahre")
                        .font(VelaFont.caption)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.stateHighText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(VelaSpace.s4)
                .background(VelaColor.stateHighTint, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.accentRecovery.opacity(0.25), lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
            }
            .buttonStyle(VelaPlainPressStyle())
            .accessibilityHint("Details und Wochenfokus")
        } else {
            VelaCard {
                VStack(alignment: .leading, spacing: VelaSpace.s2) {
                    Text("Größter Hebel").font(VelaFont.labelRegular).foregroundStyle(VelaColor.textSecondary)
                    Text("Alles im grünen Bereich – kein Faktor bremst dich gerade spürbar.")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func leverSheet(_ factor: BodyAgeCalculator.Factor) -> some View {
        let text = leverText(factor)
        let isSet = preferences.activeWeekFocus() == text.focus
        return VStack(alignment: .leading, spacing: VelaSpace.s4) {
            VelaSheetHeader(title: "Dein größter Hebel", subtitle: "letzte 4 Wochen", onClose: { showingLever = false })
            Text(text.title)
                .font(VelaFont.titleM)
                .foregroundStyle(VelaColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(text.detail)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button(isSet ? "Als Wochenfokus gesetzt" : "Als Wochenfokus setzen") {
                let replaced = preferences.setWeekFocus(text.focus)
                onToast(replaced == nil ? "Wochenfokus gesetzt" : "Wochenfokus ersetzt (vorher: \(replaced ?? ""))")
                showingLever = false
            }
            .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
            .disabled(isSet)
        }
        .padding(.horizontal, VelaLayout.margin)
        .padding(.bottom, VelaSpace.s4)
    }

    private func leverText(_ factor: BodyAgeCalculator.Factor) -> (title: String, detail: String, focus: String) {
        let gain = VelaFormat.decimal(factor.effect - factor.bestEffect, 1)
        switch factor.key {
        case .duration:
            return ("Länger schlafen bringt bis zu −\(gain) Jahre.", "Du schläfst im Schnitt \(factor.valueText.replacingOccurrences(of: "Ø ", with: "")). Zwischen 7 und 9 Stunden ist der Effekt am größten – plane 30 Min. früher ins Bett.", "30 Min. früher ins Bett")
        case .regularity:
            return ("Regelmäßiger schlafen bringt bis zu −\(gain) Jahre.", "Deine Schlaf-Regelmäßigkeit liegt bei \(factor.valueText). Gehst du an 5 von 7 Abenden zur gleichen Zeit ins Bett, steigt sie auf über 90 %.", "An 5 von 7 Abenden zur gleichen Zeit ins Bett")
        case .restorative:
            return ("Erholsamer schlafen bringt bis zu −\(gain) Jahre.", "Tief- und REM-Schlaf machen \(factor.valueText) aus. Kein Alkohol und kein spätes Essen am Abend erhöhen den Anteil spürbar.", "Abends kein Alkohol, nichts Schweres essen")
        case .vo2:
            return ("Mehr Ausdauer bringt bis zu −\(gain) Jahre.", "Deine VO₂max liegt bei \(factor.valueText). Ein Intervalltraining pro Woche (z.B. 4 × 4 Min. zügig) hebt sie am schnellsten.", "Ein Intervalltraining pro Woche")
        case .steps:
            return ("Mehr Schritte bringen bis zu −\(gain) Jahre.", "Im Schnitt gehst du \(factor.valueText.replacingOccurrences(of: "Ø ", with: "")) Schritte. Ein 20-minütiger Spaziergang am Tag bringt dich über 10.000.", "Täglich 20 Min. spazieren")
        case .strength:
            return ("Mehr Krafttraining bringt bis zu −\(gain) Jahre.", "Aktuell \(factor.valueText). Zwei bis drei Einheiten pro Woche erhalten Muskelmasse und Stoffwechsel.", "Zwei Krafttrainings pro Woche")
        case .zone2:
            return ("Mehr lockere Ausdauer bringt bis zu −\(gain) Jahre.", "Du kommst auf \(factor.valueText) in Zone 2–3. Ab 150 Minuten pro Woche ist der Effekt am größten – z.B. drei lockere Läufe à 50 Min.", "150 Min. Zone 2–3 pro Woche")
        case .rhr:
            return ("Ein niedrigerer Ruhepuls bringt bis zu −\(gain) Jahre.", "Dein Ruhepuls liegt bei \(factor.valueText). Regelmäßige Ausdauer und genug Schlaf senken ihn über die Wochen.", "Drei lockere Ausdauer-Einheiten pro Woche")
        case .hrv:
            return ("Eine höhere HRV bringt bis zu −\(gain) Jahre.", "Deine HRV liegt bei \(factor.valueText). Regelmäßiger Schlaf und weniger Alkohol stärken sie am meisten.", "Regelmäßig schlafen, wenig Alkohol")
        }
    }

    /// Veränderung zur Vorwoche, nur montags (neuer Wochenwert).
    private func weekDelta(_ history: [BodyAgeCalculator.HistoryPoint]) -> Double? {
        guard Calendar.current.component(.weekday, from: Date()) == 2, history.count >= 2 else { return nil }
        return history[history.count - 1].bodyAge - history[history.count - 2].bodyAge
    }

    // MARK: - Enthüllung (Teil 7)

    private var canShowValue: Bool {
        birthDate != nil && ageValues.available >= BodyAgeCalculator.minimumDays
    }

    /// Einmal je Aktualisierung (montags) beim ersten Öffnen der AyriAge-Seite.
    private func startRevealIfNeeded() {
        let update = CheckInDay.key(ageValues.cutoff)
        guard isActive, ageRevealDate != update, canShowValue else { return }
        ageRevealDate = update
        revealToken += 1
        let token = revealToken
        revealStart = Date()
        showRest = false
        onRevealChange(true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
            guard token == revealToken else { return }
            showRest = true
            revealStart = nil
            onRevealChange(false)
        }
    }

    private func skipReveal() {
        revealToken += 1
        revealStart = nil
        showRest = true
        onRevealChange(false)
    }

    // MARK: - Leerzustand

    private func emptyState(available: Int, hasBirthDate: Bool) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s4) {
            Text("AyriAge").font(VelaFont.titleL).tracking(VelaFont.tracking(forSize: 30)).foregroundStyle(VelaColor.textPrimary)
            VStack(spacing: VelaSpace.s3) {
                VelaDial(value: hasBirthDate ? Double(available) / Double(BodyAgeCalculator.minimumDays) : nil,
                         scale: .fraction, diameter: 96, accessibilityText: "\(available) von \(BodyAgeCalculator.minimumDays) Tagen")
                Text(hasBirthDate ? "Dein AyriAge berechnen wir, sobald 4 Wochen Daten vorliegen."
                     : "Für dein AyriAge fehlt noch dein Geburtsdatum.")
                    .font(VelaFont.titleS)
                    .foregroundStyle(VelaColor.textPrimary)
                    .multilineTextAlignment(.center)
                if hasBirthDate {
                    Text("\(available) von \(BodyAgeCalculator.minimumDays) Tagen")
                        .font(VelaFont.labelRegular)
                        .monospacedDigit()
                        .foregroundStyle(VelaColor.textSecondary)
                } else {
                    Button("Geburtsdatum eintragen") { showingBirthDatePicker = true }
                        .buttonStyle(VelaButtonStyle(.secondary, size: .medium))
                }
            }
            .frame(maxWidth: .infinity)
            .padding(VelaSpace.s6)
            .velaSurface()
        }
    }

    // MARK: - Werte

    private var ageValues: AgeValues {
        let cutoff = BodyAgeCalculator.cutoff()
        let today = Calendar.current.startOfDay(for: Date())
        let key = BodyAgeMemo.Key(
            birthDate: birthDate, sex: sex, cutoff: cutoff, today: today,
            revision: dataStore.historyRevision, strengthDates: strengthDates
        )
        if let cached = memo.values, memo.key == key { return cached }
        let values = computeValues(cutoff: cutoff, today: today)
        memo.key = key
        memo.values = values
        return values
    }

    private func computeValues(cutoff: Date, today: Date) -> AgeValues {
        let available = BodyAgeCalculator.availableDays(sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory, before: cutoff)
        // Ergebnis nur, wenn Geburtsdatum und genug Tage vorliegen.
        guard let birthDate, available >= BodyAgeCalculator.minimumDays else {
            return AgeValues(cutoff: cutoff, available: available, result: nil, history: [], leverFactors: [])
        }
        let result = BodyAgeCalculator.result(
            birthDate: birthDate, sex: sex, cutoff: cutoff,
            sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory,
            strainHistory: dataStore.strainHistory, strengthDates: strengthDates
        )
        let history = BodyAgeCalculator.history(
            birthDate: birthDate, sex: sex, cutoff: cutoff,
            sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory,
            strainHistory: dataStore.strainHistory, strengthDates: strengthDates
        )
        // Hebel aus den letzten 4 Wochen bis heute – reagiert schneller als der 6-Monats-Wert.
        let lever = BodyAgeCalculator.result(
            birthDate: birthDate, sex: sex, cutoff: today,
            sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory,
            strainHistory: dataStore.strainHistory, strengthDates: strengthDates, windowDays: 28
        ).factors
        return AgeValues(cutoff: cutoff, available: available, result: result, history: history, leverFactors: lever)
    }

    /// Eigene Werte für das ⓘ: Kalenderalter + Summe der Effekte = AyriAge.
    private func infoValues(_ result: BodyAgeCalculator.Result?) -> [InfoValue] {
        guard let result else { return [] }
        return [
            InfoValue(label: "Kalenderalter", value: VelaFormat.decimal(result.calendarAge, 1) + " J."),
            InfoValue(label: "Summe der Effekte", value: VelaFormat.signed(result.totalEffect, 1) + " J."),
            InfoValue(label: "AyriAge", value: VelaFormat.decimal(result.bodyAge, 1) + " J."),
        ]
    }

    static let birthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "d. MMMM yyyy"
        return formatter
    }()

    private var birthDateSheet: some View {
        BirthDateSheet(initial: birthDate ?? Calendar.current.date(byAdding: .year, value: -25, to: Date()) ?? Date()) { date in
            storedBirthDate = date.timeIntervalSince1970
        }
    }

    /// Einfluss in Jahren: jünger machend = Tide, älter machend = Ember.
    static func effectColor(_ value: Double) -> Color {
        if value <= -0.05 { return VelaColor.stateHighText }
        if value >= 0.05 { return VelaColor.stateLowText }
        return VelaColor.textSecondary
    }

    static func yearsText(_ value: Double, short: Bool) -> String {
        let text = VelaFormat.signed(value, 1)
        return short ? "\(text) J." : "\(text) Jahre"
    }
}

/// Pull-to-Refresh nur mit Aktion.
private struct OptionalRefresh: ViewModifier {
    let action: (() async -> Void)?

    func body(content: Content) -> some View {
        if let action {
            content.refreshable { await action() }
        } else {
            content
        }
    }
}

/// Geburtsdatum (manuell eingetragen hat Vorrang vor Apple Health) – öffnet die Auswahl als Sheet.
private struct BirthDateRow: View {
    let fallback: Date?

    @AppStorage("hm.birthDate") private var storedBirthDate: Double = 0
    @State private var showingPicker = false

    private var birthDate: Date? {
        storedBirthDate > 0 ? Date(timeIntervalSince1970: storedBirthDate) : fallback
    }

    var body: some View {
        VelaListRow("Geburtsdatum", value: birthDate.map { BodyAgeView.birthFormatter.string(from: $0) } ?? "eintragen",
                    accessory: .chevron) { showingPicker = true }
            .velaSurface()
            .velaSheet(isPresented: $showingPicker, detents: [.medium]) {
                BirthDateSheet(initial: birthDate ?? Calendar.current.date(byAdding: .year, value: -25, to: Date()) ?? Date()) { date in
                    storedBirthDate = date.timeIntervalSince1970
                }
            }
    }
}

private struct BirthDateSheet: View {
    @State var date: Date
    let onSave: (Date) -> Void
    @Environment(\.dismiss) private var dismiss

    init(initial: Date, onSave: @escaping (Date) -> Void) {
        _date = State(initialValue: initial)
        self.onSave = onSave
    }

    var body: some View {
        VStack(spacing: VelaSpace.s4) {
            VelaSheetHeader(title: "Geburtsdatum", onClose: { dismiss() })
            DatePicker("", selection: $date, in: ...Date(), displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "de_DE"))
            Button("Speichern") {
                onSave(date)
                dismiss()
            }
            .buttonStyle(VelaButtonStyle(.primary, fullWidth: true))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, VelaLayout.margin)
    }
}

// MARK: - Verlauf

/// Verlauf des AyriAge (3 M / 6 M / 1 J) mit Kalenderalter als gestrichelte Bezugslinie und Scrubbing.
private struct BodyAgeHistorySection: View {
    let history: [BodyAgeCalculator.HistoryPoint]

    enum Span: Hashable, CaseIterable {
        case three, six, year

        var label: String {
            switch self {
            case .three: return "3 M"
            case .six: return "6 M"
            case .year: return "1 J"
            }
        }

        var days: Double {
            switch self {
            case .three: return 92
            case .six: return 183
            case .year: return 366
            }
        }
    }

    @State private var span: Span = .six
    @State private var selection: Int?

    private var visible: [BodyAgeCalculator.HistoryPoint] {
        guard let last = history.last else { return [] }
        return history.filter { $0.date >= last.date.addingTimeInterval(-span.days * 86400) }
    }

    var body: some View {
        let points = visible
        let chartPoints = points.enumerated().map { VelaChartPoint(id: $0.offset, date: $0.element.date, value: $0.element.bodyAge) }
        let shown = selection.flatMap { points.indices.contains($0) ? points[$0] : nil } ?? points.last
        VStack(alignment: .leading, spacing: VelaSpace.s3) {
            HStack(alignment: .firstTextBaseline) {
                VelaSectionTitle(title: "Verlauf")
                Spacer()
            }
            VelaSegmented(items: Span.allCases, selection: Binding(get: { span }, set: { span = $0; selection = nil }), title: { $0.label })
            if points.count >= 2, let shown {
                VelaReadout(
                    caption: PremiumFormat.dayMonth(shown.date),
                    value: VelaFormat.decimal(shown.bodyAge, 1),
                    unit: "Jahre",
                    status: "Kalenderalter " + VelaFormat.decimal(shown.calendarAge, 1),
                    statusColor: VelaColor.textTertiary,
                    size: .medium
                )
                VelaLineChart(
                    points: chartPoints,
                    color: VelaColor.accentRecovery,
                    xLabels: labels(points),
                    referenceLine: points.last?.calendarAge,
                    selection: $selection,
                    height: 150,
                    accessibilitySummary: "AyriAge Verlauf \(span.label), zuletzt \(VelaFormat.decimal(points.last?.bodyAge ?? 0, 1)) Jahre"
                )
                Text("Gestrichelt: dein Kalenderalter")
                    .font(VelaFont.caption)
                    .foregroundStyle(VelaColor.textTertiary)
            } else {
                Text("Der Verlauf erscheint nach den ersten Wochen mit Daten.")
                    .font(VelaFont.bodyM)
                    .foregroundStyle(VelaColor.textSecondary)
            }
        }
    }

    private func labels(_ points: [BodyAgeCalculator.HistoryPoint]) -> [VelaAxisLabel] {
        guard points.count >= 2 else { return [] }
        let last = points.count - 1
        return [0, last / 3, last * 2 / 3, last].map { VelaAxisLabel(index: $0, text: PremiumFormat.monthName(points[$0].date)) }
    }
}

// MARK: - Simulator

/// „Was wäre, wenn …“: drei Regler (Schritte, Schlaf-Regelmäßigkeit, VO₂max) und das neue AyriAge.
private struct BodyAgeSimulator: View {
    let result: BodyAgeCalculator.Result
    let sex: UserProfile.BiologicalSex

    @State private var steps: Double = 8000
    @State private var regularity: Double = 80
    @State private var vo2: Double = 45
    @State private var didLoad = false

    private var baseSteps: Double { Statistics.clamp((result.inputs.steps ?? 8000) / 200, 20, 80).rounded() * 200 }
    private var baseRegularity: Double { Statistics.clamp(result.inputs.regularity ?? 80, 50, 100).rounded() }
    private var baseVO2: Double { Statistics.clamp(((result.inputs.vo2 ?? 45) * 2).rounded() / 2, 38, 58) }

    private var simulatedAge: Double {
        var inputs = result.inputs
        inputs.steps = steps
        inputs.regularity = regularity
        inputs.vo2 = vo2
        let total = BodyAgeCalculator.factors(inputs, age: result.calendarAge, sex: sex).reduce(0) { $0 + $1.effect }
        let base = BodyAgeCalculator.factors(baselineInputs, age: result.calendarAge, sex: sex).reduce(0) { $0 + $1.effect }
        return Statistics.clamp(result.bodyAge + (total - base), result.calendarAge - 10, result.calendarAge + 12)
    }

    /// Ausgangswerte (auf die Regler-Schritte gerundet), damit „Zurücksetzen“ exakt ± 0 zeigt.
    private var baselineInputs: BodyAgeCalculator.Inputs {
        var inputs = result.inputs
        inputs.steps = baseSteps
        inputs.regularity = baseRegularity
        inputs.vo2 = baseVO2
        return inputs
    }

    var body: some View {
        let difference = simulatedAge - result.bodyAge
        VelaCard {
            VStack(alignment: .leading, spacing: VelaSpace.s4) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Was wäre, wenn …").font(VelaFont.titleS).foregroundStyle(VelaColor.textPrimary)
                    Spacer()
                    Text("AyriAge ").font(VelaFont.labelRegular).foregroundStyle(VelaColor.textSecondary)
                        + Text(VelaFormat.decimal(simulatedAge, 1)).font(VelaFont.label).foregroundStyle(BodyAgeView.effectColor(difference))
                }
                .monospacedDigit()
                slider("Schritte pro Tag", value: $steps, range: 4000...16000, step: 200,
                       text: VelaFormat.integer(steps), base: "jetzt " + VelaFormat.integer(baseSteps))
                slider("Schlaf-Regelmäßigkeit", value: $regularity, range: 50...100, step: 1,
                       text: "\(Int(regularity)) %", base: "jetzt \(Int(baseRegularity)) %")
                slider("VO₂max", value: $vo2, range: 38...58, step: 0.5,
                       text: VelaFormat.decimal(vo2, 1), base: "jetzt " + VelaFormat.decimal(baseVO2, 1))
                HStack {
                    Text("Schätzung auf Basis deiner Daten.")
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                    Spacer()
                    Button("Zurücksetzen") { reset(animated: true) }
                        .buttonStyle(VelaButtonStyle(.tertiary, size: .small))
                }
            }
        }
        .onAppear {
            guard !didLoad else { return }
            didLoad = true
            reset(animated: false)
        }
    }

    private func reset(animated: Bool) {
        let apply = {
            steps = baseSteps
            regularity = baseRegularity
            vo2 = baseVO2
        }
        if animated { withAnimation(VelaMotion.standard) { apply() } } else { apply() }
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double,
                        text: String, base: String) -> some View {
        VStack(alignment: .leading, spacing: VelaSpace.s1) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(VelaFont.labelRegular).foregroundStyle(VelaColor.textSecondary)
                Spacer()
                Text(text).font(VelaFont.label).monospacedDigit().foregroundStyle(VelaColor.textPrimary)
                Text("(\(base))").font(VelaFont.labelRegular).monospacedDigit().foregroundStyle(VelaColor.textTertiary)
            }
            Slider(value: value, in: range, step: step)
                .tint(VelaColor.actionPrimary)
                .frame(minHeight: 44)
                .appHaptic(.selection, trigger: value.wrappedValue)
                .accessibilityLabel(title)
                .accessibilityValue(text)
        }
    }
}

// MARK: - Einflüsse

/// „Was dein Alter bestimmt“: je Gruppe eine Zeile mit der Summe ihrer Effekte, die Einzelwerte klappen auf.
private struct BodyAgeInfluencesSection: View {
    let result: BodyAgeCalculator.Result
    @State private var expanded: Set<BodyAgeCalculator.Group> = []

    private var groups: [BodyAgeCalculator.Group] {
        BodyAgeCalculator.Group.allCases.filter { group in result.factors.contains { $0.group == group } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: VelaSpace.s2) {
            VelaSectionTitle(title: "Was dein Alter bestimmt", trailing: "Ø 6 Monate")
            VStack(spacing: 0) {
                ForEach(Array(groups.enumerated()), id: \.element) { index, group in
                    groupRow(group)
                    if index < groups.count - 1 { VelaListDivider() }
                }
            }
            .velaSurface()
        }
    }

    private func groupRow(_ group: BodyAgeCalculator.Group) -> some View {
        let sum = result.groupEffect(group)
        let isOpen = expanded.contains(group)
        let factors = result.factors.filter { $0.group == group }
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(VelaMotion.standard) {
                    if isOpen { expanded.remove(group) } else { expanded.insert(group) }
                }
                VelaHaptic.toggle.play()
            } label: {
                HStack(spacing: VelaSpace.s3) {
                    Text(group.title).font(VelaFont.bodyL).foregroundStyle(VelaColor.textPrimary)
                    Spacer()
                    Text(VelaFormat.signed(sum, 1))
                        .font(VelaFont.bodyL)
                        .monospacedDigit()
                        .foregroundStyle(BodyAgeView.effectColor(sum))
                    VelaIcon(name: .chevronRight, size: 18)
                        .foregroundStyle(VelaColor.textTertiary)
                        .rotationEffect(.degrees(isOpen ? -90 : 90))
                }
                .padding(.horizontal, VelaSpace.s4)
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(VelaRowButtonStyle())
            .accessibilityLabel("\(group.title), \(BodyAgeView.yearsText(sum, short: false)), \(isOpen ? "zuklappen" : "aufklappen")")

            if isOpen {
                VStack(spacing: 0) {
                    ForEach(factors) { factor in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(factor.label).font(VelaFont.bodyM).foregroundStyle(VelaColor.textPrimary)
                                Spacer()
                                Text(factor.valueText).font(VelaFont.bodyM).monospacedDigit().foregroundStyle(VelaColor.textSecondary)
                                Text(BodyAgeView.yearsText(factor.effect, short: true))
                                    .font(VelaFont.label)
                                    .monospacedDigit()
                                    .foregroundStyle(BodyAgeView.effectColor(factor.effect))
                                    .frame(minWidth: 60, alignment: .trailing)
                            }
                            if !factor.optimum.isEmpty {
                                Text(factor.optimum).font(VelaFont.caption).foregroundStyle(VelaColor.textTertiary)
                            }
                        }
                        .padding(.horizontal, VelaSpace.s4)
                        .padding(.vertical, 10)
                        .accessibilityElement(children: .combine)
                    }
                }
                .background(VelaColor.bgRaised)
                .transition(.opacity)
            }
        }
    }
}

/// Berechnete AyriAge-Werte einer Ansicht.
private struct AgeValues {
    let cutoff: Date
    let available: Int
    let result: BodyAgeCalculator.Result?
    let history: [BodyAgeCalculator.HistoryPoint]
    let leverFactors: [BodyAgeCalculator.Factor]
}

/// Referenztyp im `@State`: Schreiben beim Zeichnen löst kein erneutes Zeichnen aus.
private final class BodyAgeMemo {
    struct Key: Equatable {
        let birthDate: Date?
        let sex: UserProfile.BiologicalSex
        let cutoff: Date
        let today: Date
        let revision: Int
        let strengthDates: [Date]
    }

    var key: Key?
    var values: AgeValues?
}
