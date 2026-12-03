//
//  FreePourEngineTests.swift
//  PourfectTests
//
//  The free Home pour: a band-less base fill, every pattern read from the same hand, the
//  closest match winning, and hands that match nothing.
//

import simd
import Testing
@testable import Pourfect

struct FreePourEngineTests {
    // MARK: Base fill

    @Test func theFillStopsOnALiftOnceFullEnough() {
        var hand = FreeHand()
        #expect(FreePourEngine.fillStopMinimum == 0.35)
        hand.run(seconds: 1, pressed: true)
        #expect(hand.engine.fill < FreePourEngine.fillStopMinimum)
        #expect(hand.engine.canStopFill == false)
        hand.lift(0.5)
        #expect(hand.engine.phase == .fill, "Lifting early is a pause.")
        #expect(hand.engine.candidates.isEmpty)

        hand.fill(to: 0.42)
        #expect(hand.engine.phase == .draw)
        #expect(hand.events == [.fillStopped])
        let stop = hand.engine.fillStop
        #expect(stop.map { $0 >= 0.42 } == true)
        #expect(hand.engine.candidates.map(\.choreography.pattern) == Pattern.allCases)
        #expect(hand.engine.candidates.allSatisfy { $0.fillStop == stop && $0.phase == .draw(move: 0) })
        #expect(hand.engine.candidates.allSatisfy { $0.awaitingLift == false && $0.judging == .free })
    }

    @Test func pouringToTheLimitStartsTheDrawingAndWaitsForALift() {
        var hand = FreeHand()
        var steps = 0
        while hand.engine.phase == .fill, steps < 10_000 {
            hand.step(pressed: true)
            steps += 1
        }
        hand.run(seconds: 0.2, pressed: true)
        #expect(hand.engine.phase == .draw)
        #expect(hand.engine.fillStop == FreePourEngine.fillLimit)
        #expect(hand.engine.candidates.allSatisfy { $0.awaitingLift })
        #expect(hand.engine.endRule.drawingBegan == false, "The finger still down from the fill isn't drawing.")
        hand.lift(3)
        #expect(hand.engine.isFinished == false, "Nothing drawn yet: lifting is no reason to end.")
    }

    // MARK: Each pattern from memory

    @Test(arguments: Pattern.allCases)
    func eachPatternPouredFromMemoryIsRecognised(_ pattern: Pattern) throws {
        var hand = FreeHand()
        hand.pour(pattern)
        #expect(hand.engine.isFinished)
        let verdict = try #require(hand.verdict)
        #expect(verdict.pattern == pattern)
        #expect(verdict.isMatch)
        let result = verdict.result
        #expect(result.pattern == pattern)
        #expect(result.score >= 70, "\(pattern) scored \(result.score)")
        #expect(result.countsTowardMastery)
        #expect(hand.leaders.last == pattern, "The art on screen ends on \(pattern): \(hand.leaders)")
    }

    @Test(arguments: Pattern.allCases)
    func aLooserHandIsStillRecognised(_ pattern: Pattern) throws {
        var hand = FreeHand()
        // Off to one side, and every hold a fifth short. (Stacked hearts and the 3-layer tulip
        // differ only in their landing spots, so a hand shifted toward the cup's near side
        // honestly reads as the other one; that's why the shift here is sideways.)
        hand.pour(pattern, offset: SIMD2(0.06, 0), timing: 0.8)
        let verdict = try #require(hand.verdict)
        #expect(verdict.pattern == pattern)
        #expect(verdict.isMatch, "\(pattern) scored \(verdict.score.score)")
    }

    @Test func theEndingFollowsThePattern() {
        var heart = FreeHand()
        heart.pour(.heart)
        #expect(heart.engine.phase == .finished(.cutThrough))

        var monk = FreeHand()
        monk.pour(.monksHead)
        #expect(monk.engine.phase == .finished(.lifted), "No cut: it ends after the finger stays up.")
    }

    // MARK: Telling patterns apart

    @Test func aHeartIsNotAMonksHead() {
        var hand = FreeHand()
        hand.pour(.heart, timing: 1.2)  // a long push: the monk's head is done too
        let monks = hand.engine.candidates[Pattern.allCases.firstIndex(of: .monksHead)!]
        #expect(monks.phase == .finished(.complete))
        #expect(hand.verdict?.pattern == .heart)
    }

    @Test func aMonksHeadIsNotAHeart() {
        var hand = FreeHand()
        hand.pour(.monksHead)
        #expect(hand.verdict?.pattern == .monksHead)
    }

    @Test func aWiggleMakesARippleHeartAndAStillPushAHeart() {
        var ripple = FreeHand()
        ripple.pour(.rippleHeart)
        #expect(ripple.verdict?.pattern == .rippleHeart)

        var heart = FreeHand()
        heart.pour(.heart)
        let rippleEngine = heart.engine.candidates[Pattern.allCases.firstIndex(of: .rippleHeart)!]
        #expect(rippleEngine.completedMoves == 0, "Holding still is no wiggle.")
        #expect(heart.verdict?.pattern == .heart)
    }

