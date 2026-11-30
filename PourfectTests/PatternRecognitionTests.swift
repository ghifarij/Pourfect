//
//  PatternRecognitionTests.swift
//  PourfectTests
//
//  Recognition of the captured reference pours and the canonical shapes, robustness to small
//  changes, and what happens with no art, a flood or a scribble.
//

import Foundation
import simd
import Testing
@testable import Pourfect

struct PatternRecognitionTests {
    // MARK: Reference pours

    @Test(arguments: ScriptedPattern.allCases)
    func referencePourIsRecognised(pattern: ScriptedPattern) throws {
        let snapshot = try ReferenceFixtures.snapshot(pattern)
        let result = PatternRecognizer.evaluate(snapshot, log: ReferenceFixtures.log(pattern))
        withKnownIssue("The simulation draws no visible ripples yet") {
            #expect(result.pattern == pattern.pattern, "Got \(result.title), confidence \(result.confidence)")
            #expect(result.confidence >= PatternRecognizer.confidenceThreshold)
        } when: {
            ReferenceFixtures.unrecognisedSimulationGaps.contains(pattern)
        }
    }

    /// Without a gesture log the shape alone decides. The 3- and 5-layer tulips need the log:
    /// at the simulation's current resolution their thin layer lines are borderline, which is
    /// exactly the tie the log is there to break.
    @Test(arguments: ScriptedPattern.allCases.filter { [.threeLayerTulip, .fiveLayerTulip].contains($0) == false })
    func referencePourIsRecognisedFromTheFoamAlone(pattern: ScriptedPattern) throws {
        let result = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot(pattern))
        withKnownIssue("The simulation draws no visible ripples yet") {
            #expect(result.pattern == pattern.pattern, "Got \(result.title)")
        } when: {
            ReferenceFixtures.unrecognisedSimulationGaps.contains(pattern)
        }
    }

    @Test(arguments: Pattern.allCases)
    func canonicalShapeIsRecognisedAndScoresExcellent(pattern: Pattern) {
        let result = PatternRecognizer.evaluate(.canonical(pattern))
        #expect(result.pattern == pattern, "Got \(result.title)")
        #expect(result.score >= 90)
    }

    @Test(arguments: Pattern.allCases)
    func canonicalShapeSurvivesATurnAndShift(pattern: Pattern) {
        let moved = FoamSnapshot.canonical(pattern, scale: 1.0).transformed(shift: SIMD2(0.06, -0.05), degrees: 14)
        #expect(PatternRecognizer.evaluate(moved).pattern == pattern)
    }

    // MARK: Robustness

    static let perturbations: [(String, SIMD2<Float>, Float, Float, Float)] = [
        // name, shift, degrees, scale, noise
        ("shift right-up", SIMD2(0.08, 0.06), 0, 1, 0),
        ("shift left-down", SIMD2(-0.08, -0.06), 0, 1, 0),
        ("turn +15°", .zero, 15, 1, 0),
        ("turn −15°", .zero, -15, 1, 0),
        ("turn +22°", .zero, 22, 1, 0),
        ("90% size", .zero, 0, 0.9, 0),
        ("110% size", .zero, 0, 1.1, 0),
        ("noise", .zero, 0, 1, 0.04),
    ]

    @Test(arguments: ScriptedPattern.allCases)
    func smallChangesKeepThePattern(pattern: ScriptedPattern) throws {
        let snapshot = try ReferenceFixtures.snapshot(pattern)
        let log = ReferenceFixtures.log(pattern)
        withKnownIssue("The simulation draws no visible ripples yet") {
            for (name, shift, degrees, scale, noise) in Self.perturbations {
                let changed = snapshot.transformed(shift: shift, degrees: degrees, scale: scale, noise: noise)
                let result = PatternRecognizer.evaluate(changed, log: log)
                #expect(result.pattern == pattern.pattern, "\(name): got \(result.title)")
            }
        } when: {
            ReferenceFixtures.unrecognisedSimulationGaps.contains(pattern)
        }
    }

    @Test func resolutionDoesNotChangeTheResult() throws {
        let heart = try ReferenceFixtures.snapshot(.heart)
        let log = ReferenceFixtures.log(.heart)
        let reference = PatternRecognizer.evaluate(heart, log: log)
        for n in [64, 256, 200] {
            let result = PatternRecognizer.evaluate(heart.resampled(to: n), log: log)
            #expect(result.pattern == .heart, "\(n)²")
            #expect(abs(result.score - reference.score) <= 4, "\(n)²: \(result.score) vs \(reference.score)")
        }
    }

    // MARK: No pattern

    @Test func emptyCupIsUnrecognisedAndScoresZero() {
        let result = PatternRecognizer.evaluate(.make { _ in 0 })
        #expect(result.pattern == nil)
        #expect(result.score == 0)
        #expect(result.countsTowardMastery == false)
        #expect(result.title.hasPrefix("Unrecognized — closest to "))
    }

    @Test func aWhiteFloodIsNotAPattern() {
        let result = PatternRecognizer.evaluate(.make { simd_length($0) < 0.97 ? 1.2 : 0 })
        #expect(result.pattern == nil)
        #expect(result.score < 40)
    }

    @Test func aRandomScribbleIsNotAPattern() {
        var state: UInt64 = 7
        func random() -> Float {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Float(state >> 40) / Float(1 << 24) * 1.4 - 0.7
        }
        var points = [SIMD2<Float>.zero]
        for _ in 0..<40 { points.append(SIMD2(random(), random())) }
        let scribble = FoamSnapshot.make { p in
            for (a, b) in zip(points, points.dropFirst()) {
                let ab = b - a
                let t = min(max(simd_dot(p - a, ab) / max(simd_dot(ab, ab), 1e-6), 0), 1)
                if simd_length(p - (a + ab * t)) < 0.04 { return 1 }
            }
            return 0
        }
        let result = PatternRecognizer.evaluate(scribble)
        #expect(result.pattern == nil, "Got \(result.title)")
        #expect(result.score < PourResult.goodScore)
    }

    @Test(arguments: ["monksHead-muddy", "heart-muddy", "simpleTulip-muddy"])
    func aMuddyPourIsUnrecognisedAndBelowGood(name: String) throws {
        let result = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot(name))
        #expect(result.pattern == nil, "Got \(result.title)")
        #expect(result.score < PourResult.goodScore)
        #expect(result.countsTowardMastery == false)
    }

    // MARK: Gesture tie-breaks

    @Test func pausesDecideBetweenTulipsWhenTheLayersAreBorderline() throws {
        // A turned 3-layer tulip shows its middle layer line only faintly.
        let turned = try ReferenceFixtures.snapshot(.threeLayerTulip).transformed(degrees: 15)
        #expect(PatternRecognizer.evaluate(turned, log: ReferenceFixtures.log(.threeLayerTulip)).pattern == .threeLayerTulip)
        #expect(PatternRecognizer.evaluate(turned, log: ReferenceFixtures.log(.simpleTulip)).pattern == .simpleTulip)
    }

    @Test func ripplesMustShowInTheFoam() {
        // A wiggle in the log can't make a plain heart a ripple heart; visible ripples can.
        let plain = GestureLog.of([.highFill, .push, .cutThrough, .lift])
        let rippled = GestureLog.of([.highFill, .push, .wiggle(count: 12), .cutThrough, .lift])
        #expect(PatternRecognizer.evaluate(.canonical(.heart), log: plain).pattern == .heart)
        #expect(PatternRecognizer.evaluate(.canonical(.heart), log: rippled).pattern == .heart)
        #expect(PatternRecognizer.evaluate(.canonical(.rippleHeart), log: plain).pattern == .rippleHeart)
        #expect(PatternRecognizer.evaluate(.canonical(.rippleHeart), log: rippled).pattern == .rippleHeart)
    }

    @Test func theLogCannotTurnAClearShapeIntoAnotherPattern() {
        // A crisp monk's head stays one even with a log that reads as a five-layer tulip.
        let tulipLog = ReferenceFixtures.log(.fiveLayerTulip)
        #expect(PatternRecognizer.evaluate(.canonical(.monksHead), log: tulipLog).pattern == .monksHead)
        #expect(PatternRecognizer.evaluate(.canonical(.stackedHearts), log: ReferenceFixtures.log(.rosetta)).pattern == .stackedHearts)
    }

    // MARK: Structure must be in the foam

    /// A real Simulator pour: big swings, then a push and a cut, leaving a ragged blob with no
    /// brown between wings and heart. It used to read as a Fair winged heart.
    @Test func aRaggedBlobAfterAWiggleIsNotAWingedHeart() throws {
        let blob = try ReferenceFixtures.snapshot("captured-messy-wiggle-push")
        let result = PatternRecognizer.evaluate(blob, log: ReferenceFixtures.capturedLog)
        #expect(result.pattern == nil, "Got \(result.title)")
        let ragged = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot("wingedHeart-ragged"),
                                                log: ReferenceFixtures.log(.wingedHeart, variant: .ragged))
        #expect(ragged.pattern != .wingedHeart, "Got \(ragged.title)")
    }

    /// A lumpy heart-shaped pour with a wiggle in the log but no ripples in the foam. It used
    /// to read as a Good ripple heart; it is a heart.
    @Test func aWiggleWithoutVisibleRipplesIsNotARippleHeart() throws {
        let lumpy = try ReferenceFixtures.snapshot("captured-lumpy-wiggle-push")
        let result = PatternRecognizer.evaluate(lumpy, log: ReferenceFixtures.capturedLog)
        #expect(result.pattern != .rippleHeart, "Got \(result.title)")
        let ragged = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot("rippleHeart-ragged"),
                                                log: ReferenceFixtures.log(.rippleHeart, variant: .ragged))
        #expect(ragged.pattern != .rippleHeart, "Got \(ragged.title)")
    }

    /// A lopsided, tall, rippled mass with a wiggle log used to read as a swan. A swan needs a
    /// neck: a thin band split from the wing by brown.
    @Test func aLopsidedMassIsNotASwan() throws {
        let ragged = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot("rippleHeart-ragged"),
                                                log: ReferenceFixtures.log(.basicSwan, variant: .ragged))
        #expect(ragged.pattern != .basicSwan, "Got \(ragged.title)")
        let swanAttempt = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot("basicSwan-ragged"),
                                                     log: ReferenceFixtures.log(.basicSwan, variant: .ragged))
        #expect(swanAttempt.pattern != .basicSwan, "Got \(swanAttempt.title)")
    }

    /// Big uneven swings that fold into a lopsided mass used to read as a rosetta. Leaves must
    /// mirror each other about the stem.
    @Test func aLopsidedMassOfSwingsIsNotARosetta() throws {
        let ragged = PatternRecognizer.evaluate(try ReferenceFixtures.snapshot("basicSwan-ragged"),
                                                log: ReferenceFixtures.log(.rosetta, variant: .ragged))
        #expect(ragged.pattern != .rosetta, "Got \(ragged.title)")
    }

    @Test func gestureSummaryReadsTheReferenceLogs() {
        let tulip = GestureSummary(ReferenceFixtures.log(.fiveLayerTulip))
        #expect(tulip.hasCut)
        #expect(tulip.pauses == 4)
        #expect(tulip.pushes == 5)
        let rosetta = GestureSummary(ReferenceFixtures.log(.rosetta))
        #expect(rosetta.wiggleSwings >= 20)
        #expect(rosetta.wiggleThenPush == false)
        let winged = GestureSummary(ReferenceFixtures.log(.wingedHeart))
        #expect(winged.wiggleThenPush)
        let monk = GestureSummary(ReferenceFixtures.log(.monksHead))
        #expect(monk.hasCut == false)
        #expect(GestureSummary(GestureLog()).agreement(with: .heart) == 0.5)
    }

    // MARK: Cost

    @Test func recognitionIsCheapEnoughForTheMainLoop() throws {
        // Generous bound for an unoptimised test build on the Simulator; a release build on an
        // iPhone XR is far faster (about 5 ms per pour on a Mac in release). Tests run in
        // parallel, so take the fastest of a few runs to measure the work, not the contention.
        let snapshot = try ReferenceFixtures.snapshot(.stackedHearts)
        let clock = ContinuousClock()
        let fastest = (0..<3).map { _ in
            clock.measure { _ = PatternRecognizer.evaluate(snapshot) }
        }.min()!
        #expect(fastest < .milliseconds(500))
    }
}
