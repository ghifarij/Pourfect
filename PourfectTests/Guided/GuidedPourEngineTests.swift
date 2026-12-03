//
//  GuidedPourEngineTests.swift
//  PourfectTests
//
//  The guided two-stage pour: the base fill and its band, lifting between moves, push and
//  path progress, stray milk off the guide, the grace period, and a full cup.
//

import simd
import Testing
@testable import Pourfect

struct GuidedPourEngineTests {
    private typealias D = GuidedDriver
    private static let fillPerSecond = PourChoreography.fillFlowRate / PourPhysics.cupCapacity
    private static let strayPerSecond = PourChoreography.strayFlowRate

    // MARK: Base fill

    @Test func theFillRisesOnlyWhilePressed() {
        var d = D(.heart)
        #expect(d.engine.phase == .fill)
        #expect(d.engine.fill == PourChoreography.espressoFill)

        d.run(seconds: 1, pressed: false)
        #expect(d.engine.fill == PourChoreography.espressoFill)
        #expect(d.lastStream == .none)

        d.run(seconds: 1, pressed: true)
        #expect(abs(d.engine.fill - (PourChoreography.espressoFill + Self.fillPerSecond)) < 0.002)
        #expect(d.lastStream == .fill)
    }

    @Test func liftingBelowTheBandIsJustAPause() {
        var d = D(.heart)
        d.run(seconds: 1, pressed: true)
        let level = d.engine.fill
        d.run(seconds: 0.5, pressed: false)
        #expect(d.engine.phase == .fill)
        #expect(d.engine.fill == level)
        #expect(d.engine.fillStop == nil)
        #expect(d.events.isEmpty)
    }

    @Test func liftingInsideTheBandStartsTheFirstMove() {
        var d = D(.heart)
        let band = d.choreography.fillBand
        d.pourFill(to: band.lowerBound + 0.02)
        #expect(d.events == [.fillReachedBand])
        #expect(d.engine.isFillInBand)
        #expect(d.engine.phase == .fill, "Still pouring: the fill only ends on a lift.")

        let level = d.engine.fill
        d.step(pressed: false)
        #expect(d.events == [.fillReachedBand, .fillStopped, .moveStarted(0)])
        #expect(d.engine.phase == .draw(move: 0))
        #expect(d.engine.fillStop == level)
        #expect(band.contains(level))
        #expect(d.engine.awaitingLift == false, "The finger is already up.")
        #expect(d.engine.target == d.engine.moves[0].start)
    }

    @Test func pouringToTheLimitEndsTheFillAndWaitsForALift() {
        var d = D(.heart)
        let limit = d.choreography.fillLimit
        d.pourFill(to: 2)
        #expect(d.engine.phase == .draw(move: 0))
        #expect(d.engine.fill == limit)
        #expect(d.engine.fillStop == limit)
        #expect(d.engine.awaitingLift)
        #expect(d.events == [.fillReachedBand, .fillStopped, .moveStarted(0)])

        // Pouring on while the lift is due: stray (after the grace), all of it overpour.
        d.run(seconds: 1, pressed: true, at: d.engine.moves[0].start)
        #expect(d.lastStream == .stray)
        #expect(d.engine.moveProgress == 0)
        #expect(d.engine.stats.strayVolume > 0)
        #expect(d.engine.stats.overpourVolume == d.engine.stats.strayVolume)
        #expect(d.engine.fill > limit)

        d.step(pressed: false)
        #expect(d.engine.awaitingLift == false)
    }

    @Test func pouringOnPastTheLimitFillsTheCup() {
        var d = D(.heart)
        d.pourFill(to: 2)
        d.strayUntilFinished()
        #expect(d.engine.phase == .finished(.cupFull))
        #expect(d.events.last == .finished(.cupFull))
        #expect(d.engine.fill == 1)
        #expect(d.engine.completedMoves == 0)
        #expect(d.engine.awaitingLift == false)

        // A finished pour ignores further input.
        let finished = d.engine
        let out = d.step(pressed: true, at: .zero)
        #expect(out == GuidedPourEngine.Output())
        #expect(d.engine == finished)
    }

