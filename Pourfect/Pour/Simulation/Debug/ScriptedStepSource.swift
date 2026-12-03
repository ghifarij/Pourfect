//
//  ScriptedStepSource.swift
//  Pourfect
//
//  Scripted reference pours that drive the simulation without the input side. They follow
//  real technique and become the reference pours for pattern recognition, so keep them
//  faithful:
//
//   1. High pour (10 cm, ~8 mL/s, floatFraction 0.05) into the middle of the espresso while
//      the cup is tilted ~30° toward the pitcher, until the cup is about half full.
//   2. Level the cup gradually while dropping the pitcher close to the surface
//      (1.5 cm, 10–14 mL/s, floatFraction 0.9): white appears and spreads.
//   3. The pattern moves: a list of `ScriptedMove`s (push, wiggle, pause, drawn line, cut…).
//   4. The cut-through: lift to ~6 cm, thin to ~4 mL/s, draw through at ~1.5 cup radii/s.
//
//  Cup space: the pitcher sits at the bottom of the screen (−y, near the user), so the
//  stream pushes toward +y and the cut runs from −y to +y.
//

import simd

nonisolated enum ScriptedPattern: String, CaseIterable, Sendable, Identifiable {
    case monksHead
    case heart
    case rippleHeart
    case simpleTulip
    case wingedHeart
    case rosetta
    case threeLayerTulip
    case fiveLayerTulip
    case stackedHearts
    case basicSwan

    var id: String { rawValue }

    var title: String {
        switch self {
        case .monksHead: "Monk's head"
        case .heart: "Heart"
        case .rippleHeart: "Ripple heart"
        case .simpleTulip: "Simple tulip"
        case .wingedHeart: "Winged heart"
        case .rosetta: "Rosetta"
        case .threeLayerTulip: "3-layer tulip"
        case .fiveLayerTulip: "5-layer tulip"
        case .stackedHearts: "Stacked hearts"
        case .basicSwan: "Basic swan"
        }
    }
}

/// The pitcher hand at one instant.
nonisolated struct PitcherHand: Sendable, Equatable {
    var pouring: Bool
    var impact: SIMD2<Float>
    var flowRate: Float       // mL/s
    var height: Float         // m
    var streamRadius: Float   // cup radii
    var floatFraction: Float
    var sinkStrength: Float
    /// Cup tilt toward the pitcher (−y), degrees.
    var cupTilt: Float
}

/// One move of the low (drawing) phase.
nonisolated struct ScriptedMove: Sendable {
    nonisolated enum Kind: Sendable {
        /// Low pour held in place: foam pushes out forward from the stream.
        case push(at: SIMD2<Float>)
        /// Low pour swinging side to side (along x) while the hand drifts by `retreat` (cup radii/s).
        /// Amplitude goes from `startAmplitude` to `endAmplitude`, eased in over `rampIn` seconds.
        case wiggle(start: SIMD2<Float>, retreat: SIMD2<Float>, startAmplitude: Float, endAmplitude: Float,
                    hertz: Float, rampIn: Float, endFlow: Float)
        /// The stream stops (pitcher tips back a little) while the hand moves to `at`.
        case pause(at: SIMD2<Float>)
        /// A thin low pour drawn along a polyline at constant speed (a swan's neck).
        case line([SIMD2<Float>], streamRadius: Float)
        /// The cut-through: lift, thin the stream and draw straight from `from` to `to`.
        case cut(from: SIMD2<Float>, to: SIMD2<Float>)
        /// Lift straight up and stop (monk's head).
        case liftOff(at: SIMD2<Float>)
    }

    var kind: Kind
    var duration: Double
    /// Flow at the start of the move (mL/s).
    var flow: Float

    static func push(at p: SIMD2<Float>, for duration: Double, flow: Float) -> ScriptedMove {
        ScriptedMove(kind: .push(at: p), duration: duration, flow: flow)
    }

    static func wiggle(from start: SIMD2<Float>, retreat: SIMD2<Float>, amplitude: (Float, Float),
                       hertz: Float = 4, rampIn: Float = 0.3, for duration: Double,
                       flow: (Float, Float)) -> ScriptedMove {
        ScriptedMove(kind: .wiggle(start: start, retreat: retreat, startAmplitude: amplitude.0, endAmplitude: amplitude.1,
                               hertz: hertz, rampIn: rampIn, endFlow: flow.1),
                 duration: duration, flow: flow.0)
    }

    static func pause(at p: SIMD2<Float>, for duration: Double) -> ScriptedMove {
        ScriptedMove(kind: .pause(at: p), duration: duration, flow: 0)
    }

    static func line(_ points: [SIMD2<Float>], for duration: Double, flow: Float, streamRadius: Float = 0.05) -> ScriptedMove {
        ScriptedMove(kind: .line(points, streamRadius: streamRadius), duration: duration, flow: flow)
    }

    /// The cut takes the lift transition plus the distance at `ScriptedPour.cutSpeed`.
    static func cut(from: SIMD2<Float>, to: SIMD2<Float>, flow: Float) -> ScriptedMove {
        let duration = 0.5 * ScriptedPour.lift + Double(simd_distance(from, to) / ScriptedPour.cutSpeed)
        return ScriptedMove(kind: .cut(from: from, to: to), duration: duration, flow: flow)
    }

    static func liftOff(at p: SIMD2<Float>, flow: Float) -> ScriptedMove {
        ScriptedMove(kind: .liftOff(at: p), duration: 0.25, flow: flow)
    }

    /// Where the stream is when the move begins.
    var startPoint: SIMD2<Float> {
        switch kind {
        case .push(let p), .pause(let p), .liftOff(let p): p
        case .wiggle(let s, _, _, _, _, _, _): s
        case .line(let points, _): points.first ?? .zero
        case .cut(let from, _): from
        }
    }
}

