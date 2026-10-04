import SwiftUI
import UIKit

/// Texte der Pause (Band, Headline, Datumsangaben im Stil "Fr, 9. Okt").
enum PauseText {
    private static let months = ["Jan", "Feb", "März", "Apr", "Mai", "Juni", "Juli", "Aug", "Sep", "Okt", "Nov", "Dez"]

    /// "Fr, 9. Okt"
    static func day(_ date: Date) -> String {
        let components = Calendar.current.dateComponents([.day, .month], from: date)
        let month = months[max(0, min(11, (components.month ?? 1) - 1))]
        return "\(WeekPlan.weekdayShort(date)), \(components.day ?? 1). \(month)"
    }

    /// "Urlaub · Tag 5 von 10" bzw. "Krank · Tag 3".
    static func bandTitle(_ pause: ActivePause, now: Date) -> String {
        let day = max(1, pause.day(at: now))
        if let count = pause.dayCount { return "\(pause.title) · Tag \(min(day, count)) von \(count)" }
        return "\(pause.title) · Tag \(day)"
    }

    /// "Ziele und Erinnerungen pausiert · bis So, 18. Okt"
    static func bandSubtitle(_ pause: ActivePause) -> String {
        let effects = pause.effects
        let what: String
        switch (effects.trainingGoal || effects.calorieGoal, effects.reminders) {
        case (true, true): what = "Ziele und Erinnerungen pausiert"
        case (true, false): what = "Ziele pausiert"
        case (false, true): what = "Erinnerungen pausiert"
        case (false, false): what = "Gemessen wird weiter"
        }
        if let end = pause.end { return "\(what) · bis \(day(end.addingTimeInterval(-1)))" }
        return pause.type == .sick ? "\(what) · bis du fit bist" : "\(what) · bis du sie beendest"
    }

    /// "Wochenende · bis So 20:00"
    static func weekendBand(_ pause: ActivePause) -> String {
        guard let end = pause.end else { return pause.title }
        return "\(pause.title) · bis \(WeekPlan.weekdayShort(end)) \(PremiumFormat.time(end))"
    }

    /// Weiche Headline der Tagesform ohne Leistungsdruck (nicht am Wochenende).
    static func headline(recovery: Double?, pause: ActivePause) -> String? {
        switch pause.type {
        case .weekend:
            return nil
        case .sick:
            return "Gute Besserung – Ruhe hat heute Vorrang."
        case .vacation, .custom:
            guard let recovery else { return "Heute ohne Ziele – genieß den Tag." }
            if recovery >= 67 { return "Gut erholt – genieß den Tag." }
            if recovery >= 34 { return "Solide erholt – lass den Tag einfach laufen." }
            return "Dein Körper bittet um Ruhe – gönn sie dir."
        }
    }

    /// Startseiten-Look: Atmosphäre mit dem Akzent der Pause tönen (höchstens 20 %, Wochenende nicht).
    static func tinted(_ colors: (Color, Color), pause: ActivePause?) -> (Color, Color) {
        guard let pause, pause.type != .weekend else { return colors }
        return (mix(colors.0, pause.type.color, 0.2), mix(colors.1, pause.type.color, 0.2))
    }

    private static func mix(_ base: Color, _ accent: Color, _ amount: CGFloat) -> Color {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        guard UIColor(base).getRed(&r1, green: &g1, blue: &b1, alpha: &a1),
              UIColor(accent).getRed(&r2, green: &g2, blue: &b2, alpha: &a2) else { return base }
        return Color(.sRGB, red: r1 + (r2 - r1) * amount, green: g1 + (g2 - g1) * amount, blue: b1 + (b2 - b1) * amount, opacity: a1)
    }
}

// MARK: - Pausen-Band

/// Band ganz oben auf der Startseite (`3_startseite_urlaub.png`): Icon, "Urlaub · Tag 5 von 10", was pausiert
/// und bis wann, rechts "Beenden", unten die Fortschrittslinie. Wochenende: nur ein schmales Band.
struct PauseBand: View {
    let pause: ActivePause
    let now: Date
    let onOpen: () -> Void
    let onEnd: () -> Void

