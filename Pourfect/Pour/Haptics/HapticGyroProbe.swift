//
//  HapticGyroProbe.swift
//  Pourfect
//
//  DEBUG only. Tests the risk that the Taptic Engine's vibration disturbs the gyroscope.
//  With the phone held still: about 3 s of device motion with the continuous haptic off,
//  then about 3 s with it on at full intensity. Reports the noise of both and a verdict.
//

#if DEBUG
import CoreMotion
import Foundation
import Observation
import simd

@Observable
final class HapticGyroProbe {
    enum State: Equatable {
        case idle
        case measuring(String)
        case finished(HapticGyroReport)
        case failed(String)
    }

    private(set) var state: State = .idle

    var isRunning: Bool {
        if case .measuring = state { true } else { false }
    }

    @ObservationIgnored private let manager: CMMotionManager
    @ObservationIgnored private let phaseDuration: Duration
    @ObservationIgnored private let settleDuration: Duration

    init(
        manager: CMMotionManager = SharedMotionManager.shared,
        phaseDuration: Duration = .seconds(3),
        settleDuration: Duration = .milliseconds(400)
    ) {
        self.manager = manager
        self.phaseDuration = phaseDuration
        self.settleDuration = settleDuration
    }

    /// Runs the probe with the given haptics player. Hold the phone still for about 7 s.
    func run(haptics: PourHaptics) async {
        guard isRunning == false else { return }
        guard manager.isDeviceMotionAvailable else {
            state = .failed("No motion sensors here. Run the probe on a real iPhone.")
            return
        }
        guard haptics.supportsHaptics else {
            state = .failed("No haptics here. Run the probe on a real iPhone.")
            return
        }

        let startedMotion = manager.isDeviceMotionActive == false
        if startedMotion {
            manager.deviceMotionUpdateInterval = PourTuning.standard.motionUpdateInterval
            manager.startDeviceMotionUpdates()
        }
        let wasEnabled = haptics.isEnabled
        haptics.isEnabled = true
        haptics.prepare()
        defer {
            haptics.stopAll()
            haptics.isEnabled = wasEnabled
            if startedMotion { manager.stopDeviceMotionUpdates() }
        }

        do {
            state = .measuring("Hold still: haptics off…")
            try await Task.sleep(for: settleDuration)
            let off = try await record()

            state = .measuring("Hold still: haptics on…")
            haptics.apply(PourHapticCue(intensity: 1, sharpness: 0.5))
            try await Task.sleep(for: settleDuration)
            let on = try await record(keepingAlive: haptics)
            haptics.stopAll()

            state = .finished(HapticGyroReport(hapticsOff: off, hapticsOn: on))
        } catch {
            state = .failed("Probe cancelled.")
        }
    }

    func dismiss() {
        guard isRunning == false else { return }
        state = .idle
    }

    /// Polls device motion for one phase, keeping only new samples.
    private func record(keepingAlive haptics: PourHaptics? = nil) async throws -> MotionJitter {
        var rates: [SIMD3<Double>] = []
        var gravities: [SIMD3<Double>] = []
        var lastTimestamp: TimeInterval = -1
        let clock = ContinuousClock()
        let end = clock.now.advanced(by: phaseDuration)
        while clock.now < end {
            if let motion = manager.deviceMotion, motion.timestamp > lastTimestamp {
                lastTimestamp = motion.timestamp
                rates.append(SIMD3(motion.rotationRate.x, motion.rotationRate.y, motion.rotationRate.z))
                gravities.append(SIMD3(motion.gravity.x, motion.gravity.y, motion.gravity.z))
            }
            haptics?.apply(PourHapticCue(intensity: 1, sharpness: 0.5))
            try await Task.sleep(for: .milliseconds(5))
        }
        return MotionJitter(rotationRates: rates, gravities: gravities)
    }
}
#endif