    // MARK: Lifts between moves

    @Test func aMoveMarkedLiftBeforeWaitsForTheFingerToLift() {
        var d = D(.simpleTulip)
        let moves = d.engine.moves
        #expect(moves[1].liftBefore)
        d.fillToBand()
        d.perfectMove()
        #expect(d.events.suffix(2) == [.moveCompleted(0), .moveStarted(1)])
        #expect(d.engine.phase == .draw(move: 1))
        #expect(d.engine.awaitingLift)
        #expect(d.engine.target == moves[1].start)

        // Pressing on, even right on the next circle, is stray milk and draws nothing.
        d.run(seconds: 1, pressed: true, at: moves[1].start)
        #expect(d.engine.moveProgress == 0)
        #expect(d.engine.moveStarted == false)
        #expect(d.engine.stats.overpourVolume > 0)
        #expect(d.engine.stats.overpourVolume == d.engine.stats.strayVolume)

        d.step(pressed: false)
        #expect(d.engine.awaitingLift == false)
        guard case .push(_, let duration) = moves[1].kind else {
            Issue.record("The tulip's second move is a push")
            return
        }
        d.run(seconds: duration / 2, pressed: true, at: moves[1].start)
        #expect(abs(d.engine.moveProgress - 0.5) < 0.02)
    }

    @Test func aMoveWithoutLiftBeforeContinuesFromThePreviousOne() {
        var d = D(.heart)
        let moves = d.engine.moves
        #expect(moves[1].liftBefore == false)
        d.fillToBand()
        d.perfectMove()
        #expect(d.engine.phase == .draw(move: 1))
        #expect(d.engine.awaitingLift == false)

        d.step(pressed: true, at: moves[1].start)
        #expect(d.engine.moveStarted)
        #expect(d.lastStream == .drawing)
        #expect(d.engine.stats.strayVolume == 0)
    }

    // MARK: Following the guide

    @Test func holdingOnThePushCircleGrowsTheBlob() {
        var d = D(.heart)
        d.fillToBand()
        guard case .push(let anchor, let duration) = d.engine.moves[0].kind else {
            Issue.record("The heart starts with a push")
            return
        }
        d.run(seconds: duration / 2, pressed: true, at: anchor)
        #expect(abs(d.engine.moveProgress - 0.5) < 0.02)
        #expect(d.lastStream == .drawing)
        #expect(d.engine.stats.strayVolume == 0)

        // Still inside the tolerance: still pushing.
        let before = d.engine.moveProgress
        d.run(seconds: 0.25, pressed: true, at: anchor + SIMD2(0.1, 0))
        #expect(d.engine.moveProgress > before)
        #expect(d.engine.stats.meanDeviation > 0)

        // Outside it: no progress.
        let held = d.engine.moveProgress
        d.run(seconds: 0.25, pressed: true, at: anchor + SIMD2(0.2, 0))
        #expect(d.engine.moveProgress == held)
        #expect(d.lastStream == .stray)
    }

    @Test func followingThePathAdvancesTheMove() {
        var d = D(.heart)
        d.fillToBand()
        d.perfectMove()
        let cut = d.engine.moves[1]
        let path = GuidedPath(points: cut.path)
        var along: Float = 0
        while along < path.length / 2 {
            along += D.dt
            d.step(pressed: true, at: path.point(at: along))
        }
        #expect(abs(d.engine.moveProgress - 0.5) < 0.03)
        #expect(d.lastStream == .drawing)
        #expect(d.engine.stats.strayVolume == 0)
        if let target = d.engine.target {
            #expect(simd_distance(target, path.point(at: along)) < 0.02, "The target keeps pace with the stream.")
        } else {
            Issue.record("A move in progress has a target")
        }
    }

