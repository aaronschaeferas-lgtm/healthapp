import SwiftUI

// Nachtgold · Reste des früheren Tabs „Körper“ (E1): AyriAge als schmale Zeile unter den Vitalwerten auf Heute
// (das Gewicht steht seit Phase 5 im Tab Ernährung). Außerdem der gedrückte Zeilenstil und das Archiv der
// Wochenrückblicke.

// MARK: - AyriAge auf Heute

/// Zeile auf Material: „AyriAge 31,4 · 2,1 Jahre jünger“. Tippen öffnet die Seite aus der Zeile heraus (Karte wird Seite).
struct NGBodyLinks: View {
    @ObservedObject var dataStore: HealthKitDataStore
    let strengthDates: [Date]
    let onOpen: (PremiumScreen) -> Void

    @AppStorage("hm.birthDate") private var storedBirthDate: Double = 0
    @State private var memo = BodyAgeMemo()

    private var birthDate: Date? {
        storedBirthDate > 0 ? Date(timeIntervalSince1970: storedBirthDate) : dataStore.userProfile.dateOfBirth
    }

    var body: some View {
        let values = currentValues
        VStack(spacing: 0) {
            row(id: "age", tone: .gold, title: "AyriAge",
                value: values.result.map { VelaFormat.decimal($0.bodyAge, 1) }, unit: "Jahre",
                detail: ageDetail(values))
        }
        .padding(6)
        .ngMaterial()
    }

    private func ageDetail(_ values: BodyAgeMemo.Values) -> String {
        guard let result = values.result else {
            if birthDate == nil { return "Geburtsdatum fehlt noch" }
            return "ab \(BodyAgeCalculator.minimumDays) Tagen Daten (\(values.available) bisher)"
        }
        let delta = result.bodyAge - result.calendarAge
        if abs(delta) < 0.05 { return "wie dein Kalenderalter" }
        return VelaFormat.decimal(abs(delta), 1) + (delta < 0 ? " Jahre jünger" : " Jahre älter")
    }

    private func row(id: String, tone: NGTone, title: String, value: String?, unit: String, detail: String) -> some View {
        Button { onOpen(.age) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    NGEyebrow(title, tone: tone)
                    Text(detail)
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: 8)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value ?? "– –")
                        .ngFont(.vitalValue)
                        .foregroundStyle(value == nil ? NGColor.inkMuted : NGColor.ink)
                    if value != nil {
                        Text(unit)
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkMuted)
                    }
                }
                NGIcon(name: .chevron, size: 14, strokeWidth: 2.2)
                    .foregroundStyle(NGColor.inkMuted)
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.ngRow)
        .cardFrame("today/screen-" + id)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title + ", " + (value.map { $0 + " " + unit } ?? "kein Wert") + ", " + detail)
        .accessibilityAddTraits(.isButton)
    }

    private var currentValues: BodyAgeMemo.Values {
        let cutoff = BodyAgeCalculator.cutoff()
        let key = BodyAgeMemo.Key(birthDate: birthDate, cutoff: cutoff, revision: dataStore.historyRevision,
                                  strengthCount: strengthDates.count)
        if let cached = memo.values, memo.key == key { return cached }
        let available = BodyAgeCalculator.availableDays(sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory,
                                                        before: cutoff)
        var result: BodyAgeCalculator.Result?
        if let birthDate, available >= BodyAgeCalculator.minimumDays {
            result = BodyAgeCalculator.result(
                birthDate: birthDate, sex: dataStore.userProfile.biologicalSex, cutoff: cutoff,
                sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory,
                strainHistory: dataStore.strainHistory, strengthDates: strengthDates
            )
        }
        let values = BodyAgeMemo.Values(available: available, result: result)
        memo.key = key
        memo.values = values
        return values
    }
}

/// Referenztyp im `@State`: Schreiben beim Zeichnen löst kein erneutes Zeichnen aus.
private final class BodyAgeMemo {
    struct Key: Equatable {
        let birthDate: Date?
        let cutoff: Date
        let revision: Int
        let strengthCount: Int
    }

    struct Values {
        let available: Int
        let result: BodyAgeCalculator.Result?
    }

    var key: Key?
    var values: Values?
}

// MARK: - Zeilenstil

/// Gedrückte Listenzeile: Raised-Fläche.
struct VelaRowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? VelaColor.bgRaised : .clear)
            .animation(.easeOut(duration: VelaMotion.instant), value: configuration.isPressed)
    }
}

// MARK: - Archiv der Wochenrückblicke

/// Seite „Frühere Wochen“: Wochen mit Daten (bis zu 26), neueste zuerst. Tippen öffnet den Rückblick der Woche.
struct WeeklyReviewArchiveScreen: View {
    let weeks: [Date]
    let summary: (Date) -> String
    let onOpen: (Date) -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VelaCompactHeader(title: "Frühere Wochen", showsTitle: false, onBack: onClose)
            ScrollView {
                VStack(alignment: .leading, spacing: VelaSpace.s4) {
                    Text("Frühere Wochen")
                        .font(VelaFont.titleL)
                        .tracking(VelaFont.tracking(forSize: 30))
                        .foregroundStyle(VelaColor.textPrimary)
                        .padding(.top, VelaSpace.s2)
                    if weeks.isEmpty {
                        VelaEmptyState(title: "Noch keine früheren Wochen",
                                       message: "Sobald eine Woche mit Daten abgeschlossen ist, findest du ihren Rückblick hier.")
                            .velaSurface()
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(weeks.enumerated()), id: \.element) { index, week in
                                VelaListRow(Self.title(week), subtitle: summary(week), accessory: .chevron) { onOpen(week) }
                                if index < weeks.count - 1 { VelaListDivider() }
                            }
                        }
                        .velaSurface()
                    }
                }
                .padding(.horizontal, VelaLayout.margin)
                .padding(.bottom, VelaSpace.s8)
            }
            .scrollIndicators(.hidden)
        }
    }

    static func title(_ weekStart: Date) -> String {
        let week = Calendar(identifier: .iso8601).component(.weekOfYear, from: weekStart)
        let end = Calendar.current.date(byAdding: .day, value: 6, to: weekStart) ?? weekStart
        return "Woche \(week) · \(PremiumFormat.dayMonth(weekStart))–\(PremiumFormat.dayMonth(end))"
    }
}

/// AyriAge als Zahl für die Vorschau im Bearbeiten-Modus (früher `HomeAgeCard`).
extension BodyAgeCalculator {
    @MainActor
    static func displayText(dataStore: HealthKitDataStore, strengthDates: [Date]) -> String? {
        let stored = UserDefaults.standard.double(forKey: "hm.birthDate")
        guard let birthDate = stored > 0 ? Date(timeIntervalSince1970: stored) : dataStore.userProfile.dateOfBirth else { return nil }
        let cutoff = BodyAgeCalculator.cutoff()
        let available = BodyAgeCalculator.availableDays(sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory, before: cutoff)
        guard available >= BodyAgeCalculator.minimumDays else { return nil }
        let result = BodyAgeCalculator.result(
            birthDate: birthDate, sex: dataStore.userProfile.biologicalSex, cutoff: cutoff,
            sleepHistory: dataStore.sleepHistory, recoveryHistory: dataStore.recoveryHistory,
            strainHistory: dataStore.strainHistory, strengthDates: strengthDates
        )
        return PremiumFormat.fix(result.bodyAge)
    }
}
