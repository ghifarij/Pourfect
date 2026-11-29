//
//  CupLevelCalibration.swift
//  Pourfect
//
//  People hold a phone-as-cup at a natural angle, not flat. Calibration captures that
//  hold as "level" and rotates every later reading into the cup frame.
//

import simd

nonisolated struct CupLevelCalibration: Sendable, Equatable {
    /// Gravity in the cup frame when the cup is level.
    static let levelGravity = SIMD3<Float>(0, 0, -1)

    static let identity = CupLevelCalibration(reference: levelGravity)

    /// Device-frame gravity that counts as level.
    let reference: SIMD3<Float>
    /// Rotation from the device frame to the cup frame.
    private let rotation: simd_quatf

    /// - Parameter reference: device-frame gravity of the hold to treat as level.
    ///   A zero vector, or a phone held screen-down (more than about 87° from flat
    ///   pointing the other way), can't be a cup and falls back to flat.
    init(reference: SIMD3<Float>) {
        let length = simd_length(reference)
        var unit = length > 1e-4 ? reference / length : Self.levelGravity
        if simd_dot(unit, Self.levelGravity) < -0.05 {
            unit = Self.levelGravity
        }
        self.reference = unit
        rotation = simd_quatf(from: unit, to: Self.levelGravity)
    }

    /// Expresses a device-frame reading in the cup frame.
    func cupPose(gravity: SIMD3<Float>, rotationRate: SIMD3<Float>) -> CupPose {
        let length = simd_length(gravity)
        let unit = length > 1e-4 ? gravity / length : reference
        return CupPose(gravity: rotation.act(unit), rotationRate: rotation.act(rotationRate))
    }
}