    @Test func layersAreCountedByTheLifts() {
        for pattern in [Pattern.simpleTulip, .threeLayerTulip, .fiveLayerTulip] {
            var hand = FreeHand()
            hand.pour(pattern)
            #expect(hand.verdict?.pattern == pattern)
        }
    }

    @Test func aScribbleMatchesNothing() throws {
        var hand = FreeHand()
        hand.fill(to: 0.5)
        hand.lift(0.3)
        // Loops all over the cup for four seconds.
        for i in 0..<240 {
            let t = Float(i) / 60
            hand.step(pressed: true, at: SIMD2(0.7 * sin(t * 4.1), 0.6 * cos(t * 2.3 + 0.5)))
        }
        hand.liftUntilFinished()
        #expect(hand.engine.isFinished)
        let verdict = try #require(hand.verdict)
        #expect(verdict.isMatch == false)
        let result = verdict.result
        #expect(result.pattern == nil)
        #expect(result.miss == .noMatch)
        #expect(result.countsTowardMastery == false)
        #expect(result.title == "Didn't match a pattern — closest to \(verdict.pattern.displayName)")
    }

    /// Read as "Ripple heart 73" in the Simulator before swings had to come in one unbroken
    /// run and the cut in one stroke: twelve quick sweeps across the whole cup.
    @Test func sweepsAcrossTheCupAreNoWiggle() throws {
        let screen: [(Float, Float)] = [(120, 200), (350, 250), (150, 420), (330, 160), (100, 330), (360, 400),
                                        (200, 150), (300, 450), (110, 260), (340, 300), (180, 440), (280, 180)]
        let points = screen.map { SIMD2<Float>(($0.0 - 233) / 200, (329 - $0.1) / 200) }
        var hand = FreeHand()
        hand.fill(to: 0.45)
        hand.lift(1)
        hand.step(pressed: true, at: points[0])
        for (a, b) in zip(points, points.dropFirst()) {
            for i in 1...12 { hand.step(pressed: true, at: a + (b - a) * Float(i) / 12) }
        }
        hand.liftUntilFinished()
        let verdict = try #require(hand.verdict)
        #expect(verdict.isMatch == false, "Read as \(verdict.pattern) \(verdict.score.score)")
        #expect(hand.result?.title.hasPrefix("Didn't match a pattern") == true)
    }

    @Test func pouringOnAndOnFillsTheCup() {
        var hand = FreeHand()
        hand.fill(to: 0.5)
        hand.lift(0.3)
        hand.hold(at: SIMD2(0.7, 0.6), for: 40)
        #expect(hand.engine.phase == .finished(.cupFull))
        #expect(hand.engine.fill == 1)
        #expect(hand.lastStream == .stray)
        #expect(hand.verdict?.isMatch == false)
    }

    // MARK: Leader

    @Test func theArtFollowsALeaderThatDoesNotFlicker() {
        var hand = FreeHand()
        hand.pour(.rosetta)
        #expect(hand.leaders.last == .rosetta)
        #expect(hand.leaders.count <= 4, "\(hand.leaders)")
    }

    @Test func nothingLeadsUntilSomethingIsDrawn() {
        var hand = FreeHand()
        hand.fill(to: 0.5)
        hand.lift(1)
        #expect(hand.engine.leader.index == nil)
        hand.hold(at: SIMD2(0.8, 0.5), for: 0.2)
        #expect(hand.engine.leader.index == nil, "Off every pattern's moves.")
        hand.hold(at: SIMD2(0, -0.3), for: 0.3)
        #expect(hand.engine.leader.index != nil)
    }

    // MARK: Result

    @Test func anOverfilledPourIsScoredAgainstThatPatternsBand() throws {
        var hand = FreeHand()
        hand.pour(.heart, fillTo: 0.67)
        let verdict = try #require(hand.verdict)
        #expect(verdict.pattern == .heart)
        #expect(verdict.score.fill < 0.5)
        let tip = verdict.result.tip
        #expect(tip.kind == .stopFillSooner)
        #expect(tip.text.contains("a heart"))
    }

    @Test func aMatchBelowSeventyIsNamedButDoesNotCount() throws {
        var hand = FreeHand()
        hand.pour(.heart, offset: SIMD2(0.17, 0))  // well off the centre line, push and cut
        let verdict = try #require(hand.verdict)
        let result = verdict.result
        #expect(verdict.pattern == .heart)
        #expect(verdict.isMatch)
        #expect(result.pattern == .heart)
        #expect(result.score < PourResult.goodScore, "Scored \(result.score)")
        #expect(result.countsTowardMastery == false)
    }

    @Test func aGoodMatchCounts() throws {
        var hand = FreeHand()
        hand.pour(.heart)
        let result = try #require(hand.result)
        #expect(result.score >= PourResult.goodScore)
        #expect(result.countsTowardMastery)
        #expect(result.title == "Heart")
    }
}
