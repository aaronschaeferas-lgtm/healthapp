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
/// Gezeichnet in einem bildschirmgroßen `Canvas` statt zweier übergroßer Verlaufsflächen (je ~2,4-fache
/// Bildschirmbreite im Quadrat) – gleiches Bild, aber nur eine Ebene in Bildschirmgröße im Speicher.
struct ScreenGlow: View {
    var style: ScreenGlowStyle = .home
    /// Eigene Leuchtfarben statt der Stil-Tabelle (Teil 12: `Atmosphere` der Root-Screens).
    var colors: (Color, Color)? = nil

    var body: some View {
        let colors = self.colors ?? style.colors
        Canvas(opaque: true) { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(AppPalette.bgApp))
            Self.glow(context, colors.0, radiusX: size.width * 1.2, radiusY: 420, center: CGPoint(x: size.width * 0.2, y: -60))
            Self.glow(context, colors.1, radiusX: size.width * 0.9, radiusY: 380, center: CGPoint(x: size.width, y: 0))
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Kreisverlauf mit Radius 70 % von `radiusX`, senkrecht auf `radiusY` gestaucht.
    private static func glow(_ context: GraphicsContext, _ color: Color, radiusX: CGFloat, radiusY: CGFloat, center: CGPoint) {
        let radius = radiusX * 0.7
        var layer = context
        layer.translateBy(x: center.x, y: center.y)
        layer.scaleBy(x: 1, y: radiusY / max(radiusX, 1))
        layer.fill(
            Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)),
            with: .radialGradient(Gradient(colors: [color, color.opacity(0)]), center: .zero, startRadius: 0, endRadius: radius)
        )
    }
}

// MARK: - Atmosphäre (Teil 12)

/// Leuchtfarben der Root-Screens (Heute, AyriAge, Planer) nach Tageszeit: Morgen, Tag, Abend, Nacht mit
/// je 60 Min. weichem Übergang um die Phasengrenzen (05, 11, 17, 22 Uhr). Abend und Nacht folgen der
/// Planer-Phase (Teil 13), damit Planer und Startseite gleichzeitig umschlagen. Die Erholung tönt die
/// Hauptfarbe dezent mit (höchstens 30 %): niedrig wärmer/gedämpft, hoch frischer/grüner.
enum Atmosphere {
    private struct RGBA {
        var r: Double, g: Double, b: Double, a: Double

        func mixed(with other: RGBA, _ t: Double) -> RGBA {
            RGBA(r: r + (other.r - r) * t, g: g + (other.g - g) * t, b: b + (other.b - b) * t, a: a + (other.a - a) * t)
        }

        var color: Color { Color(.sRGB, red: r / 255, green: g / 255, blue: b / 255, opacity: a) }
    }

    /// (Beginn in Minuten, glow1, glow2) – Morgen, Tag, Abend, Nacht.
    private static let phases: [(start: Int, glow1: RGBA, glow2: RGBA)] = [
        (5 * 60, RGBA(r: 253, g: 178, b: 126, a: 0.38), RGBA(r: 242, g: 212, b: 146, a: 0.20)),
        (11 * 60, RGBA(r: 92, g: 240, b: 192, a: 0.28), RGBA(r: 143, g: 212, b: 255, a: 0.16)),
        (17 * 60, RGBA(r: 143, g: 212, b: 255, a: 0.30), RGBA(r: 183, g: 156, b: 240, a: 0.26)),
        (22 * 60, RGBA(r: 110, g: 100, b: 220, a: 0.22), RGBA(r: 60, g: 60, b: 140, a: 0.16)),
    ]
    private static let blendMinutes = 60

