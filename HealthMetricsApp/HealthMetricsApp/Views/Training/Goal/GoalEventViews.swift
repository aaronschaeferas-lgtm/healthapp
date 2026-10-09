import SwiftUI

/// Teil 20 · Event-Tag (`8_event_tag.png`, `Ziel-Event.dc.html`): Am Morgen steht die Event-Karte oben auf
/// Heute – Startzeit, Erholung, Prognose, Wetter und der Pace-Plan je Abschnitt (verhalten starten, Mitte
/// konstant, zum Schluss steigern). "Lauf mit Pace-Plan starten" öffnet das Cardio-Setup mit Pace-Vorgabe je
/// km und Ansagen. Beim Kraft-Ziel: Testtag mit Aufwärmschema.
struct GoalEventCard: View {
    let goal: TrainingGoal
    let recovery: Double?
    let weather: DayWeather?
    let onStart: () -> Void

    @ObservedObject private var weekPlans = WeekPlanStore.shared

    private static let peach = AppPalette.accentCoral

    private var startText: String? {
        let _ = weekPlans.revision
        return WeekPlanStorage.load(containing: Date())?.sessions(on: Date())
            .first { $0.goal?.goalID == goal.id }?.startText
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "flag")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Self.peach)
                PremiumLabel(text: goal.kind == .run ? "Heute ist Event-Tag" : "Heute ist Testtag", color: Self.peach)
                Spacer(minLength: 8)
                if let startText {
                    Text("Start \(startText)")
                        .font(AppPalette.font(13.5))
                        .foregroundStyle(AppPalette.textSecondary)
                }
            }
            Text(goal.kind == .run ? "\(goal.eventName) · \(goal.title)" : goal.title)
                .font(AppPalette.font(24, .bold))
                .tracking(-0.5)
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                tile("Erholung", recovery.map { "\(Int($0.rounded())) %" } ?? "–", AppPalette.fillSuccess)
                tile(GoalText.forecastLabel(goal.kind), goal.prediction.map(goal.formatted) ?? "–", Self.peach)
                tile("Wetter", weatherText, AppPalette.accentBlue)
            }
            if goal.kind == .run {
                pacePlan
            } else {
                warmUp
            }
            Button {
                Feedback.play(.press)
                onStart()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "play.fill").font(.system(size: 13, weight: .bold))
                    Text(goal.kind == .run ? "Lauf mit Pace-Plan starten" : "Testtag starten")
                        .font(AppPalette.font(16.5, .heavy))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(Self.peach, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
        }
        .padding(20)
        .background(
            LinearGradient(colors: [Self.peach.opacity(0.13), Color.white.opacity(0.02)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: shape
        )
        .background(AppPalette.bgApp.opacity(0.55), in: shape)
        .overlay(shape.strokeBorder(Self.peach.opacity(0.3), lineWidth: 1))
    }

    private var weatherText: String {
        guard let weather else { return "–" }
        if let rain = weather.rainFrom { return "\(weather.temperature)° · Regen ab \(PremiumFormat.time(rain))" }
        return "\(weather.temperature)° · trocken"
    }

    private func tile(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            PremiumLabel(text: label, size: 9.5)
            Text(value)
                .font(AppPalette.font(18, .bold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 70, alignment: .topLeading)
        .subTile(padding: 12)
    }

    private var pacePlan: some View {
        let plan = GoalLifecycle.pacePlan(for: goal)
        let colors: [Color] = [AppPalette.accentBlue, AppPalette.fillSuccess, AppPalette.fillSuccess, Self.peach, Self.peach]
        return VStack(alignment: .leading, spacing: 8) {
            Text("Pace-Plan")
                .font(AppPalette.font(14, .bold))
                .foregroundStyle(AppPalette.textSecondary)
            HStack(spacing: 6) {
                ForEach(plan.segments) { segment in
                    VStack(spacing: 4) {
                        Text(segment.label)
                            .font(AppPalette.font(11.5))
                            .foregroundStyle(AppPalette.textMuted)
                        Text(segment.pace.map { TrainingMath.pace($0) } ?? "alles")
                            .font(AppPalette.font(14.5, .heavy))
                            .monospacedDigit()
                            .foregroundStyle(colors[min(segment.phase, colors.count - 1)])
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }

    /// Testtag: 50/70/85/95 % und der Versuch.
    private var warmUp: some View {
        let target = goal.targetKg ?? 100
        let steps: [(String, Double)] = [("50 %", 0.5), ("70 %", 0.7), ("85 %", 0.85), ("95 %", 0.95), ("Versuch", 1)]
        return VStack(alignment: .leading, spacing: 8) {
            Text("Aufwärmen")
                .font(AppPalette.font(14, .bold))
                .foregroundStyle(AppPalette.textSecondary)
            HStack(spacing: 6) {
                ForEach(steps.indices, id: \.self) { index in
                    let label = steps[index].0
                    let share = steps[index].1
                    VStack(spacing: 4) {
                        Text(label)
                            .font(AppPalette.font(11.5))
                            .foregroundStyle(AppPalette.textMuted)
                        Text(GoalFormat.kg(GoalProgress.roundKg(target * share)))
                            .font(AppPalette.font(13.5, .heavy))
                            .monospacedDigit()
                            .foregroundStyle(share == 1 ? Self.peach : AppPalette.fillSuccess)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
        }
    }
}

/// Teil 20 · Ergebnis-Karte nach dem Event-Lauf bzw. Testtag: Pokal (Gold bei "Ziel erreicht", sonst Silber)
/// mit Pop und pulsierendem Schein, Endzeit groß, Prognose zu Planbeginn, Verbesserung, Bestzeit-Badge und
/// "Nächstes Ziel setzen". Danach plant AyriAI eine Erholungswoche.
struct GoalResultCard: View {
    let goal: TrainingGoal
    let result: GoalResult
    let onNext: () -> Void
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var popped = false
    @State private var glowing = false

    private var medal: Color { result.achieved ? AppPalette.gold : Color(hex: "#C9CED6") }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous)
        VStack(spacing: 14) {
            trophy
            PremiumLabel(text: result.achieved ? "Ziel erreicht" : "Knapp verpasst", color: medal)
            Text(goal.formatted(result.value))
                .font(AppPalette.font(64, .ultraLight))
                .monospacedDigit()
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(subtitle)
                .font(AppPalette.font(14))
                .monospacedDigit()
                .foregroundStyle(AppPalette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                tile("Vor \(goal.planWeeks) Wochen", goal.startValue.map(goal.formatted) ?? "–", AppPalette.textSecondary)
                tile("Verbessert", improvement ?? "–", AppPalette.fillSuccess)
                if result.personalBest {
                    tile("Bestzeit", goal.kind == .run ? GoalFormat.distance(goal.distanceKm ?? 10) : "1RM", AppPalette.gold)
                } else {
                    tile("Ziel", goal.targetValue.map(goal.formatted) ?? "–", AppPalette.accentCoral)
                }
            }
            Button {
                Feedback.play(.press)
                onNext()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "flag").font(.system(size: 14, weight: .bold))
                    Text("Nächstes Ziel setzen").font(AppPalette.font(16.5, .heavy))
                }
                .foregroundStyle(AppPalette.bgApp)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(AppPalette.textPrimary, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(PlayfulPressStyle())
            .padding(.top, 4)
            Text("AyriAI plant danach eine Erholungswoche.")
                .font(AppPalette.font(12.5))
                .foregroundStyle(AppPalette.textMuted)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(
            RadialGradient(colors: [medal.opacity(0.16), Color.clear], center: .top, startRadius: 0, endRadius: 260),
            in: shape
        )
        .background(Color.white.opacity(0.03), in: shape)
        .overlay(shape.strokeBorder(medal.opacity(0.35), lineWidth: 1))
        .overlay(alignment: .topTrailing) {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(AppPalette.textMuted)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ergebnis ausblenden")
        }
        .onAppear {
            guard !reduceMotion else {
                popped = true
                return
            }
            withAnimation(.spring(response: 0.5, dampingFraction: 0.5).delay(0.15)) { popped = true }
            withAnimation(.easeInOut(duration: 2.4).repeatForever(autoreverses: true).delay(0.6)) { glowing = true }
        }
    }

    private var trophy: some View {
        Image(systemName: "trophy.fill")
            .font(.system(size: 30, weight: .semibold))
            .foregroundStyle(AppPalette.bgApp)
            .frame(width: 76, height: 76)
            .background(
                RadialGradient(colors: [Color.white.opacity(0.85), medal, medal.opacity(0.7)],
                               center: UnitPoint(x: 0.35, y: 0.3), startRadius: 0, endRadius: 60),
                in: Circle()
            )
            .shadow(color: medal.opacity(glowing ? 0.6 : 0.3), radius: glowing ? 34 : 18)
            .scaleEffect(popped ? 1 : 0.4)
            .opacity(popped ? 1 : 0)
    }

    private var subtitle: String {
        switch goal.kind {
        case .run:
            var parts = [goal.eventName, GoalFormat.distance(goal.distanceKm ?? 10)]
            if let pace = result.pace { parts.append("Ø \(TrainingMath.pace(pace)) /km") }
            if let target = goal.targetSeconds {
                let diff = Int((target - result.value).rounded())
                parts.append(diff >= 0 ? "\(GoalFormat.time(Double(diff))) unter Ziel" : "\(GoalFormat.time(Double(-diff))) über Ziel")
            }
            return parts.joined(separator: " · ")
        case .strength:
            return "\(goal.exercise ?? "Kraft") · Ziel \(goal.targetValue.map(goal.formatted) ?? "–")"
        case .custom:
            return "\(goal.customTitle ?? "") · Ziel \(GoalFormat.number(goal.customValue ?? 0))"
        }
    }

    /// Lauf "−5:17", Kraft "+7,5 kg".
    private var improvement: String? {
        guard let start = goal.startValue else { return nil }
        switch goal.kind {
        case .run:
            let diff = start - result.value
            return (diff >= 0 ? "−" : "+") + GoalFormat.time(abs(diff))
        case .strength:
            let diff = result.value - start
            return (diff >= 0 ? "+" : "−") + GoalFormat.kg((abs(diff) * 2).rounded() / 2)
        case .custom:
            let diff = result.value - start
            return (diff >= 0 ? "+" : "−") + GoalFormat.number(abs(diff))
        }
    }

    private func tile(_ label: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 6) {
            PremiumLabel(text: label, size: 9.5)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
            Text(value)
                .font(AppPalette.font(18, .bold))
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, minHeight: 66)
        .subTile(padding: 10)
    }
}
