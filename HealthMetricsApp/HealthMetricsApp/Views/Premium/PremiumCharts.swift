import SwiftUI

// Diagramm-Bausteine der Premium-Detailseiten. Alle mit fester Höhe (kein GeometryReader ohne feste
// Höhe innerhalb der ScrollView), Säulen wachsen beim ersten Erscheinen gestaffelt von unten.

// MARK: - Säulen

/// Kleine Legende "● Belastung  ● Erholung".
struct ChartLegend: View {
    let items: [(label: String, color: Color)]

    var body: some View {
        HStack(spacing: 16) {
            ForEach(items.indices, id: \.self) { index in
                HStack(spacing: 7) {
                    Circle().fill(items[index].color).frame(width: 8, height: 8)
                    Text(items[index].label)
                        .font(VelaFont.labelRegular)
                        .foregroundStyle(VelaColor.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Balken

// MARK: - Linie

// MARK: - Hypnogramm

// MARK: - Chips-Layout

/// Umbrechendes Layout für Chips (Check-in, Folgefragen von Frag AyriAI). Ein Chip, der allein breiter als
/// die Zeile wäre, bekommt die Zeilenbreite und bricht seinen Text um.
struct FlowLayout: Layout {
    var spacing: CGFloat = 10
    var lineSpacing: CGFloat = 10

    private func chipSize(of subview: LayoutSubview, maxWidth: CGFloat) -> CGSize {
        let ideal = subview.sizeThatFits(.unspecified)
        guard ideal.width > maxWidth, maxWidth.isFinite else { return ideal }
        return subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = chipSize(of: subview, maxWidth: maxWidth)
            if x > 0, x + size.width > maxWidth {
                y += rowHeight + lineSpacing
                x = 0
                rowHeight = 0
            }
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: proposal.width ?? widest, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = chipSize(of: subview, maxWidth: bounds.width)
            if x > bounds.minX, x + size.width > bounds.maxX {
                y += rowHeight + lineSpacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
