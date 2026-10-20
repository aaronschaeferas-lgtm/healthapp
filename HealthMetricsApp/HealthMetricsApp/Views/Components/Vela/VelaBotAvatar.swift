import SwiftUI
import UIKit

// AyriAI als Bot-Avatar: SwiftUI-Portierung des Typs „ghost“ aus bot-avatars 0.2.2 (libraries.dev/bots).
// Das Bewegungs-Rig (Blick, Blinzeln, Sprung mit Drehung, Hüpfen beim Arbeiten, Nicken im Schlaf, Atmen) ist 1:1
// übernommen; der Körper wird als aufgeblasene Scheibe aus 17 Schichten mit der Schattierung „smooth“ gezeichnet
// (das Plüsch-Fell des Originals ist nicht portiert). Mit „Bewegung reduzieren“ steht die Ruhepose des Zustands.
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

/// Zustände des Avatars.
enum VelaBotState: Int {
    /// Schaut sich um, blinzelt, springt ab und zu mit einer Drehung.
    case idle = 0
    /// Hüpft (jeder dritte Sprung mit Drehung) und lacht ab und zu.
    case working = 1
    /// Kopf gesenkt, Lider zu, langsames Atmen, gelegentliches Nicken.
    case sleeping = 2

    var accessibilityText: String {
        switch self {
        case .idle: return "AyriAI"
        case .working: return "AyriAI arbeitet"
        case .sleeping: return "AyriAI schläft"
        }
    }
}

/// AyriAI-Avatar (Ghost). Die Zeichenfläche ist 1,5 × `size`, damit Sprünge Platz haben. Tippen lässt ihn hüpfen.
struct VelaBotAvatar: View {
    var state: VelaBotState
    var size: CGFloat
    var interactive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rig: VelaBotRig

    init(state: VelaBotState = .idle, size: CGFloat = 64, seed: Double = 0.37, interactive: Bool = true) {
        self.state = state
        self.size = size
        self.interactive = interactive
        _rig = State(initialValue: VelaBotRig(seed: seed, state: state))
    }

    var body: some View {
        let model = rig
        let still = reduceMotion
        let current = state
        let dimension = size
        TimelineView(.animation(paused: still)) { context in
            Canvas { graphics, canvas in
                let pose = still ? VelaBotPose.rest(current) : model.advance(to: context.date, state: current)
                VelaBotRenderer.draw(pose, size: dimension, canvas: canvas, in: &graphics)
            }
        }
        .frame(width: size * 1.5, height: size * 1.5)
        .contentShape(Rectangle())
        .onTapGesture {
            guard interactive, !still else { return }
            model.poke()
            Feedback.play(.tick)
        }
        .accessibilityElement()
        .accessibilityLabel(state.accessibilityText)
        .accessibilityAddTraits(.isImage)
    }
}

// MARK: - Pose

struct VelaBotPose {
    var yaw = 0.0
    var pitch = 0.0
    var roll = 0.0
    var x = 0.0
    var y = 0.0
    var sx = 1.0
    var sy = 1.0
    var eyeOpen = 1.0
    var blink = 0.0
    var lookX = 0.0
    var lookY = 0.0
    var breath = 0.0
    var laugh = 0.0
    /// Gewichte der Zustände (idle, working, sleeping) während des Übergangs.
    var w: [Double] = [1, 0, 0]

    fileprivate struct Rest {
        let pitch: Double
        let roll: Double
        let y: Double
        let lookX: Double
        let lookY: Double
    }

    fileprivate static func restValues(_ state: VelaBotState) -> Rest {
        switch state {
        case .idle: return Rest(pitch: 0, roll: 0, y: 0, lookX: 0, lookY: 0)
        case .working: return Rest(pitch: 5 * VelaBotRig.deg, roll: 0, y: 0, lookX: 0, lookY: 0)
        case .sleeping: return Rest(pitch: -16 * VelaBotRig.deg, roll: 6 * VelaBotRig.deg, y: 3, lookX: 0, lookY: 1)
        }
    }

    /// Ruhepose eines Zustands (reduzierte Bewegung).
    static func rest(_ state: VelaBotState) -> VelaBotPose {
        let rest = restValues(state)
        var pose = VelaBotPose()
        pose.pitch = rest.pitch
        pose.roll = rest.roll
        pose.y = rest.y
        pose.lookX = rest.lookX
        pose.lookY = rest.lookY
        pose.w = [0, 0, 0]
        pose.w[state.rawValue] = 1
        return pose
    }
}

