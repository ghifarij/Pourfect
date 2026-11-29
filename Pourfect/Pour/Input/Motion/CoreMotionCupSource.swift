//
//  CoreMotionCupSource.swift
//  Pourfect
//
//  Cup pose from Core Motion device motion. Polled once per simulation step instead of
//  using a handler queue, so the pose is always the newest sample and never queued behind.
//

import CoreMotion
import simd

/// The app's single `CMMotionManager`. More than one instance degrades update rates.
enum SharedMotionManager {
    static let shared = CMMotionManager()
}

final class CoreMotionCupSource: CupMotionSource {
    /// The calibrated level hold. Settable so a saved calibration can be restored.
    var calibration: CupLevelCalibration = .identity

    var isAvailable: Bool { manager.isDeviceMotionAvailable }

    private let manager: CMMotionManager
    private let tuning: PourTuning
    private var gravityFilter: GravityLowPass
    private var latestRotationRate: SIMD3<Float> = .zero
    private var lastTimestamp: Double = -1
    private var calibrateOnNextSample = false

    init(manager: CMMotionManager = SharedMotionManager.shared, tuning: PourTuning = .standard) {
        self.manager = manager
        self.tuning = tuning
        gravityFilter = GravityLowPass(timeConstant: tuning.gravityFilterTimeConstant)
    }

    var currentPose: CupPose {
        refresh()
        let gravity = gravityFilter.value ?? calibration.reference
        return calibration.cupPose(gravity: gravity, rotationRate: latestRotationRate)
    }

    func start() {
        guard manager.isDeviceMotionAvailable, manager.isDeviceMotionActive == false else { return }
        manager.deviceMotionUpdateInterval = tuning.motionUpdateInterval
        // Only gravity and rotation rate are used, so the cheapest frame (no magnetometer) is enough.
        if CMMotionManager.availableAttitudeReferenceFrames().contains(.xArbitraryZVertical) {
            manager.startDeviceMotionUpdates(using: .xArbitraryZVertical)
        } else {
            manager.startDeviceMotionUpdates()
        }
    }

    func stop() {
        guard manager.isDeviceMotionActive else { return }
        manager.stopDeviceMotionUpdates()
        gravityFilter.reset()
        latestRotationRate = .zero
        lastTimestamp = -1
    }

    func calibrateLevel() {
        refresh()
        if let gravity = gravityFilter.value {
            calibration = CupLevelCalibration(reference: gravity)
        } else {
            calibrateOnNextSample = true
        }
    }

    /// Pulls the newest device-motion sample, if there is one we haven't seen.
    private func refresh() {
        guard let motion = manager.deviceMotion, motion.timestamp > lastTimestamp else { return }
        lastTimestamp = motion.timestamp
        let gravity = SIMD3<Float>(Float(motion.gravity.x), Float(motion.gravity.y), Float(motion.gravity.z))
        gravityFilter.update(gravity, timestamp: motion.timestamp)
        // Rotation rate stays unfiltered: slosh must react to the hand immediately.
        latestRotationRate = SIMD3<Float>(
            Float(motion.rotationRate.x), Float(motion.rotationRate.y), Float(motion.rotationRate.z)
        )
        if calibrateOnNextSample, let filtered = gravityFilter.value {
            calibration = CupLevelCalibration(reference: filtered)
            calibrateOnNextSample = false
        }
    }
}
