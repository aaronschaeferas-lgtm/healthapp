import SwiftUI
import UIKit

// Gepunkteter Denk-Orb für KI-Zustände: SwiftUI-Portierung von „thinking-orbs“ 0.3.2 (libraries.dev/orbs).
// Geometrie, Profile und Größen-Presets sind 1:1 aus dem Original übernommen; gezeichnet wird in einem
// `Canvas`, getaktet über `TimelineView`. Läuft nur, solange der Orb sichtbar ist und die KI arbeitet
// (DESIGN.md §2.6: keine Dauer-Animation im Ruhezustand); mit „Bewegung reduzieren“ steht ein festes Bild.
//
// MIT License
//
// Copyright (c) 2026 Jakub Antalik
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in all
// copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
// SOFTWARE.

// MARK: - Öffentliche Schnittstelle

/// Die neun Zustände des Orbs.
enum VelaOrbState: String, CaseIterable {
    /// Teilchen auf geneigten Bahnen.
    case working
    /// Ein Scan-Meridian streicht über einen gepunkteten Globus.
    case searching
    /// Bänder verdrehen sich in Vierteldrehungen und rasten wieder ein.
    case solving
    /// Eine Welle rollt durch die Breitenringe.
    case listening
    /// Ein Sternbild verdrahtet sich, Pakete laufen über die Kanten.
    case connecting
    /// Drei Stränge flechten sich um die Kugel.
    case weaving
    /// Ein wogendes, mehrbahniges Band.
    case composing
    /// Ein Ring, der sich langsam verformt.
    case breathing
    /// Umriss aus Punkten: Kreis → Dreieck → Quadrat.
    case shaping

    /// VoiceOver-Text je Zustand.
    var accessibilityText: String {
        switch self {
        case .working: return "AyriAI arbeitet"
        case .searching: return "AyriAI sucht"
        case .solving: return "AyriAI löst"
        case .listening: return "AyriAI hört zu"
        case .connecting: return "AyriAI verbindet"
        case .weaving: return "AyriAI verknüpft"
        case .composing: return "AyriAI schreibt"
        case .breathing: return "AyriAI denkt nach"
        case .shaping: return "AyriAI formt"
        }
    }

    fileprivate var mode: VelaOrbMode {
        switch self {
        case .working: return .orbits
        case .searching: return .globe
        case .solving: return .rubik
        case .listening: return .wave
        case .connecting: return .web
        case .weaving: return .braid
        case .composing: return .ribbon
        case .breathing: return .ring
        case .shaping: return .morph
        }
    }
}

/// Abgestimmte Größen: 64 (Avatar), 32 (kompakt, interpoliert), 20 (im Text).
enum VelaOrbSize: Int {
    case avatar = 64
    case compact = 32
    case inline = 20
}

/// Gepunkteter Denk-Orb. Hell auf dunkel (Vela ist fest dunkel); optional in einer Vela-Farbe getönt.
struct VelaOrb: View {
    var state: VelaOrbState = .working
    var size: VelaOrbSize = .avatar
    /// Faktor auf das abgestimmte Tempo.
    var speed: Double = 1
    /// Friert die Animation ein.
    var paused = false
    /// Optionale Tönung (z. B. `VelaColor.accentRecovery`); ohne Tönung neutral wie die Vorlage.
    var tint: Color?
    /// Vergrößert das abgestimmte Preset verlustfrei (Vektor), z. B. 2,5 für den Ladescreen.
    var scale: CGFloat = 1

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let resolved = VelaOrbPresets.resolve(state.mode, size)
        let dimension = CGFloat(size.rawValue) * scale
        let zoom = scale
        let ink = VelaOrbInk(tint: tint)
        let still = paused || reduceMotion
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: still)) { context in
            // Wie im Original: Zeit = Uhr × Tempo (Uhr auf den Tag gekürzt, damit sin/hash genau bleiben);
            // bei reduzierter Bewegung ein festes Bild (t = 0,6).
            let clock = context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 86_400)
            let t = reduceMotion ? 0.6 : clock * resolved.speed * speed
            Canvas { graphics, _ in
                graphics.scaleBy(x: zoom, y: zoom)
                let frame = VelaOrbEngine.frame(resolved.mode, size: Double(size.rawValue), t: t, opts: resolved.opts)
                ink.paint(frame, in: &graphics)
            }
        }
        .frame(width: dimension, height: dimension)
        .accessibilityElement()
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityLabel(state.accessibilityText)
    }
}

// MARK: - Zeichnen

/// Tinte nach dem Original: auf dunklem Grund wird der Tintenwert gespiegelt (nahe Punkte hell), mit
/// Tönung läuft die Rampe von der Farbe Richtung Schwarz.
private struct VelaOrbInk {
    private let rgb: (r: Double, g: Double, b: Double)?

    init(tint: Color?) {
        guard let tint else {
            rgb = nil
            return
        }
        var r: CGFloat = 0
        var g: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        if UIColor(tint).getRed(&r, green: &g, blue: &b, alpha: &a) {
            rgb = (r: Double(r), g: Double(g), b: Double(b))
        } else {
            rgb = nil
        }
    }

    func color(white: Double, alpha: Double) -> Color {
        let w = min(1, max(0, white))
        guard let rgb else {
            let grey = 1 - w
            return Color(red: grey, green: grey, blue: grey).opacity(alpha)
        }
        return Color(red: rgb.r * (1 - w), green: rgb.g * (1 - w), blue: rgb.b * (1 - w)).opacity(alpha)
    }

