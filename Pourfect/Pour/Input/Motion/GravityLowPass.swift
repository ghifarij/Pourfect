//
//  GravityLowPass.swift
//  Pourfect
//
//  Light first-order low-pass on the gravity direction, timed by sample timestamps.
//

import simd

nonisolated struct GravityLowPass: Sendable, Equatable {
    var timeConstant: Double
    private(set) var value: SIMD3<Float>?
    private var lastTimestamp: Double?

    init(timeConstant: Double) {
        self.timeConstant = timeConstant
    }

    /// Feeds one sample and returns the filtered unit gravity.
    /// A repeated or older timestamp returns the current value unchanged.
    @discardableResult
    mutating func update(_ gravity: SIMD3<Float>, timestamp: Double) -> SIMD3<Float> {
        guard let current = value, let last = lastTimestamp else {
            value = Self.normalized(gravity, fallback: CupLevelCalibration.levelGravity)
            lastTimestamp = timestamp
            return value ?? CupLevelCalibration.levelGravity
        }
        guard timestamp > last else { return current }
        let alpha = Float(PourMath.lowPassAlpha(timeConstant: timeConstant, dt: timestamp - last))
        let blended = current + (gravity - current) * alpha
        let next = Self.normalized(blended, fallback: current)
        value = next
        lastTimestamp = timestamp
        return next
    }

    mutating func reset() {
        value = nil
        lastTimestamp = nil
    }

    private static func normalized(_ v: SIMD3<Float>, fallback: SIMD3<Float>) -> SIMD3<Float> {
        let length = simd_length(v)
        return length > 1e-4 ? v / length : fallback
    }
}