    static func colors(now: Date, recovery: Double?, phase: PlannerPhase? = nil) -> (Color, Color) {
        // Auf 5 Minuten gerundet – passend zu `key`, damit sich die Farbe nur mit dem Überblenden ändert.
        let rounded = Date(timeIntervalSince1970: (now.timeIntervalSince1970 / 300).rounded(.down) * 300)
        let components = Calendar.current.dateComponents([.hour, .minute], from: rounded)
        let minute = (components.hour ?? 12) * 60 + (components.minute ?? 0)
        let count = phases.count
        // Aktuelle Phase: letzte, deren Beginn erreicht ist (vor 05:00 noch die Nacht).
        let index = phases.lastIndex { $0.start <= minute } ?? count - 1
        let current = phases[index]
        let previous = phases[(index + count - 1) % count]
        let next = phases[(index + 1) % count]
        let half = Double(blendMinutes) / 2
        let sinceStart = Double((minute - current.start + 1440) % 1440)
        let untilNext = Double((next.start - minute + 1440) % 1440)

        var glow1 = current.glow1
        var glow2 = current.glow2
        // Weicher Übergang um die festen Phasengrenzen.
        func blend() {
            if sinceStart < half {
                let t = 0.5 + sinceStart / Double(blendMinutes)
                glow1 = previous.glow1.mixed(with: current.glow1, t)
                glow2 = previous.glow2.mixed(with: current.glow2, t)
            } else if untilNext < half {
                let t = 0.5 - untilNext / Double(blendMinutes)
                glow1 = current.glow1.mixed(with: next.glow1, t)
                glow2 = current.glow2.mixed(with: next.glow2, t)
            }
        }
        switch phase {
        case .evening:
            glow1 = phases[2].glow1
            glow2 = phases[2].glow2
        case .night:
            glow1 = phases[3].glow1
            glow2 = phases[3].glow2
        case .morning, .day:
            // Feste Zeiten, aber nie schon Abend/Nacht, solange der Planer noch Tag zeigt.
            if index >= 2 || minute < phases[0].start {
                glow1 = phases[1].glow1
                glow2 = phases[1].glow2
            } else {
                blend()
            }
        case nil:
            blend()
        }

        if let recovery {
            if recovery < 34 {
                let tint = RGBA(r: 232, g: 184, b: 75, a: glow1.a * 0.85)
                glow1 = glow1.mixed(with: tint, 0.3 * min(1, (34 - recovery) / 20))
            } else if recovery > 66 {
                let tint = RGBA(r: 92, g: 240, b: 192, a: glow1.a)
                glow1 = glow1.mixed(with: tint, 0.3 * min(1, (recovery - 66) / 20))
            }
        }
        return (glow1.color, glow2.color)
    }

    /// Ändert sich nur alle 5 Minuten bzw. bei neuer Erholung – Schlüssel fürs weiche Überblenden.
    static func key(now: Date, recovery: Double?, phase: PlannerPhase? = nil) -> String {
        "\(Int(now.timeIntervalSince1970 / 300))-\(Int((recovery ?? -1).rounded()))-\(phase?.rawValue ?? "")"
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
                .rollingNumber(value)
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

// MARK: - Zweistufiges Beenden

/// Für Touren: Der erste Tipp fragt nur ("Wirklich beenden?"), erst ein zweiter Tipp innerhalb von 3 s
/// beendet – so schließt ein versehentlicher Tipp nichts.
struct ConfirmEndButton<Label: View>: View {
    let action: () -> Void
    let label: (_ confirming: Bool) -> Label

    @State private var confirming = false
    @State private var token = 0

    init(action: @escaping () -> Void, @ViewBuilder label: @escaping (_ confirming: Bool) -> Label) {
        self.action = action
        self.label = label
    }

    var body: some View {
        Button {
            guard !confirming else {
                action()
                return
            }
            Feedback.play(.tick)
            withAnimation(.premium(0.25)) { confirming = true }
            token += 1
            let current = token
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                guard current == token else { return }
                withAnimation(.premium(0.25)) { confirming = false }
            }
        } label: {
            label(confirming)
        }
        .buttonStyle(.plain)
    }
}