// MARK: - Rig (Port)

/// Zufall wie im Original (deterministisch je `seed`).
private struct VelaBotRandom {
    private var n: UInt32

    init(seed: Double) {
        let start = UInt32(truncatingIfNeeded: Int(seed * 1_000_000) + 1)
        let mixed = start &* 2_654_435_761
        n = mixed == 0 ? 1 : mixed
    }

    mutating func next() -> Double {
        n = n &+ 1_831_565_813
        var o = n
        o = (o ^ (o >> 15)) &* (o | 1)
        o ^= o &+ ((o ^ (o >> 7)) &* (o | 61))
        return Double(o ^ (o >> 14)) / 4_294_967_296
    }
}

/// Ereignis mit Dauer und Fortschritt `p` (−1 = inaktiv).
private struct VelaBotEvent {
    var duration: Double
    var p = -1.0

    var active: Bool { p >= 0 }

    mutating func fire() { p = 0 }

    mutating func update(_ dt: Double) {
        guard p >= 0 else { return }
        p += dt / duration
        if p >= 1 { p = -1 }
    }
}

/// Kanal, der ab und zu ein neues Ziel wählt; Kopf als gedämpfte Feder, Augen mit exponentieller Annäherung.
private struct VelaBotChannel {
    var amp: Double
    var holdMin: Double
    var holdMax: Double
    var rate: Double
    let spring: Bool
    var value = 0.0
    var vel = 0.0
    var target = 0.0
    var next = 0.0

    init(amp: Double, holdMin: Double, holdMax: Double, rate: Double, spring: Bool = false) {
        self.amp = amp
        self.holdMin = holdMin
        self.holdMax = holdMax
        self.rate = rate
        self.spring = spring
    }

    mutating func update(_ now: Double, _ dt: Double, _ random: inout VelaBotRandom) {
        if now >= next {
            target = (random.next() * 2 - 1) * amp
            next = now + holdMin + random.next() * (holdMax - holdMin)
        }
        if spring {
            let s = rate * 1.6
            let damping = 0.9
            vel += (s * s * (target - value) - 2 * damping * s * vel) * dt
            value += vel * dt
        } else {
            value = VelaBotRig.approach(value, target, rate, dt)
        }
    }

    mutating func aim(_ v: Double) {
        target = v
        next = .infinity
    }

    mutating func set(_ amp: Double, _ holdMin: Double, _ holdMax: Double, _ rate: Double) {
        self.amp = amp
        self.holdMin = holdMin
        self.holdMax = holdMax
        self.rate = rate
        next = 0
    }
}

final class VelaBotRig {
    static let deg = Double.pi / 180
    private static let tau = Double.pi * 2

    // Sprung (Standardwerte des Originals; alle Übergänge „pulse“).
    private static let jumpHeight = 26.0
    private static let jumpTime = 0.68
    private static let jumpStretch = 1.0
    private static let jumpSquash = 1.15
    private static let squashTime = 0.37
    private static let groundTime = 0.11
    private static let riseTime = 0.33
    private static let clickSquashTime = 0.24
    private static let jumpSpin = 1.0
    private static let jumpLean = 6.0
    private static let jumpEvery = 8.0
    private static let pulseLead = 2.0 / 7.0

    private static let gazeYaw = 35 * deg
    private static let gazePitch = 14 * deg
    private static let gazeRoll = 3.2 * deg

    private var random: VelaBotRandom
    private(set) var pose = VelaBotPose()
    private var state: VelaBotState = .idle
    private var t = 0.0
    private var lastDate: Date?
    private var wFrom: [Double] = [1, 0, 0]
    private var tr = 1.0
    private var trDuration = 1.2
    private var blink = VelaBotEvent(duration: 0.17)
    private var blinkAgain = false
    private var dart = VelaBotEvent(duration: 0.12)
    private var dartX = 0.0
    private var dartY = 0.0
    private var flip = VelaBotEvent(duration: 1)
    private var flipPoked = false
    private var flipSide = 1.0
    private var nod = VelaBotEvent(duration: 1.7)
    private var hopPhase = 0.0
    private var hopCount = 0
    private var hopGain = 0.0
    private var laughEvent = VelaBotEvent(duration: 0.8)
    private var prevYaw = 0.0
    private var jelly = 0.0
    private var jellyV = 0.0
    private var gazeLead = 0.0
    private var gazeDir: (x: Double, y: Double) = (x: 0, y: 0)
    private var gazeAt = 0.0
    private var breathPhase = 0.0
    private var baseYaw = 0.0
    private var blinkAt = 0.0
    private var flipAt = 0.0
    private var nodAt = 0.0
    private var dartAt = 0.0
    private var laughAt = 0.0
    private var yawW = VelaBotChannel(amp: 36 * deg, holdMin: 1.1, holdMax: 2.6, rate: 3, spring: true)
    private var pitchW = VelaBotChannel(amp: 10 * deg, holdMin: 1.1, holdMax: 2.6, rate: 2.6, spring: true)
    private var rollW = VelaBotChannel(amp: 5 * deg, holdMin: 1.6, holdMax: 3.2, rate: 2, spring: true)
    private var lookXW = VelaBotChannel(amp: 3.6, holdMin: 0.5, holdMax: 2, rate: 14)
    private var lookYW = VelaBotChannel(amp: 2.4, holdMin: 0.5, holdMax: 2, rate: 14)