    func paint(_ frame: VelaOrbFrame, in graphics: inout GraphicsContext) {
        for line in frame.lines {
            var path = Path()
            path.move(to: CGPoint(x: line.x1, y: line.y1))
            path.addLine(to: CGPoint(x: line.x2, y: line.y2))
            graphics.stroke(path, with: .color(color(white: line.white, alpha: line.a)), lineWidth: line.w)
        }
        for dot in frame.dots {
            let rect = CGRect(x: dot.x - dot.r, y: dot.y - dot.r, width: dot.r * 2, height: dot.r * 2)
            graphics.fill(Path(ellipseIn: rect), with: .color(color(white: dot.white, alpha: dot.a)))
        }
    }
}

// MARK: - Geometrie (Port der Engine)

private struct VelaOrbDot {
    var x: Double
    var y: Double
    var z: Double
    var r: Double
    var white: Double
    var a: Double = 1
}

private struct VelaOrbLine {
    var x1: Double
    var y1: Double
    var x2: Double
    var y2: Double
    var white: Double
    var a: Double = 1
    var w: Double
}

private struct VelaOrbFrame {
    var dots: [VelaOrbDot]
    var lines: [VelaOrbLine]
}

private typealias VelaOrbOpts = [String: Double]
private typealias VelaOrbPoint = (x: Double, y: Double, z: Double)

fileprivate enum VelaOrbMode {
    case orbits, globe, rubik, wave, web, braid, ribbon, ring, morph
}

private enum VelaOrbEngine {
    static func frame(_ mode: VelaOrbMode, size: Double, t: Double, opts: VelaOrbOpts) -> VelaOrbFrame {
        switch mode {
        case .orbits: return orbits(size, t, opts)
        case .globe: return globe(size, t, opts)
        case .rubik: return rubik(size, t, opts)
        case .wave: return wave(size, t, opts)
        case .web: return web(size, t, opts)
        case .braid: return braid(size, t, opts)
        case .ribbon, .ring: return ribbon(size, t, opts)
        case .morph: return morph(size, t, opts)
        }
    }

    // MARK: Hilfen

    static func lerp(_ a: Double, _ b: Double, _ f: Double) -> Double { a + (b - a) * f }

    static func frac(_ x: Double) -> Double { x - Foundation.floor(x) }

    static func hashD(_ a: Double, _ b: Double) -> Double {
        let h = Foundation.sin(a * 12.9898 + b * 78.233) * 43758.5453
        return h - Foundation.floor(h)
    }

    static func vnoise(_ x: Double, _ y: Double) -> Double {
        let xi = Foundation.floor(x)
        let yi = Foundation.floor(y)
        var fx = x - xi
        var fy = y - yi
        fx = fx * fx * (3 - 2 * fx)
        fy = fy * fy * (3 - 2 * fy)
        let a = hashD(xi, yi)
        let b = hashD(xi + 1, yi)
        let c = hashD(xi, yi + 1)
        let d = hashD(xi + 1, yi + 1)
        return a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy
    }

    static func fibDir(_ i: Int, _ n: Int) -> VelaOrbPoint {
        let golden = Double.pi * (3 - 5.0.squareRoot())
        let y = 1 - 2 * (Double(i) + 0.5) / Double(n)
        let rad = max(0, 1 - y * y).squareRoot()
        let a = Double(i) * golden
        return (x: rad * Foundation.cos(a), y: y, z: rad * Foundation.sin(a))
    }

    static func angleDelta(_ a: Double, _ b: Double) -> Double {
        atan2(Foundation.sin(a - b), Foundation.cos(a - b))
    }

    /// Drehung + Neigung + orthografische Projektion.
    static func makeProj(yaw: Double, tilt: Double, cx: Double, cy: Double, scale: Double) -> (Double, Double, Double) -> VelaOrbPoint {
        let st = Foundation.sin(tilt)
        let ct = Foundation.cos(tilt)
        let sy = Foundation.sin(yaw)
        let cyw = Foundation.cos(yaw)
        return { x, y, z in
            let x1 = x * cyw + z * sy
            let z1 = -x * sy + z * cyw
            let y1 = y * ct - z1 * st
            let z2 = y * st + z1 * ct
            return (x: cx + x1 * scale, y: cy - y1 * scale, z: z2)
        }
    }

    static func radiusScale(_ size: Double, _ pow: Double) -> Double {
        Foundation.pow(size / 300, pow)
    }

    static func count(_ opts: VelaOrbOpts, _ key: String, _ fallback: Int) -> Int {
        Int((opts[key] ?? Double(fallback)).rounded())
    }

    /// Unsichtbares weglassen, Radien auf das Minimum klemmen, von hinten nach vorn sortieren.
    static func finalize(_ dots: [VelaOrbDot], _ lines: [VelaOrbLine], _ rMin: Double?) -> VelaOrbFrame {
        let minimum = rMin ?? 0.3
        var visible: [VelaOrbDot] = []
        visible.reserveCapacity(dots.count)
        for dot in dots where dot.a >= 0.02 {
            var shown = dot
            shown.r = max(minimum, shown.r)
            visible.append(shown)
        }
        visible.sort { $0.z < $1.z }
        return VelaOrbFrame(dots: visible, lines: lines.filter { $0.a >= 0.02 })
    }

    // MARK: working – Bahnen

