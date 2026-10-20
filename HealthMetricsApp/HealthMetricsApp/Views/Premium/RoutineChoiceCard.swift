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
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(kind.accent)
                    .frame(width: 48, height: 48)
                    .background(kind.accent.opacity(0.18), in: Circle())
                VStack(alignment: .leading, spacing: 3) {
                    Text(displayTitle)
                        .font(VelaFont.titleS)
                        .foregroundStyle(VelaColor.textPrimary)
                    Text(subtitle)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(VelaColor.textPrimary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 18)
            .background(VelaColor.bgSurface,
                        in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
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
                    .clipShape(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
                    .allowsHitTesting(false)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(kind.accent.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(VelaPlainPressStyle())
    }
}

/// "Zum Dashboard" – Glas-Button unter der Hauptkarte (beide Intros).
struct GlassDashboardButton: View {
    var title = "Zum Dashboard"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(VelaFont.bodyM)
                .foregroundStyle(VelaColor.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(VelaColor.bgOverlay, in: RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: VelaRadius.xl, style: .continuous).strokeBorder(VelaColor.borderDefault, lineWidth: 1))
        }
        .buttonStyle(VelaPlainPressStyle())
    }
}
