import SwiftUI

// Gemeinsame Bausteine aus Teil 3: Bereiche (Tabs), Abhak-Zeile (`checkRow`), gruppierte Liste,
// Begründungs-Pille, Fortschrittsring und Pillen-Umschalter.

// MARK: - Bereiche

/// Nachtgold: vier Tabs – Heute · Training · Ernährung · Tag. Gespeicherte Werte aus früheren Ständen werden beim
/// Lesen übersetzt (`hm.tab`, Mitteilungen): "today" → Heute, "nutrition" → Ernährung, "plan" → Tag; der frühere Tab
/// „Körper“ ("body", "age") ist in Heute aufgegangen.
enum RootTab: CaseIterable, Identifiable, Hashable, RawRepresentable {
    case home, training, food, day

    init?(rawValue: String) {
        switch rawValue {
        case "home", "today", "body", "age": self = .home
        case "training": self = .training
        case "food", "nutrition": self = .food
        case "day", "plan": self = .day
        default: return nil
        }
    }

    var rawValue: String {
        switch self {
        case .home: return "home"
        case .training: return "training"
        case .food: return "food"
        case .day: return "day"
        }
    }

    var id: String { rawValue }

    /// Stelle in der Tab-Leiste (Richtung des Bereichswechsels).
    var order: Int {
        switch self {
        case .home: return 0
        case .training: return 1
        case .food: return 2
        case .day: return 3
        }
    }

    var title: String {
        switch self {
        case .home: return "Heute"
        case .training: return "Training"
        case .food: return "Ernährung"
        case .day: return "Tag"
        }
    }

    var icon: VelaIconName {
        switch self {
        case .home: return .today
        case .training: return .strength
        case .food: return .bowl
        case .day: return .calendar
        }
    }

    /// Nachtgold-Icon in der Tab-Leiste.
    var ngIcon: NGIconName {
        switch self {
        case .home: return .heute
        case .training: return .training
        case .food: return .ernaehrung
        case .day: return .tag
        }
    }

    /// Präfix, unter dem sich Ausgangskarten für „Karte wird Seite“ melden (`cardFrame("today/…")`).
    var cardPrefix: String {
        switch self {
        case .home: return "today"
        case .training: return "training"
        case .food: return "nutrition"
        case .day: return "plan"
        }
    }

    var tourTarget: TourTarget? {
        switch self {
        case .home: return nil
        case .training: return .tabTraining
        case .food: return .tabFood
        case .day: return .tabDay
        }
    }
}

// MARK: - Abhak-Zeile

/// Gruppierte Liste (Ebene 1): Karte ohne Innenabstand, Zeilen mit eingerückten Trennlinien.
struct GroupList<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .velaSurface()
    }
}

/// Trennlinie zwischen Zeilen einer `GroupList`.
struct GroupDivider: View {
    var inset: CGFloat = 56

    var body: some View {
        Rectangle()
            .fill(VelaColor.borderSubtle)
            .frame(height: 1)
            .padding(.leading, inset)
    }
}

/// Abschnitts-Kopf über einer Liste: Titel links, optional Link/Text rechts.
struct SectionCaption: View {
    let title: String
    var trailing: String? = nil
    var trailingColor: Color = VelaColor.textSecondary
    var trailingAction: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(VelaFont.label)
                .foregroundStyle(VelaColor.textSecondary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let trailing {
                if let trailingAction {
                    Button(trailing, action: trailingAction)
                        .font(VelaFont.label)
                        .foregroundStyle(trailingColor)
                        .frame(minHeight: VelaLayout.hitTarget)
                        .buttonStyle(.plain)
                } else {
                    Text(trailing)
                        .font(VelaFont.caption)
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
        }
        .frame(minHeight: 28)
    }
}

