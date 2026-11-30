//
//  LiveCupHold.swift
//  Pourfect
//
//  The cup as it is held right now, outside a pour: onboarding's live tilting cup and the
//  "set level" taps in onboarding and Settings. Owns its own motion source (Core Motion on a
//  device, the debug tilt pad's source in a DEBUG Simulator build).
//

import Foundation
import Observation
import simd

@Observable
final class LiveCupHold {
    @ObservationIgnored let source: any CupMotionSource
    @ObservationIgnored private var isRunning = false

    init(calibration: CupLevelCalibration = .identity) {
        source = CupMotionSources.makeDefault(calibration: calibration)
    }

    func start() {
        guard isRunning == false else { return }
        isRunning = true
        source.start()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        source.stop()
    }

    /// The cup-frame gravity's x/y: where the liquid pools. Read it once per frame.
    var tilt: SIMD2<Float> {
        let gravity = source.currentPose.gravity
        return SIMD2(gravity.x, gravity.y)
    }

    /// Treats the current hold as level and returns the calibration to save. Core Motion may
    /// not have delivered a sample yet; it then calibrates on the next one, so this waits
    /// briefly for it.
    func setLevel() async -> CupLevelCalibration {
        let before = source.calibration
        source.calibrateLevel()
        for _ in 0..<10 where source.calibration == before {
            _ = source.currentPose
            try? await Task.sleep(for: .milliseconds(30))
        }
        return source.calibration
    }
}