    static func orbits(_ size: Double, _ t: Double, _ o: VelaOrbOpts) -> VelaOrbFrame {
        let cx = size / 2
        let cy = size / 2
        let R = size / 2 * 0.82
        let pt = makeProj(yaw: t * 0.12, tilt: 0.3, cx: cx, cy: cy, scale: 1)
        let rs = radiusScale(size, o["rsPow"] ?? 0.6)
        var dots: [VelaOrbDot] = []
        let orbitN = count(o, "orbitN", 12)
        let ghostN = count(o, "ghostN", 40)
        let particles = count(o, "particles", 3)
        for orb in 0..<max(0, orbitN) {
            let h1 = hashD(Double(orb), 1.7)
            let h2 = hashD(Double(orb), 5.2)
            let h3 = hashD(Double(orb), 8.9)
            let ro = R * (0.45 + 0.52 * h1)
            let th = h1 * 2 * .pi
            let phi = acos(2 * h2 - 1)
            let nx = Foundation.sin(phi) * Foundation.cos(th)
            let ny = Foundation.cos(phi)
            let nz = Foundation.sin(phi) * Foundation.sin(th)
            var ux = -ny
            var uy = nx
            let uz = 0.0
            let ul = max(1e-6, (ux * ux + uy * uy).squareRoot())
            ux /= ul
            uy /= ul
            let vx = ny * uz - nz * uy
            let vy = nz * ux - nx * uz
            let vz = nx * uy - ny * ux
            let speed = (0.25 + 0.55 * h3) * (h3 > 0.5 ? 1 : -1)
            for k in 0..<max(0, ghostN) {
                let a = Double(k) / Double(ghostN) * 2 * .pi
                let p = pt((ux * Foundation.cos(a) + vx * Foundation.sin(a)) * ro,
                           (uy * Foundation.cos(a) + vy * Foundation.sin(a)) * ro,
                           (uz * Foundation.cos(a) + vz * Foundation.sin(a)) * ro)
                let depth = (p.z / ro + 1) / 2
                dots.append(VelaOrbDot(x: p.x, y: p.y, z: p.z, r: (o["ghostR"] ?? 0.9) * rs, white: 0.72,
                                       a: (o["ghostA"] ?? 0.5) * (0.4 + 0.6 * depth)))
            }
            for m in 0..<max(0, particles) {
                let a = t * speed + Double(m) / Double(particles) * 2 * .pi + h2 * 6
                let p = pt((ux * Foundation.cos(a) + vx * Foundation.sin(a)) * ro,
                           (uy * Foundation.cos(a) + vy * Foundation.sin(a)) * ro,
                           (uz * Foundation.cos(a) + vz * Foundation.sin(a)) * ro)
                let depth = (p.z / ro + 1) / 2
                dots.append(VelaOrbDot(x: p.x, y: p.y, z: p.z,
                                       r: ((o["partR"] ?? 1.2) + (o["partRDepth"] ?? 1.6) * depth) * rs,
                                       white: 0.3 - 0.22 * depth))
            }
        }
        return finalize(dots, [], o["rMin"])
    }

    // MARK: searching – Globus mit Scan

    static func globe(_ size: Double, _ t: Double, _ o: VelaOrbOpts) -> VelaOrbFrame {
        let spin = 0.5
        let radius = size / 2 * 0.82
        let tilt = 0.4 + 0.06 * Foundation.sin(t * 0.35)
        let pt = makeProj(yaw: t * spin, tilt: tilt, cx: size / 2, cy: size / 2, scale: radius)
        let scan = t * (spin + (1.7 - spin) * (o["scanMul"] ?? 1))
        let rs = radiusScale(size, o["rsPow"] ?? 0.6)
        let dimBase = o["dimBase"] ?? 1
        var dots: [VelaOrbDot] = []
        let latRings = count(o, "latRings", 17)
        let lonDensity = o["lonDensity"] ?? 44
        guard latRings > 0 else { return finalize(dots, [], o["rMin"]) }
        for li in 0...latRings {
            let lat = -Double.pi / 2 + Double(li) / Double(latRings) * .pi
            let cosLat = Foundation.cos(lat)
            let sinLat = Foundation.sin(lat)
            let lonCount = max(1, Int((abs(cosLat) * lonDensity).rounded()))
            for lj in 0..<lonCount {
                let lon = Double(lj) / Double(lonCount) * 2 * .pi
                let p = pt(cosLat * Foundation.cos(lon), sinLat, cosLat * Foundation.sin(lon))
                let depth = (p.z + 1) / 2
                let d = angleDelta(lon + t * spin, scan)
                let boost = exp(-(d * d) / 0.18) * max(0, p.z)
                dots.append(VelaOrbDot(x: p.x, y: p.y, z: p.z,
                                       r: ((o["rBase"] ?? 0.6) + (o["rDepth"] ?? 1.7) * depth + (o["rBoost"] ?? 1) * boost) * rs,
                                       white: (o["inkFar"] ?? 0.62) - (o["inkSpan"] ?? 0.54) * depth,
                                       a: dimBase + (1 - dimBase) * min(1, boost)))
            }
        }
        return finalize(dots, [], o["rMin"])
    }

    // MARK: solving – Bänder drehen sich

    private struct Move {
        let axis: Int
        let lo: Double
        let hi: Double
        let ang: Double
    }

    private static func makeMoves(_ count: Int) -> [Move] {
        (0..<max(0, count)).map { i in
            let index = Double(i)
            let axis = min(2, Int(Foundation.floor(hashD(index, 2.3) * 3)))
            let lo = -1 + 0.5 * min(3, Foundation.floor(hashD(index, 5.9) * 4))
            let dir: Double = hashD(index, 7.7) < 0.5 ? 1 : -1
            return Move(axis: axis, lo: lo, hi: lo + 0.5, ang: dir * .pi / 2)
        }
    }