    init(seed: Double, state initial: VelaBotState) {
        random = VelaBotRandom(seed: seed)
        flip.duration = Self.jumpDuration(poked: false)
        t = random.next() * 10
        hopPhase = random.next()
        breathPhase = random.next()
        blinkAt = t + 1 + random.next() * 3
        flipAt = nextFlip(t, 1)
        nodAt = t + 3 + random.next() * 4
        dartAt = t + 1 + random.next() * 2
        laughAt = t + 0.6 + random.next() * 1.5
        setState(initial, force: true)
    }

    // MARK: Helfer (aus dem Original)

    static func approach(_ value: Double, _ target: Double, _ rate: Double, _ dt: Double) -> Double {
        value + (target - value) * (1 - exp(-rate * dt))
    }

    private static func easeInOutCubic(_ x: Double) -> Double {
        x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
    }

    private static func easeCos(_ x: Double) -> Double { 0.5 - 0.5 * cos(Double.pi * x) }

    /// Landung: Bump um 0 bzw. 1.
    private static func bump(_ x: Double) -> Double {
        exp(-pow(min(abs(x), abs(x - 1)) / 0.11, 2))
    }

    /// Aufrichten nach dem Bodenkontakt („pulse“).
    private static func rise(_ x: Double) -> Double {
        if x <= 0 { return 1 }
        if x >= 1 { return 0 }
        let o = 4.2 * x
        return (1 + o) * exp(-o) - x * x * x * 0.078
    }

    /// Stauchung beim Aufsetzen („pulse“).
    private static func squashCurve(_ x: Double) -> Double {
        if x <= 0 || x >= 1 { return 0 }
        let a = 7 * x
        let o = a * a * exp(2 - a) / 4
        let s = x > 0.85 ? 1 - (x - 0.85) / 0.15 : 1
        return o * s * s * (3 - 2 * s)
    }

    private static func ground(_ x: Double) -> Double { 1 + 0.25 * squashCurve(x) }

    private static func squashLead(poked: Bool) -> Double { poked ? clickSquashTime : 0.2 * jumpTime }

    private static func jumpDuration(poked: Bool) -> Double {
        squashLead(poked: poked) + jumpTime + pulseLead * (poked ? clickSquashTime : squashTime) + groundTime + riseTime + 0.05
    }

    private func nextFlip(_ now: Double, _ factor: Double) -> Double {
        now + Self.jumpEvery * factor * (0.625 + random.next() * 0.75)
    }

    private func nextGaze() -> (x: Double, y: Double) {
        if gazeDir.x != 0 || gazeDir.y != 0 {
            let e = random.next()
            if e < 0.66 { return (x: -gazeDir.x, y: -gazeDir.y) }
            if e < 0.85 { return (x: -gazeDir.x, y: gazeDir.y) }
            return (x: 0, y: 0)
        }
        let corners: [(x: Double, y: Double)] = [(x: 1, y: -1), (x: -1, y: 1), (x: -1, y: -1), (x: 1, y: 1)]
        return corners[min(corners.count - 1, Int(random.next() * Double(corners.count)))]
    }

    // MARK: Steuerung

