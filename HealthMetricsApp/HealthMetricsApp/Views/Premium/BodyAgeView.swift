import SwiftUI

/// Bereich "AyriAge" (früher Körperalter) (Teil 3, Abschnitt 2): geschätztes biologisches Alter aus neun Faktoren,
/// Alterungstempo, Verlauf, Einflussfaktoren, größter Hebel und ein Simulator. Alles aus echten Daten
/// (`BodyAgeCalculator`); ohne Geburtsdatum bzw. mit weniger als 4 Wochen Daten ein Leerzustand.
struct BodyAgeView: View {
    @ObservedObject var dataStore: HealthKitDataStore
    @ObservedObject var preferences: PremiumPreferences
    let strengthDates: [Date]
    let scrollToTopToken: Int
    /// Bereich gerade sichtbar (für die Enthüllung beim ersten Öffnen am Tag).
    var isActive = true
    /// Enthüllung läuft (Navigationsleiste blendet erst danach ein).
    var onRevealChange: (Bool) -> Void = { _ in }
    let onToast: (String) -> Void
    /// Teil 12: Pull-to-Refresh am oberen Ende.
    var onRefresh: (() async -> Void)? = nil
    /// Teil 21: als Unterseite von "Heute" (Details der AyriAge-Karte) – mit Zurück-Knopf, ohne Tab-Leiste.
    var onClose: (() -> Void)? = nil

    /// Aktualisierung ("yyyy-MM-dd" des Stichtags, montags), die zuletzt enthüllt wurde.
    @AppStorage("hm.ageRevealDate") private var ageRevealDate = ""
    @State private var revealStart: Date?
    /// Kopf, Karten und Info – während der Enthüllung erst ab 3,6 s.
    @State private var showRest = true
    @State private var revealToken = 0

    /// Manuell eingetragenes Geburtsdatum (Sekunden seit 1970, 0 = keins) – hat Vorrang vor Apple Health.
    @AppStorage("hm.birthDate") private var storedBirthDate: Double = 0
    @State private var showingBirthDatePicker = false
    /// Zwischengespeicherte Berechnung (Ergebnis, Verlauf, Hebel) – neu nur bei geänderten Daten.
    @State private var memo = BodyAgeMemo()
    /// Teil 15: eigene Reihenfolge der Bereiche.
    @ObservedObject private var layouts = LayoutStore.shared

    private var birthDate: Date? {
        storedBirthDate > 0 ? Date(timeIntervalSince1970: storedBirthDate) : dataStore.userProfile.dateOfBirth
    }

    private var sex: UserProfile.BiologicalSex { dataStore.userProfile.biologicalSex }

