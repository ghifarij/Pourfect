//
//  PourContracts.swift
//  Pourfect
//
//  The seam between the pour *input* side (touch, motion, pitcher, jet model, haptics)
//  and the pour *simulation* side (Metal fluid solver + renderer).
//
//  Input side produces one `PourStep` per fixed simulation step.
//  Simulation side consumes it and never reaches back into touch or motion directly.
//
//  Coordinate system ("cup space"), shared by both sides:
//  - Origin at the centre of the cup's liquid surface, seen from above.
//  - Unit length = the cup's inner radius, so the rim is at length 1.
//  - +x points to the right of the screen, +y to the top of the screen (away from the user).
//

import CoreGraphics
import simd

/// Fixed physics constants shared by both sides. Physics must be identical on every device.
nonisolated enum PourPhysics {
    /// Fixed simulation timestep (s). The display may run faster; physics never does.
    static let stepDuration: Double = 1.0 / 60.0
    /// Standard gravity (m/s²).
    static let gravity: Float = 9.81
    /// Inner diameter of the virtual latte cup at the liquid surface (m).
    static let cupDiameter: Float = 0.090
    /// Total liquid capacity of the cup (mL).
    static let cupCapacity: Float = 240
    /// Espresso already in the cup when a pour starts (mL).
    static let espressoVolume: Float = 36
}

/// How the cup is held. Produced from Core Motion (device) or a debug control (Simulator).
nonisolated struct CupPose: Sendable, Equatable {
    /// Unit gravity direction expressed in the cup frame.
    /// (0, 0, -1) = phone flat, screen up, cup perfectly level.
    /// A non-zero x/y component means the cup is tilted and liquid pools toward that side.
    var gravity: SIMD3<Float>
    /// Angular velocity of the cup (rad/s), cup frame. Drives slosh.
    var rotationRate: SIMD3<Float>

    static let level = CupPose(gravity: SIMD3(0, 0, -1), rotationRate: .zero)

    /// Tilt angle away from level, in radians (0 = level).
    var tiltAngle: Float { acos(min(max(-gravity.z, -1), 1)) }
}

/// The milk stream at the moment it meets the surface, for one simulation step.
nonisolated struct JetFrame: Sendable, Equatable {
    /// True while milk is flowing.
    var isPouring: Bool
    /// Where the stream lands, in cup space.
    var impact: SIMD2<Float>
    /// How fast the landing point moves across the surface (cup radii per second).
    var impactVelocity: SIMD2<Float>
    /// Volumetric flow rate (mL/s).
    var flowRate: Float
    /// Spout-to-surface height (m). Set automatically from fill level and tilt.
    var height: Float
    /// Impact speed (m/s) = sqrt(2 g H).
    var impactSpeed: Float
    /// Radius of the stream where it meets the surface (cup radii).
    var streamRadius: Float
    /// 0...1: share of the milk that stays on the surface as foam (1 = full low "float" pour,
    /// 0 = everything dives under the crema).
    var floatFraction: Float
    /// 0...1: strength of the line sink along the stream's path (the cut-through).
    /// High when the stream is thin and fast and moving across the surface.
    var sinkStrength: Float

    static let idle = JetFrame(
        isPouring: false, impact: .zero, impactVelocity: .zero, flowRate: 0,
        height: 0, impactSpeed: 0, streamRadius: 0, floatFraction: 0, sinkStrength: 0
    )
}

/// Everything the simulation needs for one fixed step.
nonisolated struct PourStep: Sendable, Equatable {
    var jet: JetFrame
    var pose: CupPose
    /// 0 = espresso only, 1 = cup full. Integrated on the CPU from flow rate; never read back from the GPU.
    var fillFraction: Float
    /// Seconds since the pour session started (fixed-step clock).
    var time: Double
}

/// Supplies one `PourStep` per fixed simulation step. Implemented by the input side.
protocol PourStepSource: AnyObject {
    /// Called exactly once per fixed step, in order, with dt = `PourPhysics.stepDuration`.
    func nextStep() -> PourStep
}

/// Where the cup sits on screen. Both the renderer and the touch mapping must use this,
/// so a finger and the pixels under it always agree.
nonisolated struct CupGeometry: Sendable, Equatable {
    /// Cup centre in view points.
    var center: CGPoint
    /// Inner radius of the cup (liquid surface edge) in view points.
    var radius: CGFloat

    /// The cup fills most of the width and sits slightly above the vertical centre,
    /// leaving room below for the hand that pours.
    static func fitting(_ size: CGSize) -> CupGeometry {
        let radius = min(size.width * 0.44, size.height * 0.30)
        return CupGeometry(center: CGPoint(x: size.width / 2, y: size.height * 0.42), radius: radius)
    }

    /// View point → cup space (+y up).
    func cupPoint(fromView p: CGPoint) -> SIMD2<Float> {
        SIMD2(Float((p.x - center.x) / radius), Float((center.y - p.y) / radius))
    }

    /// Cup space → view point.
    func viewPoint(fromCup c: SIMD2<Float>) -> CGPoint {
        CGPoint(x: center.x + CGFloat(c.x) * radius, y: center.y - CGFloat(c.y) * radius)
    }
}