    @Test func jumpingAheadAlongThePathDoesNotSkipIt() {
        var d = D(.heart)
        d.fillToBand()
        d.perfectMove()
        let cut = d.engine.moves[1]
        // Straight to the far end of the cut: beyond the lookahead, so it counts for nothing.
        d.run(seconds: 0.5, pressed: true, at: cut.end)
        #expect(d.engine.moveProgress == 0)
        #expect(d.engine.phase == .draw(move: 1))
        #expect(d.lastStream == .stray)
    }

    @Test func aWiggleFollowedExactlyIsDone() {
        var d = D(.rosetta)
        d.fillToBand()
        #expect(d.engine.moves[0].path.count > 3)
        d.perfectMove(speed: 1)
        #expect(d.events.contains(.moveCompleted(0)))
        #expect(d.engine.phase == .draw(move: 1))
        #expect(d.engine.stats.meanDeviation < 0.01)
    }

    /// Walks the heart's cut to `remaining` short of its end and returns the driver there.
    private func heartCut(stoppingShortBy remaining: Float) -> D {
        var d = D(.heart)
        d.fillToBand()
        d.perfectMove()
        let path = GuidedPath(points: d.engine.moves[1].path)
        var along: Float = 0
        while along + D.dt < path.length - remaining {
            along += D.dt
            d.step(pressed: true, at: path.point(at: along))
        }
        return d
    }

    @Test func liftingJustShortOfThePathsEndFinishesTheMove() {
        var d = heartCut(stoppingShortBy: GuidedPourEngine.liftFinishSlack - 0.04)
        #expect(d.engine.phase == .draw(move: 1), "Not done yet while pressed.")
        #expect(d.engine.moveProgress < 1)

        d.step(pressed: false)
        #expect(d.engine.phase == .finished(.complete))
        #expect(d.events.suffix(2) == [.moveCompleted(1), .finished(.complete)])
        #expect(d.engine.stats.cutSpeed != nil)
        #expect(abs(d.engine.fill - PourChoreography.drawingEndFill) < 0.01)
    }

    @Test func liftingFarFromThePathsEndLeavesTheMoveOpen() {
        var d = heartCut(stoppingShortBy: GuidedPourEngine.liftFinishSlack + 0.2)
        let progress = d.engine.moveProgress
        d.step(pressed: false)
        d.run(seconds: 0.3, pressed: false)
        #expect(d.engine.phase == .draw(move: 1))
        #expect(d.engine.moveProgress == progress)
        #expect(d.events.contains(.moveCompleted(1)) == false)
    }

    @Test func liftingNearTheEndOfAPushDoesNotFinishIt() {
        var d = D(.heart)
        d.fillToBand()
        guard case .push(let anchor, let duration) = d.engine.moves[0].kind else {
            Issue.record("The heart starts with a push")
            return
        }
        d.run(seconds: duration * 0.95, pressed: true, at: anchor)
        d.step(pressed: false)
        #expect(d.engine.phase == .draw(move: 0), "A push is timed; only holding it finishes it.")
    }

    @Test func pausingAtTheCutsStartDoesNotSlowTheCut() {
        var d = D(.heart)
        d.fillToBand()
        d.perfectMove()
        let cut = d.engine.moves[1]
        // The push spot sits on the cut's first stretch: hold near the start for a while…
        d.run(seconds: 1.5, pressed: true, at: cut.start)
        d.run(seconds: 0.5, pressed: true, at: cut.start + SIMD2(0, 0.05))
        #expect(d.engine.phase == .draw(move: 1))
        // …then one quick line through.
        d.perfectMove(speed: 1.6)
        #expect(d.engine.phase == .finished(.complete))
        #expect((d.engine.stats.cutSpeed ?? 0) >= 1.2, "cut speed \(d.engine.stats.cutSpeed ?? 0)")
        #expect(GuidedPourScore(engine: d.engine).cut == 1)
    }