    func setState(_ next: VelaBotState, force: Bool = false) {
        guard next != state || force else { return }
        let previous = state
        state = next
        if force {
            pose.w = [0, 0, 0]
            pose.w[next.rawValue] = 1
            tr = 1
        } else {
            wFrom = pose.w
            tr = 0
            if previous == .sleeping {
                trDuration = 1
            } else {
                switch next {
                case .idle: trDuration = 1.2
                case .working: trDuration = 0.7
                case .sleeping: trDuration = 1.4
                }
            }
        }
        let deg = Self.deg
        switch next {
        case .idle:
            yawW.set(Self.gazeYaw, 2.6, 5.4, 2)
            pitchW.set(Self.gazePitch, 2.8, 5.8, 1.8)
            rollW.set(Self.gazeRoll, 3.4, 6.6, 1.5)
            gazeAt = 0
            gazeDir = (x: 0, y: 0)
            lookXW.set(3.6, 0.6, 2.2, 13)
            lookYW.set(2.4, 0.6, 2.2, 13)
            flipAt = nextFlip(t, 0.6)
        case .working:
            yawW.set(16 * deg, 0.9, 1.8, 4)
            pitchW.set(3 * deg, 1.2, 2.4, 3)
            rollW.set(0, 1, 2, 3)
            lookXW.set(2, 0.5, 1.2, 12)
            lookYW.set(1, 0.5, 1.2, 12)
            hopPhase = 0
            hopCount = 0
            laughAt = t + 0.5 + random.next() * 1.2
        case .sleeping:
            yawW.set(7 * deg, 3, 6, 0.7)
            pitchW.set(3 * deg, 3, 6, 0.7)
            rollW.set(2 * deg, 3, 6, 0.6)
            lookXW.set(0, 2, 4, 2)
            lookYW.set(0, 2, 4, 2)
            nodAt = t + 2.5 + random.next() * 4
        }
    }

    /// Hüpfen mit ganzer Drehung, sofort (Tippen).
    func poke() {
        if flip.active && flip.p < 0.6 { return }
        flipPoked = true
        flip.duration = Self.jumpDuration(poked: true)
        flipSide = random.next() < 0.5 ? -1 : 1
        flip.fire()
        flipAt = nextFlip(t, 1.1)
    }

    /// Schritt bis `date`; liefert die Pose.
    func advance(to date: Date, state next: VelaBotState) -> VelaBotPose {
        setState(next)
        let dt = lastDate.map { max(0, date.timeIntervalSince($0)) } ?? 0
        lastDate = date
        update(min(dt, 0.1))
        return pose
    }

    // MARK: Schritt (Port von update)

