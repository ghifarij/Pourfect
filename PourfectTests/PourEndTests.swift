//
//  PourEndTests.swift
//  PourfectTests
//
//  The pour ends when the finger lifts after the cut-through, or when the cup is full.
//

import Foundation
import simd
import Testing
@testable import Pourfect

struct PourEndDetectorTests {
    @Test func liftAfterTheCutEndsThePour() {
        let log = GestureLog.of([.highFill, .level, .push, .cutThrough, .lift])
        #expect(PourEndDetector.reason(log: log, isFull: false) == .liftAfterCut)
    }

    @Test func liftWithoutACutIsAPause() {
        let log = GestureLog.of([.highFill, .level, .push, .lift])
        #expect(PourEndDetector.reason(log: log, isFull: false) == nil)
    }

    @Test func cutStillPouringIsNotTheEnd() {
        let log = GestureLog.of([.highFill, .push, .cutThrough])
        #expect(PourEndDetector.reason(log: log, isFull: false) == nil)
    }

    @Test func aFullCupEndsThePour() {
        #expect(PourEndDetector.reason(log: GestureLog.of([.highFill, .push, .full]), isFull: true) == .cupFull)
        #expect(PourEndDetector.reason(log: GestureLog(), isFull: true) == .cupFull)
    }

    @Test func anEmptyLogIsNotTheEnd() {
        #expect(PourEndDetector.reason(log: GestureLog(), isFull: false) == nil)
    }
}

@MainActor
struct PourSessionEndTests {
    let session = PourSession(motion: FakeCupMotion(), haptics: FakeHaptics())

    private func pourAHeart() {
        let start = SIMD2<Float>(0, -0.2)
        session.press(at: start)
        session.pourUntilLow(at: start)
        session.run(seconds: 1)
        session.drag(seconds: 0.5) { t in start + SIMD2(0, -0.8 * Float(t)) }
        session.drag(seconds: 0.35) { t in SIMD2(0, -0.6 + 4 * Float(t)) }
        session.lift(at: SIMD2(0, 0.8))
        session.run(seconds: 0.2)
    }

    @Test func liftingAfterTheCutEndsThePour() {
        pourAHeart()
        #expect(session.gestureLog.tokens.contains(.cutThrough))
        #expect(session.endReason == .liftAfterCut)
    }

    @Test func liftingWithoutACutDoesNotEndThePour() {
        let start = SIMD2<Float>(0, -0.2)
        session.press(at: start)
        session.pourUntilLow(at: start)
        session.run(seconds: 1)
        session.lift(at: start)
        session.run(seconds: 0.5)
        #expect(session.endReason == nil)
        // Pressing again carries on pouring the same cup.
        session.press(at: start)
        #expect(session.run(seconds: 0.3).contains { $0.jet.isPouring })
    }

    @Test func aFullCupEndsThePour() {
        session.press(at: SIMD2(0, -0.3))
        var elapsed = 0.0
        while session.isFull == false, elapsed < 60 {
            _ = session.nextStep()
            elapsed += PourPhysics.stepDuration
        }
        #expect(session.endReason == .cupFull)
    }

    @Test func nothingPoursAfterTheEndUntilReset() {
        pourAHeart()
        let fill = session.nextStep().fillFraction
        session.press(at: SIMD2(0, -0.2))
        let after = session.run(seconds: 0.5)
        #expect(after.allSatisfy { $0.jet.isPouring == false })
        #expect(after.allSatisfy { $0.fillFraction == fill })
        #expect(session.endReason == .liftAfterCut)
    }

    @Test func resetClearsTheEndAndNeverProducesOne() {
        pourAHeart()
        session.reset()
        #expect(session.endReason == nil)
        session.run(seconds: 1)
        #expect(session.endReason == nil)
    }
}

struct FoamSnapshotCodecTests {
    @Test func roundTripKeepsFoamAndMilkWithinOneStep() throws {
        let snapshot = FoamSnapshot.make(n: 32) { p in max(0, 1.6 - 2 * simd_length(p)) }
        let decoded = try FoamSnapshot(encoded: snapshot.encoded())
        #expect(decoded.width == 32 && decoded.height == 32)
        for (a, b) in zip(snapshot.foam, decoded.foam) { #expect(abs(a - b) <= 2.0 / 255 + 1e-6) }
        for (a, b) in zip(snapshot.milk, decoded.milk) { #expect(abs(a - b) <= 1.0 / 255 + 1e-6) }
    }

    @Test func rejectsSomethingThatIsNotAFixture() {
        #expect(throws: (any Error).self) { try FoamSnapshot(encoded: Data("hello".utf8)) }
    }

    @Test(arguments: ScriptedPattern.allCases.map(\.rawValue) + ReferenceFixtures.sloppy + ReferenceFixtures.captured)
    func everyFixtureLoads(name: String) throws {
        let snapshot = try ReferenceFixtures.snapshot(name)
        #expect(snapshot.width == ReferencePourExporter.fixtureResolution)
        #expect(snapshot.foam.contains { $0 > 0.05 })
    }
}
