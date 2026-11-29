//
//  SimulationTuning.swift
//  Pourfect
//
//  Every hand-tuned constant of the pour simulation in one place. Research risk #1: there is
//  no primary literature on free-pour pattern formation, so these are fitted by eye against
//  real pours. Units are noted per field. Cup space: 1 = cup inner radius (45 mm).
//

nonisolated struct SimulationTuning: Sendable, Equatable {
    // MARK: Jet: float (foam surfacing)

    /// Effective thickness (mm) of the white layer a floating pour spreads into.
    /// Sets how fast the white grows: area rate = Q·floatFraction / thickness.
    var foamLayerThickness: Float = 22
    /// Float source radius as a multiple of the stream radius.
    var floatRadiusScale: Float = 0.55
    /// How far ahead of the impact (toward the push) the foam resurfaces (cup radii).
    var floatLead: Float = 0.025
    /// Surface entrainment sink of a floating stream (cup radii²/s at 12 mL/s, per cup radius/s
    /// of stream motion, ×0.5, plus a 0.1 floor for a still stream).
    var floatEntrainment: Float = 0.05
    /// Stream speed across the surface (cup radii/s) at which only half the foam floats.
    var sweepFloatSpeed: Float = 4.0
    /// Extra foam consumption under a fast-sweeping stream (scales with 1 − sweep float share).
    var sweepCut: Float = 10
    /// Foam thickness the float source converges to (1 = opaque white).
    var foamTarget: Float = 1.0
    /// Forward push of a floating stream (cup radii/s at 12 mL/s, floatFraction 1).
    var pushSpeed: Float = 0.6
    /// How quickly the surface under the stream is brought up to the push speed (1/s).
    var pushRate: Float = 7
    /// Push footprint as a multiple of the float source radius.
    var pushRadiusScale: Float = 2.6
    /// Direction the stream travels after landing (away from the pitcher, which sits at the
    /// bottom of the screen, near the user).
    var pushDirection: SIMD2<Float> = SIMD2(0, 1)

    // MARK: Jet: sink (plunge and cut-through)

    /// Surface sink (cup radii²/s) of a fully plunging high pour (8 mL/s from 10 cm).
    var plungeSink: Float = 0.10
    /// Surface sink (cup radii²/s) at sinkStrength 1, 4 mL/s.
    var cutSink: Float = 0.5
    /// Sink radius as a multiple of the stream radius.
    var sinkRadiusScale: Float = 0.6
    /// How strongly the sink removes foam/crema along the stream line (dimensionless).
    var sinkConsume: Float = 0.15
    /// Drag of a moving stream on the surface (1/s at 1 m/s, 8 mL/s).
    var dragRate: Float = 28
    /// Drag footprint = stream radius + this (cup radii).
    var dragRadiusPad: Float = 0.045
    /// Milk lightening around a plunging stream (1/s at full plunge).
    var plungeMilkRate: Float = 0.8
    /// Radius of the light halo around a plunging stream (cup radii).
    var plungeRadius: Float = 0.16
    /// Fraction of crema broken where milk boils up (0...1).
    var cremaBreak: Float = 0.45
    /// Near-threshold mixing of foam into the canvas (1/s at floatFraction 0.5, 10 mL/s).
    var mixRate: Float = 4

    // MARK: Surface rheology

    /// Implicit viscosity α = ν·dt/dx² for espresso/crema and for thick foam.
    var viscosityCrema: Float = 0.15
    var viscosityFoam: Float = 45
    /// Shear-thinning (Cross model): foam viscosity × 1/(1 + (γ̇/γ0)^n). γ0 in 1/s.
    var shearThinningRate: Float = 4
    var shearThinningExponent: Float = 1.5
    /// Linear velocity damping (1/s) for crema and extra for thick foam.
    var dampingCrema: Float = 0.9
    var dampingFoam: Float = 2.5
    /// Yield-stress-like deceleration of thick foam (cup radii/s²): slow foam stops dead.
    var yieldDeceleration: Float = 0.3

    // MARK: Walls and bulk

    /// Width of the downwelling band along the liquid edge (cup radii).
    var wallBand: Float = 0.07
    /// Crema thickening where the surface dives at the wall (dimensionless).
    var cremaCompression: Float = 1.0
    /// Crema concentration of liquid that wells up during the high pour.
    var upwellingCrema: Float = 0.75
    /// Slosh damping ratio (Reduce Motion raises it to `reducedMotionSloshDamping`).
    var sloshDamping: Float = 0.07
    var reducedMotionSloshDamping: Float = 0.7
    /// Surface velocity per unit slope rate from sloshing (dimensionless).
    var sloshDrift: Float = 0.5
    /// Spin-up time of the liquid when the cup rotates about its axis (s).
    var swirlSpinUp: Float = 2.5

    // MARK: Rendering

    /// Raised height of thick foam (cup radii, ~0.5 mm).
    var foamRelief: Float = 0.006
    /// Optical density of foam: opacity = 1 - exp(-k·F).
    var foamOpacity: Float = 3.6

    static let standard = SimulationTuning()
}
