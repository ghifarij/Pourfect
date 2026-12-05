//
//  FreeJudgingTests.swift
//  PourfectTests
//
//  `GuidedPourEngine` judged `.free`: wider tolerances, wiggles counted by swings, moves
//  handed over when the hand moves on, and milk after the last move counted as stray.
//

import simd
import Testing
@testable import Pourfect

struct FreeJudgingTests {
    private static let dt: Float = 1 / 60

    private static func engine(_ pattern: Pattern, fill: Float = 0.5) -> GuidedPourEngine {
        GuidedPourEngine(choreography: .of(pattern), judging: .free, fillStoppedAt: fill, awaitingLift: false)
    }

    private static func run(_ engine: inout GuidedPourEngine, seconds: Float, pressed: Bool,
                            at point: SIMD2<Float> = .zero) {
        for _ in 0..<Int((seconds / dt).rounded()) { _ = engine.update(dt: dt, isPressed: pressed, impact: point) }
    }

    @Test func aFreeEngineStartsAtTheFirstMoveWithTheSharedFill() {
        let e = Self.engine(.heart, fill: 0.48)
        #expect(e.phase == .draw(move: 0))
        #expect(e.fill == 0.48)
        #expect(e.fillStop == 0.48)
        #expect(e.judging == .free)
        #expect(e.tolerance(of: e.moves[0]) == e.moves[0].tolerance * GuidedPourEngine.freeToleranceScale)
        #expect(GuidedPourEngine(choreography: .of(.heart)).tolerance(of: e.moves[0]) == e.moves[0].tolerance)
    }

    @Test func holdingStillIsNoWiggle() {
        var e = Self.engine(.rippleHeart)
        Self.run(&e, seconds: 4, pressed: true, at: SIMD2(0, -0.32))
        #expect(e.completedMoves == 0)
        #expect(e.swings == 0)
        #expect(e.moveProgress == 0)
    }

    @Test func aWiggleCountsItsSwings() {
        var e = Self.engine(.rippleHeart)
        let required = GuidedPourEngine.requiredSwings(e.moves[0])
        #expect(required == 5)
        // Side to side at 2.5 swings a second, ±0.14.
        var t: Float = 0
        while e.completedMoves == 0, t < 5 {
            _ = e.update(dt: Self.dt, isPressed: true, impact: SIMD2(0.14 * sin(t * 2.5 * .pi), -0.32))
            t += Self.dt
        }
        #expect(e.completedMoves == 1, "The wiggle is done once enough swings turned.")
        #expect(t < Float(required + 1) / 2.5 + 0.2)
    }

    @Test func aPushHeldMostOfItsTimeHandsOverToTheCut() {
        var e = Self.engine(.heart)
        let push = e.moves[0]
        guard case .push(let anchor, let duration) = push.kind else { Issue.record("heart starts with a push"); return }
        Self.run(&e, seconds: duration * 0.7, pressed: true, at: anchor)
        #expect(e.completedMoves == 0)
        // Straight into the cut, without waiting for the push to finish.
        var y = anchor.y
        while y < 0.8 {
            y += 1.4 * Self.dt
            _ = e.update(dt: Self.dt, isPressed: true, impact: SIMD2(0, y))
        }
        #expect(e.phase == .finished(.complete))
        #expect(e.stats.cutSpeed.map { $0 > 1 } == true, "The cut is timed from where the hand joined it.")
    }

    @Test func aShortPushLiftedCompletesOnlyWhenHeldLongEnough() {
        guard case .push(let anchor, let duration) = PourChoreography.of(.monksHead).moves[0].kind else { return }
        var short = Self.engine(.monksHead)
        Self.run(&short, seconds: duration * 0.4, pressed: true, at: anchor)
        Self.run(&short, seconds: 0.1, pressed: false)
        #expect(short.completedMoves == 0)

        var long = Self.engine(.monksHead)
        Self.run(&long, seconds: duration * 0.65, pressed: true, at: anchor)
        Self.run(&long, seconds: 0.1, pressed: false)
        #expect(long.phase == .finished(.complete))
        let score = GuidedPourScore(engine: long)
        #expect(score.trace < 1, "The missing time counts against the trace.")
    }

    @Test func milkAfterTheLastMoveIsStray() {
        var e = Self.engine(.monksHead)
        guard case .push(let anchor, let duration) = e.moves[0].kind else { return }
        Self.run(&e, seconds: duration + 0.05, pressed: true, at: anchor)
        #expect(e.phase == .finished(.complete))
        let before = e.stats.strayVolume
        Self.run(&e, seconds: 1.5, pressed: true, at: SIMD2(0, 0.5))
        #expect(e.stats.strayVolume > before)
        #expect(e.phase == .finished(.complete), "Still complete; the stray milk costs the clean score.")
    }

    @Test func aTutorialEngineStillIgnoresInputOnceFinished() {
        var d = GuidedDriver(.monksHead)
        d.perfectPour()
        let finished = d.engine
        d.run(seconds: 1, pressed: true, at: .zero)
        #expect(d.engine.stats == finished.stats)
        #expect(d.engine.fill == finished.fill)
        #expect(d.engine.phase == finished.phase)
    }

    @Test func freeTipsNeverMentionAGuide() {
        for kind in [PourTip.Kind.steadySpots, .lessStray, .pourTheMoves] {
            #expect(PourTip(kind).text.lowercased().contains("guide") == false)
        }
        for pattern in Pattern.allCases {
            let tip = PourTip.stopFillSooner(for: pattern)
            #expect(tip.kind == .stopFillSooner)
            #expect(tip.text.contains(pattern.withArticle))
            #expect(tip.text.hasSuffix("."))
            for phrase in GuidedPourScoreTests.bannedPhrases {
                #expect(tip.text.lowercased().contains(phrase) == false)
            }
        }
    }
}
