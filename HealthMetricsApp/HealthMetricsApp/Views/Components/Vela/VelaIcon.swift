import SwiftUI

/// Vela-Icons (DESIGN.md §2.5, Pfade aus `design/vela/reference/Tiefe-Motion.html`): 24-pt-Raster, Strich 1,5
/// (bei 20 pt: 1,75), runde Enden und Ecken, keine Füllung – Ausnahmen Play, Pause, Stopp. Icons übernehmen die
/// Textfarbe (`foregroundStyle`) und sind farbig nur, wenn sie eine Metrik benennen.
enum VelaIconName: String, CaseIterable, Identifiable {
    case arrowUp, arrowDown, today, pulse, strength, bowl, calendar, trends, orbit, heart, sleep, strain, route, goal, timer, temp, breath, settings, info, chevronRight, chevronLeft, close, add, minus, check, share, lock, warning, offline, search, barcode, camera, mic, more, play, pause, stop

    var id: String { rawValue }

    /// Play, Pause und Stopp sind gefüllt, alle anderen gezeichnet.
    var isFilled: Bool { self == .play || self == .pause || self == .stop }
}

/// Pfad eines Icons im 24-pt-Raster, auf das Zielrechteck skaliert.
struct VelaIconShape: Shape {
    let name: VelaIconName

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width, rect.height) / 24
        let offset = CGPoint(x: rect.midX - 12 * scale, y: rect.midY - 12 * scale)
        func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: offset.x + x * scale, y: offset.y + y * scale)
        }
        func R(_ r: CGRect) -> CGRect {
            CGRect(x: offset.x + r.minX * scale, y: offset.y + r.minY * scale, width: r.width * scale, height: r.height * scale)
        }
        func S(_ s: CGSize) -> CGSize { CGSize(width: s.width * scale, height: s.height * scale) }
        var p = Path()
        switch name {
        case .arrowUp:
            p.move(to: P(12, 19))
            p.addLine(to: P(12, 5.5))
            p.move(to: P(6.5, 11))
            p.addLine(to: P(12, 5.5))
            p.addLine(to: P(17.5, 11))
        case .arrowDown:
            p.move(to: P(12, 5))
            p.addLine(to: P(12, 18.5))
            p.move(to: P(6.5, 13))
            p.addLine(to: P(12, 18.5))
            p.addLine(to: P(17.5, 13))
        case .today:
            p.move(to: P(3, 17.5))
            p.addLine(to: P(21, 17.5))
            p.move(to: P(7, 17.5))
            p.addCurve(to: P(12, 12.5), control1: P(7, 14.739), control2: P(9.239, 12.5))
            p.addCurve(to: P(17, 17.5), control1: P(14.761, 12.5), control2: P(17, 14.739))
            p.move(to: P(12, 6))
            p.addLine(to: P(12, 8.5))
            p.move(to: P(5.6, 9.6))
            p.addLine(to: P(7.2, 11.2))
            p.move(to: P(18.4, 9.6))
            p.addLine(to: P(16.8, 11.2))
        case .pulse:
            p.move(to: P(3, 12))
            p.addLine(to: P(7, 12))
            p.addLine(to: P(9, 7))
            p.addLine(to: P(12, 17))
            p.addLine(to: P(14, 12))
            p.addLine(to: P(21, 12))
        case .strength:
            p.move(to: P(6.5, 7))
            p.addLine(to: P(6.5, 17))
            p.move(to: P(17.5, 7))
            p.addLine(to: P(17.5, 17))
            p.move(to: P(3.5, 9.5))
            p.addLine(to: P(3.5, 14.5))
            p.move(to: P(20.5, 9.5))
            p.addLine(to: P(20.5, 14.5))
            p.move(to: P(6.5, 12))
            p.addLine(to: P(17.5, 12))
        case .bowl:
            p.move(to: P(4, 11.5))
            p.addLine(to: P(20, 11.5))
            p.addCurve(to: P(12, 19.5), control1: P(20, 15.918), control2: P(16.418, 19.5))
            p.addCurve(to: P(4, 11.5), control1: P(7.582, 19.5), control2: P(4, 15.918))
            p.closeSubpath()
            p.move(to: P(9.5, 8))
            p.addCurve(to: P(10.5, 4.5), control1: P(9.5, 6.5), control2: P(10.5, 6))
            p.move(to: P(13.5, 8))
            p.addCurve(to: P(14.5, 4.5), control1: P(13.5, 6.5), control2: P(14.5, 6))
        case .calendar:
            p.addRoundedRect(in: R(CGRect(x: 4, y: 5.5, width: 16, height: 14)), cornerSize: S(CGSize(width: 3, height: 3)))
            p.move(to: P(4, 10))
            p.addLine(to: P(20, 10))
            p.move(to: P(8.5, 3.5))
            p.addLine(to: P(8.5, 7.5))
            p.move(to: P(15.5, 3.5))
            p.addLine(to: P(15.5, 7.5))
        case .trends:
            p.move(to: P(4, 19.5))
            p.addLine(to: P(20, 19.5))
            p.move(to: P(5, 15))
            p.addLine(to: P(9, 11))
            p.addLine(to: P(12.5, 14))
            p.addLine(to: P(19, 7.5))
        case .orbit:
            p.addEllipse(in: R(CGRect(x: 9, y: 9, width: 6, height: 6)))
            p.move(to: P(4.5, 12))
            p.addCurve(to: P(9.131, 5.077), control1: P(4.503, 8.969), control2: P(6.33, 6.237))
            p.addCurve(to: P(17.3, 6.7), control1: P(11.932, 3.917), control2: P(15.155, 4.558))
            p.move(to: P(19.5, 12))
            p.addCurve(to: P(14.869, 18.923), control1: P(19.497, 15.031), control2: P(17.67, 17.763))
            p.addCurve(to: P(6.7, 17.3), control1: P(12.068, 20.083), control2: P(8.845, 19.442))
        case .heart:
            p.move(to: P(12, 19.5))
            p.addCurve(to: P(5, 9.9), control1: P(12, 19.5), control2: P(5, 15.2))
            p.addCurve(to: P(7.682, 6.261), control1: P(5.028, 8.24), control2: P(6.104, 6.779))
            p.addCurve(to: P(12, 7.6), control1: P(9.26, 5.742), control2: P(10.993, 6.28))
            p.addCurve(to: P(16.318, 6.261), control1: P(13.007, 6.28), control2: P(14.74, 5.742))
            p.addCurve(to: P(19, 9.9), control1: P(17.896, 6.779), control2: P(18.972, 8.24))
            p.addCurve(to: P(12, 19.5), control1: P(19, 15.2), control2: P(12, 19.5))
            p.closeSubpath()
        case .sleep:
            p.move(to: P(19, 14.5))
            p.addCurve(to: P(11.305, 12.695), control1: P(16.3, 15.408), control2: P(13.319, 14.709))
            p.addCurve(to: P(9.5, 5), control1: P(9.291, 10.681), control2: P(8.592, 7.7))
            p.addCurve(to: P(4.435, 12.918), control1: P(6.162, 6.123), control2: P(4.055, 9.417))
            p.addCurve(to: P(11.082, 19.565), control1: P(4.816, 16.419), control2: P(7.581, 19.184))
            p.addCurve(to: P(19, 14.5), control1: P(14.583, 19.945), control2: P(17.877, 17.838))
            p.closeSubpath()
        case .strain:
            p.move(to: P(13, 3.5))
            p.addLine(to: P(6, 13.5))
            p.addLine(to: P(11.5, 13.5))
            p.addLine(to: P(10.5, 20.5))
            p.addLine(to: P(18, 10.5))
            p.addLine(to: P(12.5, 10.5))
            p.closeSubpath()
        case .route:
            p.addEllipse(in: R(CGRect(x: 4, y: 16, width: 4, height: 4)))
            p.addEllipse(in: R(CGRect(x: 16, y: 4, width: 4, height: 4)))
            p.move(to: P(8, 18))
            p.addLine(to: P(14.5, 18))
            p.addCurve(to: P(17.5, 15), control1: P(16.157, 18), control2: P(17.5, 16.657))
            p.addCurve(to: P(14.5, 12), control1: P(17.5, 13.343), control2: P(16.157, 12))
            p.addLine(to: P(9.5, 12))
            p.addCurve(to: P(6.5, 9), control1: P(7.843, 12), control2: P(6.5, 10.657))
            p.addCurve(to: P(9.5, 6), control1: P(6.5, 7.343), control2: P(7.843, 6))
            p.addLine(to: P(16, 6))
        case .goal:
            p.move(to: P(6, 20))
            p.addLine(to: P(6, 4.5))
            p.move(to: P(6, 5))
            p.addLine(to: P(16.5, 5))
            p.addLine(to: P(14.5, 8.5))
            p.addLine(to: P(16.5, 12))
            p.addLine(to: P(6, 12))
        case .timer:
            p.addEllipse(in: R(CGRect(x: 5, y: 6.5, width: 14, height: 14)))
            p.move(to: P(12, 13.5))
            p.addLine(to: P(12, 10))
            p.move(to: P(10, 3.5))
            p.addLine(to: P(14, 3.5))
            p.move(to: P(18, 7))
            p.addLine(to: P(19.5, 5.5))
        case .temp:
            p.move(to: P(10, 14.5))
            p.addLine(to: P(10, 5.5))
            p.addCurve(to: P(12, 3.5), control1: P(10, 4.395), control2: P(10.895, 3.5))
            p.addCurve(to: P(14, 5.5), control1: P(13.105, 3.5), control2: P(14, 4.395))
            p.addLine(to: P(14, 14.5))
            p.addCurve(to: P(15.339, 18.42), control1: P(15.255, 15.374), control2: P(15.797, 16.961))
            p.addCurve(to: P(12, 20.872), control1: P(14.881, 19.879), control2: P(13.529, 20.872))
            p.addCurve(to: P(8.661, 18.42), control1: P(10.471, 20.872), control2: P(9.119, 19.879))
            p.addCurve(to: P(10, 14.5), control1: P(8.203, 16.961), control2: P(8.745, 15.374))
            p.closeSubpath()
        case .breath:
            p.move(to: P(4, 9))
            p.addLine(to: P(14, 9))
            p.addCurve(to: P(16.5, 6.5), control1: P(15.381, 9), control2: P(16.5, 7.881))
            p.addCurve(to: P(14, 4), control1: P(16.5, 5.119), control2: P(15.381, 4))
            p.addCurve(to: P(11.5, 6.5), control1: P(12.619, 4), control2: P(11.5, 5.119))
            p.move(to: P(4, 13))
            p.addLine(to: P(18, 13))
            p.addCurve(to: P(20.5, 15.5), control1: P(19.381, 13), control2: P(20.5, 14.119))
            p.addCurve(to: P(18, 18), control1: P(20.5, 16.881), control2: P(19.381, 18))
            p.addCurve(to: P(15.5, 15.5), control1: P(16.619, 18), control2: P(15.5, 16.881))
            p.move(to: P(4, 17))
            p.addLine(to: P(10, 17))
        case .settings:
            p.move(to: P(4, 7))
            p.addLine(to: P(13, 7))
            p.move(to: P(17, 7))
            p.addLine(to: P(20, 7))
            p.move(to: P(4, 17))
            p.addLine(to: P(7, 17))
            p.move(to: P(11, 17))
            p.addLine(to: P(20, 17))
            p.addEllipse(in: R(CGRect(x: 13, y: 5, width: 4, height: 4)))
            p.addEllipse(in: R(CGRect(x: 7, y: 15, width: 4, height: 4)))
        case .info:
            p.addEllipse(in: R(CGRect(x: 3.5, y: 3.5, width: 17, height: 17)))
            p.move(to: P(12, 11))
            p.addLine(to: P(12, 16))
            p.move(to: P(12, 8))
            p.addLine(to: P(12.01, 8))
        case .chevronRight:
            p.move(to: P(9, 6))
            p.addLine(to: P(15, 12))
            p.addLine(to: P(9, 18))
        case .chevronLeft:
            p.move(to: P(15, 6))
            p.addLine(to: P(9, 12))
            p.addLine(to: P(15, 18))
        case .close:
            p.move(to: P(6.5, 6.5))
            p.addLine(to: P(17.5, 17.5))
            p.move(to: P(17.5, 6.5))
            p.addLine(to: P(6.5, 17.5))
        case .add:
            p.move(to: P(12, 5))
            p.addLine(to: P(12, 19))
            p.move(to: P(5, 12))
            p.addLine(to: P(19, 12))
        case .minus:
            p.move(to: P(5, 12))
            p.addLine(to: P(19, 12))
        case .check:
            p.move(to: P(5, 12.5))
            p.addLine(to: P(9.5, 17))
            p.addLine(to: P(19, 7.5))
        case .share:
            p.move(to: P(12, 15))
            p.addLine(to: P(12, 3.5))
            p.move(to: P(7.5, 8))
            p.addLine(to: P(12, 3.5))
            p.addLine(to: P(16.5, 8))
            p.move(to: P(5, 12.5))
            p.addLine(to: P(5, 17.5))
            p.addCurve(to: P(7, 19.5), control1: P(5, 18.605), control2: P(5.895, 19.5))
            p.addLine(to: P(17, 19.5))
            p.addCurve(to: P(19, 17.5), control1: P(18.105, 19.5), control2: P(19, 18.605))
            p.addLine(to: P(19, 12.5))
        case .lock:
            p.addRoundedRect(in: R(CGRect(x: 5.5, y: 10.5, width: 13, height: 9)), cornerSize: S(CGSize(width: 2.5, height: 2.5)))
            p.move(to: P(8.5, 10.5))
            p.addLine(to: P(8.5, 8))
            p.addCurve(to: P(12, 4.5), control1: P(8.5, 6.067), control2: P(10.067, 4.5))
            p.addCurve(to: P(15.5, 8), control1: P(13.933, 4.5), control2: P(15.5, 6.067))
            p.addLine(to: P(15.5, 10.5))
        case .warning:
            p.move(to: P(12, 4.5))
            p.addLine(to: P(20.5, 19))
            p.addLine(to: P(3.5, 19))
            p.closeSubpath()
            p.move(to: P(12, 10))
            p.addLine(to: P(12, 14))
            p.move(to: P(12, 16.5))
            p.addLine(to: P(12.01, 16.5))
        case .offline:
            p.move(to: P(7, 17.5))
            p.addLine(to: P(16.5, 17.5))
            p.addCurve(to: P(19.998, 14.301), control1: P(18.32, 17.506), control2: P(19.841, 16.115))
            p.addCurve(to: P(17.1, 10.55), control1: P(20.154, 12.487), control2: P(18.894, 10.857))
            p.addCurve(to: P(12.204, 6.16), control1: P(16.619, 8.165), control2: P(14.628, 6.379))
            p.addCurve(to: P(6.6, 9.6), control1: P(9.781, 5.941), control2: P(7.501, 7.34))
            p.addCurve(to: P(3.402, 13.722), control1: P(4.661, 9.994), control2: P(3.302, 11.746))
            p.addCurve(to: P(7, 17.5), control1: P(3.502, 15.698), control2: P(5.032, 17.304))
            p.closeSubpath()
            p.move(to: P(4, 4))
            p.addLine(to: P(20, 20))
        case .search:
            p.addEllipse(in: R(CGRect(x: 4.5, y: 4.5, width: 13, height: 13)))
            p.move(to: P(16, 16))
            p.addLine(to: P(20, 20))
        case .barcode:
            p.move(to: P(4, 8))
            p.addLine(to: P(4, 6))
            p.addCurve(to: P(6, 4), control1: P(4, 4.895), control2: P(4.895, 4))
            p.addLine(to: P(8, 4))
            p.move(to: P(16, 4))
            p.addLine(to: P(18, 4))
            p.addCurve(to: P(20, 6), control1: P(19.105, 4), control2: P(20, 4.895))
            p.addLine(to: P(20, 8))
            p.move(to: P(20, 16))
            p.addLine(to: P(20, 18))
            p.addCurve(to: P(18, 20), control1: P(20, 19.105), control2: P(19.105, 20))
            p.addLine(to: P(16, 20))
            p.move(to: P(8, 20))
            p.addLine(to: P(6, 20))
            p.addCurve(to: P(4, 18), control1: P(4.895, 20), control2: P(4, 19.105))
            p.addLine(to: P(4, 16))
            p.move(to: P(8, 8))
            p.addLine(to: P(8, 16))
            p.move(to: P(11, 8))
            p.addLine(to: P(11, 16))
            p.move(to: P(14, 8))
            p.addLine(to: P(14, 16))
            p.move(to: P(16.5, 8))
            p.addLine(to: P(16.5, 16))
        case .camera:
            p.addRoundedRect(in: R(CGRect(x: 3.5, y: 7, width: 17, height: 12)), cornerSize: S(CGSize(width: 3, height: 3)))
            p.addEllipse(in: R(CGRect(x: 8.5, y: 9.5, width: 7, height: 7)))
            p.move(to: P(9, 7))
            p.addLine(to: P(10.2, 5))
            p.addLine(to: P(13.8, 5))
            p.addLine(to: P(15, 7))
        case .mic:
            p.addRoundedRect(in: R(CGRect(x: 9, y: 3.5, width: 6, height: 11)), cornerSize: S(CGSize(width: 3, height: 3)))
            p.move(to: P(6, 11.5))
            p.addCurve(to: P(12, 17.5), control1: P(6, 14.814), control2: P(8.686, 17.5))
            p.addCurve(to: P(18, 11.5), control1: P(15.314, 17.5), control2: P(18, 14.814))
            p.move(to: P(12, 17.5))
            p.addLine(to: P(12, 20.5))
        case .more:
            p.move(to: P(6, 12))
            p.addLine(to: P(6.01, 12))
            p.move(to: P(12, 12))
            p.addLine(to: P(12.01, 12))
            p.move(to: P(18, 12))
            p.addLine(to: P(18.01, 12))

        case .play:
            p.move(to: P(8, 5.5))
            p.addLine(to: P(18.5, 12))
            p.addLine(to: P(8, 18.5))
            p.closeSubpath()
        case .pause:
            p.addRoundedRect(in: R(CGRect(x: 6.5, y: 5, width: 4, height: 14)), cornerSize: S(CGSize(width: 1, height: 1)))
            p.addRoundedRect(in: R(CGRect(x: 13.5, y: 5, width: 4, height: 14)), cornerSize: S(CGSize(width: 1, height: 1)))
        case .stop:
            p.addRoundedRect(in: R(CGRect(x: 6, y: 6, width: 12, height: 12)), cornerSize: S(CGSize(width: 2, height: 2)))
        }
        return p
    }
}

/// Ein Icon in Textfarbe. `size` 24 (Standard) oder 20; Strich 1,5 bzw. 1,75 im 24er-Raster.
struct VelaIcon: View {
    let name: VelaIconName
    var size: CGFloat = 24

    var body: some View {
        let shape = VelaIconShape(name: name)
        let unit = size / 24
        let width = (size <= 20 ? 1.75 : 1.5) * unit
        Group {
            if name.isFilled {
                shape.fill()
            } else {
                shape.stroke(style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

#Preview("Icons") {
    ScrollView {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 5), spacing: 20) {
            ForEach(VelaIconName.allCases) { name in
                VStack(spacing: 6) {
                    VelaIcon(name: name)
                    Text(name.rawValue)
                        .font(VelaFont.micro)
                        .foregroundStyle(VelaColor.textTertiary)
                }
            }
        }
        .padding(VelaLayout.margin)
    }
    .foregroundStyle(VelaColor.textPrimary)
    .background(VelaColor.bgBase)
}
