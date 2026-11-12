import SwiftUI

// Navigations-Shell: Kopf jedes Tabs (seit Nachtgold Phase 2 im Layout `ng-trtab-head`), dazu die früheren
// Vela-Leisten (Live, Studio), die Phase 7 entfernt.

// MARK: - Umgebung

private struct VelaOpenProfileKey: EnvironmentKey {
    static let defaultValue: (() -> Void)? = nil
}

extension EnvironmentValues {
    /// Profil-Knopf im Tab-Header → Einstellungen (Sheet).
    var velaOpenProfile: (() -> Void)? {
        get { self[VelaOpenProfileKey.self] }
        set { self[VelaOpenProfileKey.self] = newValue }
    }
}

// MARK: - Tab-Header

/// Zusätzlicher Knopf im Tab-Header (Übergang, bis die Screens in Phase 4 neu gebaut sind).
struct VelaHeaderExtra: Identifiable {
    let icon: VelaIconName
    let label: String
    let action: () -> Void

    var id: String { label }
}

/// Kopf eines Tabs im Nachtgold-Layout (`ng-trtab-head`): oben links auf Höhe des Schnellzugriffs die kleine Zeile
/// (Datum, Woche), direkt darunter der große Titel, beide bündig am Seitenrand. Rechts neben dem Titel ist Platz für
/// genau eine Sache (`aside`). AyriAI und Profil liegen nicht mehr im Kopf, sondern als Schnellzugriff in der Shell.
///
/// Übergang bis zu den Phasen 4–6: Zusätzliche Knöpfe (`extras`) stehen ohne `aside` als runde Knöpfe neben dem
/// Titel, mit `aside` als Kapseln unter dem Titel.
struct VelaTabHeader<Subtitle: View>: View {
    var subtitle: String?
    let title: String
    var extras: [VelaHeaderExtra] = []
    var aside: AnyView?
    let subtitleView: () -> Subtitle

    init(subtitle: String? = nil, title: String, extras: [VelaHeaderExtra] = [], aside: AnyView? = nil,
         @ViewBuilder subtitleView: @escaping () -> Subtitle) {
        self.subtitle = subtitle
        self.title = title
        self.extras = extras
        self.aside = aside
        self.subtitleView = subtitleView
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Kleine Zeile auf Höhe des Schnellzugriffs; rechts bleibt Platz für ihn.
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    if let subtitle {
                        Text(subtitle)
                            .ngFont(.meta)
                            .foregroundStyle(NGColor.inkSoft)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    subtitleView()
                        .ngFont(.meta)
                        .foregroundStyle(NGColor.inkSoft)
                }
                Spacer(minLength: NGHeadMetrics.quickAccessWidth)
            }
            .frame(minHeight: NGHeadMetrics.firstRow)

            HStack(alignment: .center, spacing: NGSpace.s) {
                Text(title)
                    .ngFont(.titleLarge)
                    .foregroundStyle(NGColor.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .layoutPriority(1)
                    .accessibilityAddTraits(.isHeader)
                if let aside {
                    aside
                        .frame(maxWidth: .infinity, alignment: .trailing)
                } else {
                    Spacer(minLength: 0)
                    extraButtons
                }
            }
            .frame(minHeight: 44)

            if aside != nil, !extras.isEmpty {
                extraChips
                    .padding(.top, NGSpace.s)
            }
        }
    }

    private var extraButtons: some View {
        HStack(spacing: NGSpace.xs) {
            ForEach(extras) { extra in
                Button(action: extra.action) {
                    VelaIcon(name: extra.icon, size: 19)
                        .foregroundStyle(NGColor.ink)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(NGColor.fill))
                        .frame(width: NGLayout.hitTarget, height: NGLayout.hitTarget)
                        .contentShape(Circle())
                }
                .buttonStyle(.ngGlass)
                .accessibilityLabel(extra.label)
            }
        }
    }

    private var extraChips: some View {
        HStack(spacing: NGSpace.xs) {
            ForEach(extras) { extra in
                Button(action: extra.action) {
                    HStack(spacing: 6) {
                        VelaIcon(name: extra.icon, size: 15)
                        Text(extra.label)
                            .ngFont(.callout)
                    }
                    .foregroundStyle(NGColor.ink)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 34)
                    .background(Capsule(style: .continuous).fill(NGColor.scrimPill))
                    .frame(minHeight: NGLayout.hitTarget)
                    .contentShape(Capsule())
                }
                .buttonStyle(.ngGlass)
            }
        }
    }
}

extension VelaTabHeader where Subtitle == EmptyView {
    init(subtitle: String? = nil, title: String, extras: [VelaHeaderExtra] = [], aside: AnyView? = nil) {
        self.init(subtitle: subtitle, title: title, extras: extras, aside: aside, subtitleView: { EmptyView() })
    }
}

// MARK: - Live-Leiste

// MARK: - Im Studio angekommen

