import SwiftUI

// Teil 16 · Bausteine der Ernährungsseiten: Farben, Ringe, Makro-Balken, Tagesleiste, Energie-Rechnung.

enum NutritionPalette {
    // Pulse: Kalorien-Fortschritt Teal, Makros weiß in drei Deckkraft-Stufen (keine eigenen Datenfarben).
    static let accent = AppPalette.fillSuccess
    static let protein = Color.white
    static let carbs = Color.white.opacity(0.7)
    static let fat = Color.white.opacity(0.45)
    static let over = AppPalette.accentRed
    /// Schätzungen von AyriAI.
    static let estimate = AppPalette.gold
}

/// Grundumsatz (Mifflin-St Jeor) und Verbrauch.
enum EnergyMath {
    static func bmr(weightKg: Double, profile: UserProfile) -> Double {
        let female = profile.biologicalSex == .female
        let height = profile.heightCm ?? (female ? 167 : 180)
        let age = Double(profile.age ?? 30)
        return 10 * weightKg + 6.25 * height - 5 * age + (female ? -161 : 5)
    }

    /// "Verbraucht": Grundumsatz (am laufenden Tag anteilig bis jetzt) + Aktivenergie (inkl. Training).
    static func burned(dayKey: String, todayKey: String, weightKg: Double, profile: UserProfile, strainHistory: [StrainMetrics], now: Date = Date()) -> Double? {
        guard let date = CheckInDay.date(dayKey) else { return nil }
        let calendar = Calendar.current
        let bmr = bmr(weightKg: weightKg, profile: profile)
        let active = strainHistory.last { calendar.isDate($0.date, inSameDayAs: date) }?.activeEnergyBurned ?? 0
        if dayKey == todayKey {
            // Logischer Tag: nach Mitternacht läuft der Vortag weiter (Anteil dann 1).
            let start = calendar.startOfDay(for: date)
            let fraction = min(1, max(0, now.timeIntervalSince(start) / 86_400))
            return bmr * fraction + active
        }
        return bmr + active
    }
}

/// Ring mit Fortschritt; über dem Ziel läuft er rot weiter.
struct NutritionRing: View {
    let fraction: Double
    var lineWidth: CGFloat = 14
    var color: Color = NutritionPalette.accent
    var animate = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    var body: some View {
        let main = min(shown, 1)
        let over = max(0, min(shown - 1, 1))
        ZStack {
            Circle().stroke(Color.white.opacity(0.07), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.0001, main))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: color.opacity(0.45), radius: lineWidth * 0.6)
            if over > 0 {
                Circle()
                    .trim(from: 0, to: over)
                    .stroke(NutritionPalette.over, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: NutritionPalette.over.opacity(0.5), radius: lineWidth * 0.6)
            }
        }
        .onAppear {
            guard animate, !reduceMotion else { shown = fraction; return }
            withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 1.2)) { shown = fraction }
        }
        .onChange(of: fraction) { _, value in
            withAnimation(reduceMotion ? nil : .timingCurve(0.16, 1, 0.3, 1, duration: 0.6)) { shown = value }
        }
    }
}

/// Makro-Balken "Protein 92 / 160 g".
struct MacroBar: View {
    let title: String
    let value: Double
    let target: Double
    let color: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(AppPalette.font(13.5, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(1)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(value > target * 1.05 && target > 0 ? NutritionPalette.over : color)
                        .frame(width: proxy.size.width * min(1, shown))
                }
            }
            .frame(height: 5)
            (Text(NutritionFormat.grams(value)).foregroundColor(AppPalette.textPrimary).bold()
             + Text(" / \(NutritionFormat.grams(target)) g").foregroundColor(AppPalette.textSecondary))
                .font(AppPalette.font(13.5))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .onAppear {
            let fraction = target > 0 ? value / target : 0
            guard !reduceMotion else { shown = fraction; return }
            withAnimation(.timingCurve(0.16, 1, 0.3, 1, duration: 1.1).delay(0.15)) { shown = fraction }
        }
        .onChange(of: value) { _, newValue in
            withAnimation(reduceMotion ? nil : .timingCurve(0.16, 1, 0.3, 1, duration: 0.5)) { shown = target > 0 ? newValue / target : 0 }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Symbol einer Mahlzeit im getönten Quadrat.
struct MealIcon: View {
    let meal: MealConfig
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: meal.icon)
            .font(.system(size: size * 0.36, weight: .semibold))
            .foregroundStyle(meal.color)
            .frame(width: size, height: size)
            .background(meal.color.opacity(0.12), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous).strokeBorder(meal.color.opacity(0.2), lineWidth: 1))
    }
}

