//
//  JetSubmodel.swift
//  Pourfect
//
//  Turns the stream at the surface (`JetFrame`) into the source terms the GPU solver uses:
//  a float source (foam surfaces, ∇·u > 0), a sink (milk dives, ∇·u < 0), drag along the
//  stream's motion, the forward push of a low pour, near-threshold mixing (muddy pours), and
//  milk lightening around a plunge. Research §1.2–1.3.
//
//  Pure value type: unit-testable.
//

import simd

nonisolated struct JetParameters: Sendable, Equatable {
    var isPouring: Bool
    /// Float source: area rate (cup radii²/s) and Gaussian radius (cup radii).
    var floatRate: Float
    var floatSigma: Float
    /// Where the foam resurfaces relative to the impact (cup radii).
    var floatLead: SIMD2<Float>
    var foamTarget: Float
    /// Sink: area rate (cup radii²/s) and radius.
    var sinkRate: Float
    var sinkSigma: Float
    var sinkConsume: Float
    /// Drag of the surface toward the stream's velocity (1/s) and footprint radius.
    var dragRate: Float
    var dragSigma: Float
    /// Push of a floating stream: target velocity (cup radii/s), rate (1/s), radius.
    var push: SIMD2<Float>
    var pushRate: Float
    var pushSigma: Float
    /// Near-threshold mixing of foam into the canvas (1/s) and radius.
    var mixRate: Float
    var mixSigma: Float
    /// Milk lightening around a plunge (1/s), radius, crema broken there.
    var plungeRate: Float
    var plungeSigma: Float
    var cremaBreak: Float

    static let idle = JetParameters(
        isPouring: false, floatRate: 0, floatSigma: 0.05, floatLead: .zero, foamTarget: 1, sinkRate: 0, sinkSigma: 0.03,
        sinkConsume: 0, dragRate: 0, dragSigma: 0.05, push: .zero, pushRate: 0, pushSigma: 0.1,
        mixRate: 0, mixSigma: 0.1, plungeRate: 0, plungeSigma: 0.15, cremaBreak: 0
    )
}

nonisolated enum JetSubmodel {
    /// mm² of one cup radius².
    static let cupRadiusSquaredMM: Float = pow(PourPhysics.cupDiameter * 500, 2)

    static func parameters(for jet: JetFrame, tuning t: SimulationTuning) -> JetParameters {
        guard jet.isPouring, jet.flowRate > 0 else { return .idle }
        let q = jet.flowRate                       // mL/s
        let phi = min(max(jet.floatFraction, 0), 1)
        let speed = max(jet.impactSpeed, 0)        // m/s
        let radius = max(jet.streamRadius, 0.01)   // cup radii
        let sink = min(max(jet.sinkStrength, 0), 1)

        // A stream sweeping across the surface spreads the same foam over a longer path: the
        // deposit per area drops below the float threshold, so it mixes and dives instead.
        // A wiggle therefore lays foam at its slow turning points (crescents) and drags crema
        // in at the fast centre crossing.
        let moving = simd_length(jet.impactVelocity)
        let sweep = moving / max(t.sweepFloatSpeed, 0.05)
        let sweepFloat = 1 / (1 + sweep * sweep)

        // Float: foam volume reaching the surface spreads into a layer of fixed thickness.
        let floatRate = q * 1000 * phi * sweepFloat / max(t.foamLayerThickness, 0.5) / cupRadiusSquaredMM
        let floatSigma = max(radius * t.floatRadiusScale, 0.015)

        // Plunge strength: share that dives × flow × impact speed (1 at a 10 cm, 8 mL/s pour).
        let plunge = (1 - phi) * (q / 8) * (speed / 1.4)
        // Even a floating stream dips at the impact and entrains the surface around it, more so
        // when it moves (wiggle): the surface converges behind it while foam surfaces ahead.
        let entrain = t.floatEntrainment * phi * (q / 12) * (0.1 + 0.5 * moving)
        let sinkRate = t.plungeSink * plunge + t.cutSink * sink * (q / 4).squareRoot() + entrain
        let sinkSigma = max(radius * t.sinkRadiusScale, 0.012)

        let dragRate = t.dragRate * speed * (q / 8).squareRoot()
        let dragSigma = radius + t.dragRadiusPad

        let pushSpeed = t.pushSpeed * phi * min(q / 12, 1.5) * sweepFloat
        let dir = simd_length(t.pushDirection) > 0 ? simd_normalize(t.pushDirection) : SIMD2<Float>(0, 1)

        // Mixing peaks when the stream sits right at the float/sink threshold.
        let nearThreshold = 4 * phi * (1 - phi)
        let mixRate = t.mixRate * (nearThreshold * nearThreshold + phi * (1 - sweepFloat)) * (q / 10)

        return JetParameters(
            isPouring: true,
            floatRate: floatRate,
            floatSigma: floatSigma,
            floatLead: dir * (t.floatLead * phi),
            foamTarget: t.foamTarget,
            sinkRate: sinkRate,
            sinkSigma: sinkSigma,
            // A thick stream sweeping fast across foam cuts a groove through it.
            sinkConsume: t.sinkConsume + t.sweepCut * phi * (1 - sweepFloat),
            dragRate: dragRate,
            dragSigma: dragSigma,
            push: dir * pushSpeed,
            pushRate: t.pushRate * phi,
            pushSigma: floatSigma * t.pushRadiusScale,
            mixRate: mixRate,
            mixSigma: floatSigma * 1.6,
            plungeRate: t.plungeMilkRate * plunge,
            plungeSigma: t.plungeRadius,
            cremaBreak: t.cremaBreak
        )
    }
}
