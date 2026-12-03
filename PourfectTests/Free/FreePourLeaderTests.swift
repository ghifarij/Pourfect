//
//  FreePourLeaderTests.swift
//  PourfectTests
//
//  Which pattern the free pour shows, and when it ends.
//

import Testing
@testable import Pourfect

struct FreePourLeaderTests {
    private typealias Match = FreePourLeader.Match
    private static let dt: Float = 1 / 60

    private static func match(_ units: Float, of moves: Float = 2, stray: Float = 0, complete: Bool = false) -> Match {
        Match(units: units, share: units / moves, stray: stray, deviation: 0, isComplete: complete)
    }

    @Test func nothingLeadsBeforeAnythingIsDrawn() {
        var leader = FreePourLeader()
        leader.update(dt: Self.dt, matches: [Self.match(0), Self.match(0)])
        #expect(leader.index == nil)
        leader.update(dt: Self.dt, matches: [Self.match(0), Self.match(0.1)])
        #expect(leader.index == 1)
    }

    @Test func aSmallLeadMustLastBeforeItTakesOver() {
        var leader = FreePourLeader()
        leader.update(dt: Self.dt, matches: [Self.match(0.5), Self.match(0.4)])
        #expect(leader.index == 0)
        // Ahead by a little: not at once…
        let close = [Self.match(0.5), Self.match(0.55)]
        leader.update(dt: Self.dt, matches: close)
        #expect(leader.index == 0)
        // …and a flicker back resets the wait.
        for _ in 0..<10 { leader.update(dt: Self.dt, matches: close) }
        leader.update(dt: Self.dt, matches: [Self.match(0.6), Self.match(0.55)])
        for _ in 0..<10 { leader.update(dt: Self.dt, matches: close) }
        #expect(leader.index == 0)
        // Held for the delay: it leads.
        for _ in 0..<Int(FreePourLeader.switchDelay / Self.dt) { leader.update(dt: Self.dt, matches: close) }
        #expect(leader.index == 1)
    }

    @Test func aClearLeadTakesOverAtOnce() {
        var leader = FreePourLeader()
        leader.update(dt: Self.dt, matches: [Self.match(0.5), Self.match(0.4)])
        leader.update(dt: Self.dt, matches: [Self.match(0.5), Self.match(0.5 + FreePourLeader.switchMargin + 0.05)])
        #expect(leader.index == 1)
    }

    @Test func aFinishedPatternTakesOverFromAnUnfinishedOne() {
        var leader = FreePourLeader()
        leader.update(dt: Self.dt, matches: [Self.match(0.9, of: 1), Self.match(0.95, of: 2)])
        #expect(leader.index == 1)
        leader.update(dt: Self.dt, matches: [Self.match(1, of: 1, complete: true), Self.match(1.0, of: 2)])
        #expect(leader.index == 0)
    }

    @Test func strayMilkCostsTheLead() {
        let clean = Self.match(1), messy = Self.match(1.5, stray: 8)
        #expect(clean.value > messy.value)
    }

    // MARK: End

    @Test func aLiftAfterTheCutEndsThePour() {
        var rule = FreePourEndRule()
        #expect(rule.update(dt: Self.dt, isPressed: false, leaderCutDone: false, cupFull: false) == nil)
        #expect(rule.update(dt: Self.dt, isPressed: true, leaderCutDone: false, cupFull: false) == nil)
        #expect(rule.update(dt: Self.dt, isPressed: true, leaderCutDone: true, cupFull: false) == nil,
                "Still pouring after the cut.")
        #expect(rule.update(dt: Self.dt, isPressed: false, leaderCutDone: true, cupFull: false) == .cutThrough)
    }

    @Test func aPauseIsJustAPauseUntilTheTimeout() {
        var rule = FreePourEndRule()
        _ = rule.update(dt: Self.dt, isPressed: false, leaderCutDone: false, cupFull: false)
        _ = rule.update(dt: Self.dt, isPressed: true, leaderCutDone: false, cupFull: false)
        var ending: FreePourEngine.Ending?
        var seconds: Float = 0
        while ending == nil, seconds < 5 {
            ending = rule.update(dt: Self.dt, isPressed: false, leaderCutDone: false, cupFull: false)
            seconds += Self.dt
            if seconds < FreePourEndRule.liftTimeout - 0.05 { #expect(ending == nil) }
        }
        #expect(ending == .lifted)
        #expect(abs(seconds - FreePourEndRule.liftTimeout) < 0.05)

        // Pressing again restarts the wait.
        var again = FreePourEndRule()
        _ = again.update(dt: Self.dt, isPressed: false, leaderCutDone: false, cupFull: false)
        _ = again.update(dt: Self.dt, isPressed: true, leaderCutDone: false, cupFull: false)
        _ = again.update(dt: 1.5, isPressed: false, leaderCutDone: false, cupFull: false)
        _ = again.update(dt: Self.dt, isPressed: true, leaderCutDone: false, cupFull: false)
        #expect(again.update(dt: 1.5, isPressed: false, leaderCutDone: false, cupFull: false) == nil)
    }

    @Test func noTimeoutBeforeDrawingBegins() {
        var rule = FreePourEndRule()
        // The finger still down from a fill that stopped at its limit isn't drawing.
        _ = rule.update(dt: Self.dt, isPressed: true, leaderCutDone: false, cupFull: false)
        #expect(rule.drawingBegan == false)
        #expect(rule.update(dt: 10, isPressed: false, leaderCutDone: false, cupFull: false) == nil)
    }

    @Test func aFullCupEndsThePourAnyTime() {
        var rule = FreePourEndRule()
        #expect(rule.update(dt: Self.dt, isPressed: true, leaderCutDone: false, cupFull: true) == .cupFull)
    }
}