/// Tagesleiste: sieben Tage mit Mini-Ring (coral = im Ziel, rot = mehr als 5 % darüber). Wischen wechselt
/// die Woche, ein Tipp den Tag.
struct NutritionWeekStrip: View {
    @Binding var selected: String
    let todayKey: String
    let goal: (String) -> Double
    let kcal: (String) -> Double

    @State private var weekOffset = 0

    private static let weekday: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "de_DE")
        formatter.dateFormat = "EE"
        return formatter
    }()

    private var days: [String] {
        guard let today = CheckInDay.date(todayKey) else { return [] }
        let calendar = Calendar.current
        return (0..<7).compactMap { index in
            calendar.date(byAdding: .day, value: index - 6 + weekOffset * 7, to: today).map(CheckInDay.key)
        }
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(days, id: \.self) { key in
                dayCell(key)
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 24)
                .onEnded { value in
                    guard abs(value.translation.width) > abs(value.translation.height) else { return }
                    withAnimation(.premium(0.35)) {
                        if value.translation.width > 40 { weekOffset -= 1 }
                        if value.translation.width < -40, weekOffset < 0 { weekOffset += 1 }
                    }
                    Feedback.play(.tick)
                }
        )
        .onChange(of: selected) { _, key in
            // Sprung zu einem Tag außerhalb der Woche (z.B. "heute") → passende Woche zeigen.
            guard !days.contains(key), let today = CheckInDay.date(todayKey), let day = CheckInDay.date(key) else { return }
            let diff = Calendar.current.dateComponents([.day], from: day, to: today).day ?? 0
            weekOffset = -(diff / 7)
        }
    }

    private func dayCell(_ key: String) -> some View {
        let date = CheckInDay.date(key) ?? Date()
        let isSelected = key == selected
        let isFuture = key > todayKey
        let eaten = kcal(key)
        let target = goal(key)
        let fraction = target > 0 ? eaten / target : 0
        let over = fraction > 1.05
        return Button {
            guard !isFuture else { return }
            withAnimation(.premium(0.3)) { selected = key }
            Feedback.play(.tick)
        } label: {
            VStack(spacing: 6) {
                Text(Self.weekday.string(from: date).replacingOccurrences(of: ".", with: ""))
                    .font(AppPalette.font(12, .bold))
                    .foregroundStyle(isSelected ? AppPalette.textPrimary : AppPalette.textSecondary)
                ZStack {
                    Circle().stroke(Color.white.opacity(0.1), lineWidth: 3.5)
                    Circle()
                        .trim(from: 0, to: min(1, fraction))
                        .stroke(over ? NutritionPalette.over : NutritionPalette.accent, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 26, height: 26)
                .opacity(isFuture ? 0.35 : 1)
                Text("\(Calendar.current.component(.day, from: date))")
                    .font(AppPalette.font(11.5, .semibold))
                    .monospacedDigit()
                    .foregroundStyle(AppPalette.textMuted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(isSelected ? Color.white.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(Self.weekday.string(from: date)), \(Int(eaten)) kcal")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Glas-Karte der Ernährungsseiten.
struct NutritionCardStyle: ViewModifier {
    var padding: CGFloat = 20
    var tint: Color? = nil

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(colors: [Color.white.opacity(0.06), Color.white.opacity(0.022)], startPoint: .top, endPoint: .bottom),
                in: RoundedRectangle(cornerRadius: 26, style: .continuous)
            )
            .background((tint ?? .clear).opacity(0.06), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder((tint ?? .white).opacity(tint == nil ? 0.075 : 0.25), lineWidth: 1))
    }
}

extension View {
    func nutritionCard(padding: CGFloat = 20, tint: Color? = nil) -> some View {
        modifier(NutritionCardStyle(padding: padding, tint: tint))
    }
}

/// Runder Kopf-Knopf (Zurück, Trends, Ziele).
struct NutritionHeaderButton: View {
    let icon: String
    let label: String
    var tint: Color = AppPalette.textPrimary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(Color.white.opacity(0.07), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityLabel(label)
    }
}