    // swiftlint:disable:next function_body_length
    private func update(_ dtIn: Double) {
        let n = min(dtIn, 0.05)
        t += n
        let o = t
        let deg = Self.deg
        let tau = Self.tau

        if tr < 1 {
            tr = min(1, tr + n / trDuration)
            let eased = Self.easeCos(tr)
            for q in 0..<3 {
                let goal: Double = q == state.rawValue ? 1 : 0
                pose.w[q] = wFrom[q] + (goal - wFrom[q]) * eased
            }
        }
        let wIdle = pose.w[0]
        let wWork = pose.w[1]
        let wSleep = pose.w[2]

        var restPitch = 0.0
        var restRoll = 0.0
        var restY = 0.0
        var restLookX = 0.0
        var restLookY = 0.0
        for q in 0..<3 {
            let rest = VelaBotPose.restValues(VelaBotState(rawValue: q) ?? .idle)
            restPitch += rest.pitch * pose.w[q]
            restRoll += rest.roll * pose.w[q]
            restY += rest.y * pose.w[q]
            restLookX += rest.lookX * pose.w[q]
            restLookY += rest.lookY * pose.w[q]
        }

        if state == .idle && o >= gazeAt {
            let gaze = nextGaze()
            gazeDir = gaze
            let v = 0.84 + random.next() * 0.16
            yawW.aim(gaze.x * Self.gazeYaw * v)
            pitchW.aim(gaze.y * Self.gazePitch * v)
            rollW.aim(gaze.x * Self.gazeRoll * v)
            gazeAt = o + 2.6 + random.next() * (4.4 - 2.6)
        }
        yawW.update(o, n, &random)
        pitchW.update(o, n, &random)
        rollW.update(o, n, &random)
        lookXW.update(o, n, &random)
        lookYW.update(o, n, &random)

        baseYaw = Self.approach(baseYaw, yawW.value, 5, n)
        let headPitch = restPitch + pitchW.value
        let headRoll = restRoll + rollW.value
        let lookX = restLookX + lookXW.value
        let lookY = restLookY + lookYW.value

        var spinYaw = 0.0
        var lift = 0.0
        var sx = 1.0
        var sy = 1.0
        var nodPitch = 0.0
        var lean = 0.0
        var blinkAmount = 0.0
        var dartOffsetX = 0.0
        var dartOffsetY = 0.0
        var laughTarget = 0.0

        // Blinzeln
        if o >= blinkAt && !blink.active && wIdle + wWork > 0.5 {
            blink.fire()
            blinkAgain = !blinkAgain && random.next() < 0.22
            blinkAt = o + (blinkAgain ? 0.28 : 2.2 + random.next() * 2.6)
        }
        blink.update(n)
        if blink.active { blinkAmount = sin(Double.pi * blink.p) }

        // Augen huschen
        if o >= dartAt && !dart.active && wIdle + wWork > 0.5 {
            dart.fire()
            dartX = (random.next() * 2 - 1) * 4
            dartY = (random.next() * 2 - 1) * 2
            dart.duration = 0.25 + random.next() * 0.45
            dartAt = o + 1.2 + random.next() * 2.6
        }
        dart.update(n)
        if dart.active {
            let p = dart.p
            let q = p < 0.15 ? p / 0.15 : (p > 0.8 ? (1 - p) / 0.2 : 1)
            dartOffsetX += dartX * q * (wIdle + wWork)
            dartOffsetY += dartY * q * (wIdle + wWork)
        }

        // Sprung mit Drehung (idle alle ~8 s, oder durch Tippen)
        if state == .idle && o >= flipAt && !flip.active {
            flipPoked = false
            flip.duration = Self.jumpDuration(poked: false)
            flipSide = random.next() < 0.5 ? -1 : 1
            flip.fire()
            flipAt = nextFlip(o, 1)
        }
        flip.update(n)
        if flip.active {
            let lead = Self.squashLead(poked: flipPoked)
            let v = (flip.p * flip.duration - lead) / Self.jumpTime
            let air = min(1, max(0, v))
            let arc = sin(Double.pi * air)
            spinYaw += tau * Self.jumpSpin * Self.easeInOutCubic(air)
            lift -= Self.jumpHeight * arc
            let landed = (v - 1) * Self.jumpTime
            let squashDur = flipPoked ? Self.clickSquashTime : Self.squashTime
            let delay = Self.pulseLead * squashDur
            let afterGround = landed - delay - Self.groundTime
            let landing: Double
            if landed <= delay {
                landing = Self.squashCurve(landed / squashDur)
            } else if afterGround <= 0 {
                landing = Self.ground((landed - delay) / Self.groundTime)
            } else {
                landing = Self.rise(afterGround / Self.riseTime)
            }
            let crouch: Double
            if v < 0 {
                let w = max(0, 1 + v * Self.jumpTime / lead)
                crouch = flipPoked ? w * w * (3 - 2 * w) : Self.bump(w - 1)
            } else if landed > 0 {
                crouch = landing
            } else {
                crouch = v < 0.2 ? Self.bump(v) : 0
            }
            let squash = crouch * Self.jumpSquash
            sx += 0.16 * squash - 0.06 * arc * Self.jumpStretch
            sy += -0.18 * squash + 0.09 * arc * Self.jumpStretch
            lean += flipSide * Self.jumpLean * deg * arc
            laughTarget = max(laughTarget, arc)
        }

        // Hüpfen beim Arbeiten (jeder dritte Sprung mit Drehung)
        let settle = Self.groundTime + Self.riseTime
        if state == .working { hopGain = wWork }
        if hopGain > 0.02 && (state == .working || hopPhase > 0) {
            hopPhase += n / Self.jumpTime
            if hopPhase >= 1 {
                if state == .working {
                    hopPhase -= 1
                    hopCount += 1
                } else if (hopPhase - 1) * Self.jumpTime >= settle {
                    hopPhase = 0
                    hopGain = 0
                }
            }
            let gain = hopGain
            let q = min(1, hopPhase)
            let arc = sin(Double.pi * q)
            let spins = hopCount % 3 == 2
            lift -= (spins ? Self.jumpHeight : 18) * arc * gain
            let landed = state != .working && hopPhase > 1 ? (hopPhase - 1) * Self.jumpTime : -1
            let landing: Double
            if landed < 0 {
                landing = Self.bump(hopPhase)
            } else if landed < Self.groundTime {
                landing = Self.ground(landed / Self.groundTime)
            } else {
                landing = Self.rise((landed - Self.groundTime) / Self.riseTime)
            }
            sx += (0.16 * landing - 0.06 * arc) * gain
            sy += (-0.18 * landing + 0.09 * arc) * gain
            if spins {
                spinYaw += tau * Self.easeInOutCubic(q) * gain
                laughTarget = max(laughTarget, arc * gain)
            }
            lean += (hopCount % 2 == 0 ? 1 : -1) * 6 * deg * arc * gain
        }

        // Lachen beim Arbeiten
        if state == .working && o >= laughAt && !laughEvent.active {
            laughEvent.fire()
            laughEvent.duration = 0.6 + random.next() * 0.5
            laughAt = o + 1.6 + random.next() * 2.2
        }
        laughEvent.update(n)
        if laughEvent.active {
            let p = laughEvent.p
            laughTarget = max(laughTarget, p < 0.18 ? p / 0.18 : (p > 0.78 ? (1 - p) / 0.22 : 1))
        }

        // Nicken im Schlaf
        if state == .sleeping && o >= nodAt && !nod.active {
            nod.fire()
            nodAt = o + 4 + random.next() * 4
        }
        nod.update(n)
        if nod.active {
            let p = nod.p
            let q = p < 0.72 ? Self.easeInOutCubic(p / 0.72) : 1 - Self.easeInOutCubic((p - 0.72) / 0.28)
            nodPitch -= 13 * deg * q * wSleep
        }

        // Atmen
        breathPhase += n / (3.6 + 1.2 * wSleep)
        let breath = sin(breathPhase * tau)
        pose.breath = breath
        sx += breath * (0.008 + 0.014 * wSleep)
        sy += breath * (0.012 + 0.02 * wSleep)
        let bob = sin(o * tau / 3.4) * 2 * (1 - wSleep)

        pose.yaw = baseYaw + spinYaw
        var deltaYaw = baseYaw - prevYaw
        deltaYaw = ((deltaYaw + Double.pi).truncatingRemainder(dividingBy: tau) + tau).truncatingRemainder(dividingBy: tau) - Double.pi
        prevYaw = baseYaw
        let turnSpeed = n > 0 ? abs(deltaYaw) / n : 0
        let leadTarget = n > 0 ? max(-2.2, min(2.2, deltaYaw / n * 2.4)) : 0
        gazeLead = Self.approach(gazeLead, leadTarget, 9, n)
        let jellyTarget = min(0.22, 0.055 * turnSpeed)
        let stiffness = 16.0
        let damping = 0.45
        jellyV += (stiffness * stiffness * (jellyTarget - jelly) - 2 * damping * stiffness * jellyV) * n
        jelly += jellyV * n
        let wobble = max(-0.08, min(0.28, jelly)) * 0.6
        sx *= 1 + wobble
        sy *= 1 - 0.55 * wobble

        pose.pitch = headPitch + nodPitch
        pose.roll = headRoll + lean
        pose.x = 0
        pose.y = restY + lift + bob
        pose.sx = sx
        pose.sy = sy
        pose.eyeOpen = 1
        pose.laugh = Self.approach(pose.laugh, laughTarget, 30, n)
        pose.blink = blinkAmount
        pose.lookX = lookX + dartOffsetX + gazeLead
        pose.lookY = lookY + dartOffsetY
    }
}

