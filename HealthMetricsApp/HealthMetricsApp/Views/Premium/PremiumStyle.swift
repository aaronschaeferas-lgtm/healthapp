import SwiftUI

// Gemeinsame Bausteine des Premium-Updates (siehe Handoff-Briefing, Abschnitt 2 und 6.0): Hintergrund mit
// zwei weichen Leuchtflächen pro Screen, runde 44-pt-Icon-Buttons, Labels, Hinweis-Box, Kopfzeile der
// Detailseiten mit Tag/Woche-Umschalter, einfarbige 4-pt-Balken und eine kleine Toast-Meldung.

// MARK: - Hintergrund

/// Welche zwei Leuchtfarben ein Screen oben bekommt (Tabelle 2.4 im Briefing).
enum ScreenGlowStyle {
    case home, homeEvening, sleep, recovery, strain, stress, review, checkIn, age, plannerMorning, plannerEvening

    var colors: (Color, Color) {
        switch self {
        case .home: return (AppPalette.fillSuccess.opacity(0.16), AppPalette.accentBlue.opacity(0.08))
        case .homeEvening: return (AppPalette.accentBlue.opacity(0.16), AppPalette.lilac.opacity(0.12))
        case .sleep: return (AppPalette.accentBlue.opacity(0.18), AppPalette.lilac.opacity(0.08))
        case .recovery: return (AppPalette.fillSuccess.opacity(0.18), AppPalette.accentBlue.opacity(0.08))
        case .strain: return (AppPalette.accentCoral.opacity(0.16), AppPalette.accentRed.opacity(0.06))
        case .stress: return (AppPalette.lilac.opacity(0.20), AppPalette.accentBlue.opacity(0.06))
        case .review: return (AppPalette.fillSuccess.opacity(0.16), AppPalette.accentBlue.opacity(0.10))
        case .checkIn: return (AppPalette.fillSuccess.opacity(0.14), AppPalette.accentBlue.opacity(0.08))
        case .age: return (AppPalette.age.opacity(0.16), AppPalette.fillSuccess.opacity(0.08))
        case .plannerMorning: return (AppPalette.accentCoral.opacity(0.16), AppPalette.age.opacity(0.10))
        case .plannerEvening: return (AppPalette.accentBlue.opacity(0.16), AppPalette.lilac.opacity(0.12))
        }
    }
}

/// App-Hintergrund #08080B mit zwei radialen Leuchtflächen oben (ersetzt die früheren vier Farbflecken):
/// `radial-gradient(120% 420px at 20% -60px, glow1, transparent 70%)` und
/// `radial-gradient(90% 380px at 100% 0, glow2, transparent 70%)`.
struct ScreenGlow: View {
    var style: ScreenGlowStyle = .home

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let colors = style.colors
            ZStack(alignment: .topLeading) {
                AppPalette.bgApp
                glow(colors.0, radiusX: width * 1.2, radiusY: 420, center: CGPoint(x: width * 0.2, y: -60))
                glow(colors.1, radiusX: width * 0.9, radiusY: 380, center: CGPoint(x: width, y: 0))
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private func glow(_ color: Color, radiusX: CGFloat, radiusY: CGFloat, center: CGPoint) -> some View {
        Rectangle()
            .fill(RadialGradient(colors: [color, color.opacity(0)], center: .center, startRadius: 0, endRadius: radiusX * 0.7))
            .frame(width: radiusX * 2, height: radiusX * 2)
            .scaleEffect(x: 1, y: radiusY / max(radiusX, 1))
            .position(x: center.x, y: center.y)
    }
}

// MARK: - Buttons & Labels

/// Runder Icon-Button (Einstellungen, Aktualisieren, Zurück, Schließen): 44 × 44 pt, weiß 6 % mit 1-pt-Rand.
struct IconCircleButton: View {
    let systemImage: String
    let accessibilityLabel: String
    var rotation: Double = 0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(AppPalette.textPrimary)
                .rotationEffect(.degrees(rotation))
                .frame(width: 44, height: 44)
                .background(Color.white.opacity(0.06), in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(PlayfulPressStyle())
        .accessibilityLabel(accessibilityLabel)
    }
}

/// `.lbl` aus dem Briefing: 10,5 pt, fett, 0,14 em Laufweite, Großbuchstaben.
struct PremiumLabel: View {
    let text: String
    var color: Color = AppPalette.textSecondary
    var size: CGFloat = 10.5

    var body: some View {
        Text(text.uppercased())
            .font(AppPalette.font(size, .bold))
            .tracking(size * 0.14)
            .foregroundStyle(color)
    }
}

/// Kartenkopf: Titel (17 pt fett) links, optional ein kleiner Zusatz rechts.
struct CardHeader: View {
    let title: String
    var trailing: String? = nil
    var trailingIsLabel = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .font(AppPalette.font(17, .bold))
                .tracking(-0.17)
                .foregroundStyle(AppPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            if let trailing {
                if trailingIsLabel {
                    PremiumLabel(text: trailing)
                        .multilineTextAlignment(.trailing)
                } else {
                    Text(trailing)
                        .font(AppPalette.font(12.5, .medium))
                        .foregroundStyle(AppPalette.textSecondary)
                        .multilineTextAlignment(.trailing)
                }
            }
        }
    }
}

