import SwiftUI

/// Hauptkarte am Ende der Intros – abends "Abend vorbereiten" (Teil 8), morgens "Morgen vorbereiten"
/// (Ende der Morgen-Tour): Verlauf in den Farben der Tageszeit, Symbol im Kreis (48 pt), Titel 17/700 und
/// Untertitel mit dem Routine-Stand. `sheen` (0…1, `nil` = aus) lässt einen Lichtreflex über die Karte
/// wandern.
struct RoutineChoiceCard: View {
    let kind: RoutineBox.Kind
    let subtitle: String
    var sheen: Double? = nil
    /// Teil 17: eigener Titel/Symbol ("Tag abschließen · 1 Min.", "Abendroutine starten").
    var title: String? = nil
    var icon: String? = nil
    let action: () -> Void

    private var displayTitle: String { title ?? (kind == .morning ? "Morgen vorbereiten" : "Abend vorbereiten") }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon ?? kind.icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(kind.accent)
                    .frame(width: 48, height: 48)
                    .background(kind.accent.opacity(0.18), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(displayTitle)
                        .font(AppPalette.font(17, .bold))
                        .foregroundStyle(AppPalette.textPrimary)
                    Text(subtitle)
                        .font(AppPalette.font(12.5))
                        .foregroundStyle(AppPalette.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppPalette.textPrimary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
            .background(LinearGradient(colors: [kind.accent.opacity(0.22), kind.secondary.opacity(0.14)], startPoint: .topLeading, endPoint: .bottomTrailing),
                        in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
            .overlay {
                if let sheen, sheen > 0, sheen < 1 {
                    GeometryReader { proxy in
                        LinearGradient(stops: [
                            .init(color: .clear, location: 0.3),
                            .init(color: .white.opacity(0.12), location: 0.5),
                            .init(color: .clear, location: 0.7),
                        ], startPoint: .leading, endPoint: .trailing)
                        .offset(x: proxy.size.width * CGFloat(-1 + 2 * sheen))
                    }
                    .clipShape(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                    .allowsHitTesting(false)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(kind.accent.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle(scale: 0.98))
    }
}

/// "Zum Dashboard" – Glas-Button unter der Hauptkarte (beide Intros).
struct GlassDashboardButton: View {
    var title = "Zum Dashboard"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AppPalette.font(15, .bold))
                .foregroundStyle(AppPalette.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: AppPalette.radiusCard, style: .continuous).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        }
        .buttonStyle(PlayfulPressStyle())
    }
}
