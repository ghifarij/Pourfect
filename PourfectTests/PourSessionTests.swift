//
//  PourSessionTests.swift
//  PourfectTests
//
//  The composed input side, driven by scripted touches on the fixed-step clock.
//

import Foundation
import simd
import Testing
@testable import Pourfect

@MainActor
struct PourSessionTests {
    let motion = FakeCupMotion()
    let haptics = FakeHaptics()
    let session: PourSession

    init() {
        session = PourSession(motion: motion, haptics: haptics)
    }

    // MARK: Clock and fill

    @Test func startsWithOnlyEspresso() {
        let step = session.nextStep()
        #expect(isClose(step.fillFraction, 36.0 / 240.0))
        #expect(step.time == 0)
        #expect(step.jet.isPouring == false)
    }

    @Test func clockAdvancesOneFixedStepAtATime() {
        let times = session.run(seconds: 0.5).map(\.time)
        let expected = (0..<times.count).map { Double($0) * PourPhysics.stepDuration }
        #expect(zip(times, expected).allSatisfy { abs($0 - $1) < 1e-9 })
    }

    @Test func noTouchMeansNoMilk() {
        let steps = session.run(seconds: 2)
        #expect(steps.allSatisfy { $0.jet.isPouring == false })
        #expect(isClose(steps.last?.fillFraction ?? 0, 36.0 / 240.0))
    }

    @Test func fillIsEspressoPlusTheIntegralOfFlow() {
        session.press(at: SIMD2(0, -0.3))
        let steps = session.run(seconds: 5)
        var poured: Float = 0
        for step in steps {
            poured += step.jet.flowRate * Float(PourPhysics.stepDuration)
            #expect(isClose(step.fillFraction, (36 + poured) / 240, tolerance: 1e-5))
        }
        #expect(poured > 30)   // about 8 mL/s for 5 s, minus the ramp
    }

    @Test func pourStopsWhenTheCupIsFull() throws {
        session.press(at: SIMD2(0, -0.3))
        var elapsed = 0.0
        while session.isFull == false, elapsed < 60 {
            _ = session.nextStep()
            elapsed += PourPhysics.stepDuration
        }
        #expect(session.isFull)
        let after = session.run(seconds: 1)   // finger still down
        #expect(after.allSatisfy { $0.fillFraction == 1 })
        #expect(after.allSatisfy { $0.jet.isPouring == false && $0.jet.flowRate == 0 })
        #expect(session.gestureLog.tokens.last == .full)
        #expect(haptics.stopCount >= 1)
    }

    @Test func resetStartsAFreshCup() {
        session.press(at: SIMD2(0, -0.3))
        session.run(seconds: 3)
        session.reset()

        #expect(isClose(session.fillFraction, 36.0 / 240.0))
        #expect(session.gestureLog.events.isEmpty)
        #expect(session.isFull == false)
        #expect(haptics.stopCount >= 1)

        // The finger that was down before the reset doesn't pour until it lifts and presses again.
        let step = session.nextStep()
        #expect(step.time == 0)
        #expect(step.jet.isPouring == false)
        session.lift(at: SIMD2(0, -0.3))
        session.press(at: SIMD2(0, -0.3))
        #expect(session.run(seconds: 0.5).last?.jet.isPouring == true)
    }

    // MARK: Automatic pitcher height

    @Test func pitcherComesDownOnceHalfFullAndLevel() {
        session.press(at: SIMD2(0, -0.3))
        session.pourUntilLow(at: SIMD2(0, -0.3))
        let step = session.nextStep()
        #expect(step.fillFraction > 0.45 && step.fillFraction < 0.65)
        #expect(isClose(step.jet.height, 0.015, tolerance: 1e-3))
        #expect(step.jet.floatFraction == 1)
    }

    @Test func pitcherStaysHighWhileTheCupIsTilted() {
        motion.pose = tiltedPose(degrees: 40)
        session.press(at: SIMD2(0, -0.3))
        let steps = session.run(seconds: 15)
        #expect(steps.last.map { $0.fillFraction > 0.6 } == true)
        #expect(steps.last.map { isClose($0.jet.height, 0.10, tolerance: 1e-4) } == true)
        #expect(steps.last?.jet.floatFraction == 0)
        #expect(isClose(session.debugState.tiltDegrees, 40, tolerance: 0.01))
    }