    var body: some View {
        let values = ageValues
        let cutoff = values.cutoff
        let result = values.result
        VStack(spacing: 0) {
            if let onClose {
                HStack {
                    IconCircleButton(systemImage: "chevron.left", accessibilityLabel: "Zurück zu Heute", action: onClose)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .opacity(showRest ? 1 : 0)
                .animation(PremiumMotion.ease(0.9), value: showRest)
            }
            RootHeader(caption: "Aktualisiert \(PremiumFormat.headerDate(cutoff))", title: "AyriAge") {
                InfoButton(info: .ayriAge, values: infoValues(result), size: 44, extra: infoExtra(result))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)
            .fadeUp(0)
            .opacity(showRest ? 1 : 0)
            .offset(y: showRest ? 0 : 14)
            .animation(PremiumMotion.ease(0.9), value: showRest)

            // Pulse: durchgehende Scroll-Seite statt Fokus-Spur.
            PulseSectionScroll(
                sections: sections(values),
                resetToken: scrollToTopToken,
                // Als Unterseite ohne Tab-Leiste darunter.
                bottomReserve: onClose == nil ? 104 : 32,
                showsLabels: false,
                // Während der Enthüllung kein Aktualisieren.
                onRefresh: showRest ? onRefresh : nil
            )
            // Teil 15: Langes Drücken → Bereiche anpassen (nicht während der Enthüllung/im Leerzustand).
            .modifier(LayoutEditPress(page: .age, active: showRest && result != nil))
        }
        // Als Unterseite eigener Hintergrund (als Bereich lag die Atmosphäre der Startseite dahinter).
        .background {
            if onClose != nil { ScreenGlow(style: .age) }
        }
        .contentShape(Rectangle())
        // Antippen während der Enthüllung springt zum Endzustand.
        .simultaneousGesture(TapGesture().onEnded { if !showRest { skipReveal() } })
        .sheet(isPresented: $showingBirthDatePicker) { birthDateSheet }
        .onAppear { startRevealIfNeeded() }
        .onChange(of: isActive) { _, _ in startRevealIfNeeded() }
    }

    // MARK: - Enthüllung (Teil 7)

    private var canShowValue: Bool {
        birthDate != nil && ageValues.available >= BodyAgeCalculator.minimumDays
    }

    /// Teil 21: einmal je Aktualisierung (montags) beim ersten Öffnen der AyriAge-Seite.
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
            onRevealChange(false)
        }
    }

    private func skipReveal() {
        revealToken += 1
        revealStart = Date().addingTimeInterval(-10)
        showRest = true
        onRevealChange(false)
    }

    // MARK: - Bereiche (Fokus-Modus)

    /// Während der Enthüllung nur der Kopfbereich, danach Tempo, Verlauf, die drei Gruppen, Hebel,
    /// Simulator und das Geburtsdatum als eigene Bereiche.
    private func sections(_ values: AgeValues) -> [FocusSection] {
        let color = AppPalette.textPrimary
        guard let result = values.result else {
            return [
                FocusSection("AyriAge", color: color) {
                    emptyState(available: values.available, hasBirthDate: birthDate != nil).fadeUp(1)
                },
            ]
        }
        let content = BodyAgeContent(
            result: result,
            history: values.history,
            leverFactors: values.leverFactors,
            sex: sex,
            preferences: preferences,
            reveal: revealStart,
            onToast: onToast
        )
        let list = content.sections(showRest: showRest)
        // Während der Enthüllung nur der Kopfbereich – unabhängig von der eigenen Reihenfolge.
        return showRest ? list.arranged(by: layouts.order(.age)) : list
    }

    // MARK: - Leerzustand

    private func emptyState(available: Int, hasBirthDate: Bool) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "hourglass")
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(width: 72, height: 72)
                .background(AppPalette.textPrimary.opacity(0.1), in: Circle())
            if hasBirthDate {
                Text("Dein AyriAge berechnen wir, sobald 4 Wochen Daten vorliegen")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .multilineTextAlignment(.center)
                SolidBar(fraction: Double(available) / Double(BodyAgeCalculator.minimumDays), color: AppPalette.textPrimary, height: 5)
                Text("\(available) von \(BodyAgeCalculator.minimumDays) Tagen")
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
            } else {
                Text("Für dein AyriAge fehlt noch dein Geburtsdatum")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .multilineTextAlignment(.center)
                Button("Geburtsdatum eintragen") { showingBirthDatePicker = true }
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.bgApp)
                    .padding(.horizontal, 20)
                    .frame(height: 48)
                    .background(AppPalette.fillSuccess, in: Capsule())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .playfulCard()
    }

    // MARK: - Info

    /// Alles, was die Ansicht aus dem Verlauf berechnet. Teuer (Ergebnis, 27 Verlaufspunkte, Hebel), daher
    /// zwischengespeichert und nur neu berechnet, wenn sich Verlauf, Geburtsdatum, Krafttage oder der
    /// Stichtag geändert haben – nicht bei jedem Neuzeichnen (Enthüllung, Scrollen, andere Bereiche).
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
            InfoValue(label: "Kalenderalter", value: PremiumFormat.fix(result.calendarAge) + " J."),
            InfoValue(label: "Summe der Effekte", value: PremiumFormat.signed(result.totalEffect, decimals: 1) + " J."),
            InfoValue(label: "AyriAge", value: PremiumFormat.fix(result.bodyAge) + " J."),
        ]
    }

    /// Im ⓘ unter "Deine Werte": der Was-wäre-wenn-Rechner und das Geburtsdatum (beides bewusst nicht
    /// mehr in der normalen Ansicht).
    private func infoExtra(_ result: BodyAgeCalculator.Result?) -> AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 22) {
                if let result {
                    BodyAgeSimulator(result: result, sex: sex)
                }
                BirthDateRow(fallback: dataStore.userProfile.dateOfBirth)
            }
        )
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
        .presentationDetents([.medium])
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
        VStack(alignment: .leading, spacing: 0) {
            Button {
                showingPicker = true
            } label: {
                HStack {
                    Text("Geburtsdatum")
                        .font(AppPalette.font(14, .semibold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer()
                    Text(birthDate.map { BodyAgeView.birthFormatter.string(from: $0) } ?? "eintragen")
                        .font(AppPalette.font(14, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppPalette.textMuted)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous).strokeBorder(Color.white.opacity(0.06), lineWidth: 1))
        .sheet(isPresented: $showingPicker) {
            BirthDateSheet(initial: birthDate ?? Calendar.current.date(byAdding: .year, value: -25, to: Date()) ?? Date()) { date in
                storedBirthDate = date.timeIntervalSince1970
            }
            .presentationDetents([.medium])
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
        VStack(spacing: 16) {
            Text("Geburtsdatum")
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .padding(.top, 20)
            DatePicker("", selection: $date, in: ...Date(), displayedComponents: .date)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "de_DE"))
            Button {
                onSave(date)
                dismiss()
            } label: {
                Text("Speichern")
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(AppPalette.bgApp)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(AppPalette.fillSuccess, in: Capsule())
            }
            .buttonStyle(PlayfulPressStyle())
            .padding(.horizontal, 20)
            Spacer()
        }
        .background(AppPalette.surface.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}

// MARK: - Inhalt

/// Liefert die AyriAge-Bereiche für den Fokus-Modus. Bewusst keine eigene View: `BodyAgeView` beobachtet
/// `preferences` und baut die Bereiche bei Änderungen neu. `@MainActor`, weil `preferences` (wie jede
/// View) auf dem Main Actor lebt – als Nicht-View erbt die Struktur das sonst nicht.
@MainActor
private struct BodyAgeContent {
    let result: BodyAgeCalculator.Result
    let history: [BodyAgeCalculator.HistoryPoint]
    /// Faktoren der letzten 4 Wochen – Grundlage für "Dein größter Hebel".
    let leverFactors: [BodyAgeCalculator.Factor]
    let sex: UserProfile.BiologicalSex
    let preferences: PremiumPreferences
    /// Beginn der Enthüllung (Teil 7) – dann zeigt der Kopfbereich die animierte Variante.
    var reveal: Date? = nil
    let onToast: (String) -> Void

    /// Veränderung zur Vorwoche, nur montags (neuer Wochenwert).
    private var weekDelta: Double? {
        guard Calendar.current.component(.weekday, from: Date()) == 2, history.count >= 2 else { return nil }
        return history[history.count - 1].bodyAge - history[history.count - 2].bodyAge
    }

    func sections(showRest: Bool) -> [FocusSection] {
        let color = AppPalette.textPrimary
        // Zahl und Alterungstempo bilden einen gemeinsamen Bereich (Tempo erst nach der Enthüllung).
        var list = [FocusSection("AyriAge", color: color, standalone: true) {
            VStack(spacing: 16) {
                heroSection
                if showRest {
                    tempoCard.fadeUp(2)
                }
            }
        }.keyed("ayriage")]
        guard showRest else { return list }
        list.append(FocusSection("Verlauf", color: color) { BodyAgeHistoryCard(history: history).fadeUp(3) }.keyed("verlauf"))
        // Schlaf, Fitness und Herz gemeinsam in einer Karte, Details zugeklappt.
        list.append(FocusSection("Einflüsse", color: color) { BodyAgeInfluencesCard(result: result).fadeUp(4) }.keyed("einfluesse"))
        if let lever {
            list.append(FocusSection("Hebel", color: color) {
                VStack(spacing: 16) {
                    leverCard(lever).fadeUp(6)
                    AskTopicChip(topic: .ayriAge).fadeUp(7)
                }
            }.keyed("hebel"))
        } else {
            list.append(FocusSection("AyriAI", color: color) { AskTopicChip(topic: .ayriAge).fadeUp(6) }.keyed("hebel"))
        }
        return list
    }

    @ViewBuilder
    private var heroSection: some View {
        if let reveal {
            AyriAgeRevealHero(bodyAge: result.bodyAge, calendarAge: result.calendarAge, weekDelta: weekDelta, start: reveal)
        } else {
            hero.fadeUp(1)
        }
    }

    // MARK: Hero

    private var difference: Double { result.bodyAge - result.calendarAge }

    private var hero: some View {
        VStack(spacing: 14) {
            AnimatedNumber(value: result.bodyAge, decimals: 1)
                .font(AppPalette.font(96, .ultraLight))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            differencePill
            AgeScale(bodyAge: result.bodyAge, calendarAge: result.calendarAge)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    private var differencePill: some View {
        let magnitude = abs(difference)
        let color: Color = magnitude < 0.05 ? AppPalette.textSecondary : (difference < 0 ? AppPalette.fillSuccess : AppPalette.gold)
        let text: String
        if magnitude < 0.05 {
            text = "Genau dein Kalenderalter"
        } else {
            text = "\(PremiumFormat.fix(magnitude)) Jahre \(difference < 0 ? "jünger" : "älter") als dein Kalenderalter"
        }
        return HStack(spacing: 8) {
            if magnitude >= 0.05 {
                Image(systemName: difference < 0 ? "arrow.down" : "arrow.up")
                    .font(.system(size: 13, weight: .bold))
            }
            Text(text)
                .font(AppPalette.font(15, .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 18)
        .frame(height: 44)
        .background(color.opacity(0.1), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.25), lineWidth: 1))
    }

    // MARK: Alterungstempo

    private var tempoCard: some View {
        let now = BodyAgeCalculator.pace(history: history, at: result.cutoff)
        let monthAgo = BodyAgeCalculator.pace(history: history, at: result.cutoff.addingTimeInterval(-30 * 86400))
        let halfYearAgo = BodyAgeCalculator.pace(history: history, at: result.cutoff.addingTimeInterval(-182 * 86400))
        return VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                ZStack {
                    ArcGauge(fraction: now.map { $0 / 2 }, color: AppPalette.textPrimary, lineWidth: 8, inset: 8)
                        .frame(width: 112, height: 112)
                    Text(now.map { PremiumFormat.fix($0) + "×" } ?? "–")
                        .font(AppPalette.font(28, .light))
                        .foregroundStyle(AppPalette.textPrimary)
                        .monospacedDigit()
                }
                VStack(alignment: .leading, spacing: 6) {
                    PremiumLabel(text: "Alterungstempo")
                    Text(tempoTitle(now))
                        .font(AppPalette.font(19, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(now.map { "Pro Kalenderjahr alterst du gerade um etwa \(PremiumFormat.fix($0)) Jahre. Unter 1.0× ist besser." }
                         ?? "Für das Tempo braucht es mindestens 8 Wochen Verlauf.")
                        .font(AppPalette.font(13))
                        .foregroundStyle(AppPalette.textSecondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 8) {
                MetricTile(label: "Vor 30 Tagen", value: monthAgo.map { PremiumFormat.fix($0) + "×" } ?? "–")
                MetricTile(label: "Vor 6 Mon.", value: halfYearAgo.map { PremiumFormat.fix($0) + "×" } ?? "–")
                MetricTile(label: "Trend", value: trendText(now: now, before: monthAgo).text, valueColor: trendText(now: now, before: monthAgo).color)
            }
        }
        .playfulCard()
    }

    private func tempoTitle(_ pace: Double?) -> String {
        guard let pace else { return "Noch zu wenig Verlauf" }
        if pace < 0.95 { return "Langsamer als die Zeit" }
        if pace <= 1.05 { return "Im Takt der Zeit" }
        return "Schneller als die Zeit"
    }

    private func trendText(now: Double?, before: Double?) -> (text: String, color: Color) {
        guard let now, let before else { return ("–", AppPalette.textMuted) }
        if now < before - 0.05 { return ("besser", AppPalette.fillSuccess) }
        if now > before + 0.05 { return ("schlechter", AppPalette.gold) }
        return ("stabil", AppPalette.textPrimary)
    }

    // MARK: Faktoren

    static func groupIcon(_ group: BodyAgeCalculator.Group) -> (String, Color) {
        switch group {
        case .sleep: return ("moon", AppPalette.accentBlue)
        case .fitness: return ("figure.run", AppPalette.accentCoral)
        case .heart: return ("heart", AppPalette.fillSuccess)
        }
    }

    static func effectColor(_ value: Double) -> Color {
        if value <= -0.05 { return AppPalette.fillSuccess }
        if value >= 0.05 { return AppPalette.gold }
        return AppPalette.textSecondary
    }

    static func yearsText(_ value: Double, short: Bool) -> String {
        let text = PremiumFormat.signed(value, decimals: 1)
        return short ? "\(text) J." : "\(text) Jahre"
    }

    // MARK: Größter Hebel

    private var lever: BodyAgeCalculator.Factor? {
        leverFactors
            .filter { $0.effect - $0.bestEffect > 0.05 }
            .max { ($0.effect - $0.bestEffect) < ($1.effect - $1.bestEffect) }
    }

    private func leverText(_ factor: BodyAgeCalculator.Factor) -> (title: String, detail: String, focus: String) {
        let gain = PremiumFormat.fix(factor.effect - factor.bestEffect)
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

    private func leverCard(_ factor: BodyAgeCalculator.Factor) -> some View {
        let text = leverText(factor)
        let isSet = preferences.activeWeekFocus() == text.focus
        return VStack(alignment: .leading, spacing: 12) {
            PremiumLabel(text: "Dein größter Hebel · letzte 4 Wochen", color: AppPalette.textPrimary, size: 11)
            Text(text.title)
                .font(AppPalette.font(22, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(text.detail)
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textSecondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                let replaced = preferences.setWeekFocus(text.focus)
                onToast(replaced == nil ? "Wochenfokus gesetzt" : "Wochenfokus ersetzt (vorher: \(replaced ?? ""))")
            } label: {
                HStack(spacing: 8) {
                    if isSet { Image(systemName: "checkmark").font(.system(size: 13, weight: .bold)) }
                    Text(isSet ? "Als Wochenfokus gesetzt" : "Als Wochenfokus setzen")
                        .font(AppPalette.font(16, .bold))
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(AppPalette.textPrimary.opacity(isSet ? 0.75 : 1), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .padding(.top, 4)
        }
        .padding(22)
        .background(
            AppPalette.surface,
            in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.textPrimary.opacity(0.2), lineWidth: 1))
    }
}

// MARK: - Altersskala

private struct AgeScale: View {
    let bodyAge: Double
    let calendarAge: Double

    var body: some View {
        let lower = (calendarAge - 7).rounded(.down)
        let upper = lower + 20
        GeometryReader { proxy in
            let width = proxy.size.width
            let x: (Double) -> CGFloat = { age in
                width * CGFloat(Statistics.clamp((age - lower) / (upper - lower), 0, 1))
            }
            ZStack(alignment: .topLeading) {
                Capsule()
                    .fill(LinearGradient(colors: [AppPalette.fillSuccess.opacity(0.7), AppPalette.recoveryNeutral.opacity(0.6), AppPalette.gold.opacity(0.6), AppPalette.accentRed.opacity(0.6)], startPoint: .leading, endPoint: .trailing))
                    .frame(height: 8)
                    .offset(y: 5)
                Rectangle()
                    .fill(AppPalette.textPrimary.opacity(0.8))
                    .frame(width: 2, height: 22)
                    .offset(x: x(calendarAge) - 1, y: -2)
                Circle()
                    .fill(AppPalette.textPrimary)
                    .overlay(Circle().strokeBorder(AppPalette.bgApp, lineWidth: 3))
                    .frame(width: 20, height: 20)
                    .offset(x: x(bodyAge) - 10, y: -1)
                // Nur die Zahlen – die Farbe sagt, welche welche ist (Gold = AyriAge, Weiß = Kalender).
                label(PremiumFormat.fix(bodyAge), color: AppPalette.textPrimary)
                    .frame(width: 70)
                    .offset(x: x(bodyAge) - 35 - (bodyAge < calendarAge ? 14 : -14), y: 26)
                label(PremiumFormat.fix(calendarAge), color: AppPalette.textPrimary)
                    .frame(width: 70)
                    .offset(x: x(calendarAge) - 35 + (bodyAge < calendarAge ? 22 : -22), y: 26)
            }
        }
        .frame(height: 50)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("AyriAge \(PremiumFormat.fix(bodyAge)), Kalenderalter \(PremiumFormat.fix(calendarAge))")
    }

    private func label(_ value: String, color: Color) -> some View {
        Text(value)
            .font(AppPalette.font(14, .bold))
            .foregroundStyle(color)
            .monospacedDigit()
    }
}

// MARK: - Verlauf

private struct BodyAgeHistoryCard: View {
    let history: [BodyAgeCalculator.HistoryPoint]

    enum Span: Hashable { case three, six, year }
    @State private var span: Span = .six

    private var visible: [BodyAgeCalculator.HistoryPoint] {
        guard let last = history.last else { return [] }
        let days: Double
        switch span {
        case .three: days = 92
        case .six: days = 183
        case .year: days = 366
        }
        return history.filter { $0.date >= last.date.addingTimeInterval(-days * 86400) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Verlauf")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                PillSegmented(
                    options: [
                        PillSegmented<Span>.Option(value: .three, label: "3 M"),
                        PillSegmented<Span>.Option(value: .six, label: "6 M"),
                        PillSegmented<Span>.Option(value: .year, label: "1 J"),
                    ],
                    selection: $span
                )
            }
            if visible.count >= 2 {
                BodyAgeChart(points: visible)
                    .frame(height: 150)
                HStack(spacing: 16) {
                    HStack(spacing: 6) {
                        Capsule().fill(AppPalette.textPrimary).frame(width: 16, height: 3)
                        Text("AyriAge")
                    }
                    HStack(spacing: 6) {
                        Text("- - -").foregroundStyle(AppPalette.textMuted)
                        Text("Kalenderalter")
                    }
                    Spacer()
                }
                .font(AppPalette.font(12.5, .medium))
                .foregroundStyle(AppPalette.textSecondary)
            } else {
                Text("Der Verlauf erscheint nach den ersten Wochen mit Daten.")
                    .font(AppPalette.font(13.5))
                    .foregroundStyle(AppPalette.textSecondary)
            }
        }
        .playfulCard()
    }
}

private struct BodyAgeChart: View {
    let points: [BodyAgeCalculator.HistoryPoint]
    @State private var scrub: Double?

    private var selected: Int? {
        guard let scrub, points.count > 1 else { return nil }
        return min(points.count - 1, max(0, Int((scrub * Double(points.count - 1)).rounded())))
    }

    var body: some View {
        let values = points.map(\.bodyAge) + points.map(\.calendarAge)
        let low = (values.min() ?? 0) - 0.5
        let high = (values.max() ?? 1) + 0.5
        VStack(spacing: 8) {
            Canvas { context, size in
                guard points.count > 1 else { return }
                func point(_ index: Int, _ value: Double) -> CGPoint {
                    CGPoint(
                        x: size.width * CGFloat(index) / CGFloat(points.count - 1),
                        y: size.height * CGFloat(1 - (value - low) / (high - low))
                    )
                }
                var line = Path()
                line.addLines(points.indices.map { point($0, points[$0].bodyAge) })
                var area = line
                area.addLine(to: CGPoint(x: size.width, y: size.height))
                area.addLine(to: CGPoint(x: 0, y: size.height))
                area.closeSubpath()
                context.fill(area, with: .linearGradient(Gradient(colors: [AppPalette.textPrimary.opacity(0.25), AppPalette.textPrimary.opacity(0)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                var calendarLine = Path()
                calendarLine.addLines(points.indices.map { point($0, points[$0].calendarAge) })
                context.stroke(calendarLine, with: .color(Color.white.opacity(0.35)), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                context.stroke(line, with: .color(AppPalette.textPrimary), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                let markerIndex = selected ?? points.count - 1
                let marker = point(markerIndex, points[markerIndex].bodyAge)
                if selected != nil {
                    var guide = Path()
                    guide.move(to: CGPoint(x: marker.x, y: 0))
                    guide.addLine(to: CGPoint(x: marker.x, y: size.height))
                    context.stroke(guide, with: .color(Color.white.opacity(0.3)), lineWidth: 1)
                }
                let circle = Path(ellipseIn: CGRect(x: marker.x - 6, y: marker.y - 6, width: 12, height: 12))
                context.fill(circle, with: .color(AppPalette.bgApp))
                context.stroke(circle, with: .color(AppPalette.textPrimary), lineWidth: 2.5)
            }
            .chartScrub($scrub)
            .overlay {
                if let selected {
                    TooltipLayer(
                        anchor: Double(selected) / Double(max(points.count - 1, 1)),
                        title: PremiumFormat.dayMonth(points[selected].date),
                        lines: [
                            TooltipLine(text: "Körper \(PremiumFormat.fix(points[selected].bodyAge))", color: AppPalette.textPrimary),
                            TooltipLine(text: "Kalender \(PremiumFormat.fix(points[selected].calendarAge))", color: AppPalette.textSecondary),
                        ],
                        yOffset: -26
                    )
                }
            }
            .appHaptic(.selection, trigger: selected)

            HStack {
                ForEach(monthLabels.indices, id: \.self) { index in
                    Text(monthLabels[index])
                    if index < monthLabels.count - 1 { Spacer() }
                }
            }
            .font(AppPalette.font(11.5))
            .foregroundStyle(AppPalette.textMuted)
        }
    }

    private var monthLabels: [String] {
        guard let first = points.first?.date, let last = points.last?.date else { return [] }
        let count = 4
        return (0..<count).map { index in
            let date = first.addingTimeInterval(last.timeIntervalSince(first) * Double(index) / Double(count - 1))
            return PremiumFormat.monthName(date)
        }
    }
}

// MARK: - Simulator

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

    /// Die Ausgangswerte des Simulators (gerundet auf die Regler-Schritte), damit "Zurücksetzen" exakt
    /// ±0.0 zeigt.
    private var baselineInputs: BodyAgeCalculator.Inputs {
        var inputs = result.inputs
        inputs.steps = baseSteps
        inputs.regularity = baseRegularity
        inputs.vo2 = baseVO2
        return inputs
    }

    var body: some View {
        let difference = simulatedAge - result.bodyAge
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Was wäre, wenn …")
                    .font(AppPalette.font(17, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Button("Zurücksetzen") { reset(animated: true) }
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(AppPalette.textSecondary)
                    .frame(minHeight: 44)
            }
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    PremiumLabel(text: "Neues AyriAge", size: 10)
                    AnimatedNumber(value: simulatedAge, decimals: 1)
                        .font(AppPalette.font(36, .light))
                        .foregroundStyle(AppPalette.textPrimary)
                }
                Spacer()
                Text(BodyAgeContent.yearsText(difference, short: false))
                    .font(AppPalette.font(16, .bold))
                    .foregroundStyle(BodyAgeContent.effectColor(difference))
                    .monospacedDigit()
            }
            .padding(18)
            .background(AppPalette.textPrimary.opacity(0.07), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(AppPalette.textPrimary.opacity(0.18), lineWidth: 1))

            slider("Schritte pro Tag", value: $steps, range: 4000...16000, step: 200, color: AppPalette.accentCoral, text: PremiumFormat.num(steps))
            slider("Schlaf-Regelmäßigkeit", value: $regularity, range: 50...100, step: 1, color: AppPalette.accentBlue, text: "\(Int(regularity)) %")
            slider("VO₂max", value: $vo2, range: 38...58, step: 0.5, color: AppPalette.fillSuccess, text: PremiumFormat.fix(vo2))

            Text("Schätzung auf Basis deiner Daten – so siehst du, welche Gewohnheit am meisten bewirkt.")
                .font(AppPalette.font(12.5))
                .foregroundStyle(AppPalette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .playfulCard()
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
        if animated { withAnimation(.premium(0.4)) { apply() } } else { apply() }
    }

    private func slider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double, color: Color, text: String) -> some View {
        VStack(spacing: 8) {
            HStack {
                Text(title)
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                Text(text)
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(color)
                    .monospacedDigit()
            }
            Slider(value: value, in: range, step: step)
                .tint(color)
                .frame(height: 32)
                .appHaptic(.selection, trigger: value.wrappedValue)
        }
    }
}

/// "Was dein Alter bestimmt": Schlaf, Fitness und Herz in einer Karte – je Gruppe eine Zeile mit der
/// Summe ihrer Effekte, die Einzelwerte klappen per Tippen auf (standardmäßig zu).
private struct BodyAgeInfluencesCard: View {
    let result: BodyAgeCalculator.Result
    @State private var expanded: Set<BodyAgeCalculator.Group> = []

    private var groups: [BodyAgeCalculator.Group] {
        BodyAgeCalculator.Group.allCases.filter { group in result.factors.contains { $0.group == group } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Was dein Alter bestimmt")
                    .font(AppPalette.font(19, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Text("Einfluss in Jahren · Durchschnitt der letzten 6 Monate")
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
            }
            .padding(.bottom, 8)

            ForEach(Array(groups.enumerated()), id: \.element) { index, group in
                if index > 0 {
                    Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
                }
                groupRow(group)
            }
        }
        .playfulCard()
    }

    private func groupRow(_ group: BodyAgeCalculator.Group) -> some View {
        let icon = BodyAgeContent.groupIcon(group)
        let sum = result.groupEffect(group)
        let isOpen = expanded.contains(group)
        let factors = result.factors.filter { $0.group == group }
        return VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.timingCurve(0.22, 1, 0.36, 1, duration: 0.4)) {
                    if isOpen { expanded.remove(group) } else { expanded.insert(group) }
                }
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: icon.0)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(icon.1)
                        .frame(width: 36, height: 36)
                        .background(icon.1.opacity(0.12), in: RoundedRectangle(cornerRadius: AppPalette.radiusSub, style: .continuous))
                    Text(group.title)
                        .font(AppPalette.font(16, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Spacer()
                    Text(BodyAgeContent.yearsText(sum, short: false))
                        .font(AppPalette.font(15, .bold))
                        .foregroundStyle(BodyAgeContent.effectColor(sum))
                        .monospacedDigit()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(AppPalette.textMuted)
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(group.title), \(BodyAgeContent.yearsText(sum, short: false)), \(isOpen ? "zuklappen" : "aufklappen")")

            if isOpen {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(factors.enumerated()), id: \.element.id) { index, factor in
                        if index > 0 {
                            Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1)
                        }
                        factorRow(factor)
                    }
                }
                .padding(.bottom, 12)
                .transition(.opacity)
            }
        }
    }

    private func factorRow(_ factor: BodyAgeCalculator.Factor) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                Text(factor.label)
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer(minLength: 6)
                Text(factor.valueText)
                    .font(AppPalette.font(14, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .monospacedDigit()
                Text(BodyAgeContent.yearsText(factor.effect, short: true))
                    .font(AppPalette.font(13.5, .bold))
                    .foregroundStyle(BodyAgeContent.effectColor(factor.effect))
                    .monospacedDigit()
                    .frame(minWidth: 56, alignment: .trailing)
            }
            CenterBar(value: factor.effect / BodyAgeCalculator.maxEffect, color: factor.effect < 0 ? AppPalette.fillSuccess : AppPalette.gold)
            if !factor.optimum.isEmpty {
                Text(factor.optimum)
                    .font(AppPalette.font(11.5))
                    .foregroundStyle(AppPalette.textMuted)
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