    private static func solveCycle(_ time: Double, _ count: Int, _ slotDur: Double, _ rest: Double) -> (amount: [Double], active: Int) {
        let cyc = 2 * Double(count) * slotDur + rest
        let tc = time.truncatingRemainder(dividingBy: cyc)
        var amount = [Double](repeating: 0, count: count)
        var active = -1
        if count > 0, tc < 2 * Double(count) * slotDur {
            let slot = Int(Foundation.floor(tc / slotDur))
            let p = (tc - Double(slot) * slotDur) / slotDur
            let cl = min(1, p / 0.7)
            let ep = 1 - Foundation.pow(1 - cl, 3)
            if slot < count {
                for i in 0..<slot { amount[i] = 1 }
                amount[slot] = ep
                active = slot
            } else {
                let u = 2 * count - 1 - slot
                if u >= 0 {
                    for i in 0..<u { amount[i] = 1 }
                    amount[u] = 1 - ep
                    active = u
                }
            }
        }
        return (amount: amount, active: active)
    }

    private static func applyMoves(_ point: VelaOrbPoint, _ moves: [Move], _ amount: [Double], _ active: Int) -> (point: VelaOrbPoint, inActive: Bool) {
        var x = point.x
        var y = point.y
        var z = point.z
        var inActive = false
        for (i, move) in moves.enumerated() where amount[i] > 0 {
            let coord = move.axis == 0 ? x : (move.axis == 1 ? y : z)
            if coord < move.lo || coord >= move.hi { continue }
            if i == active { inActive = true }
            let a = move.ang * amount[i]
            let ca = Foundation.cos(a)
            let sa = Foundation.sin(a)
            if move.axis == 0 {
                let y2 = y * ca - z * sa
                z = y * sa + z * ca
                y = y2
            } else if move.axis == 1 {
                let x2 = x * ca + z * sa
                z = -x * sa + z * ca
                x = x2
            } else {
                let x2 = x * ca - y * sa
                y = x * sa + y * ca
                x = x2
            }
        }
        return (point: (x: x, y: y, z: z), inActive: inActive)
    }

    static func rubik(_ size: Double, _ t: Double, _ o: VelaOrbOpts) -> VelaOrbFrame {
        let R = size / 2 * 0.82
        let pt = makeProj(yaw: t * 0.55, tilt: 0.35 + 0.1 * Foundation.sin(t * 0.9), cx: size / 2, cy: size / 2, scale: R)
        let rs = radiusScale(size, o["rsPow"] ?? 0.6)
        let moveCount = count(o, "moveCount", 14)
        let moves = makeMoves(moveCount)
        let cycle = solveCycle(t, moveCount, 0.42, 1.2)
        var dots: [VelaOrbDot] = []
        let latRings = count(o, "latRings", 15)
        let lonDensity = o["lonDensity"] ?? 40
        guard latRings > 0 else { return finalize(dots, [], o["rMin"]) }
        for li in 0...latRings {
            let lat = -Double.pi / 2 + Double(li) / Double(latRings) * .pi
            let cosLat = Foundation.cos(lat)
            let sinLat = Foundation.sin(lat)
            let lonCount = max(1, Int((abs(cosLat) * lonDensity).rounded()))
            for lj in 0..<lonCount {
                let lon = Double(lj) / Double(lonCount) * 2 * .pi
                let moved = applyMoves((x: cosLat * Foundation.cos(lon), y: sinLat, z: cosLat * Foundation.sin(lon)),
                                       moves, cycle.amount, cycle.active)
                let p = pt(moved.point.x, moved.point.y, moved.point.z)
                let depth = (p.z + 1) / 2
                let activeR = moved.inActive ? (o["rActive"] ?? 0.3) : 0
                let activeInk = moved.inActive ? 0.14 : 0
                dots.append(VelaOrbDot(x: p.x, y: p.y, z: p.z,
                                       r: ((o["rBase"] ?? 0.6) + (o["rDepth"] ?? 1.7) * depth + activeR) * rs,
                                       white: (o["inkFar"] ?? 0.62) - (o["inkSpan"] ?? 0.54) * depth - activeInk))
            }
        }
        return finalize(dots, [], o["rMin"])
    }

    // MARK: listening – Welle durch die Ringe

    static func wave(_ size: Double, _ t: Double, _ o: VelaOrbOpts) -> VelaOrbFrame {
        let R = size / 2 * 0.874
        let pt = makeProj(yaw: t * 0.18, tilt: 0.38, cx: size / 2, cy: size / 2, scale: 1)
        let rs = radiusScale(size, o["rsPow"] ?? 0.6)
        var dots: [VelaOrbDot] = []
        let rings = count(o, "rings", 15)
        let lonDensity = o["lonDensity"] ?? 40
        guard rings > 0 else { return finalize(dots, [], o["rMin"]) }
        for ri in 0...rings {
            let ring = Double(ri)
            let lat = -Double.pi / 2 + ring / Double(rings) * .pi
            let cosLat = Foundation.cos(lat)
            let sinLat = Foundation.sin(lat)
            let w = 0.62 * Foundation.sin(t * 2.1 - ring * 0.52) + 0.38 * Foundation.sin(t * 1.27 + ring * 0.83)
            let rr = R * (0.88 + 0.105 * w)
            let lonCount = max(1, Int((abs(cosLat) * lonDensity).rounded()))
            let crest = max(0, w)
            for lj in 0..<lonCount {
                let lon = Double(lj) / Double(lonCount) * 2 * .pi
                let p = pt(cosLat * Foundation.cos(lon) * rr, sinLat * rr, cosLat * Foundation.sin(lon) * rr)
                let depth = (p.z / R + 1) / 2
                dots.append(VelaOrbDot(x: p.x, y: p.y, z: p.z,
                                       r: ((o["rBase"] ?? 0.6) + (o["rDepth"] ?? 1.7) * depth) * (1 + 0.4 * crest) * rs,
                                       white: 0.66 - 0.56 * depth - 0.1 * crest))
            }
        }
        return finalize(dots, [], o["rMin"])
    }