    @Test func stepCarriesTheCupPose() {
        motion.pose = tiltedPose(degrees: 12)
        #expect(session.nextStep().pose == tiltedPose(degrees: 12))
    }

    // MARK: Gesture log and haptics over a whole pour

    /// High fill, push, wiggle, cut-through, lift. Returns the cut-through steps.
    @discardableResult
    private func pourAHeartWithRipples() -> [PourStep] {
        let start = SIMD2<Float>(0, -0.2)
        session.press(at: start)
        session.pourUntilLow(at: start)
        session.run(seconds: 1)   // push
        session.drag(seconds: 2) { t in start + SIMD2(0.15 * Float(sin(2 * .pi * 4 * t)), 0) }
        // Ease back toward the near rim, then pull through the pattern at 4 cup radii/s.
        session.drag(seconds: 0.5) { t in start + SIMD2(0, -0.8 * Float(t)) }
        let cut = session.drag(seconds: 0.35) { t in SIMD2(0, -0.6 + 4 * Float(t)) }
        session.lift(at: SIMD2(0, 0.8))
        session.run(seconds: 0.2)
        return cut
    }

    @Test func wholePourIsTokenized() throws {
        pourAHeartWithRipples()
        let tokens = session.gestureLog.tokens
        // The slow move back toward the rim between the wiggle and the cut reads as a push.
        try #require(tokens.count == 6, "Got \(session.gestureLog.summary)")
        #expect(tokens[0] == .highFill)
        #expect(tokens[1] == .push)
        if case .wiggle(let count) = tokens[2] {
            #expect(count >= 10)
        } else {
            Issue.record("Expected a wiggle, got \(session.gestureLog.summary)")
        }
        #expect(Array(tokens[3...]) == [.push, .cutThrough, .lift])
    }

    @Test func cutThroughLiftsAndThinsTheStream() throws {
        let cut = pourAHeartWithRipples()
        let peak = try #require(cut.max { $0.jet.sinkStrength < $1.jet.sinkStrength })
        #expect(peak.jet.sinkStrength > 0.5)
        #expect(peak.jet.height > 0.03)
        #expect(peak.jet.streamRadius < 0.06)
        #expect(peak.jet.floatFraction < 0.5)
    }

    @Test func wiggleAloneIsNotACutThrough() {
        let start = SIMD2<Float>(0, -0.2)
        session.press(at: start)
        session.pourUntilLow(at: start)
        let steps = session.drag(seconds: 2) { t in start + SIMD2(0.15 * Float(sin(2 * .pi * 4 * t)), 0) }
        #expect(steps.allSatisfy { $0.jet.sinkStrength < 0.2 })
        #expect(session.gestureLog.tokens.contains(.cutThrough) == false)
    }

    @Test func hapticsGetOneCuePerStep() {
        session.start()
        #expect(haptics.prepareCount == 1)
        session.press(at: .zero)
        let steps = session.run(seconds: 1)
        #expect(haptics.cues.count == steps.count)
        #expect(haptics.cues.first?.intensity ?? 0 > 0)
        session.lift(at: .zero)
        session.run(seconds: 0.5)
        #expect(haptics.cues.last?.intensity == 0)
    }

    @Test func hapticIntensityFollowsFlow() {
        session.press(at: .zero)
        session.run(seconds: 0.05)
        let early = haptics.cues.last?.intensity ?? 0
        session.run(seconds: 1)
        let full = haptics.cues.last?.intensity ?? 0
        #expect(early >= PourTuning.standard.hapticMinIntensity)
        #expect(full > early)
    }

    @Test func hapticsMarkFoamCutAndWiggle() {
        pourAHeartWithRipples()
        let transients = haptics.transients
        #expect(transients.count(where: { $0 == .foamSurfaced }) == 1)
        #expect(transients.count(where: { $0 == .cutThrough }) == 1)
        #expect(transients.count(where: { $0 == .wiggleReversal }) >= 3)
    }

    @Test func highPourFeelsCrisperThanLowPour() throws {
        session.press(at: .zero)
        session.run(seconds: 1)
        let high = try #require(haptics.cues.last).sharpness
        session.pourUntilLow(at: .zero)
        session.run(seconds: 1)
        let low = try #require(haptics.cues.last).sharpness
        #expect(high > low)
    }
}
