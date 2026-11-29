//
//  DebugTiltSource.swift
//  Pourfect
//
//  DEBUG only. Stands in for Core Motion in the Simulator, which has no motion sensors.
//  Driven by `DebugTiltPad`.
//

#if DEBUG
import Foundation
import Observation
import simd

@Observable
final class DebugTiltSource: CupMotionSource {
    /// Pad position, unit disc. The direction is where the liquid pools (the cup's low side),
    /// in cup space (+y = top of the screen). The length scales up to the maximum tilt.
    var stick: SIMD2<Float> = .zero {
        didSet {
            let length = simd_length(stick)
            if length > 1 { stick /= length }
        }
    }

    /// Tilt the pad is asking for, before smoothing and calibration (degrees).
    var requestedTiltDegrees: Float { simd_length(stick) * tuning.debugMaxTiltDegrees }

    @ObservationIgnored private let tuning: PourTuning
    @ObservationIgnored private let clock: () -> Double
    @ObservationIgnored private var calibration: CupLevelCalibration = .identity
    @ObservationIgnored private var smoothedGravity = CupLevelCalibration.levelGravity
    @ObservationIgnored private var rotationRate: SIMD3<Float> = .zero
    @ObservationIgnored private var lastTime: Double?

    init(tuning: PourTuning = .standard, clock: @escaping () -> Double = { ProcessInfo.processInfo.systemUptime }) {
        self.tuning = tuning
        self.clock = clock
    }

    var currentPose: CupPose {
        advance()
        return calibration.cupPose(gravity: smoothedGravity, rotationRate: rotationRate)
    }

    func start() {
        lastTime = nil
    }

    func stop() {
        rotationRate = .zero
    }

    func calibrateLevel() {
        advance()
        calibration = CupLevelCalibration(reference: smoothedGravity)
    }

    /// Gravity for a stick position: tilt toward the stick direction.
    static func gravity(forStick stick: SIMD2<Float>, maxTilt: Float) -> SIMD3<Float> {
        let length = min(simd_length(stick), 1)
        guard length > 1e-5 else { return CupLevelCalibration.levelGravity }
        let direction = stick / simd_length(stick)
        let angle = length * maxTilt
        return SIMD3(direction.x * sin(angle), direction.y * sin(angle), -cos(angle))
    }

    private func advance() {
        let now = clock()
        let target = Self.gravity(forStick: stick, maxTilt: tuning.debugMaxTilt)
        guard let last = lastTime else {
            lastTime = now
            smoothedGravity = target
            return
        }
        let dt = now - last
        guard dt > 0 else { return }
        lastTime = now
        let alpha = Float(PourMath.lowPassAlpha(timeConstant: tuning.debugTiltTimeConstant, dt: dt))
        let previous = smoothedGravity
        smoothedGravity = simd_normalize(previous + (target - previous) * alpha)
        // For a world-fixed gravity seen from a rotating body, ġ = g × ω, so ω⊥ = ġ × g.
        let gravityRate = (smoothedGravity - previous) / Float(dt)
        rotationRate = simd_cross(gravityRate, smoothedGravity)
    }
}
#endif
