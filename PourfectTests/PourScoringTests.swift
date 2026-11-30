//
//  PourScoringTests.swift
//  PourfectTests
//
//  The 0–100 score is honest and reproducible, falls as a pour gets worse, and comes with
//  exactly one neutral tip.
//

import Foundation
import simd
import Testing
@testable import Pourfect

struct PourScoringTests {
    // MARK: Honest score

    @Test(arguments: ScriptedPattern.allCases.filter {
        ReferenceFixtures.simulationGaps.contains($0) == false
            && ReferenceFixtures.unrecognisedSimulationGaps.contains($0) == false
    })
    func aCleanReferencePourScoresGood(pattern: ScriptedPattern) throws {
        let result = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot(pattern), log: ReferenceFixtures.log(pattern))
        #expect(result.score >= PourResult.goodScore, "\(pattern): \(result.score) \(result.breakdown)")
        #expect(result.countsTowardMastery)
    }

    @Test func scoreIsTheWeightedBreakdown() throws {
        let result = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot("heart-offCentre"))
        #expect(result.score == Int((100 * result.breakdown.weightedTotal).rounded()))
        let w = ScoreBreakdown.weights
        #expect(abs(w.shape + w.symmetry + w.centering + w.size + w.definition - 1) < 1e-6)
    }

    @Test func bandsFollowTheDocumentedCutoffs() {
        #expect(ScoreBand(score: 100) == .excellent)
        #expect(ScoreBand(score: 90) == .excellent)
        #expect(ScoreBand(score: 89) == .good)
        #expect(ScoreBand(score: 70) == .good)
        #expect(ScoreBand(score: 69) == .fair)
        #expect(ScoreBand(score: 40) == .fair)
        #expect(ScoreBand(score: 39) == .early)
        #expect(ScoreBand(score: 0) == .early)
    }

    @Test func sameFoamGivesTheSameResult() throws {
        let snapshot = try ReferenceFixtures.snapshot(.wingedHeart)
        let log = ReferenceFixtures.log(.wingedHeart)
        let first = PatternRecognizer.evaluate(snapshot, log: log)
        for _ in 0..<3 {
            #expect(PatternRecognizer.evaluate(snapshot, log: log) == first)
        }
    }

    @Test func movingTheArtOffCentreLowersTheScore() throws {
        let heart = try ReferenceFixtures.snapshot(.heart)
        var previous = Int.max
        for distance: Float in [0, 0.15, 0.25, 0.35] {
            let score = PatternRecognizer.evaluate(heart.transformed(shift: SIMD2(distance, 0))).score
            #expect(score <= previous, "shift \(distance): \(score) after \(previous)")
            previous = score
        }
        #expect(previous < PatternRecognizer.evaluate(heart).score)
    }

    @Test func aHazierPourScoresLower() throws {
        let heart = try ReferenceFixtures.snapshot(.heart)
        var previous = Int.max
        for amount: Float in [0, 0.4, 0.7, 0.9] {
            let score = PatternRecognizer.evaluate(heart.hazier(by: amount)).score
            #expect(score <= previous, "haze \(amount): \(score) after \(previous)")
            previous = score
        }
        #expect(previous < PourResult.goodScore)
    }

    @Test func aSmallerHeartScoresLowerThanAFullSizedOne() throws {
        let full = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot(.heart))
        let small = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot("heart-small"))
        #expect(small.pattern == .heart)
        #expect(small.score < full.score)
    }

    // MARK: One tip

    @Test func anOffCentreHeartIsToldWhereToAim() throws {
        let result = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot("heart-offCentre"),
                                                log: ReferenceFixtures.log(.heart, variant: .offCentre))
        // The art sits right of centre and toward the user.
        #expect(result.tip.kind == .aimLeft)
    }

    @Test func aSmallHeartIsToldToGrowLarger() throws {
        let result = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot("heart-small"),
                                                log: ReferenceFixtures.log(.heart, variant: .small))
        #expect(result.tip.kind == .growLarger)
    }

    @Test func aMuddyPourIsToldToFloatSooner() throws {
        let result = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot("heart-muddy"),
                                                log: ReferenceFixtures.log(.heart, variant: .muddy))
        #expect(result.tip.kind == .floatSooner)
    }

    @Test func noArtAndFloodGetTheirOwnTips() {
        #expect(PatternRecognizer.evaluate(.make { _ in 0 }).tip.kind == .startLow)
        #expect(PatternRecognizer.evaluate(.make { simd_length($0) < 0.97 ? 1.2 : 0 }).tip.kind == .keepInside)
    }

    @Test func aHeartPouredWithoutACutIsToldToCut() {
        let blob = FoamSnapshot.make { p in
            let q = (p - SIMD2(0, 0.0)) / SIMD2(0.42, 0.36)
            return simd_length(q) < 1 ? 1.2 : 0
        }
        // The shape and the pushes read as a heart attempt; there was no cut-through.
        let log = GestureLog.of([.highFill, .level, .push, .lift])
        let tips = [Pattern.heart, .rippleHeart, .simpleTulip].map {
            PourTip.select(pattern: nil, closest: $0, breakdown: ScoreBreakdown(shape: 0, symmetry: 1, centering: 1, size: 1, definition: 1),
                           features: ShapeAnalyzer.features(of: FoamField(snapshot: blob, resolution: 128)),
                           gestures: GestureSummary(log))
        }
        #expect(tips.allSatisfy { $0.kind == .addCut })
    }

    static let bannedPhrases = [
        "so close", "almost", "nearly", "just missed", "missed", "fail", "bad", "wrong", "should have",
        "shame", "lazy", "try harder", "disappoint", "oops", "too bad", "!",
    ]

    @Test(arguments: PourTip.Kind.allCases)
    func tipWordingIsNeutral(kind: PourTip.Kind) {
        let text = PourTip(kind).text
        #expect(text.isEmpty == false)
        #expect(text.count <= 130, "\(kind): \(text.count) characters")
        #expect(text.hasSuffix("."))
        for phrase in Self.bannedPhrases {
            #expect(text.lowercased().contains(phrase) == false, "\(kind) uses “\(phrase)”")
        }
    }

    @Test func resultTitlesAreNeutralToo() {
        for pattern in Pattern.allCases {
            let result = PourResult(pattern: nil, closest: pattern, confidence: 0, score: 10,
                                    breakdown: ScoreBreakdown(shape: 0, symmetry: 0, centering: 0, size: 0, definition: 0),
                                    tip: PourTip(.startLow))
            #expect(result.title == "Unrecognized — closest to \(pattern.displayName)")
            for phrase in Self.bannedPhrases {
                #expect(result.title.lowercased().contains(phrase) == false)
            }
        }
        for band in ScoreBand.allCases {
            #expect(Self.bannedPhrases.allSatisfy { band.title.lowercased().contains($0) == false })
        }
    }
}