    // MARK: connecting – Sternbild

    static func web(_ size: Double, _ t: Double, _ o: VelaOrbOpts) -> VelaOrbFrame {
        let R = size / 2 * 0.8 * (o["spread"] ?? 1)
        let pt = makeProj(yaw: t * 0.12, tilt: 0.32, cx: size / 2, cy: size / 2, scale: R)
        let rs = radiusScale(size, o["rsPow"] ?? 0.6)
        let nodeN = max(0, count(o, "nodeN", 30))
        let thr = o["thr"] ?? 0.72
        let nodeR = o["nodeR"] ?? 1.4
        let nodeRDepth = o["nodeRDepth"] ?? 1.8
        var nodes: [VelaOrbPoint] = []
        for i in 0..<nodeN {
            let d = fibDir(i, nodeN)
            let index = Double(i)
            let x = d.x + 0.3 * (vnoise(index * 0.31 + 9, t * 0.24) - 0.5) * 2
            let y = d.y + 0.3 * (vnoise(index * 0.53 + 27, t * 0.21) - 0.5) * 2
            let z = d.z + 0.3 * (vnoise(index * 0.77 + 55, t * 0.27) - 0.5) * 2
            let l = max(1e-6, (x * x + y * y + z * z).squareRoot())
            nodes.append((x: x / l, y: y / l, z: z / l))
        }
        let projected = nodes.map { pt($0.x, $0.y, $0.z) }
        var lines: [VelaOrbLine] = []
        var dots: [VelaOrbDot] = []
        for i in 0..<nodeN {
            for j in (i + 1)..<max(i + 1, nodeN) {
                let dx = nodes[i].x - nodes[j].x
                let dy = nodes[i].y - nodes[j].y
                let dz = nodes[i].z - nodes[j].z
                let dist = (dx * dx + dy * dy + dz * dz).squareRoot()
                if dist >= thr { continue }
                let p1 = projected[i]
                let p2 = projected[j]
                let depth = ((p1.z + p2.z) / 2 + 1) / 2
                lines.append(VelaOrbLine(x1: p1.x, y1: p1.y, x2: p2.x, y2: p2.y, white: 0.42,
                                         a: (1 - dist / thr) * (0.3 + 0.55 * depth),
                                         w: max(0.6, (o["lineW"] ?? 0.8) * rs)))
            }
        }
        for i in 0..<nodeN {
            let p = projected[i]
            let depth = (p.z + 1) / 2
            let pulse = 1 + 0.25 * Foundation.sin(t * 1.4 + Double(i) * 2.7)
            dots.append(VelaOrbDot(x: p.x, y: p.y, z: p.z, r: (nodeR + nodeRDepth * depth) * pulse * rs,
                                   white: 0.55 - 0.45 * depth))
        }
        let signals = count(o, "signals", 5)
        if nodeN > 1 {
            for s in 0..<max(0, signals) {
                let sig = Double(s)
                let seg = Foundation.floor(t * 0.55 + sig * 7.31)
                let a = min(nodeN - 1, Int(Foundation.floor(hashD(seg, sig * 3.1 + 1.7) * Double(nodeN))))
                let b = min(nodeN - 1, Int(Foundation.floor(hashD(seg, sig * 5.7 + 4.2) * Double(nodeN))))
                if a == b { continue }
                let f = frac(t * 0.55 + sig * 7.31)
                let x = lerp(nodes[a].x, nodes[b].x, f)
                let y = lerp(nodes[a].y, nodes[b].y, f)
                let z = lerp(nodes[a].z, nodes[b].z, f)
                let l = max(1e-6, (x * x + y * y + z * z).squareRoot())
                let p = pt(x / l, y / l, z / l)
                let depth = (p.z + 1) / 2
                dots.append(VelaOrbDot(x: p.x, y: p.y, z: p.z, r: (nodeR * 1.5 + nodeRDepth * depth) * rs,
                                       white: 0.05, a: 0.5 + 0.5 * depth))
            }
        }
        return finalize(dots, lines, o["rMin"])
    }

    // MARK: weaving – Zopf

    static func ghostSphere(_ count: Int, radius R: Double, rs: Double, pt: (Double, Double, Double) -> VelaOrbPoint) -> [VelaOrbDot] {
        (0..<max(0, count)).map { i in
            let d = fibDir(i, count)
            let p = pt(d.x * R, d.y * R, d.z * R)
            let depth = (p.z / R + 1) / 2
            return VelaOrbDot(x: p.x, y: p.y, z: p.z, r: 0.8 * rs, white: 0.78, a: 0.1 + 0.22 * depth)
        }
    }

    static func braid(_ size: Double, _ t: Double, _ o: VelaOrbOpts) -> VelaOrbFrame {
        let R = size / 2 * 0.76
        let pt = makeProj(yaw: t * 0.4, tilt: 0.3, cx: size / 2, cy: size / 2, scale: 1)
        let rs = radiusScale(size, o["rsPow"] ?? 0.6)
        var dots = ghostSphere(count(o, "ghostN", 150), radius: R, rs: rs, pt: pt)
        let strandN = count(o, "strandN", 52)
        let turns = o["turns"] ?? 3
        for s in 0..<3 {
            let phase = Double(s) / 3 * 2 * .pi
            for i in 0..<max(0, strandN) {
                let u = (frac(Double(i) / Double(strandN) + t * 0.045) * 2 - 1) * 0.96
                let surf = max(0, 1 - u * u).squareRoot()
                let endFade = min(1, (1 - abs(u)) / 0.1)
                let a = u * .pi * turns + phase
                let weave = 1 + 0.075 * Foundation.sin(u * .pi * turns * 2 + phase * 2 + t * 0.8)
                let rr = surf * R * weave
                let p = pt(Foundation.cos(a) * rr, u * R * weave, Foundation.sin(a) * rr)
                let depth = (p.z / R + 1) / 2
                dots.append(VelaOrbDot(x: p.x, y: p.y, z: p.z,
                                       r: ((o["rBase"] ?? 1.2) + (o["rDepth"] ?? 1.8) * depth) * rs,
                                       white: 0.55 - 0.45 * depth,
                                       a: endFade * (0.45 + 0.55 * depth)))
            }
        }
        return finalize(dots, [], o["rMin"])
    }