    @State private var confirming = false

    private var color: Color { pause.type.color }

    private var progress: Double? {
        guard let end = pause.end else { return nil }
        let total = end.timeIntervalSince(pause.start)
        guard total > 0 else { return nil }
        return min(1, max(0, now.timeIntervalSince(pause.start) / total))
    }

    var body: some View {
        if pause.type == .weekend {
            slim
        } else {
            full
        }
    }

    private var full: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return HStack(spacing: 14) {
            Image(systemName: pause.type.icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 46, height: 46)
                .background(color.opacity(0.18), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(PauseText.bandTitle(pause, now: now))
                    .font(AppPalette.font(16.5, .bold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Text(PauseText.bandSubtitle(pause))
                    .font(AppPalette.font(13))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 6)
            Button { confirming = true } label: {
                Text(pause.type == .sick ? "Wieder fit" : "Beenden")
                    .font(AppPalette.font(14.5, .bold))
                    .foregroundStyle(color)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(LinearGradient(colors: [color.opacity(0.16), color.opacity(0.05)], startPoint: .leading, endPoint: .trailing), in: shape)
        .overlay(alignment: .bottomLeading) {
            if let progress {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(color)
                        .frame(width: proxy.size.width * progress, height: 3)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
            }
        }
        .clipShape(shape)
        .overlay(shape.strokeBorder(color.opacity(0.35), lineWidth: 1))
        .contentShape(shape)
        .onTapGesture(perform: onOpen)
        .accessibilityAction(named: "Details", onOpen)
        .confirmationDialog(pause.type == .sick ? "Wieder fit?" : "\(pause.title) beenden?", isPresented: $confirming, titleVisibility: .visible) {
            Button(pause.type == .sick ? "Ich bin wieder fit" : "Jetzt beenden", role: pause.type == .sick ? nil : .destructive, action: onEnd)
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Ziele und Erinnerungen laufen ab sofort wieder.")
        }
    }

    private var slim: some View {
        HStack(spacing: 10) {
            Image(systemName: pause.type.icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(color)
            Text(PauseText.weekendBand(pause))
                .font(AppPalette.font(14, .semibold))
                .foregroundStyle(AppPalette.textPrimary)
            Spacer(minLength: 6)
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(AppPalette.textMuted)
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
        .background(color.opacity(0.08), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.25), lineWidth: 1))
        .contentShape(Capsule())
        .onTapGesture(perform: onOpen)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Heute · ohne Ziele

/// Ziele-Bereich in Urlaub/Krank/Eigener Pause: nur Werte ohne Fortschrittsbalken (Schritte mit Ø der Pause,
/// Kalorien "nur protokolliert", Trainings inkl. erkannter) und ein AyriAI-Satz ohne Bewertung.
struct PauseTodayCard: View {
    let pause: ActivePause
    let strainHistory: [StrainMetrics]
    let recoveryHistory: [RecoveryMetrics]
    @ObservedObject var training: TrainingAvatarStore
    let onOpenNutrition: () -> Void

    @ObservedObject private var nutrition = NutritionStore.shared
    @ObservedObject private var nutritionGoals = NutritionGoals.shared
    @ObservedObject private var detection = TrainingDetectionStore.shared

    private var pauseStart: Date { Calendar.current.startOfDay(for: pause.start) }

    private var todaySteps: Double? { strainHistory.last?.steps }

    /// Ø Schritte der bisherigen Pausentage (ohne heute).
    private var stepsAverage: Double? {
        let today = Calendar.current.startOfDay(for: Date())
        let steps = strainHistory.filter { $0.date >= pauseStart && $0.date < today }.compactMap(\.steps)
        return steps.isEmpty ? nil : steps.reduce(0, +) / Double(steps.count)
    }

    /// Ø Schritte der 14 Tage vor der Pause.
    private var normalSteps: Double? {
        let from = pauseStart.addingTimeInterval(-14 * 86_400)
        let steps = strainHistory.filter { $0.date >= from && $0.date < pauseStart }.compactMap(\.steps)
        return steps.isEmpty ? nil : steps.reduce(0, +) / Double(steps.count)
    }

    private var recoveryAverage: Double? {
        let values = recoveryHistory.filter { $0.date >= pauseStart }.map(\.recoveryScore)
        return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }

    private var dayKey: String { NutritionStore.dayKey(for: Date()) }

    private var todayCalories: Double? {
        nutrition.entries(on: dayKey).isEmpty ? nil : nutrition.totals(on: dayKey).kcal
    }

    private var caloriesNote: String {
        if pause.type == .sick && pause.effects.calorieGoal {
            return "Erhaltung · \(PremiumFormat.num(nutritionGoals.targets(on: dayKey).kcal))"
        }
        if PauseCenter.caloriesLogOnly(dayKey: dayKey) { return "nur protokolliert" }
        return "von \(PremiumFormat.num(nutritionGoals.targets(on: dayKey).kcal))"
    }

    private var todaySessions: [WorkoutSessionEntry] {
        training.history.filter { Calendar.current.isDateInToday($0.date) }
    }

    private var todayDetected: [DetectedWorkout] {
        detection.openCandidates.filter { Calendar.current.isDateInToday($0.start) }
    }

    private var trainingNote: String {
        if let session = todaySessions.first {
            return session.type.shortLabel + (session.source == .detected ? " · erkannt" : "")
        }
        if let candidate = todayDetected.first { return "\(candidate.type.shortLabel) · erkannt" }
        return pause.type == .sick ? "Ruhe" : "Ruhetag"
    }

    private var sentence: String {
        if pause.type == .sick {
            return "Erholung zuerst: viel trinken, früh ins Bett – heute keine Trainingsvorschläge."
        }
        let recovery = recoveryAverage.map { "Ø \(Int($0.rounded())) %" }
        if let steps = stepsAverage, let normal = normalSteps, steps > normal * 1.1 {
            return "Viel Bewegung ganz ohne Plan" + (recovery.map { " – deine Erholung bleibt stabil bei \($0)." } ?? ".")
        }
        if let recovery {
            return "Ruhige Tage tun gut – deine Erholung liegt bei \(recovery)."
        }
        return "Heute zählt nur, wie es dir geht – gemessen wird weiter, ganz ohne Ziele."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Text("Heute")
                    .font(AppPalette.font(19, .bold))
                    .tracking(-0.2)
                    .foregroundStyle(AppPalette.textPrimary)
                Spacer()
                PremiumLabel(text: "Ohne Ziele", color: pause.type.color)
            }
            HStack(spacing: 8) {
                tile(
                    "Schritte", value: todaySteps.map { PremiumFormat.num($0) } ?? "–",
                    note: stepsAverage.map { "Ø \(pause.title) \(PremiumFormat.num($0))" } ?? "heute",
                    color: GoalCardPalette.Accent.steps.bright
                )
                Button(action: onOpenNutrition) {
                    tile("Kalorien", value: todayCalories.map { PremiumFormat.num($0) } ?? "–", note: caloriesNote,
                         color: GoalCardPalette.Accent.calories.bright)
                }
                .buttonStyle(PlayfulPressStyle(scale: 0.97))
                tile(
                    "Training", value: "\(todaySessions.count + todayDetected.count)×", note: trainingNote,
                    color: AppPalette.fillSuccess
                )
            }
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppPalette.lilac)
                Text(sentence)
                    .font(AppPalette.font(15))
                    .foregroundStyle(AppPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .goalGlassCard()
    }

    private func tile(_ label: String, value: String, note: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            PremiumLabel(text: label)
            Text(value)
                .font(AppPalette.font(22, .bold))
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .rollingNumber(value)
            Text(note)
                .font(AppPalette.font(12.5))
                .foregroundStyle(AppPalette.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .padding(12)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.white.opacity(0.07), lineWidth: 1))
    }
}