    // MARK: Stray milk and grace

    @Test func milkOffTheGuideIsStrayAndFillsTheCup() {
        var d = D(.heart)
        d.fillToBand()
        d.run(seconds: 0.5, pressed: false)  // let the grace run out
        let stop = d.engine.fillStop ?? 0
        d.run(seconds: 1, pressed: true, at: D.offGuide)
        #expect(d.lastStream == .stray)
        #expect(abs(d.engine.stats.strayVolume - Self.strayPerSecond) < 0.1)
        #expect(d.engine.stats.overpourVolume == 0, "No lift was due.")
        #expect(abs(d.engine.fill - (stop + d.engine.stats.strayVolume / PourPhysics.cupCapacity)) < 1e-4)
        #expect(d.engine.moveProgress == 0)
    }

    @Test func aShortGraceForgivesMovingOn() {
        var d = D(.heart)
        d.fillToBand()
        // Pressing off the guide right after the fill stopped: forgiven for 0.35 s.
        d.run(seconds: 0.3, pressed: true, at: D.offGuide)
        #expect(d.engine.stats.strayVolume == 0)
        #expect(d.lastStream == .drawing)

        d.run(seconds: 0.2, pressed: true, at: D.offGuide)
        #expect(d.engine.stats.strayVolume > 0)
        #expect(d.engine.stats.strayVolume < Self.strayPerSecond * 0.2)
        #expect(d.lastStream == .stray)
    }

    @Test func theGraceFollowsEveryCompletedMoveToo() {
        var d = D(.heart)
        d.fillToBand()
        d.run(seconds: 0.5, pressed: false)
        d.perfectMove()
        #expect(d.engine.phase == .draw(move: 1))
        d.run(seconds: 0.3, pressed: true, at: D.offGuide)
        #expect(d.engine.stats.strayVolume == 0)
    }

    // MARK: Whole pours

    @Test(arguments: Pattern.allCases)
    func aPerfectPourCompletesEveryMove(_ pattern: Pattern) {
        var d = D(pattern)
        d.perfectPour()
        let count = d.engine.moves.count
        #expect(d.engine.phase == .finished(.complete))
        #expect(d.events.last == .finished(.complete))
        #expect(d.engine.completedMoves == count)
        #expect(d.engine.stats.completedMoves == count)
        #expect(d.events.filter { if case .moveCompleted = $0 { true } else { false } }.count == count)
        #expect(d.engine.stats.strayVolume == 0)
        #expect(d.engine.stats.meanDeviation < 0.01)
        #expect(abs(d.engine.fill - PourChoreography.drawingEndFill) < 0.01,
                "A clean pour ends at the drawing's end fill: \(d.engine.fill)")
        if d.engine.moves.contains(where: \.isPullThrough) {
            #expect((d.engine.stats.cutSpeed ?? 0) >= 1.2)
        }
    }

    // MARK: Path geometry

    @Test func aPathMeasuresAndInterpolates() {
        let path = GuidedPath(points: [SIMD2(0, 0), SIMD2(1, 0), SIMD2(1, 1)])
        #expect(path.length == 2)
        #expect(path.point(at: 0.5) == SIMD2(0.5, 0))
        #expect(path.point(at: 1.5) == SIMD2(1, 0.5))
        #expect(path.point(at: 5) == SIMD2(1, 1))
        #expect(path.point(at: -1) == SIMD2(0, 0))

        let near = path.nearest(to: SIMD2(0.5, 0.2))
        #expect(abs(near.distance - 0.2) < 1e-5)
        #expect(abs(near.along - 0.5) < 1e-5)
        // Restricted to the second leg, the nearest point is on it, level with the point.
        let windowed = path.nearest(to: SIMD2(0.5, 0.2), within: 1...2)
        #expect(abs(windowed.along - 1.2) < 1e-5)
        #expect(abs(windowed.distance - 0.5) < 1e-5)
    }
}
