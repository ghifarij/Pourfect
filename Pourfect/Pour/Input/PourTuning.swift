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
    /// Fixed steps without a new touch sample before the finger counts as still
    /// and the velocity starts decaying. UIKit only reports touches that move.
    var stillStepsBeforeDecay: Int = 2

    // MARK: - Stream

    /// High pour while the cup fills (m). Milk dives under the crema: v = 1.40 m/s.
    var highPourHeight: Float = 0.10
    /// Low pour while drawing (m). Spout almost on the surface: v = 0.54 m/s.
    var lowPourHeight: Float = 0.015
    /// Ratio of the stream's footprint on the surface to the free jet's radius.
    /// The jet radius follows continuity, r = √(Q / (π v)).
    var streamFootprintScale: Float = 1.35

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
}

nonisolated extension PourTuning {
    var debugMaxTilt: Float { debugMaxTiltDegrees * .pi / 180 }
}