/// Wiederverwendbare Hinweis-Box (`insight(text, color, icon)`): Radius 18, Farbe 8 % Fläche, 18 % Rand.
/// `text` darf Markdown-Fettdruck (`**…**`) enthalten.
struct InsightBox: View {
    let text: String
    var color: Color = AppPalette.fillSuccess
    var systemImage: String = "sparkles"

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 20)
                .padding(.top, 1)
            Text(PremiumFormat.markdown(text))
                .font(AppPalette.font(14))
                .foregroundStyle(AppPalette.textPrimary)
                .lineSpacing(4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(color.opacity(0.18), lineWidth: 1))
    }
}

/// Kennzahl-Kachel (2 × 2-Raster der Detailseiten): Label oben, Wert darunter.
struct MetricTile: View {
    let label: String
    let value: String
    var valueColor: Color = AppPalette.textPrimary
    var caption: String? = nil
    var captionColor: Color = AppPalette.textSecondary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PremiumLabel(text: label, size: 10)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(value)
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(valueColor)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            if let caption {
                Text(caption)
                    .font(AppPalette.font(11.5, .semibold))
                    .foregroundStyle(captionColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .subTile(padding: 14)
    }
}

/// Einfarbiger 4-pt-Fortschrittsbalken (kein Verlauf mehr), wächst beim ersten Erscheinen von links.
struct SolidBar: View {
    let fraction: Double
    let color: Color
    var height: CGFloat = 4
    var track: Color = Color.white.opacity(0.07)
    var delay: Double = 0

    var body: some View {
        ZStack(alignment: .leading) {
            Capsule().fill(track)
            Capsule().fill(color)
                .growX(fraction: Statistics.clamp(fraction, 0, 1), delay: delay)
        }
        .frame(height: height)
    }
}

// MARK: - Kopfzeile der Detailseiten

enum DetailRange: String, CaseIterable, Identifiable {
    case day, week
    var id: String { rawValue }
    var label: String { self == .day ? "Tag" : "Woche" }
}

/// Umschalter "Tag | Woche" (Pille, Höhe 38).
struct RangeToggle: View {
    @Binding var selection: DetailRange