    // MARK: composing / breathing – Band bzw. Ring

    static func ribbon(_ size: Double, _ t: Double, _ o: VelaOrbOpts) -> VelaOrbFrame {
        let R = size / 2 * 0.78
        let spin = o["spin"] ?? 1
        let camTilt = 0.3
        let faceOn = (o["faceOn"] ?? 0) != 0
        let pt = makeProj(yaw: t * 0.1 * spin, tilt: camTilt, cx: size / 2, cy: size / 2, scale: 1)
        let rs = radiusScale(size, o["rsPow"] ?? 0.6)
        var dots = ghostSphere(count(o, "ghostN", 150), radius: R, rs: rs, pt: pt)
        let ya = t * 0.24 * spin
        let ta = faceOn ? -camTilt : 0.55 + 0.3 * Foundation.sin(t * 0.18) * spin
        let ux = Foundation.cos(ya)
        let uy = 0.0
        let uz = Foundation.sin(ya)
        let vx = -uz * Foundation.sin(ta)
        let vy = Foundation.cos(ta)
        let vz = ux * Foundation.sin(ta)
        let nx = uy * vz - uz * vy
        let ny = uz * vx - ux * vz
        let nz = ux * vy - uy * vx
        let wobMul = o["wobMul"] ?? 1
        let wobAmp = 0.23 * wobMul
        let baseR = faceOn ? R / (1 + 0.85 * wobAmp) : R
        let baseLanes = o["lanes"] ?? 5
        let segs = count(o, "segs", 88)
        let lanes = max(1, Int((baseLanes * (o["bandMul"] ?? 1)).rounded()))
        let halfSpan = Double(lanes - 1) / 2
        for w in 0..<lanes {
            let lane = Double(w)
            let laneOff = (lane - halfSpan) * 0.075
            let edge = abs(lane - halfSpan) / max(1, halfSpan)
            for k in 0..<max(0, segs) {
                let a = Double(k) / Double(segs) * 2 * .pi
                let wob = (0.16 * Foundation.sin(a * 3 - t * 1.7 + lane * 0.22) + 0.07 * Foundation.sin(a * 5 + t * 1.1)) * wobMul
                let radial = faceOn ? 1 + wob : 1
                let off = faceOn ? laneOff : laneOff + wob
                let x = ux * Foundation.cos(a) + vx * Foundation.sin(a) + nx * off
                let y = uy * Foundation.cos(a) + vy * Foundation.sin(a) + ny * off
                let z = uz * Foundation.cos(a) + vz * Foundation.sin(a) + nz * off
                let l = max(1e-6, (x * x + y * y + z * z).squareRoot())
                let rr = baseR * radial
                let p = pt(x / l * rr, y / l * rr, z / l * rr)
                let depth = (p.z / R + 1) / 2
                dots.append(VelaOrbDot(x: p.x, y: p.y, z: p.z,
                                       r: ((o["rBase"] ?? 1.1) + (o["rDepth"] ?? 1.7) * depth) * (1 - 0.25 * edge) * rs,
                                       white: 0.52 - 0.44 * depth + 0.18 * edge,
                                       a: 0.4 + 0.6 * depth))
            }
        }
        return finalize(dots, [], o["rMin"])
    }

    // MARK: shaping – Kreis → Dreieck → Quadrat

    private static func smoothE(_ x: Double) -> Double { x * x * (3 - 2 * x) }

    /// Punkt auf einem geschlossenen Polygon bei Anteil `f` (0…1) der Umfangslänge.
    private static func polygonPoint(_ verts: [(x: Double, y: Double)], _ f: Double) -> (x: Double, y: Double) {
        let count = verts.count
        var lengths: [Double] = []
        var total = 0.0
        for i in 0..<count {
            let a = verts[i]
            let b = verts[(i + 1) % count]
            let l = hypot(b.x - a.x, b.y - a.y)
            lengths.append(l)
            total += l
        }
        var target = f * total
        var i = 0
        while target > lengths[i] && i < count - 1 {
            target -= lengths[i]
            i += 1
        }
        let a = verts[i]
        let b = verts[(i + 1) % count]
        let ff = lengths[i] > 0 ? min(1, target / lengths[i]) : 0
        return (x: a.x + (b.x - a.x) * ff, y: a.y + (b.y - a.y) * ff)
    }

    private static let triangle: [(x: Double, y: Double)] = [(x: 0, y: -0.26), (x: 0.24, y: 0.16), (x: -0.24, y: 0.16)]
    private static let square: [(x: Double, y: Double)] = [(x: 0, y: -0.2), (x: 0.2, y: -0.2), (x: 0.2, y: 0.2),
                                                           (x: -0.2, y: 0.2), (x: -0.2, y: -0.2)]

    private static func shapePoint(_ shape: Int, _ f: Double) -> (x: Double, y: Double) {
        switch shape {
        case 0:
            let a = -Double.pi / 2 + f * 2 * .pi
            return (x: Foundation.cos(a) * 0.24, y: Foundation.sin(a) * 0.24)
        case 1:
            return polygonPoint(triangle, f)
        default:
            return polygonPoint(square, f)
        }
    }