/// Deliberately sloppy versions of a reference pour, for calibrating scores.
nonisolated enum ReferenceVariant: String, CaseIterable, Sendable {
    /// The faithful pour.
    case clean
    /// The low pour stays about 3.7 cm high: foam and crema mix into a muddy, soft-edged blob.
    case muddy
    /// The whole drawing is shifted toward the side and the pitcher.
    case offCentre
    /// Pushes and wiggles last half as long: a small pattern.
    case small
    /// A rough first attempt: every wiggle becomes a few big, slow swings across the cup, so
    /// the foam ends as a ragged blob instead of folded leaves or wings. Negative cases for the
    /// wiggle-built patterns.
    case ragged
}

/// Pure, time-indexed script for one pattern.
nonisolated struct ScriptedPour: Sendable {
    let pattern: ScriptedPattern
    let variant: ReferenceVariant
    /// The low-phase moves, in order. The first must pour (it sets where the pitcher drops).
    let moves: [ScriptedMove]

    // Shared phase timing (s).
    static let highStart = 0.5
    static let highFlow: Float = 8
    /// The high pour runs until the cup is about half full: 0.5 × 204 mL / 8 mL/s.
    static let highEnd = highStart + 12.9
    static let drop = 0.35          // pitcher comes down to the surface
    static let levelStart = 9.5     // cup starts levelling during the high pour
    static let levelDuration = 3.2  // ...and is level this long after the low pour begins
    static let lift = 0.15          // transition into the cut
    static let cutSpeed: Float = 1.5           // cup radii/s

    static let high = PitcherHand(pouring: true, impact: .zero, flowRate: highFlow, height: 0.10,
                                  streamRadius: 0.04, floatFraction: 0.05, sinkStrength: 0.25, cupTilt: 30)
    static func low(flow: Float) -> PitcherHand {
        PitcherHand(pouring: true, impact: .zero, flowRate: flow, height: 0.015,
                    streamRadius: 0.08, floatFraction: 0.9, sinkStrength: 0, cupTilt: 0)
    }
    static let cut = PitcherHand(pouring: true, impact: .zero, flowRate: 4, height: 0.06,
                                 streamRadius: 0.035, floatFraction: 0.15, sinkStrength: 0.9, cupTilt: 0)

    init(pattern: ScriptedPattern, variant: ReferenceVariant = .clean) {
        self.pattern = pattern
        self.variant = variant
        var moves = Self.moves(for: pattern)
        if variant == .small {
            moves = moves.map { move in
                var m = move
                switch move.kind {
                case .push, .wiggle: m.duration *= 0.5
                default: break
                }
                return m
            }
        }
        if variant == .ragged {
            moves = moves.map { move in
                guard case let .wiggle(start, retreat, _, _, _, _, endFlow) = move.kind else { return move }
                var m = move
                m.kind = .wiggle(start: start, retreat: retreat, startAmplitude: 0.42, endAmplitude: 0.36,
                                 hertz: 1.25, rampIn: 0.1, endFlow: endFlow)
                return m
            }
        }
        self.moves = moves
        var starts: [Double] = []
        var t = 0.0
        for move in moves {
            starts.append(t)
            t += move.duration
        }
        moveStarts = starts
        lowDuration = t
    }

    private let moveStarts: [Double]
    private let lowDuration: Double

    var lowStart: Double { Self.highEnd + Self.drop }

    /// Time at which the pour is over (pitcher lifted away).
    var duration: Double { lowStart + lowDuration }

    // MARK: - Patterns

    private static func moves(for pattern: ScriptedPattern) -> [ScriptedMove] {
        let cutEndY: Float = 0.62
        switch pattern {
        case .monksHead:
            // Hold one spot low and let the white bloom into a round dot, then lift away.
            let p = SIMD2<Float>(0, -0.12)
            return [.push(at: p, for: 4.0, flow: 12), .liftOff(at: p, flow: 12)]

        case .heart:
            // Push a round blob, then cut through it toward the far side.
            let p = SIMD2<Float>(0, -0.18)
            return [.push(at: p, for: 3.6, flow: 12), .cut(from: p, to: SIMD2(0, cutEndY), flow: 12)]

        case .rippleHeart:
            // A heart whose push carries a small, gentle wiggle: the white grows in rings.
            let p = SIMD2<Float>(0, -0.15)
            let wiggle = ScriptedMove.wiggle(from: p, retreat: .zero, amplitude: (0.08, 0.08),
                                         hertz: 2.5, rampIn: 0.2, for: 3.0, flow: (12, 12))
            let end = p
            return [.push(at: p, for: 0.6, flow: 12), wiggle, .cut(from: end, to: SIMD2(0, cutEndY), flow: 12)]

        case .simpleTulip:
            // Push, stop, push again just behind the first so it wraps into a crescent, cut both.
            let a = SIMD2<Float>(0, 0.0), b = SIMD2<Float>(0, -0.45)
            return [
                .push(at: a, for: 1.5, flow: 12),
                .pause(at: b, for: 0.4),
                .push(at: b, for: 1.4, flow: 12),
                .cut(from: b, to: SIMD2(0, 0.5), flow: 12),
            ]

        case .wingedHeart:
            // A short wiggle base (the wings), then a heart pushed into its middle, then the cut.
            let a = SIMD2<Float>(0, -0.08)
            let wiggle = ScriptedMove.wiggle(from: a, retreat: SIMD2(0, -0.08), amplitude: (0.16, 0.12),
                                         for: 1.6, flow: (13, 12))
            let b = SIMD2<Float>(0, -0.26)
            return [
                .push(at: a, for: 0.4, flow: 13),
                wiggle,
                .push(at: b, for: 1.8, flow: 12),
                .cut(from: b, to: SIMD2(0, 0.5), flow: 12),
            ]

        case .rosetta:
            // Settle, then wiggle while retreating toward the pitcher; leaves fold out of the
            // sweep. Lift and pull the stem through from the back.
            let start = SIMD2<Float>(0, 0.12)
            let wiggleTime = 3.2
            let retreat: Float = 0.2
            let wiggle = ScriptedMove.wiggle(from: start, retreat: SIMD2(0, -retreat), amplitude: (0.19, 0.12),
                                         for: wiggleTime, flow: (14, 12))
            let back = SIMD2<Float>(0, start.y - retreat * Float(wiggleTime))
            return [.push(at: start, for: 0.5, flow: 14), wiggle, .cut(from: back, to: SIMD2(0, cutEndY), flow: 12)]

        case .threeLayerTulip:
            // Three pushes, each just behind the last, so the earlier ones nest into crescents.
            let ys: [Float] = [0.05, -0.22, -0.48]
            return layeredTulip(ys: ys, firstPush: 1.1, laterPush: 0.9, pause: 0.35, cutTo: 0.55)

        case .fiveLayerTulip:
            let ys: [Float] = [0.22, 0.02, -0.18, -0.38, -0.58]
            return layeredTulip(ys: ys, firstPush: 0.7, laterPush: 0.5, pause: 0.35, cutTo: 0.6)

        case .stackedHearts:
            // Small separate blobs from the far side back toward the pitcher, then one cut
            // through the whole column.
            let ys: [Float] = [0.22, -0.16, -0.54]
            var moves: [ScriptedMove] = []
            for (i, y) in ys.enumerated() {
                if i > 0 { moves.append(.pause(at: SIMD2(0, y), for: 0.35)) }
                moves.append(.push(at: SIMD2(0, y), for: 0.8, flow: 11))
            }
            moves.append(.cut(from: SIMD2(0, ys.last!), to: SIMD2(0, 0.6), flow: 11))
            return moves

        case .basicSwan:
            // Wing: a rosetta-style wiggle down the right side, wide at the far end. Neck: a thin
            // low line from the wing's base curving across and up the left side. Head: a small
            // push at the top of the neck, pulled into a little heart.
            let wingStart = SIMD2<Float>(0.22, 0.3)
            let wingTime = 2.6
            let wingRetreat: Float = 0.22
            let wingEnd = wingStart + SIMD2(0, -wingRetreat * Float(wingTime))
            let head = SIMD2<Float>(-0.24, 0.25)
            let neck: [SIMD2<Float>] = [
                wingEnd, SIMD2(0.1, -0.42), SIMD2(-0.12, -0.44), SIMD2(-0.3, -0.28),
                SIMD2(-0.34, -0.02), SIMD2(-0.3, 0.16), head,
            ]
            return [
                .push(at: wingStart, for: 0.4, flow: 13),
                .wiggle(from: wingStart, retreat: SIMD2(0, -wingRetreat), amplitude: (0.14, 0.06),
                        for: wingTime, flow: (13, 11)),
                .line(neck, for: 1.3, flow: 5, streamRadius: 0.04),
                .push(at: head, for: 0.5, flow: 9),
                .cut(from: head + SIMD2(0, -0.05), to: head + SIMD2(0, 0.18), flow: 9),
            ]
        }
    }

    private static func layeredTulip(ys: [Float], firstPush: Double, laterPush: Double,
                                     pause: Double, cutTo: Float) -> [ScriptedMove] {
        var moves: [ScriptedMove] = []
        for (i, y) in ys.enumerated() {
            if i > 0 { moves.append(.pause(at: SIMD2(0, y), for: pause)) }
            moves.append(.push(at: SIMD2(0, y), for: i == 0 ? firstPush : laterPush, flow: 12))
        }
        moves.append(.cut(from: SIMD2(0, ys.last!), to: SIMD2(0, cutTo), flow: 12))
        return moves
    }

    // MARK: - Hand

    func hand(at t: Double) -> PitcherHand {
        var out = cleanHand(at: t)
        guard out.pouring, t >= Self.highEnd else { return out }
        switch variant {
        case .clean, .small, .ragged:
            break
        case .muddy:
            if out.height < 0.03 {
                out.height = 0.037
                out.floatFraction = 0.5
            }
        case .offCentre:
            out.impact += SIMD2(0.3, -0.15)
        }
        return out
    }

    private func cleanHand(at t: Double) -> PitcherHand {
        var h = Self.high
        h.cupTilt = tilt(at: t)
        guard t >= Self.highStart, t < duration else {
            h.pouring = false
            h.flowRate = 0
            return h
        }
        if t < Self.highEnd {
            // High pour into the pool, which shifts toward the low rim; small stirring circles.
            let k = Float((t - Self.highStart) / (Self.highEnd - Self.highStart))
            let ramp = Float(min((t - Self.highStart) / 0.25, 1))
            let a = Float(t) * 2 * .pi * 0.8
            h.impact = SIMD2(0, -0.27 + 0.2 * k) + 0.05 * SIMD2(cos(a), sin(a))
            h.flowRate = Self.highFlow * ramp
            return h
        }
        let first = moves[0]
        if t < lowStart {
            // The drop: pitcher comes down toward the surface, stream thickens and floats.
            let k = smooth(Float((t - Self.highEnd) / Self.drop))
            var low = Self.low(flow: first.flow)
            low.impact = first.startPoint
            var from = Self.high
            let a = Float(Self.highEnd) * 2 * .pi * 0.8
            from.impact = SIMD2(0, -0.07) + 0.05 * SIMD2(cos(a), sin(a))
            var out = mix(from, low, k)
            out.cupTilt = tilt(at: t)
            return out
        }
        let tl = t - lowStart
        let index = (moveStarts.lastIndex { $0 <= tl }) ?? 0
        var out = hand(for: moves[index], at: tl - moveStarts[index])
        out.cupTilt = tilt(at: t)
        return out
    }

    private func hand(for move: ScriptedMove, at tm: Double) -> PitcherHand {
        var out = Self.low(flow: move.flow)
        switch move.kind {
        case .push(let p):
            out.impact = p
        case let .wiggle(start, retreat, startAmplitude, endAmplitude, hertz, rampIn, endFlow):
            let tw = Float(tm)
            let progress = tw / Float(move.duration)
            let amp = (startAmplitude + (endAmplitude - startAmplitude) * progress) * smooth(min(tw / rampIn, 1))
            out.impact = start + retreat * tw + SIMD2(amp * sin(2 * .pi * hertz * tw), 0)
            out.flowRate = move.flow + (endFlow - move.flow) * progress
        case .pause(let p):
            out.pouring = false
            out.flowRate = 0
            out.height = 0.03
            out.impact = p
        case let .line(points, radius):
            out.impact = Self.point(along: points, fraction: Float(tm / move.duration))
            out.streamRadius = radius
        case let .cut(from, to):
            out = cutPhase(tm, from: from, to: to, flow: move.flow)
        case .liftOff(let p):
            out.impact = p
            let k = smooth(Float(tm / move.duration))
            out.height = 0.015 + 0.06 * k
            out.flowRate = move.flow * (1 - 0.8 * k)
            out.floatFraction = 0.9 - 0.5 * k
        }
        return out
    }

    private func cutPhase(_ tc: Double, from start: SIMD2<Float>, to end: SIMD2<Float>, flow: Float) -> PitcherHand {
        var low = Self.low(flow: flow)
        low.impact = start
        var cut = Self.cut
        let length = simd_distance(start, end)
        let dir = length > 0 ? (end - start) / length : SIMD2<Float>(0, 1)
        // The pitcher lifts and starts moving in one motion.
        if tc < Self.lift {
            let k = smooth(Float(tc / Self.lift))
            cut.impact = start + dir * (Self.cutSpeed * 0.5 * Float(tc))
            var out = mix(low, cut, k)
            out.impact = cut.impact
            return out
        }
        let s = min(Self.cutSpeed * Float(0.5 * Self.lift + (tc - Self.lift)), length)
        cut.impact = start + dir * s
        return cut
    }

    /// Point at `fraction` (0…1) of a polyline's length.
    static func point(along points: [SIMD2<Float>], fraction: Float) -> SIMD2<Float> {
        guard points.count > 1 else { return points.first ?? .zero }
        let lengths = zip(points, points.dropFirst()).map { simd_distance($0, $1) }
        var remaining = min(max(fraction, 0), 1) * lengths.reduce(0, +)
        for (i, l) in lengths.enumerated() {
            if remaining <= l || i == lengths.count - 1 {
                let k = l > 0 ? min(remaining / l, 1) : 0
                return points[i] + (points[i + 1] - points[i]) * k
            }
            remaining -= l
        }
        return points.last!
    }

    /// Cup tilt (degrees toward the pitcher): 30° while filling, levelled as the pour goes low.
    func tilt(at t: Double) -> Float {
        let levelEnd = lowStart + Self.levelDuration
        if t < Self.levelStart { return 30 }
        if t >= levelEnd { return 0 }
        let k = smooth(Float((t - Self.levelStart) / (levelEnd - Self.levelStart)))
        return 30 * (1 - k)
    }

    private func smooth(_ x: Float) -> Float {
        let c = min(max(x, 0), 1)
        return c * c * (3 - 2 * c)
    }

    private func mix(_ a: PitcherHand, _ b: PitcherHand, _ k: Float) -> PitcherHand {
        func l(_ x: Float, _ y: Float) -> Float { x + (y - x) * k }
        return PitcherHand(
            pouring: true,
            impact: a.impact + (b.impact - a.impact) * k,
            flowRate: l(a.flowRate, b.flowRate),
            height: l(a.height, b.height),
            streamRadius: l(a.streamRadius, b.streamRadius),
            floatFraction: l(a.floatFraction, b.floatFraction),
            sinkStrength: l(a.sinkStrength, b.sinkStrength),
            cupTilt: l(a.cupTilt, b.cupTilt)
        )
    }

    // MARK: - Gesture log

    /// The gesture log the input side would record for this pour, for recognition tests and
    /// for scoring reference fixtures. Wiggle counts are the direction changes of the swing.
    var referenceGestureLog: GestureLog {
        var log = GestureLog()
        log.insert(GestureEvent(token: .highFill, start: Self.highStart, duration: Self.highEnd - Self.highStart))
        log.insert(GestureEvent(token: .level, start: lowStart + Self.levelDuration * 0.5))
        for (move, start) in zip(moves, moveStarts) {
            let time = lowStart + start
            let token: GestureToken?
            switch move.kind {
            case .push, .line: token = .push
            case let .wiggle(_, _, _, _, hertz, _, _): token = .wiggle(count: Int((2 * hertz * Float(move.duration)).rounded()))
            case .pause: token = .pause
            case .cut: token = .cutThrough
            case .liftOff: token = nil
            }
            guard let token else { continue }
            log.insert(GestureEvent(token: token, start: time, duration: move.duration))
        }
        log.insert(GestureEvent(token: .lift, start: duration))
        return log
    }
}