// MARK: - Zeichnen

private enum VelaBotRenderer {
    /// Umriss „ghost“ in der 100×100-Box.
    static let ghostPath: Path = {
        var path = Path()
        path.move(to: CGPoint(x: 17, y: 50))
        path.addCurve(to: CGPoint(x: 50, y: 17), control1: CGPoint(x: 17, y: 31.78), control2: CGPoint(x: 31.78, y: 17))
        path.addCurve(to: CGPoint(x: 83, y: 50), control1: CGPoint(x: 68.22, y: 17), control2: CGPoint(x: 83, y: 31.78))
        path.addLine(to: CGPoint(x: 83, y: 81.5))
        path.addQuadCurve(to: CGPoint(x: 61, y: 81.5), control: CGPoint(x: 72, y: 93.5))
        path.addQuadCurve(to: CGPoint(x: 39, y: 81.5), control: CGPoint(x: 50, y: 93.5))
        path.addQuadCurve(to: CGPoint(x: 17, y: 81.5), control: CGPoint(x: 28, y: 93.5))
        path.closeSubpath()
        return path
    }()

    private static let layers = 17
    private static let halfDepth = 15 * 0.65
    private static let rimProfile = 1 - (1 - 0.9) * 0.5
    private static let faceY = 48.0
    private static let faceScale = 0.95
    /// Licht von oben links (300°).
    private static let lightX = sin(300 * Double.pi / 180)
    private static let lightY = -cos(300 * Double.pi / 180)

