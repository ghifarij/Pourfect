//
//  BulkLiquidModel.swift
//  Pourfect
//
//  The bulk/tilt layer: where the liquid sits in the bowl. The free surface is a plane that
//  stays level in the world (normal = -gravity), offset so the liquid volume matches the fill
//  level, plus the fundamental slosh mode as a damped oscillator of that plane's slope
//  (ω² = g·1.841/R·tanh(1.841·h/R), the first sloshing mode of a round vessel) and a swirl
//  mode for spinning the cup about its axis. The GPU evaluates this model into a 128² height
//  field (depth + distance to the liquid edge) that masks the surface solver and drives drift.
//
//  Pure value type on doubles: deterministic and identical on every device.
//

import simd

/// The ceramic bowl, in cup space (1 = rim radius = 45 mm). Ellipsoidal profile:
/// floor(ρ) = H·(1 − √(1 − ρ²)), flat-ish bottom, wall vertical at the rim.
nonisolated enum CupBowl {
    /// Depth of the bowl at the rim (cup radii). 1.33 × 45 mm ≈ 60 mm.
    static let rimHeight: Double = 1.33
    /// Cup radius in metres.
    static let radiusMetres = Double(PourPhysics.cupDiameter) / 2
    /// Millilitres per cup-radius³ (45 mm)³ = 91.125 mL.
    static let millilitresPerUnitVolume = pow(radiusMetres * 100, 3)

    static func floorHeight(atRadius r: Double) -> Double {
        let r2 = min(r * r, 1)
        return rimHeight * (1 - (1 - r2).squareRoot())
    }

    /// Liquid volume (mL) for a fill fraction (0 = espresso only, 1 = full).
    static func volume(forFill fill: Double) -> Double {
        let espresso = Double(PourPhysics.espressoVolume)
        let capacity = Double(PourPhysics.cupCapacity)
        return espresso + min(max(fill, 0), 1.05) * (capacity - espresso)
    }
}

/// Polar quadrature over the cup disk used for volumes and wet-region moments.
nonisolated struct BowlQuadrature: Sendable {
    let points: [SIMD2<Double>]
    let weights: [Double]   // area weights (cup radii²)
    let floors: [Double]

    init(radial: Int, angular: Int) {
        var pts: [SIMD2<Double>] = []
        var w: [Double] = []
        var f: [Double] = []
        pts.reserveCapacity(radial * angular)
        let dr = 1.0 / Double(radial)
        let dθ = 2 * Double.pi / Double(angular)
        for i in 0..<radial {
            let r = (Double(i) + 0.5) * dr
            let floor = CupBowl.floorHeight(atRadius: r)
            for k in 0..<angular {
                let θ = (Double(k) + 0.5) * dθ
                pts.append(SIMD2(r * cos(θ), r * sin(θ)))
                w.append(r * dr * dθ)
                f.append(floor)
            }
        }
        points = pts
        weights = w
        floors = f
    }

    /// Volume (cup radii³) under the plane z = h + s·p, clipped by the bowl and rim.
    func volume(offset h: Double, slope s: SIMD2<Double>) -> Double {
        var v = 0.0
        let rim = CupBowl.rimHeight
        for i in points.indices {
            let eta = min(h + simd_dot(s, points[i]), rim)
            let d = eta - floors[i]
            if d > 0 { v += d * weights[i] }
        }
        return v
    }

    /// Area, centroid and mean depth of the wet region, with a soft edge for smooth motion.
    func wetMoments(offset h: Double, slope s: SIMD2<Double>, softness: Double) -> (area: Double, centroid: SIMD2<Double>, meanDepth: Double) {
        var a = 0.0, depthSum = 0.0
        var c = SIMD2<Double>.zero
        let rim = CupBowl.rimHeight
        for i in points.indices {
            let d = min(h + simd_dot(s, points[i]), rim) - floors[i]
            let w = min(max(d / softness + 0.5, 0), 1) * weights[i]
            a += w
            c += w * points[i]
            depthSum += max(d, 0) * weights[i]
        }
        return (a, a > 0 ? c / a : .zero, a > 0 ? depthSum / a : 0)
    }
}

/// Per-step output of the bulk model, consumed by the GPU.
nonisolated struct BulkState: Sendable, Equatable {
    /// Plane offset: liquid surface height at the cup axis (cup radii above the bowl bottom).
    var surfaceOffset: Float
    /// Surface slope in the cup frame: η(p) = offset + slope·p.
    var surfaceSlope: SIMD2<Float>
    /// Wet region approximated as a circle, and how it moves (drives material drift).
    var wetCenter: SIMD2<Float>
    var wetRadius: Float
    var wetCenterVelocity: SIMD2<Float>
    /// ρ̇/ρ of the wet circle (1/s): uniform stretch of the surface as it grows.
    var wetStretchRate: Float
    /// Surface velocity amplitude from the slosh mode (cup radii/s).
    var sloshVelocity: SIMD2<Float>
    /// Relative spin of the liquid against the cup (rad/s, + = counter-clockwise from above).
    var swirl: Float
    /// Milk share of the mixed bulk liquid (0...1): what wells up as the canvas lightens.
    var bulkMilk: Float
    var meanDepth: Float

    static let empty = BulkState(
        surfaceOffset: 0, surfaceSlope: .zero, wetCenter: .zero, wetRadius: 0.7,
        wetCenterVelocity: .zero, wetStretchRate: 0, sloshVelocity: .zero, swirl: 0,
        bulkMilk: 0, meanDepth: 0.3
    )
}

