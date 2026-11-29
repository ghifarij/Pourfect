//
//  PourTuning.swift
//  Pourfect
//
//  Every tunable of the pour input side in one place. Units are in each comment.
//  The defaults are physically motivated (see the notes per group) and are the
//  starting point for tuning by feel on a real iPhone.
//

import CoreGraphics

nonisolated struct PourTuning: Sendable, Equatable {

    static let standard = PourTuning()

    // MARK: - Touch → stream

    /// How far above the fingertip the stream lands (pt). About one finger-width,
    /// so the finger never covers what it is drawing.
    var fingertipOffset: Double = 44
    /// Largest distance of the impact point from the cup centre (cup radii).
    /// A finger past the rim keeps the stream just inside it.
    var maxImpactRadius: Float = 0.97
    /// One Euro filter: cutoff (Hz) when the finger is still. Removes touch jitter.
    var positionMinCutoff: Double = 3.0
    /// One Euro filter: cutoff increase per cup radius/s of speed. Keeps wiggles (3–5 Hz)
    /// almost unattenuated (about 0.93 of their amplitude at 4 Hz).
    var positionBeta: Double = 2.0
    /// One Euro filter: cutoff (Hz) of its internal speed estimate.
    var positionDerivativeCutoff: Double = 1.0
    /// Low-pass cutoff (Hz) of the reported stream velocity across the surface.
    var velocityCutoff: Double = 8.0
    /// Time constant (s) of the "sustained" velocity. A wiggle averages out over it,
    /// a cut-through does not, which is how the two are told apart.
    var sustainedVelocityTimeConstant: Double = 0.1
    /// Fixed steps without a new touch sample before the finger counts as still
    /// and the velocity starts decaying. UIKit only reports touches that move.
    var stillStepsBeforeDecay: Int = 2
    /// Start of a press (s) over which the finger's resting contact radius is measured.
    var touchRadiusBaselineWindow: Double = 0.15
    /// Low-pass time constant (s) of the contact radius. `majorRadius` is coarse and noisy.
    var touchRadiusTimeConstant: Double = 0.25

    // MARK: - Pitcher (automatic height, flow ramp)

    /// High pour while the cup fills (m). Milk dives under the crema: v = 1.40 m/s.
    var highPourHeight: Float = 0.10
    /// Flow during the high pour (mL/s).
    var highPourFlow: Float = 8
    /// Low pour once the cup is half full and level (m). Spout almost on the surface: v = 0.54 m/s.
    var lowPourHeight: Float = 0.015
    /// Flow during the low pour (mL/s). Baristas pour faster when low to push the foam.
    var lowPourFlow: Float = 12
    /// Height the pitcher lifts to during a cut-through (m).
    var cutThroughHeight: Float = 0.06
    /// Flow during a cut-through (mL/s). A thin stream slices instead of depositing.
    var cutThroughFlow: Float = 4
    /// Fill fraction where the pitcher starts coming down…
    var lowPourFillStart: Float = 0.40
    /// …and where it is fully down (if the cup is level).
    var lowPourFillFull: Float = 0.55
    /// Cup tilt (degrees) under which the cup counts as fully level for the low pour.
    var levelTiltFullDegrees: Float = 20
    /// Cup tilt (degrees) above which the pitcher stays high. Between the two, it blends (about 25°).
    var levelTiltStartDegrees: Float = 30
    /// Time constant (s) of the pitcher moving between high and low. A smooth drop, never a jump.
    var pitcherMoveTimeConstant: Double = 0.4
    /// Time (s) for the flow to ramp up after touch down, like a pitcher tipping.
    var flowRampUpTime: Double = 0.3
    /// Time (s) for the flow to stop after lift, like a pitcher tipping back.
    var flowRampDownTime: Double = 0.1
    /// Sustained stream speed (cup radii/s) where a cut-through starts to register.
    /// A crossing cut moves 2 radii in about 0.4–0.6 s (3–5 r/s).
    var cutSpeedStart: Float = 1.8
    /// Sustained stream speed (cup radii/s) of a full cut-through.
    var cutSpeedFull: Float = 3.2
    /// Time constant (s) of the pitcher reacting to a cut-through.
    var cutResponseTimeConstant: Double = 0.06
    /// Ratio of the stream's footprint on the surface to the free jet's radius.
    /// The jet radius follows continuity, r = √(Q / (π v)); 1.35 makes the defaults land on
    /// about 0.04 r (high), 0.08 r (low) and 0.03 r (cut).
    var streamFootprintScale: Float = 1.35
    /// Whether pressing the finger flatter (larger `majorRadius`) pours a little more.
    var touchRadiusModulatesFlow: Bool = true
    /// Largest flow change from finger pressure (fraction, ±).
    var touchRadiusFlowRange: Float = 0.30
    /// Radius change (fraction of the resting radius) ignored as noise.
    var touchRadiusDeadZone: Float = 0.08
    /// Radius change beyond the dead zone (fraction) that gives the full flow change.
    var touchRadiusFullScale: Float = 0.25

    // MARK: - Jet (sink vs float)

    /// Density of steamed milk (kg/m³).
    var milkDensity: Float = 1030
    /// Dynamic pressure ρv² (Pa) at which half the milk floats. Set by the buoyancy and yield
    /// stress of the foam. 750 Pa ≈ a 3.7 cm drop: below about 2.5 cm everything floats,
    /// above about 5 cm everything dives.
    var foamRetentionPressure: Float = 750
    /// Half-width of the muddy partial-float band, as a fraction of `foamRetentionPressure`.
    var floatTransitionWidth: Float = 0.35
    /// Sink strength of a full cut-through.
    var maxSinkStrength: Float = 0.9
    /// Stream radius (cup radii) at or below which the stream counts as fully thin.
    var thinStreamRadius: Float = 0.04
    /// Stream radius (cup radii) at or above which the stream is too thick to slice.
    var thickStreamRadius: Float = 0.08
    /// Thinness never removes the sink completely (a thick fast stream still drags a little).
    var minThinnessFactor: Float = 0.25
    /// Heights (m) over which the stream gains enough speed to drag the surface down.
    var sinkHeightStart: Float = 0.02
    var sinkHeightFull: Float = 0.05

    // MARK: - Motion

    /// Device-motion update interval (s). Core Motion's processed rate is about 100 Hz.
    var motionUpdateInterval: Double = 1.0 / 100.0
    /// Low-pass time constant (s) on gravity. Light: removes sensor jitter, keeps tilt immediate.
    /// Rotation rate is never filtered on device, so slosh stays responsive.
    var gravityFilterTimeConstant: Double = 0.03
    /// Largest tilt (degrees) the debug tilt pad produces at its edge.
    var debugMaxTiltDegrees: Float = 60
    /// Smoothing (s) of the debug tilt pad, so mouse drags don't produce infinite angular speed.
    var debugTiltTimeConstant: Double = 0.08

    // MARK: - Gesture log

    /// Pitcher lowness above which the pour counts as a low pour.
    var lowPhaseLowness: Float = 0.5
    /// Hysteresis (degrees) for leaving "level" again.
    var levelHysteresisDegrees: Float = 3
    /// Side-to-side swing (cup radii) that counts as a wiggle direction change.
    var wiggleMinSwing: Float = 0.04
    /// Longest gap (s) between direction changes for them to belong to one wiggle.
    var wiggleMaxReversalInterval: Double = 0.6
    /// Shortest push or high-fill segment (s) worth logging.
    var minSegmentDuration: Double = 0.15
    /// Cut amount at which a cut-through begins, and where it ends again.
    var cutOnsetAmount: Float = 0.5
    var cutReleaseAmount: Float = 0.25

    // MARK: - Haptics

    /// Continuous intensity floor while pouring, so a trickle is still felt.
    var hapticMinIntensity: Float = 0.15
    /// Continuous intensity = (Q / reference)^exponent.
    var hapticIntensityExponent: Float = 0.7
    /// Flow (mL/s) that gives full continuous intensity.
    var hapticReferenceFlow: Float = 14
    /// Sharpness range: dull for a low heavy stream, crisp for a high thin one.
    var hapticMinSharpness: Float = 0.2
    var hapticMaxSharpness: Float = 0.8
    /// Float fraction that marks foam first surfacing (the "catch"), once per pour.
    var foamSurfaceThreshold: Float = 0.5
    /// Shortest gap (s) between wiggle-reversal taps, so fast wiggles don't buzz.
    var wiggleTransientMinInterval: Double = 0.12
}

nonisolated extension PourTuning {
    var levelTiltFull: Float { levelTiltFullDegrees * .pi / 180 }
    var levelTiltStart: Float { levelTiltStartDegrees * .pi / 180 }
    var levelHysteresis: Float { levelHysteresisDegrees * .pi / 180 }
    var debugMaxTilt: Float { debugMaxTiltDegrees * .pi / 180 }
}