    /// Farbe je Schicht: hinten dunkler, ab der Mitte Körperfarbe (Schattierung „smooth“).
    private static let layerColors: [Color] = {
        func rgba(_ color: Color) -> (r: CGFloat, g: CGFloat, b: CGFloat) {
            var r: CGFloat = 0
            var g: CGFloat = 0
            var b: CGFloat = 0
            var a: CGFloat = 0
            UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
            return (r: r, g: g, b: b)
        }
        let far = rgba(VelaColor.botGhostFar)
        let base = rgba(VelaColor.botGhost)
        return (0..<layers).map { index in
            let d = Double(index) / Double(layers - 1)
            if d >= 0.5 { return VelaColor.botGhost }
            let f = CGFloat(d / 0.5)
            return Color(red: Double(far.r + (base.r - far.r) * f), green: Double(far.g + (base.g - far.g) * f),
                         blue: Double(far.b + (base.b - far.b) * f))
        }
    }()

    private static func profile(_ v: Double) -> Double {
        rimProfile + (1 - rimProfile) * sqrt(max(0, 1 - v * v))
    }

    private static func awayFromZero(_ v: Double) -> Double {
        abs(v) < 0.22 ? (v < 0 ? -0.22 : 0.22) : v
    }

    static func draw(_ pose: VelaBotPose, size: CGFloat, canvas: CGSize, in graphics: inout GraphicsContext) {
        let scale = Double(size) / 100
        let cosYaw = cos(pose.yaw)
        let sinYaw = sin(pose.yaw)
        let cosPitch = cos(pose.pitch)
        let sinPitch = sin(pose.pitch)
        let facing = cosYaw * cosPitch
        let sY = awayFromZero(cosYaw)
        let sP = awayFromZero(cosPitch)
        let cosRoll = cos(pose.roll)
        let sinRoll = sin(pose.roll)
        let cx = pose.sx * scale
        let cy = pose.sy * scale
        let anchor = 50 * (1 - pose.sy) * scale
        let body = CGAffineTransform(a: cosRoll * cx, b: sinRoll * cx, c: -sinRoll * cy, d: cosRoll * cy,
                                     tx: Double(canvas.width) / 2 + pose.x * scale - sinRoll * anchor,
                                     ty: Double(canvas.height) / 2 + 0.1 * Double(size) + pose.y * scale + cosRoll * anchor)

        var context = graphics
        context.concatenate(body)

        // Scheibe aus Schichten, von hinten nach vorn.
        let direction = facing >= 0 ? 1 : -1
        var silhouette = Path()
        for index in 0..<layers {
            let order = direction > 0 ? index : layers - 1 - index
            let v = -1 + 2 * Double(order) / Double(layers - 1)
            let a = profile(v)
            let oo = sY * a
            let xs = sinYaw * sinPitch * a
            let nt = sP * a
            let tx = v * sinYaw * halfDepth - 50 * oo
            let ty = -v * sY * sinPitch * halfDepth - 50 * xs - 50 * nt
            let slice = CGAffineTransform(a: oo, b: xs, c: 0, d: nt, tx: tx, ty: ty)
            let layer = ghostPath.applying(slice)
            context.fill(layer, with: .color(layerColors[index]))
            silhouette.addPath(layer)
        }

        // Schattierung „smooth“: weicher Schatten unten rechts, Glanz oben links.
        var shaded = context
        shaded.clip(to: silhouette)
        let spread = 1.55
        let shadowAlpha = min(1, 0.34 * 0.35)
        shaded.blendMode = .multiply
        shaded.fill(Path(CGRect(x: -120, y: -120, width: 240, height: 240)), with: .radialGradient(
            Gradient(stops: [
                .init(color: .black.opacity(shadowAlpha), location: 0),
                .init(color: .black.opacity(shadowAlpha * 0.35), location: 0.5),
                .init(color: .clear, location: 1)
            ]),
            center: CGPoint(x: -lightX * 45, y: -lightY * 45), startRadius: 4 * spread, endRadius: 84 * spread))
        shaded.blendMode = .normal
        let highlightAlpha = min(1, 0.22 * 1.3)
        shaded.fill(Path(CGRect(x: -120, y: -120, width: 240, height: 240)), with: .radialGradient(
            Gradient(stops: [
                .init(color: .white.opacity(highlightAlpha), location: 0),
                .init(color: .white.opacity(highlightAlpha * 0.23), location: 0.6),
                .init(color: .clear, location: 1)
            ]),
            center: CGPoint(x: lightX * 37, y: lightY * 37), startRadius: 0, endRadius: 62 * spread))

        // Gesicht auf der Vorderseite.
        guard facing > -0.2 else { return }
        let front = profile(Double(direction))
        let gx = sY * front
        let nx = sinYaw * sinPitch * front
        let dy = sP * front
        let frontSlice = CGAffineTransform(a: gx, b: nx, c: 0, d: dy,
                                           tx: Double(direction) * sinYaw * halfDepth - 50 * gx,
                                           ty: -Double(direction) * sY * sinPitch * halfDepth - 50 * nx - 50 * dy)
        var face = context
        face.clip(to: ghostPath.applying(frontSlice))
        face.translateBy(x: 0, y: faceY - 50)
        face.scaleBy(x: faceScale, y: faceScale)
        drawEyes(pose, in: &face)
    }