    static func morph(_ size: Double, _ t: Double, _ o: VelaOrbOpts) -> VelaOrbFrame {
        let shapes = 3
        let hold = 1.4
        let morphTime = 0.9
        let segment = hold + morphTime
        let tc = t.truncatingRemainder(dividingBy: segment * Double(shapes))
        let held: Int
        if let shape = o["shape"], shape >= 0, shape < Double(shapes) {
            held = Int(shape)
        } else {
            held = -1
        }
        let k = held >= 0 ? held : Int(Foundation.floor(tc / segment))
        let local = held >= 0 ? t.truncatingRemainder(dividingBy: segment) : tc - Double(k) * segment
        let m = held >= 0 ? 0 : (local > hold ? smoothE((local - hold) / morphTime) : 0)
        let spread = o["spread"] ?? 1
        let next = held >= 0 ? k : (k + 1) % shapes
        let samples = 160
        var pts: [(x: Double, y: Double)] = []
        for i in 0..<samples {
            let f = Double(i) / Double(samples)
            let a = shapePoint(k, f)
            let b = shapePoint(next, f)
            pts.append((x: (a.x + (b.x - a.x) * m) * spread, y: (a.y + (b.y - a.y) * m) * spread))
        }
        var lengths: [Double] = []
        var total = 0.0
        for i in 0..<samples {
            let a = pts[i]
            let b = pts[(i + 1) % samples]
            let l = hypot(b.x - a.x, b.y - a.y)
            lengths.append(l)
            total += l
        }
        let n = max(6, Int((34 * (o["iconD"] ?? 1)).rounded()))
        let re = (o["rDot"] ?? 0.021) * 1.35 * spread
        let pulse = 1 + 0.02 * Foundation.sin(local * 3.1)
        let center = size / 2
        var dots: [VelaOrbDot] = []
        var seg = 0
        var acc = 0.0
        for k2 in 0..<n {
            let target = Double(k2) / Double(n) * total
            while acc + lengths[seg] < target && seg < samples - 1 {
                acc += lengths[seg]
                seg += 1
            }
            let a = pts[seg]
            let b = pts[(seg + 1) % samples]
            let f = lengths[seg] > 0 ? min(1, (target - acc) / lengths[seg]) : 0
            let x = (a.x + (b.x - a.x) * f) * pulse
            let y = (a.y + (b.y - a.y) * f) * pulse
            dots.append(VelaOrbDot(x: center + x * size, y: center + y * size, z: 0, r: max(0.35, re * size), white: 0.1))
        }
        return finalize(dots, [], o["rMin"])
    }
}

// MARK: - Profile und Größen-Presets (aus dem Original)

private enum VelaOrbPresets {
    struct Preset {
        let speed: Double
        let count: Double
        let size: Double
        var extra: VelaOrbOpts = [:]
    }

    struct Resolved {
        let mode: VelaOrbMode
        let speed: Double
        let opts: VelaOrbOpts
    }

    static func base(_ mode: VelaOrbMode) -> VelaOrbOpts {
        switch mode {
        case .globe:
            return ["latRings": 17, "lonDensity": 44, "rBase": 0.6, "rDepth": 1.7, "rBoost": 1, "inkFar": 0.62,
                    "inkSpan": 0.54, "rsPow": 0.6, "rMin": 0.3]
        case .orbits:
            return ["orbitN": 12, "ghostN": 40, "ghostR": 0.9, "ghostA": 0.5, "particles": 3, "partR": 1.2,
                    "partRDepth": 1.6, "rsPow": 0.6, "rMin": 0.3]
        case .rubik:
            return ["latRings": 15, "lonDensity": 40, "moveCount": 14, "rBase": 0.6, "rDepth": 1.7, "rActive": 0.3,
                    "inkFar": 0.62, "inkSpan": 0.54, "rsPow": 0.6, "rMin": 0.3]
        case .wave:
            return ["rings": 15, "lonDensity": 40, "rBase": 0.6, "rDepth": 1.7, "rsPow": 0.6, "rMin": 0.3]
        case .web:
            return ["nodeN": 30, "thr": 0.72, "signals": 5, "nodeR": 1.4, "nodeRDepth": 1.8, "lineW": 0.8,
                    "rsPow": 0.6, "rMin": 0.3]
        case .braid:
            return ["strandN": 52, "turns": 3, "ghostN": 150, "rBase": 1.2, "rDepth": 1.8, "rsPow": 0.6, "rMin": 0.3]
        case .ribbon:
            return ["lanes": 5, "segs": 88, "ghostN": 150, "rBase": 1.1, "rDepth": 1.7, "rsPow": 0.6, "rMin": 0.3]
        case .ring:
            return ["lanes": 5, "segs": 88, "ghostN": 0, "faceOn": 1, "rBase": 1.1, "rDepth": 1.7, "rsPow": 0.6, "rMin": 0.3]
        case .morph:
            return ["rDot": 0.021, "iconD": 1, "rMin": 0.25]
        }
    }

