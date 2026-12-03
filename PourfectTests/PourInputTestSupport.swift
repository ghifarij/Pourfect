//
//  PourInputTestSupport.swift
//  PourfectTests
//
//  Fakes and trace helpers for the pour input tests. CPU only.
//

import CoreGraphics
import simd
@testable import Pourfect

@MainActor
final class FakeCupMotion: CupMotionSource {
    var pose: CupPose = .level
    private(set) var isStarted = false
    private(set) var calibrationCount = 0
    var calibration: CupLevelCalibration = .identity

    var currentPose: CupPose { pose }
    func start() { isStarted = true }
    func stop() { isStarted = false }
    func calibrateLevel() { calibrationCount += 1 }
}

@MainActor
final class FakeHaptics: PourHapticsOutput {
    private(set) var cues: [PourHapticCue] = []
    private(set) var prepareCount = 0
    private(set) var stopCount = 0

    var transients: [PourHapticTransient] { cues.flatMap(\.transients) }

    func prepare() { prepareCount += 1 }
    func apply(_ cue: PourHapticCue) { cues.append(cue) }
    func stopAll() { stopCount += 1 }
}

func isClose(_ a: Float, _ b: Float, tolerance: Float = 1e-4) -> Bool {
    abs(a - b) <= tolerance
}

func isClose(_ a: SIMD2<Float>, _ b: SIMD2<Float>, tolerance: Float = 1e-4) -> Bool {
    simd_length(a - b) <= tolerance
}

/// Gravity for a cup tilted by `degrees` with the liquid pooling toward the bottom of the screen.
func tiltedPose(degrees: Float) -> CupPose {
    let angle = degrees * .pi / 180
    return CupPose(gravity: SIMD3(0, -sin(angle), -cos(angle)), rotationRate: .zero)
}

extension CupGeometry {
    /// Where to put the fingertip so the stream lands on `cup` (the stream is offset above the finger).
    func fingertip(for cup: SIMD2<Float>, offset: Double = PourTuning.standard.fingertipOffset) -> CGPoint {
        let landing = viewPoint(fromCup: cup)
        return CGPoint(x: landing.x, y: landing.y + offset)
    }
}

/// Scripted touches on the session's fixed clock: one touch sample per step.
@MainActor
extension PourSession {
    func press(at cup: SIMD2<Float>, radius: Double = 20) {
        handleTouch(PourTouchEvent(phase: .began, samples: [sample(cup, radius: radius)]))
    }

    func move(to cup: SIMD2<Float>, radius: Double = 20) {
        handleTouch(PourTouchEvent(phase: .moved, samples: [sample(cup, radius: radius)]))
    }

    func lift(at cup: SIMD2<Float>) {
        handleTouch(PourTouchEvent(phase: .ended, samples: [sample(cup, radius: 20)]))
    }

    /// Runs `seconds` of fixed steps without new touch samples.
    @discardableResult
    func run(seconds: Double) -> [PourStep] {
        (0..<stepCount(seconds)).map { _ in nextStep() }
    }

    /// Runs `seconds` of fixed steps, moving the finger along `path` (t = seconds into this call).
    @discardableResult
    func drag(seconds: Double, along path: (Double) -> SIMD2<Float>) -> [PourStep] {
        (0..<stepCount(seconds)).map { index in
            move(to: path(Double(index) * PourPhysics.stepDuration))
            return nextStep()
        }
    }

    /// Holds the stream still until the pitcher is fully down (bounded, so a bug can't hang).
    func pourUntilLow(at cup: SIMD2<Float>, maxSeconds: Double = 30) {
        var elapsed = 0.0
        while debugState.lowness < 0.995, elapsed < maxSeconds {
            _ = nextStep()
            elapsed += PourPhysics.stepDuration
        }
    }

    private func sample(_ cup: SIMD2<Float>, radius: Double) -> TouchSample {
        TouchSample(location: geometry.fingertip(for: cup), majorRadius: radius, timestamp: time)
    }

    private func stepCount(_ seconds: Double) -> Int {
        Int((seconds / PourPhysics.stepDuration).rounded())
    }
}

extension GestureLog {
    /// A log with one event per token, a second apart, for pour-end tests.
    static func of(_ tokens: [GestureToken], cutDuration: Double = 0.4, cutLength: Float = 0.8) -> GestureLog {
        var log = GestureLog()
        for (i, token) in tokens.enumerated() {
            let isCut = token == .cutThrough
            log.insert(GestureEvent(token: token, start: Double(i), duration: isCut ? cutDuration : 0.5,
                                    pathLength: isCut ? cutLength : 0))
        }
        return log
    }
}