    /// Projektion eines Gesichtspunkts auf eine Kugel (r 30), wie im Original.
    private static func project(_ x: Double, _ y: Double, yaw: Double, pitch: Double)
        -> (x: Double, y: Double, sx: Double, sy: Double, z: Double) {
        let radius = 30.0
        let a = asin(max(-1, min(1, x / radius))) + yaw
        let e = asin(max(-1, min(1, -y / radius))) + pitch
        let r = cos(e)
        return (x: radius * sin(a) * r, y: -radius * sin(e), sx: cos(a), sy: r, z: cos(a) * r)
    }

    private static func eyeStroke(width e: Double, endY z: Double, controlY b: Double) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: -e, y: z))
        for step in 1...8 {
            let f = Double(step) / 8
            let g = 1 - f
            path.addLine(to: CGPoint(x: g * g * -e + f * f * e, y: (g * g + f * f) * z + 2 * g * f * b))
        }
        return path
    }

    private static func drawEyes(_ pose: VelaBotPose, in context: inout GraphicsContext) {
        let wIdle = pose.w[0]
        let wWork = pose.w[1]
        let wSleep = pose.w[2]
        let spacing = 12.5
        let eyeY = 1.0
        func dead(_ s: Double, _ o: Double) -> Double { abs(s) <= o ? 0 : (s < 0 ? -1 : 1) * (abs(s) - o) / (1 - o) }
        func clamp1(_ s: Double) -> Double { max(-1, min(1, s)) }
        let tiltUp = dead(clamp1(-pose.pitch / 0.26 - pose.lookY / 7), 0.34)
        let side = abs(dead(clamp1(pose.lookX / 4.5), 0.4))
        let tall = max(0.3, 1 + 0.55 * tiltUp - 0.1 * side)
        let wide = 1 - 0.05 * tiltUp + 0.12 * side
        let open = wIdle + wWork * (1 - pose.laugh)
        let laughing = wWork * pose.laugh
        let air = max(0, -pose.y) / 26
        let breath = 0.5 + 0.5 * pose.breath
        for sideSign in [-1.0, 1.0] {
            let lid = max(0, min(1, pose.eyeOpen * (1 - pose.blink)))
            let w = open * lid
            let c = open * (1 - lid)
            let l = laughing
            let s = wSleep
            let halfWidth = w * 0.01 + c * 5.4 + l * 6.2 + s * 6
            let endY = w * 1.1 * tall + c * 0.6 + l * (2.2 - air * 1.5) + s * (-1.4 + breath)
            let controlY = w * -3.3 * tall + c * 0.6 + l * (-11.4 - 4 * air) + s * (5.4 + 2 * breath)
            let lineWidth = w * 6.3 * 2 * wide + c * 2.8 + l * 4.4 + s * 4
            let offsetX = pose.lookX * (w + 0.5 * (c + l))
            let offsetY = pose.lookY * (w + 0.5 * c)
            let p = project(sideSign * spacing + offsetX, eyeY + offsetY, yaw: pose.yaw, pitch: pose.pitch)
            guard p.z > 0.02, lineWidth > 0.01 else { continue }
            var eye = context
            eye.opacity = min(1, p.z * 5)
            eye.translateBy(x: p.x, y: p.y)
            eye.scaleBy(x: max(0.02, p.sx), y: max(0.02, p.sy))
            eye.stroke(eyeStroke(width: halfWidth, endY: endY, controlY: controlY), with: .color(VelaColor.botInk),
                       style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        }
    }
}