/// `PourStepSource` that replays a `ScriptedPour` on the fixed-step clock.
final class ScriptedStepSource: PourStepSource {
    let script: ScriptedPour
    private(set) var stepIndex = 0
    private(set) var fillFraction: Float = 0
    private var previousTilt: Float?

    init(pattern: ScriptedPattern, variant: ReferenceVariant = .clean) {
        script = ScriptedPour(pattern: pattern, variant: variant)
    }

    var pattern: ScriptedPattern { script.pattern }
    var time: Double { Double(stepIndex) * PourPhysics.stepDuration }
    var isFinished: Bool { time >= script.duration }

    func restart() {
        stepIndex = 0
        fillFraction = 0
        previousTilt = nil
    }

    func nextStep() -> PourStep {
        let dt = PourPhysics.stepDuration
        let t = time
        let hand = script.hand(at: t)
        let before = script.hand(at: max(t - dt, 0))
        stepIndex += 1

        let capacity = PourPhysics.cupCapacity - PourPhysics.espressoVolume
        if hand.pouring { fillFraction = min(fillFraction + hand.flowRate * Float(dt) / capacity, 1) }

        let tiltRad = hand.cupTilt * .pi / 180
        let gravity = SIMD3<Float>(0, -sin(tiltRad), -cos(tiltRad))
        let tiltRate = previousTilt.map { (tiltRad - $0) / Float(dt) } ?? 0
        previousTilt = tiltRad

        let velocity = hand.pouring && before.pouring ? (hand.impact - before.impact) / Float(dt) : .zero
        let jet = JetFrame(
            isPouring: hand.pouring,
            impact: hand.impact,
            impactVelocity: velocity,
            flowRate: hand.pouring ? hand.flowRate : 0,
            height: hand.height,
            impactSpeed: (2 * PourPhysics.gravity * hand.height).squareRoot(),
            streamRadius: hand.streamRadius,
            floatFraction: hand.floatFraction,
            sinkStrength: hand.sinkStrength
        )
        return PourStep(
            jet: jet,
            pose: CupPose(gravity: gravity, rotationRate: SIMD3(-tiltRate, 0, 0)),
            fillFraction: fillFraction,
            time: t
        )
    }
}