    var body: some View {
        HStack(spacing: 2) {
            ForEach(DetailRange.allCases) { range in
                Button {
                    withAnimation(.premium(0.35)) { selection = range }
                } label: {
                    Text(range.label)
                        .font(AppPalette.font(13, selection == range ? .bold : .semibold))
                        .foregroundStyle(selection == range ? AppPalette.textPrimary : AppPalette.textSecondary)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background {
                            if selection == range {
                                Capsule().fill(Color.white.opacity(0.12))
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == range ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Color.white.opacity(0.05), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }
}

/// Kopf der Detailseiten (`dhead`): Zurück-Button links, Datum + Titel, optional Tag/Woche rechts. Ohne
/// Umschalter stehen Datum und Titel mittig; mit Umschalter direkt neben dem Zurück-Button, damit sich
/// Datum und Pille auf schmalen Geräten nicht überlappen.
struct DetailHeader: View {
    let title: String
    var dateText: String = PremiumFormat.headerDate(Date())
    var range: Binding<DetailRange>? = nil
    var closeIcon: String = "chevron.left"
    /// ⓘ oben rechts: wie die Kennzahl der Seite entsteht.
    var info: MetricInfo? = nil
    var infoValues: [InfoValue] = []
    let onBack: () -> Void

    var body: some View {
        if let range {
            HStack(spacing: 8) {
                IconCircleButton(systemImage: closeIcon, accessibilityLabel: "Zurück", action: onBack)
                titleBlock(alignment: .leading)
                Spacer(minLength: 4)
                RangeToggle(selection: range)
                if let info {
                    InfoButton(info: info, values: infoValues)
                        .padding(.trailing, -6)
                }
            }
            .frame(minHeight: 48)
        } else {
            ZStack {
                titleBlock(alignment: .center)
                    .padding(.horizontal, 56)
                HStack {
                    IconCircleButton(systemImage: closeIcon, accessibilityLabel: "Zurück", action: onBack)
                    Spacer()
                    if let info {
                        InfoButton(info: info, values: infoValues, size: 44)
                            .frame(width: 44, height: 44)
                    }
                }
            }
            .frame(minHeight: 48)
        }
    }

    private func titleBlock(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 3) {
            PremiumLabel(text: dateText, size: 10)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(title)
                .font(AppPalette.font(17, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .lineLimit(1)
        }
    }
}

// MARK: - Toast

/// Kurze Rückmeldung am unteren Bildschirmrand (`toast()` aus der Web-Vorlage), z.B. "Wochenziel gesetzt".
@MainActor
final class ToastCenter: ObservableObject {
    @Published private(set) var message: String?
    private var hideTask: Task<Void, Never>?

    func show(_ text: String) {
        hideTask?.cancel()
        withAnimation(.premium(0.4)) { message = text }
        hideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.premium(0.4)) { self?.message = nil }
        }
    }
}

struct ToastOverlay: View {
    @ObservedObject var center: ToastCenter
    /// Abstand nach unten – höher, solange die Navigationsleiste sichtbar ist.
    var bottomPadding: CGFloat = 28

    var body: some View {
        VStack {
            Spacer()
            if let message = center.message {
                Text(message)
                    .font(AppPalette.font(14, .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(AppPalette.surfaceAlt, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
                    .shadow(color: .black.opacity(0.5), radius: 16, y: 8)
                    .padding(.bottom, bottomPadding)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Formatierung

/// Zahlen-/Zeitformate der Premium-Screens: Scores/Vitalwerte mit Punkt (`fix()`), Schritte/kcal mit
/// deutschem Tausenderpunkt (`num()`), Dauern als "7:24".
enum PremiumFormat {
    private static let germanLocale = Locale(identifier: "de_DE")

    private static let headerFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = germanLocale
        formatter.dateFormat = "EEEE, d. MMMM"
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = germanLocale
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let weekdayShortFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = germanLocale
        formatter.dateFormat = "EE"
        return formatter
    }()

    private static let weekdayLongFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = germanLocale
        formatter.dateFormat = "EEEE"
        return formatter
    }()

    private static let monthAbbreviations = ["Jan", "Feb", "Mär", "Apr", "Mai", "Jun", "Jul", "Aug", "Sep", "Okt", "Nov", "Dez"]

    private static let monthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = germanLocale
        formatter.dateFormat = "LLLL"
        return formatter
    }()

    static func headerDate(_ date: Date) -> String { headerFormatter.string(from: date) }
    static func time(_ date: Date) -> String { timeFormatter.string(from: date) }
    /// "Mo", "Di", … (ohne Punkt).
    static func weekdayShort(_ date: Date) -> String {
        weekdayShortFormatter.string(from: date).replacingOccurrences(of: ".", with: "")
    }
    static func weekdayLong(_ date: Date) -> String { weekdayLongFormatter.string(from: date) }
    /// "28. Sep" (ohne Punkt nach dem Monat).
    static func dayMonth(_ date: Date) -> String {
        let components = Calendar.current.dateComponents([.day, .month], from: date)
        let month = monthAbbreviations[max(0, min(11, (components.month ?? 1) - 1))]
        return "\(components.day ?? 1). \(month)"
    }
    static func monthName(_ date: Date) -> String { monthFormatter.string(from: date) }

    /// Text mit `**fett**`-Markierungen – bewusst über `AttributedString(markdown:)` statt
    /// `LocalizedStringKey`, damit Prozentzeichen im Text nie als Formatplatzhalter gelesen werden.
    static func markdown(_ text: String) -> AttributedString {
        (try? AttributedString(markdown: text)) ?? AttributedString(text)
    }

    /// Dezimalzahl mit Punkt (Scores/Vitalwerte), z.B. "11.4".
    static func fix(_ value: Double, _ decimals: Int = 1) -> String {
        String(format: "%.\(decimals)f", value)
    }

    /// Ganze Zahl mit deutschem Tausenderpunkt, z.B. "6.842".
    static func num(_ value: Double) -> String {
        integerFormatter.string(from: NSNumber(value: value.rounded())) ?? "\(Int(value.rounded()))"
    }

    private static let integerFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = germanLocale
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    /// Dauer als "7:24" (Stunden:Minuten).
    static func duration(_ interval: TimeInterval) -> String {
        let totalMinutes = max(0, Int((interval / 60).rounded()))
        return "\(totalMinutes / 60):" + String(format: "%02d", totalMinutes % 60)
    }

    /// Dauer als "1 Std. 35 Min." / "35 Min.".
    static func longDuration(_ interval: TimeInterval) -> String {
        let totalMinutes = max(0, Int((interval / 60).rounded()))
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours == 0 { return "\(minutes) Min." }
        if minutes == 0 { return "\(hours) Std." }
        return "\(hours) Std. \(minutes) Min."
    }

    /// Vorzeichen-Differenz, z.B. "+6", "−1.4" (echtes Minuszeichen).
    static func signed(_ value: Double, decimals: Int = 0) -> String {
        let magnitude = String(format: "%.\(decimals)f", abs(value))
        if (value * pow(10, Double(decimals))).rounded() == 0 { return "±" + magnitude }
        return (value > 0 ? "+" : "−") + magnitude
    }
}
