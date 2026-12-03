//
//  MasteryTests.swift
//  PourfectTests
//
//  Mastery counting: recognised Good free pours count, thresholds come from the tier, the
//  mastered date is the pour that reached it, best pour is the highest (earliest on ties),
//  drills never unlock, and a drill miss counts for no pattern.
//

import Foundation
import Testing
@testable import Pourfect

struct MasteryTests {
    private typealias F = PracticeFixtures
    private let start = F.date(2026, 11, 1)

    @Test(arguments: [Pattern.heart, .rosetta, .threeLayerTulip])
    func masteredExactlyAtTheTierThreshold(pattern: Pattern) throws {
        let threshold = pattern.masteryThreshold
        let pours = F.dailyPours(pattern, from: start, count: threshold)
        let oneShort = MasteryRules.progress(for: pattern, from: Array(pours.dropLast()))
        #expect(oneShort.isMastered == false)
        #expect(oneShort.progress == threshold - 1)

        let progress = MasteryRules.progress(for: pattern, from: pours)
        #expect(progress.isMastered)
        #expect(progress.progressText == "\(threshold) / \(threshold)")
        #expect(progress.masteredAt == pours.last?.date, "The mastered date is the pour that reached the threshold.")
    }

    @Test func thresholdsByTierAreThreeFiveSevenTen() {
        #expect(MasteryRules.progress(for: .monksHead, from: []).threshold == 3)
        #expect(MasteryRules.progress(for: .wingedHeart, from: []).threshold == 5)
        #expect(MasteryRules.progress(for: .stackedHearts, from: []).threshold == 7)
        // Tier four has no pattern now; its threshold stays for when one returns.
        #expect(PatternTier.four.masteryThreshold == 10)
    }

    @Test func unrecognisedAndBelowGoodPoursDoNotCount() {
        let pours = F.dailyPours(.heart, score: 69, from: start, count: 5)
            + F.dailyPours(nil, score: 95, from: start, count: 5)
        let progress = MasteryRules.progress(for: .heart, from: pours)
        #expect(progress.progress == 0)
        #expect(progress.pourCount == 5, "Low-scoring pours still count as pours of the pattern.")
        #expect(MasteryRules.progress(from: pours).allSatisfy { $0.isMastered == false })
    }

    @Test func seventyIsTheFirstScoreThatCounts() {
        let progress = MasteryRules.progress(for: .heart, from: [F.pour(.heart, score: 70, at: start)])
        #expect(progress.progress == 1)
    }

    @Test func morePoursAfterMasteryNeverMoveTheDateOrUnlockAgain() {
        let pours = F.dailyPours(.heart, from: start, count: 9)
        let progress = MasteryRules.progress(for: .heart, from: pours)
        #expect(progress.masteredAt == pours[2].date)
        #expect(progress.progress == 3)
        #expect(progress.qualifyingPours == 9)

        let outcome = MasteryRules.outcome(of: F.pour(.heart, score: 90, at: F.date(2026, 11, 20)), history: pours)
        #expect(outcome.justMastered == false)
        #expect(outcome.countedTowardMastery == false)
        #expect(outcome.progressLine == "Heart · Mastered")
    }

    @Test func outcomeReportsTheMasteringPourOnce() {
        let history = F.dailyPours(.monksHead, from: start, count: 2)
        let pour = F.pour(.monksHead, score: 75, at: F.date(2026, 11, 3))
        let outcome = MasteryRules.outcome(of: pour, history: history)
        #expect(outcome.justMastered)
        #expect(outcome.countedTowardMastery)
        #expect(outcome.progressLine == "Monk's head 3 / 3 · Mastered")
    }

    @Test func outcomeLinesForProgressAndForPoursThatCountForNothing() {
        let first = MasteryRules.outcome(of: F.pour(.heart, score: 80, at: start), history: [])
        #expect(first.progressLine == "Heart 1 / 3")

        let low = MasteryRules.outcome(of: F.pour(.heart, score: 50, at: start), history: [])
        #expect(low.progressLine == "Heart 0 / 3")
        #expect(low.countedTowardMastery == false)

        let unrecognised = MasteryRules.outcome(of: F.pour(nil, score: 50, at: start), history: [])
        #expect(unrecognised.progressLine == nil)
        #expect(unrecognised.pattern == nil)
    }

    @Test func bestPourIsTheHighestScoreAndTiesKeepTheEarliest() {
        let a = F.pour(.heart, score: 82, at: F.date(2026, 11, 1))
        let b = F.pour(.heart, score: 91, at: F.date(2026, 11, 2))
        let c = F.pour(.heart, score: 91, at: F.date(2026, 11, 3))
        let d = F.pour(.heart, score: 60, at: F.date(2026, 11, 4))
        // Order of the input doesn't matter.
        let progress = MasteryRules.progress(for: .heart, from: [d, c, a, b])
        #expect(progress.bestPour?.id == b.id)
    }

    @Test func unrecognisedPoursAreNeverABestPour() {
        let pour = F.pour(nil, score: 99, at: start)
        #expect(MasteryRules.progress(for: pour.closest, from: [pour]).bestPour == nil)
    }

    @Test func drillPoursNeverCountTowardMastery() {
        let drills = (0..<5).map { F.pour(.heart, score: 95, at: F.date(2026, 11, 1 + $0), drill: .heart) }
        let progress = MasteryRules.progress(for: .heart, from: drills)
        #expect(progress.progress == 0)
        #expect(progress.isMastered == false)
        #expect(progress.pourCount == 5)
    }

    @Test func aDrillHitCanReplaceTheBestPour() {
        let free = F.dailyPours(.heart, score: 80, from: start, count: 3)
        let drill = F.pour(.heart, score: 93, at: F.date(2026, 11, 10), drill: .heart)
        let outcome = MasteryRules.outcome(of: drill, history: free)
        #expect(outcome.isNewBest)
        #expect(outcome.justMastered == false)
        #expect(outcome.after?.masteredAt == free[2].date, "A drill never changes the mastered date.")
    }

    @Test func aDrillMissCountsForNoPattern() {
        let free = F.dailyPours(.heart, score: 80, from: start, count: 3)
        // Asked for a heart, poured a Good tulip.
        let miss = F.pour(.simpleTulip, score: 95, at: F.date(2026, 11, 10), drill: .heart)
        #expect(miss.isDrillMiss)
        let all = free + [miss]
        #expect(MasteryRules.progress(for: .simpleTulip, from: all).pourCount == 0)
        #expect(MasteryRules.progress(for: .simpleTulip, from: all).bestPour == nil)
        #expect(MasteryRules.progress(for: .heart, from: all).bestPour?.id == free[0].id)

        let outcome = MasteryRules.outcome(of: miss, history: free)
        #expect(outcome.isDrillMiss)
        #expect(outcome.progressLine == nil)
        #expect(outcome.isNewBest == false)
    }

    @Test func anUnrecognisedDrillIsAMiss() {
        #expect(F.pour(nil, at: start, drill: .heart).isDrillMiss)
    }

    @Test func progressCoversAllPatternsInCatalogOrder() {
        let pours = F.dailyPours(.rosetta, from: start, count: 2) + F.dailyPours(.heart, from: start, count: 3)
        let all = MasteryRules.progress(from: pours)
        #expect(all.map(\.pattern) == Pattern.allCases)
        #expect(all.first { $0.pattern == .rosetta }?.progressText == "2 / 5")
        #expect(all.first { $0.pattern == .heart }?.isMastered == true)
        #expect(all.filter(\.isStarted).map(\.pattern) == [.heart, .rosetta])
    }
}
