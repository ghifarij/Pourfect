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
//   3. The pattern move (hold / wiggle while retreating).
//   4. The cut-through: lift to ~6 cm, thin to ~4 mL/s, draw through at ~1.5 cup radii/s.
//
//  Cup space: the pitcher sits at the bottom of the screen (−y, near the user), so the
//  stream pushes toward +y and the cut runs from −y to +y.
//

import simd

nonisolated enum ScriptedPattern: String, CaseIterable, Sendable, Identifiable {
    case monksHead
    case heart
    case rosetta

    var id: String { rawValue }

    var title: String {
        switch self {
        case .monksHead: "Monk's head"
        case .heart: "Heart"
        case .rosetta: "Rosetta"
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

/// Pure, time-indexed script for one pattern.
nonisolated struct ScriptedPour: Sendable {
    let pattern: ScriptedPattern

    // Shared phase timing (s).
    static let highStart = 0.5
    static let highFlow: Float = 8
    /// The high pour runs until the cup is about half full: 0.5 × 204 mL / 8 mL/s.
    static let highEnd = highStart + 12.9
    static let drop = 0.35          // pitcher comes down to the surface
    static let levelStart = 9.5     // cup starts levelling during the high pour
    static let levelDuration = 3.2  // ...and is level this long after the low pour begins

    static let high = PitcherHand(pouring: true, impact: .zero, flowRate: highFlow, height: 0.10,
                                  streamRadius: 0.04, floatFraction: 0.05, sinkStrength: 0.25, cupTilt: 30)
    static func low(flow: Float) -> PitcherHand {
        PitcherHand(pouring: true, impact: .zero, flowRate: flow, height: 0.015,
                    streamRadius: 0.08, floatFraction: 0.9, sinkStrength: 0, cupTilt: 0)
    }
    static let cut = PitcherHand(pouring: true, impact: .zero, flowRate: 4, height: 0.06,
                                 streamRadius: 0.035, floatFraction: 0.15, sinkStrength: 0.9, cupTilt: 0)

    var lowStart: Double { Self.highEnd + Self.drop }

    /// Low-pour start point and flow for the pattern.
    private var lowSetup: (start: SIMD2<Float>, flow: Float) {
        switch pattern {
        case .monksHead: (SIMD2(0, -0.12), 12)
        case .heart: (SIMD2(0, -0.18), 12)
        case .rosetta: (SIMD2(0, 0.12), 14)
        }
    }

    // Pattern phases after `lowStart`.
    private static let monkHold = 4.0
    private static let heartHold = 3.6
    private static let rosettaSettle = 0.5
    private static let rosettaWiggle = 3.2
    private static let rosettaRetreat: Float = 0.2    // cup radii/s
    private static let wiggleHz: Float = 4.0
    private static let lift = 0.15                     // transition into the cut
    private static let cutSpeed: Float = 1.5           // cup radii/s
    private static let cutEndY: Float = 0.62

    /// Time at which the pour is over (pitcher lifted away).
    var duration: Double {
        switch pattern {
        case .monksHead: lowStart + Self.monkHold + 0.25
        case .heart: lowStart + Self.heartHold + 0.5 * Self.lift + Double((Self.cutEndY - lowSetup.start.y) / Self.cutSpeed)
        case .rosetta:
            lowStart + Self.rosettaSettle + Self.rosettaWiggle + 0.5 * Self.lift
                + Double((Self.cutEndY - rosettaEndY) / Self.cutSpeed)
        }
    }

    private var rosettaEndY: Float { lowSetup.start.y - Self.rosettaRetreat * Float(Self.rosettaWiggle) }

    func hand(at t: Double) -> PitcherHand {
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
        let (start, flow) = lowSetup
        if t < lowStart {
            // The drop: pitcher comes down toward the surface, stream thickens and floats.
            let k = smooth(Float((t - Self.highEnd) / Self.drop))
            var low = Self.low(flow: flow)
            low.impact = start
            var from = Self.high
            let a = Float(Self.highEnd) * 2 * .pi * 0.8
            from.impact = SIMD2(0, -0.07) + 0.05 * SIMD2(cos(a), sin(a))
            var out = mix(from, low, k)
            out.cupTilt = tilt(at: t)
            return out
        }
        let tl = t - lowStart
        var out: PitcherHand
        switch pattern {
        case .monksHead:
            out = Self.low(flow: flow)
            out.impact = start
            if tl > Self.monkHold {
                // Lift straight up and stop.
                let k = smooth(Float((tl - Self.monkHold) / 0.25))
                out.height = 0.015 + 0.06 * k
                out.flowRate = flow * (1 - 0.8 * k)
                out.floatFraction = 0.9 - 0.5 * k
            }
        case .heart:
            out = Self.low(flow: flow)
            out.impact = start
            if tl > Self.heartHold {
                out = cutPhase(tl - Self.heartHold, from: start, flow: flow)
            }
        case .rosetta:
            out = Self.low(flow: flow)
            if tl < Self.rosettaSettle {
                out.impact = start
            } else if tl < Self.rosettaSettle + Self.rosettaWiggle {
                let tw = Float(tl - Self.rosettaSettle)
                let progress = tw / Float(Self.rosettaWiggle)
                let amp = (0.19 - 0.07 * progress) * smooth(min(tw / 0.3, 1))
                out.impact = SIMD2(amp * sin(2 * .pi * Self.wiggleHz * tw), start.y - Self.rosettaRetreat * tw)
                out.flowRate = flow - 2 * progress
            } else {
                let back = SIMD2<Float>(0, rosettaEndY)
                out = cutPhase(tl - Self.rosettaSettle - Self.rosettaWiggle, from: back, flow: flow - 2)
            }
        }
        out.cupTilt = tilt(at: t)
        return out
    }

    private func cutPhase(_ tc: Double, from start: SIMD2<Float>, flow: Float) -> PitcherHand {
        var low = Self.low(flow: flow)
        low.impact = start
        var cut = Self.cut
        // The pitcher lifts and starts moving in one motion.
        if tc < Self.lift {
            let k = smooth(Float(tc / Self.lift))
            cut.impact = start + SIMD2(0, Self.cutSpeed * 0.5 * Float(tc))
            var out = mix(low, cut, k)
            out.impact = cut.impact
            return out
        }
        let y = min(start.y + Self.cutSpeed * Float(0.5 * Self.lift + (tc - Self.lift)), Self.cutEndY)
        cut.impact = SIMD2(0, y)
        return cut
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
}

/// `PourStepSource` that replays a `ScriptedPour` on the fixed-step clock.
final class ScriptedStepSource: PourStepSource {
    let script: ScriptedPour
    private(set) var stepIndex = 0
    private(set) var fillFraction: Float = 0
    private var previousTilt: Float?

    init(pattern: ScriptedPattern) {
        script = ScriptedPour(pattern: pattern)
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
