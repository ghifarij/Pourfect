//
//  PitcherController.swift
//  Pourfect
//
//  The invisible barista's other hand. The app sets pitcher height the way real technique does:
//  high while the cup fills (milk dives under the crema), then low once the cup is about half full
//  and close to level (foam floats and draws). The user's levers are flow (press, finger pressure)
//  and motion. A fast pass across the surface is a cut-through: the pitcher lifts a little
//  and the stream thins.
//

import simd

nonisolated struct PitcherInput: Sendable, Equatable {
    /// 0 = espresso only, 1 = full.
    var fillFraction: Float
    /// Cup tilt from level (radians).
    var tiltAngle: Float
    /// Finger on the surface (and the cup not full).
    var isPressed: Bool
    /// Contact radius relative to the start of the press (1 = unchanged).
    var touchRadiusRatio: Float = 1
    /// Sustained stream speed across the surface (cup radii/s).
    var surfaceSpeed: Float = 0
}

nonisolated struct PitcherOutput: Sendable, Equatable {
    /// Spout-to-surface height (m).
    var height: Float
    /// Flow (mL/s).
    var flowRate: Float
    /// Stream radius at the surface (cup radii).
    var streamRadius: Float
    /// 0 = high fill pour, 1 = fully lowered.
    var lowness: Float
    /// 0…1: how far into a cut-through the pitcher is.
    var cutAmount: Float
}

nonisolated struct PitcherController: Sendable, Equatable {
    var tuning: PourTuning

    private(set) var lowness: Float = 0
    private(set) var cutAmount: Float = 0
    /// Linear 0…1 progress of the pitcher tipping; flow follows its smoothstep.
    private(set) var tip: Float = 0

    init(tuning: PourTuning = .standard) {
        self.tuning = tuning
    }

    /// Where the pitcher wants to be for this fill and tilt: 0 = high, 1 = low.
    func targetLowness(fillFraction: Float, tiltAngle: Float) -> Float {
        let filled = PourMath.smoothstep(tuning.lowPourFillStart, tuning.lowPourFillFull, fillFraction)
        let level = 1 - PourMath.smoothstep(tuning.levelTiltFull, tuning.levelTiltStart, tiltAngle)
        return filled * level
    }

    mutating func update(_ input: PitcherInput, dt: Double) -> PitcherOutput {
        // Height: follow the target smoothly (a pitcher takes about half a second to come down).
        let target = targetLowness(fillFraction: input.fillFraction, tiltAngle: input.tiltAngle)
        lowness += (target - lowness) * Float(PourMath.lowPassAlpha(timeConstant: tuning.pitcherMoveTimeConstant, dt: dt))

        // Cut-through only means something once the pour is low and drawing.
        let cutTarget = PourMath.smoothstep(tuning.cutSpeedStart, tuning.cutSpeedFull, input.surfaceSpeed)
            * PourMath.smoothstep(tuning.lowPhaseLowness * 0.6, 1, lowness)
        cutAmount += (cutTarget - cutAmount) * Float(PourMath.lowPassAlpha(timeConstant: tuning.cutResponseTimeConstant, dt: dt))

        // Flow: the pitcher tips over `flowRampUpTime` and tips back over `flowRampDownTime`.
        if input.isPressed {
            tip = min(tip + Float(dt / max(tuning.flowRampUpTime, 1e-3)), 1)
        } else {
            tip = max(tip - Float(dt / max(tuning.flowRampDownTime, 1e-3)), 0)
        }
        let tipFlow = PourMath.smoothstep(0, 1, tip)

        let baseHeight = PourMath.mix(tuning.highPourHeight, tuning.lowPourHeight, lowness)
        // The cut only ever lifts the pitcher, never lowers it.
        let height = baseHeight + cutAmount * max(tuning.cutThroughHeight - baseHeight, 0)

        let baseFlow = PourMath.mix(tuning.highPourFlow, tuning.lowPourFlow, lowness)
        let flowTarget = PourMath.mix(baseFlow, tuning.cutThroughFlow, cutAmount)
        let flow = flowTarget * tipFlow * pressureMultiplier(input.touchRadiusRatio)

        return PitcherOutput(
            height: height,
            flowRate: flow,
            streamRadius: Self.streamRadius(flowRate: flow, height: height, footprintScale: tuning.streamFootprintScale),
            lowness: lowness,
            cutAmount: cutAmount
        )
    }

    mutating func reset() {
        lowness = 0
        cutAmount = 0
        tip = 0
    }

    /// Flow multiplier from finger pressure: flatter finger, a bit more milk (±`touchRadiusFlowRange`).
    /// A dead zone absorbs `majorRadius` noise and quantisation.
    func pressureMultiplier(_ ratio: Float) -> Float {
        guard tuning.touchRadiusModulatesFlow, ratio.isFinite, ratio > 0 else { return 1 }
        let change = ratio - 1
        let beyond = copysign(max(abs(change) - tuning.touchRadiusDeadZone, 0), change)
        let normalized = min(max(beyond / max(tuning.touchRadiusFullScale, 1e-3), -1), 1)
        return 1 + normalized * tuning.touchRadiusFlowRange
    }

    /// Stream radius at the surface (cup radii). Continuity gives the free jet radius
    /// r = √(Q / (π v)) with v = √(2 g H); the footprint is a little wider than the jet.
    static func streamRadius(flowRate: Float, height: Float, footprintScale: Float) -> Float {
        guard flowRate > 0 else { return 0 }
        let speed = max(sqrt(2 * PourPhysics.gravity * max(height, 0)), 0.05)
        let area = flowRate * 1e-6 / speed  // m²
        let jetRadius = sqrt(area / .pi)    // m
        return footprintScale * jetRadius / (PourPhysics.cupDiameter / 2)
    }
}
