//
//  JetModel.swift
//  Pourfect
//
//  Where the milk goes when it meets the surface.
//  A fast stream punches through the buoyant, yield-stress foam raft and dives (no white);
//  a slow one can't, so the foam floats and draws. The split is a smooth function of momentum,
//  so a pour near the threshold gives a partial, muddy result, the beginner's mistake for free.
//

import simd

nonisolated struct JetModel: Sendable, Equatable {
    var tuning: PourTuning

    init(tuning: PourTuning = .standard) {
        self.tuning = tuning
    }

    /// Impact speed (m/s) for a free fall from `height` (m): v = √(2gH).
    static func impactSpeed(height: Float) -> Float {
        sqrt(2 * PourPhysics.gravity * max(height, 0))
    }

    /// Momentum flux of the stream ρv²A (N), with A = Q / v by continuity.
    func momentumFlux(flowRate: Float, height: Float) -> Float {
        let speed = Self.impactSpeed(height: height)
        guard speed > 0, flowRate > 0 else { return 0 }
        let area = flowRate * 1e-6 / speed
        return tuning.milkDensity * speed * speed * area
    }

    /// Share of the milk that stays on the surface as foam.
    /// The momentum flux ρv²A is compared with the force the foam raft can hold back over the same
    /// area (retention pressure × A), so the comparison is ρv² against the retention pressure.
    func floatFraction(height: Float) -> Float {
        let speed = Self.impactSpeed(height: height)
        let dynamicPressure = tuning.milkDensity * speed * speed
        let p0 = tuning.foamRetentionPressure
        let w = tuning.floatTransitionWidth
        return 1 - PourMath.smoothstep(p0 * (1 - w), p0 * (1 + w), dynamicPressure)
    }

    /// Strength of the line sink along the stream's path: high when the stream is
    /// moving across the surface, thin, and falling far enough to drag the surface down.
    func sinkStrength(surfaceSpeed: Float, streamRadius: Float, height: Float) -> Float {
        let moving = PourMath.smoothstep(tuning.cutSpeedStart, tuning.cutSpeedFull, surfaceSpeed)
        let thin = PourMath.mix(
            tuning.minThinnessFactor, 1,
            1 - PourMath.smoothstep(tuning.thinStreamRadius, tuning.thickStreamRadius, streamRadius)
        )
        let falling = PourMath.smoothstep(tuning.sinkHeightStart, tuning.sinkHeightFull, height)
        return tuning.maxSinkStrength * moving * thin * falling
    }

    func frame(
        pitcher: PitcherOutput,
        impact: SIMD2<Float>,
        impactVelocity: SIMD2<Float>,
        surfaceSpeed: Float
    ) -> JetFrame {
        let isPouring = pitcher.flowRate > 1e-3
        guard isPouring else {
            var idle = JetFrame.idle
            idle.impact = impact
            idle.height = pitcher.height
            return idle
        }
        return JetFrame(
            isPouring: true,
            impact: impact,
            impactVelocity: impactVelocity,
            flowRate: pitcher.flowRate,
            height: pitcher.height,
            impactSpeed: Self.impactSpeed(height: pitcher.height),
            streamRadius: pitcher.streamRadius,
            floatFraction: floatFraction(height: pitcher.height),
            sinkStrength: sinkStrength(surfaceSpeed: surfaceSpeed, streamRadius: pitcher.streamRadius, height: pitcher.height)
        )
    }
}
