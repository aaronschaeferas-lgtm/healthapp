import SwiftUI

/// Teil 22 · "Tag abschließen" letzter Schritt – Morgen vorbereiten: Vorhaben (wird Top 1 von morgen), Karte
/// "Morgen, <Wochentag>" mit erstem Termin samt Los-Zeit, Training aus dem Wochenplan und Bettzeit für den
/// Schlafbedarf, darunter der Wecker (Uhrzeit passend zum ersten Termin bzw. Training) mit Schalter – gestellt
/// wird er nur, wenn der Schalter an ist und iOS es erlaubt.
struct DayCloseTomorrowStep: View {
    let label: String
    let info: DayReviewFlowView.Tomorrow
    let suggestions: [IntroSuggestion]
    @Binding var plan: String
    @Binding var alarm: Date
    @Binding var alarmOn: Bool
    /// "passt zu Laufen 07:30", "dein gewohnter Wecker", "selbst gewählt".
    let alarmNote: String
    let onFinish: () -> Void

    @State private var denied = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    DayCloseHeader(
                        label: label, color: AppPalette.accentBlue, title: "Morgen vorbereiten",
                        subtitle: "Was nimmst du dir vor? Es wird Top 1 von morgen."
                    )
                    planField
                        .padding(.top, 24)
                    if !suggestions.isEmpty {
                        FlowLayout(spacing: 8, lineSpacing: 8) {
                            ForEach(suggestions, id: \.self) { suggestion in
                                IntroChip(title: suggestion.label, color: AppPalette.accentBlue, plus: true) {
                                    plan = suggestion.text
                                    Feedback.play(.tick)
                                }
                            }
                        }
                        .padding(.top, 12)
                    }
                    dayCard
                        .padding(.top, 20)
                    alarmCard
                        .padding(.top, 12)
                }
                .padding(.bottom, 12)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)

            IntroPrimaryButton(title: "Tag abschließen") {
                focused = false
                onFinish()
            }
            .padding(.top, 10)
        }
    }

    // MARK: Vorhaben

    private var planField: some View {
        HStack(alignment: .top, spacing: 12) {
            Text("1")
                .font(AppPalette.font(13, .bold))
                .foregroundStyle(AppPalette.gold)
                .frame(width: 28, height: 28)
                .overlay(Circle().strokeBorder(AppPalette.gold.opacity(0.6), lineWidth: 1.5))
            TextField("", text: $plan, prompt: Text("Dein Vorhaben für morgen …").foregroundColor(AppPalette.textMuted), axis: .vertical)
                .font(AppPalette.font(17, .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(1...3)
                .focused($focused)
                .submitLabel(.done)
                .padding(.top, 3)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(hex: "161A2E").opacity(0.85), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.09), lineWidth: 1))
        .contentShape(Rectangle())
        .onTapGesture { focused = true }
        // Ein Vorhaben, eine Zeile: Zeilenumbruch schließt die Tastatur.
        .onChange(of: plan) { _, value in
            guard value.contains("\n") else { return }
            plan = value.replacingOccurrences(of: "\n", with: " ").trimmed
            focused = false
        }
    }

    // MARK: Morgen

    private var dayCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            PremiumLabel(text: "Morgen, \(PremiumFormat.weekdayLong(info.date))", color: AppPalette.accentBlue, size: 10.5)
            if let event = info.firstEvent {
                infoRow(
                    icon: "calendar", color: AppPalette.gold,
                    title: "\(PremiumFormat.time(event.start))  \(event.title)",
                    subtitle: losText(event)
                )
            }
            if let training = info.training {
                infoRow(
                    icon: training.workoutType.systemImage, color: AppPalette.fillSuccess,
                    title: "\(PremiumFormat.time(training.start))  \(training.title.replacingOccurrences(of: " · Training", with: ""))",
                    subtitle: info.trainingFromPlan ? "aus deinem Wochenplan" : "aus deinem Kalender"
                )
            }
            if info.firstEvent == nil, info.training == nil {
                infoRow(icon: "sun.horizon", color: AppPalette.textSecondary, title: "Noch keine Termine", subtitle: "Ein freier Start in den Tag")
            }
            bedRow
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func losText(_ event: PlannerEvent) -> String? {
        if let leaveAt = info.leaveAt {
            var text = "Los \(PremiumFormat.time(leaveAt))"
            if let commute = info.commute { text += " · \(commute.phrase)" }
            return text
        }
        return event.location.flatMap { $0.trimmed.isEmpty ? nil : $0 }
    }

    private var bedRow: some View {
        let need = AppSettings.sleepNeed
        let bed = alarm.addingTimeInterval(-need)
        let now = Date()
        if bed > now {
            return infoRow(
                icon: "bed.double", color: AppPalette.fillSuccess,
                title: "Ins Bett um \(PremiumFormat.time(bed))",
                subtitle: "für \(PremiumFormat.longDuration(need)) Schlaf bis zum Wecker"
            )
        }
        return infoRow(
            icon: "bed.double", color: AppPalette.fillSuccess,
            title: "Am besten gleich ins Bett",
            subtitle: "noch \(PremiumFormat.longDuration(max(0, alarm.timeIntervalSince(now)))) bis zum Wecker"
        )
    }

    private func infoRow(icon: String, color: Color, title: String, subtitle: String?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 36, height: 36)
                .background(color.opacity(0.15), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppPalette.font(15, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(2)
                if let subtitle {
                    Text(subtitle)
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Wecker

    private var alarmCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: "alarm")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(AppPalette.accentCoral)
                    .frame(width: 36, height: 36)
                    .background(AppPalette.accentCoral.opacity(0.15), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Wecker")
                        .font(AppPalette.font(15.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(alarmNote)
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
                Spacer(minLength: 8)
                DatePicker("Weckzeit", selection: $alarm, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .environment(\.locale, Locale(identifier: "de_DE"))
                    .tint(AppPalette.accentCoral)
            }
            Divider().overlay(Color.white.opacity(0.06))
            Toggle(isOn: Binding(get: { alarmOn }, set: setAlarm)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(WakeAlarm.isSystemAlarm ? "Wecker stellen" : "Weck-Mitteilung")
                        .font(AppPalette.font(14.5, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(footnote)
                        .font(AppPalette.font(12))
                        .foregroundStyle(denied ? AppPalette.accentRed : AppPalette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(AppPalette.accentCoral)
        }
        .padding(16)
        .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }

    private var footnote: String {
        if denied { return "Nicht erlaubt – du kannst es in den iOS-Einstellungen freigeben." }
        if WakeAlarm.isSystemAlarm { return "Echter Wecker – klingelt auch im Stumm- und Fokusmodus." }
        return "Mitteilung mit Ton zur Weckzeit (ab iOS 26 als echter Wecker)."
    }

    /// Einschalten fragt nach der Erlaubnis – ohne Zustimmung kein Wecker.
    private func setAlarm(_ on: Bool) {
        guard on else {
            alarmOn = false
            denied = false
            return
        }
        Task {
            let granted = await WakeAlarm.requestAccess()
            denied = !granted
            withAnimation(.easeOut(duration: 0.2)) { alarmOn = granted }
            if granted { Feedback.play(.tick) }
        }
    }
}
