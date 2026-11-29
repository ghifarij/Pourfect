//
//  MotionJitter.swift
//  Pourfect
//
//  Noise statistics for a stretch of device motion recorded while the phone is held still,
//  and the verdict of comparing haptics off against haptics on. Pure, so it is unit-tested.
//

import Foundation
import simd

nonisolated struct MotionJitter: Sendable, Equatable {
    /// RMS deviation of the rotation rate from its mean (rad/s).
    var rotationRMS: Double
    /// RMS angle between each gravity sample and the mean gravity (degrees).
    var gravityJitterDegrees: Double
    var sampleCount: Int

    static let empty = MotionJitter(rotationRMS: 0, gravityJitterDegrees: 0, sampleCount: 0)

    init(rotationRMS: Double, gravityJitterDegrees: Double, sampleCount: Int) {
        self.rotationRMS = rotationRMS
        self.gravityJitterDegrees = gravityJitterDegrees
        self.sampleCount = sampleCount
    }

    init(rotationRates: [SIMD3<Double>], gravities: [SIMD3<Double>]) {
        let count = min(rotationRates.count, gravities.count)
        guard count > 1 else {
            self = .empty
            return
        }
        let rates = rotationRates.prefix(count)
        let meanRate = rates.reduce(SIMD3<Double>.zero, +) / Double(count)
        let rateVariance = rates.reduce(0) { $0 + simd_length_squared($1 - meanRate) } / Double(count)

        let gravitySlice = gravities.prefix(count)
        let gravitySum = gravitySlice.reduce(SIMD3<Double>.zero, +)
        let meanGravity = simd_length(gravitySum) > 0 ? simd_normalize(gravitySum) : SIMD3(0, 0, -1)
        let angleSquares = gravitySlice.reduce(0.0) { total, g in
            let unit = simd_length(g) > 0 ? simd_normalize(g) : meanGravity
            let angle = acos(min(max(simd_dot(unit, meanGravity), -1), 1))
            return total + angle * angle
        }
        let gravityRMS = (angleSquares / Double(count)).squareRoot() * 180 / .pi

        self.init(rotationRMS: rateVariance.squareRoot(), gravityJitterDegrees: gravityRMS, sampleCount: count)
    }

    var rotationRMSDegreesPerSecond: Double { rotationRMS * 180 / .pi }
}

nonisolated struct HapticGyroReport: Sendable, Equatable {
    nonisolated enum Verdict: Sendable, Equatable {
        /// Haptics change the readings by less than anything the pour can feel.
        case negligible
        /// Measurable, but light filtering of rotation rate while haptics play would hide it.
        case minor
        /// Big enough to stir the slosh. Lower haptic intensity or gate rotation rate while pouring.
        case significant
        /// Not enough samples (no motion sensors or no haptics).
        case inconclusive
    }

    var hapticsOff: MotionJitter
    var hapticsOn: MotionJitter

    /// Added rotation noise (rad/s) below which the pour can't notice. Deliberate pouring
    /// rotations are about 0.5–2 rad/s; 0.02 rad/s is about 1°/s.
    static let negligibleRotationIncrease = 0.02
    /// Added rotation noise (rad/s) above which slosh would visibly react.
    static let significantRotationIncrease = 0.08
    /// Added gravity jitter (degrees) below which tilt can't notice.
    static let negligibleGravityIncrease = 0.2
    /// Added gravity jitter (degrees) above which tilt would visibly wobble.
    static let significantGravityIncrease = 1.0

    var rotationIncrease: Double { hapticsOn.rotationRMS - hapticsOff.rotationRMS }
    var gravityIncrease: Double { hapticsOn.gravityJitterDegrees - hapticsOff.gravityJitterDegrees }

    /// Haptics-on noise as a multiple of haptics-off noise.
    var rotationRatio: Double {
        hapticsOn.rotationRMS / max(hapticsOff.rotationRMS, 1e-6)
    }

    var verdict: Verdict {
        guard hapticsOff.sampleCount >= 50, hapticsOn.sampleCount >= 50 else { return .inconclusive }
        if rotationIncrease > Self.significantRotationIncrease || gravityIncrease > Self.significantGravityIncrease {
            return .significant
        }
        if rotationIncrease > Self.negligibleRotationIncrease || gravityIncrease > Self.negligibleGravityIncrease {
            return .minor
        }
        return .negligible
    }

    var summary: String {
        let off = hapticsOff
        let on = hapticsOn
        let rates = "Rotation RMS off \(Self.format(off.rotationRMSDegreesPerSecond)) °/s, on \(Self.format(on.rotationRMSDegreesPerSecond)) °/s (×\(Self.format(rotationRatio)))"
        let gravity = "Gravity jitter off \(Self.format(off.gravityJitterDegrees))°, on \(Self.format(on.gravityJitterDegrees))°"
        let verdictText = switch verdict {
        case .negligible: "Negligible: haptics don't disturb the motion the pour uses."
        case .minor: "Minor: filter rotation rate lightly while haptics play."
        case .significant: "Significant: haptics disturb motion. Lower intensity or gate rotation rate while pouring."
        case .inconclusive: "Inconclusive: too few samples (needs a real iPhone with haptics)."
        }
        return "\(rates)\n\(gravity)\n\(verdictText)"
    }

    private static func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(3)))
    }
}