nonisolated struct BulkLiquidModel: Sendable {
    private let volumeGrid = BowlQuadrature(radial: 40, angular: 48)
    private let momentGrid = BowlQuadrature(radial: 64, angular: 72)

    private(set) var state = BulkState.empty
    private var slope = SIMD2<Double>.zero
    private var slopeRate = SIMD2<Double>.zero
    private var offset = 0.4
    private var liquidSpin = 0.0
    private var milkMixed = 0.0
    private var milkTotal = 0.0
    private var smoothedCenterVelocity = SIMD2<Double>.zero
    private var smoothedStretch = 0.0
    private var previousCenter: SIMD2<Double>?
    private var previousRadius: Double?
    private var initialized = false

    init() {}

    mutating func reset() { self = BulkLiquidModel() }

    /// Equilibrium surface slope for a gravity direction in the cup frame.
    static func equilibriumSlope(gravity: SIMD3<Float>) -> SIMD2<Double> {
        let g = simd_normalize(SIMD3<Double>(gravity))
        let up = max(-g.z, 0.3)  // beyond ~72° of tilt the cup would have spilled anyway
        return SIMD2(g.x, g.y) / up
    }

    mutating func advance(_ step: PourStep, dt: Double, tuning: SimulationTuning, reduceMotion: Bool) -> BulkState {
        let gravity = simd_length(step.pose.gravity) > 1e-3 ? step.pose.gravity : CupPose.level.gravity
        let target = Self.equilibriumSlope(gravity: gravity)
        let gUp = max(-Double(simd_normalize(gravity).z), 0.3)

        if !initialized {
            slope = target
            slopeRate = .zero
            liquidSpin = Double(step.pose.rotationRate.z)
        }

        // Slosh: damped oscillator of the plane slope around the hydrostatic equilibrium.
        let depthR = max(Double(state.meanDepth), 0.05)
        let omega = (9.81 * gUp / CupBowl.radiusMetres * 1.841 * tanh(1.841 * depthR)).squareRoot()
        let zeta = Double(reduceMotion ? tuning.reducedMotionSloshDamping : tuning.sloshDamping)
        let substeps = 4
        let h = dt / Double(substeps)
        for _ in 0..<substeps {
            let accel = -omega * omega * (slope - target) - 2 * zeta * omega * slopeRate
            slopeRate += accel * h
            slope += slopeRate * h
        }

        // Swirl: liquid keeps its world spin while the cup turns under it.
        let cupSpin = Double(step.pose.rotationRate.z)
        let spinUp = 1 - exp(-dt / Double(max(tuning.swirlSpinUp, 0.05)))
        liquidSpin += (cupSpin - liquidSpin) * spinUp
        let relativeSpin = reduceMotion ? 0 : liquidSpin - cupSpin

        // Milk bookkeeping (what wells up under the crema).
        if step.jet.isPouring {
            let q = Double(max(step.jet.flowRate, 0)) * dt
            milkTotal += q
            milkMixed += q * Double(1 - min(max(step.jet.floatFraction, 0), 1) * 0.6)
        }
        let espresso = Double(PourPhysics.espressoVolume)
        let bulkMilk = milkMixed / (espresso + milkTotal)

        // Plane offset so the liquid volume matches the fill.
        let target3 = CupBowl.volume(forFill: Double(step.fillFraction)) / CupBowl.millilitresPerUnitVolume
        offset = solveOffset(volume: target3, slope: slope, guess: offset)

        let moments = momentGrid.wetMoments(offset: offset, slope: slope, softness: 0.02)
        let center = moments.centroid
        let radius = (moments.area / Double.pi).squareRoot()

        var centerVelocity = SIMD2<Double>.zero
        var stretch = 0.0
        if let pc = previousCenter, let pr = previousRadius, initialized {
            centerVelocity = (center - pc) / dt
            stretch = (radius - pr) / (dt * max(radius, 0.05))
        }
        previousCenter = center
        previousRadius = radius
        let smoothing = 1 - exp(-dt / 0.08)
        smoothedCenterVelocity += (centerVelocity - smoothedCenterVelocity) * smoothing
        smoothedStretch += (stretch - smoothedStretch) * smoothing

        let sloshVelocity = slopeRate * Double(tuning.sloshDrift) / (3 * max(moments.meanDepth, 0.2))

        initialized = true
        state = BulkState(
            surfaceOffset: Float(offset),
            surfaceSlope: SIMD2<Float>(slope),
            wetCenter: SIMD2<Float>(center),
            wetRadius: Float(radius),
            wetCenterVelocity: SIMD2<Float>(smoothedCenterVelocity),
            wetStretchRate: Float(smoothedStretch),
            sloshVelocity: SIMD2<Float>(sloshVelocity),
            swirl: Float(relativeSpin),
            bulkMilk: Float(min(max(bulkMilk, 0), 1)),
            meanDepth: Float(moments.meanDepth)
        )
        return state
    }

    private func solveOffset(volume target: Double, slope s: SIMD2<Double>, guess: Double) -> Double {
        // Volume is monotonic in the offset: bracket around the guess, then bisect.
        var lo = guess - 0.25, hi = guess + 0.25
        while volumeGrid.volume(offset: lo, slope: s) > target && lo > -4 { lo -= 0.5 }
        while volumeGrid.volume(offset: hi, slope: s) < target && hi < 6 { hi += 0.5 }
        for _ in 0..<24 {
            let mid = (lo + hi) / 2
            if volumeGrid.volume(offset: mid, slope: s) < target { lo = mid } else { hi = mid }
        }
        return (lo + hi) / 2
    }
}