    // swiftlint:disable:next cyclomatic_complexity
    static func preset(_ mode: VelaOrbMode, _ size: VelaOrbSize) -> Preset {
        switch (mode, size) {
        case (.orbits, .avatar): return Preset(speed: 1.885, count: 1, size: 1)
        case (.orbits, .compact): return Preset(speed: 2.9072, count: 0.4251, size: 1.6849)
        case (.orbits, .inline): return Preset(speed: 3.9, count: 0.238, size: 2.4)
        case (.globe, .avatar): return Preset(speed: 2.015, count: 0.42, size: 1.15, extra: ["scanMul": 4.08, "dimBase": 0.45])
        case (.globe, .compact): return Preset(speed: 2.3803, count: 0.1839, size: 1.4769, extra: ["scanMul": 4.2301, "dimBase": 0.45])
        case (.globe, .inline): return Preset(speed: 2.665, count: 0.105, size: 1.75, extra: ["scanMul": 4.335, "dimBase": 0.45])
        case (.rubik, .avatar): return Preset(speed: 1.82, count: 0.35, size: 1.05)
        case (.rubik, .compact): return Preset(speed: 1.8964, count: 0.1537, size: 1.4951)
        case (.rubik, .inline): return Preset(speed: 1.95, count: 0.088, size: 1.9)
        case (.wave, .avatar): return Preset(speed: 4.388, count: 0.341, size: 1)
        case (.wave, .compact): return Preset(speed: 4.1512, count: 0.169, size: 1.3232)
        case (.wave, .inline): return Preset(speed: 3.998, count: 0.105, size: 1.6)
        case (.web, .avatar): return Preset(speed: 3.315, count: 1.35, size: 0.95)
        case (.web, .compact): return Preset(speed: 5.0104, count: 0.4942, size: 1.2571)
        case (.web, .inline): return Preset(speed: 6.63, count: 0.25, size: 1.52)
        case (.braid, .avatar): return Preset(speed: 1.625, count: 0.5, size: 1)
        case (.braid, .compact): return Preset(speed: 2.2234, count: 0.2056, size: 1.2011)
        case (.braid, .inline): return Preset(speed: 2.75, count: 0.1125, size: 1.36)
        case (.ribbon, .avatar): return Preset(speed: 2.34, count: 0.25, size: 0.85, extra: ["spin": 0, "bandMul": 3.9, "wobMul": 1])
        case (.ribbon, .compact): return Preset(speed: 2.7776, count: 0.0969, size: 0.9766, extra: ["spin": 0, "bandMul": 4.49, "wobMul": 1])
        case (.ribbon, .inline): return Preset(speed: 3.12, count: 0.051, size: 1.073, extra: ["spin": 0, "bandMul": 4.94, "wobMul": 1])
        case (.ring, .avatar): return Preset(speed: 3.24, count: 0.25, size: 0.956, extra: ["spin": 0, "bandMul": 3.627, "wobMul": 0.368])
        case (.ring, .compact): return Preset(speed: 3.5517, count: 0.0678, size: 1.31, extra: ["spin": 0, "bandMul": 3.8265, "wobMul": 0.4751])
        case (.ring, .inline): return Preset(speed: 3.78, count: 0.028, size: 1.622, extra: ["spin": 0, "bandMul": 3.968, "wobMul": 0.565])
        case (.morph, .avatar): return Preset(speed: 2.405, count: 0.702, size: 0.395, extra: ["spread": 1.45])
        case (.morph, .compact): return Preset(speed: 2.2057, count: 0.5937, size: 0.6916, extra: ["spread": 1.45])
        case (.morph, .inline): return Preset(speed: 2.08, count: 0.53, size: 1.011, extra: ["spread": 1.45])
        }
    }

    private static let countPairs: [(a: String, b: String)] = [(a: "latRings", b: "lonDensity"), (a: "rings", b: "lonDensity"),
                                                              (a: "lanes", b: "segs")]
    private static let countKeys = ["orbitN", "ghostN", "nodeN", "strandN", "signals"]
    private static let radiusKeys = ["rBase", "rDepth", "rActive", "rDot", "ghostR", "partR", "partRDepth", "nodeR", "nodeRDepth"]

    /// Wie `scaleCounts`: Rasterpaare mit √scale, Einzelzahlen mit scale, Symbol-Dichte mit scale.
    private static func scaleCounts(_ opts: VelaOrbOpts, _ scale: Double) -> VelaOrbOpts {
        var out = opts
        var done = Set<String>()
        let rt = scale.squareRoot()
        for pair in countPairs {
            if let va = out[pair.a], let vb = out[pair.b], !done.contains(pair.a), !done.contains(pair.b) {
                out[pair.a] = max(2, (va * rt).rounded())
                out[pair.b] = max(2, (vb * rt).rounded())
                done.insert(pair.a)
                done.insert(pair.b)
            }
        }
        for key in countKeys {
            if let v = out[key], v != 0, !done.contains(key) { out[key] = max(1, (v * scale).rounded()) }
        }
        if let v = out["iconD"] { out["iconD"] = max(0.02, v * scale) }
        return out
    }

    private static func scaleRadii(_ opts: VelaOrbOpts, _ scale: Double) -> VelaOrbOpts {
        var out = opts
        for key in radiusKeys {
            if let v = out[key] { out[key] = v * scale }
        }
        out["rSizeMul"] = (out["rSizeMul"] ?? 1) * scale
        return out
    }

    static func resolve(_ mode: VelaOrbMode, _ size: VelaOrbSize) -> Resolved {
        let preset = preset(mode, size)
        var opts = base(mode)
        if preset.count != 1 { opts = scaleCounts(opts, preset.count) }
        if preset.size != 1 { opts = scaleRadii(opts, preset.size) }
        opts.merge(preset.extra) { _, new in new }
        return Resolved(mode: mode, speed: preset.speed, opts: opts)
    }
}

#Preview {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 24) {
        ForEach(VelaOrbState.allCases, id: \.self) { state in
            VStack(spacing: 8) {
                VelaOrb(state: state)
                Text(state.rawValue).font(VelaFont.caption).foregroundStyle(VelaColor.textSecondary)
            }
        }
    }
    .padding()
    .background(VelaColor.bgBase)
}
