//
//  GuidedPourScoreTests.swift
//  PourfectTests
//
//  The guided pour's score and its one tip: honest weights, unfinished pours scaled by the
//  moves done, and the tip for the biggest shortfall.
//

import Testing
@testable import Pourfect

struct GuidedPourScoreTests {
    private typealias D = GuidedDriver

    @Test func weightsSumToOne() {
        let w = GuidedPourScore.weights
        #expect(abs(w.trace + w.fill + w.clean + w.cut - 1) < 1e-6)
    }

    @Test(arguments: Pattern.allCases)
    func aPerfectPourScoresTopAndPointsToARealCup(_ pattern: Pattern) {
        var d = D(pattern)
        d.perfectPour()
        let score = GuidedPourScore(engine: d.engine)
        #expect(score.isFinished)
        #expect(score.trace > 0.99)
        #expect(score.fill == 1)
        #expect(score.clean == 1)
        #expect(score.cut == 1)
        #expect(score.score >= 99)
        #expect(score.tip(for: d.engine).kind == .realCup)

        let result = score.result(for: d.engine)
        #expect(result.pattern == pattern)
        #expect(result.closest == pattern)
        #expect(result.score == score.score)
        #expect(result.countsTowardMastery)
        #expect(result.title == pattern.displayName)
    }

    @Test func anUnfinishedPourCountsForNoPatternAndIsScaledByMovesDone() {
        var d = D(.heart)
        d.fillToBand()
        d.perfectMove()
        d.strayUntilFinished()
        #expect(d.engine.phase == .finished(.cupFull))
        #expect(d.engine.completedMoves == 1)

        let score = GuidedPourScore(engine: d.engine)
        #expect(score.isFinished == false)
        #expect(score.finished == 0.5)
        #expect(score.cut == 0, "No cut was poured.")
        #expect(score.clean == 0, "The cup filled with stray milk.")
        let w = GuidedPourScore.weights
        let unscaled = score.trace * w.trace + score.fill * w.fill + score.clean * w.clean + score.cut * w.cut
        #expect(score.score == Int((100 * unscaled * 0.5).rounded()))
        var whole = score
        whole.finished = 1
        #expect(abs(score.score * 2 - whole.score) <= 1)

        let result = score.result(for: d.engine)
        #expect(result.pattern == nil)
        #expect(result.closest == .heart)
        #expect(result.countsTowardMastery == false)
        #expect(result.title == "Heart · unfinished")
        #expect(result.tip.kind == .stayOnGuide)
    }

    @Test func aCupFilledDuringTheBaseFillScoresNothing() {
        var d = D(.heart)
        d.pourFill(to: 2)
        d.strayUntilFinished()
        let score = GuidedPourScore(engine: d.engine)
        #expect(score.finished == 0)
        #expect(score.fill == 0, "The fill stopped at the limit.")
        #expect(score.score == 0)
        #expect(score.result(for: d.engine).pattern == nil)
    }

    @Test func aSlowCutCostsTheCutComponent() {
        var d = D(.heart)
        d.fillToBand()
        d.perfectMove()
        d.perfectMove(speed: 0.3)
        #expect(d.engine.phase == .finished(.complete))
        let score = GuidedPourScore(engine: d.engine)
        #expect(score.cut == 0)
        #expect(score.score == 85)
        #expect(score.tip(for: d.engine).kind == .quickerCut)
    }

    @Test func aFillPastTheBandCostsTheFillComponent() {
        var d = D(.heart)
        let choreography = d.choreography
        d.pourFill(to: choreography.fillLimit - 0.02)
        d.step(pressed: false)
        #expect(d.engine.fillStop.map { $0 > choreography.fillBand.upperBound } == true)
        while d.engine.currentMoveIndex != nil { d.perfectMove() }
        let score = GuidedPourScore(engine: d.engine)
        #expect(score.fill > 0 && score.fill < 0.5)
        #expect(score.tip(for: d.engine).kind == .stopFillSooner)
    }

    // MARK: Tips map to the worst component

    private static func score(trace: Float = 1, fill: Float = 1, clean: Float = 1, cut: Float = 1,
                              finished: Float = 1) -> GuidedPourScore {
        GuidedPourScore(trace: trace, fill: fill, clean: clean, cut: cut, finished: finished)
    }

    private static func engine(_ pattern: Pattern) -> GuidedPourEngine {
        GuidedPourEngine(choreography: .of(pattern))
    }

    @Test func aWobblyTraceAsksToFollowTheGuide() {
        let tip = Self.score(trace: 0.4, clean: 0.8).tip(for: Self.engine(.heart))
        #expect(tip.kind == .followGuide)
    }

    @Test(arguments: [Pattern.rippleHeart, .wingedHeart, .rosetta])
    func aWobblyTraceOnAWiggledPatternAsksForAnEvenWiggle(_ pattern: Pattern) {
        #expect(Self.score(trace: 0.4).tip(for: Self.engine(pattern)).kind == .evenWiggle)
    }

    @Test func strayMilkAsksToStayOnTheGuide() {
        let tip = Self.score(trace: 0.9, clean: 0.2).tip(for: Self.engine(.heart))
        #expect(tip.kind == .stayOnGuide)
    }

    @Test func pouringOnWhenALiftWasDueAsksToStopBetweenMoves() {
        var d = D(.heart)
        d.pourFill(to: 2)
        d.run(seconds: 1, pressed: true, at: d.engine.moves[0].start)
        #expect(d.engine.stats.overpourVolume > d.engine.stats.strayVolume / 2)
        #expect(Self.score(clean: 0.2).tip(for: d.engine).kind == .stopBetweenMoves)
    }

    @Test func aLateFillStopAsksToStopSooner() {
        #expect(Self.score(fill: 0.2).tip(for: Self.engine(.heart)).kind == .stopFillSooner)
    }

    @Test func aSlowCutAsksForAQuickerOne() {
        #expect(Self.score(cut: 0.2).tip(for: Self.engine(.heart)).kind == .quickerCut)
    }

    @Test func smallShortfallsStillPointToARealCup() {
        #expect(Self.score(trace: 0.97, fill: 0.95, clean: 0.95).tip(for: Self.engine(.heart)).kind == .realCup)
    }

    @Test func anUnfinishedPourAlwaysAsksToStayOnTheGuide() {
        let tip = Self.score(fill: 0, cut: 0, finished: 0.5).tip(for: Self.engine(.heart))
        #expect(tip.kind == .stayOnGuide)
    }

    @Test func theBreakdownKeepsTheStoredColumns() {
        let b = Self.score(trace: 0.1, fill: 0.2, clean: 0.3, cut: 0.4, finished: 0.5).breakdown
        #expect(b == ScoreBreakdown(shape: 0.1, symmetry: 0.4, centering: 0.2, size: 0.5, definition: 0.3))
    }

    // MARK: Wording

    /// Never guilt, shame or near-miss language (CLAUDE.md "Never add").
    static let bannedPhrases = [
        "so close", "almost", "nearly", "just missed", "missed", "fail", "bad", "wrong", "should have",
        "shame", "lazy", "try harder", "disappoint", "oops", "too bad", "!",
    ]

    @Test(arguments: PourTip.Kind.allCases)
    func tipWordingIsNeutral(_ kind: PourTip.Kind) {
        let text = PourTip(kind).text
        #expect(text.isEmpty == false)
        #expect(text.count <= 130)
        #expect(text.hasSuffix("."))
        for phrase in Self.bannedPhrases {
            #expect(text.lowercased().contains(phrase) == false, "\(kind) uses “\(phrase)”")
        }
    }

    @Test(arguments: Pattern.allCases)
    func moveWordingIsNeutralToo(_ pattern: Pattern) {
        for move in PourChoreography.of(pattern).moves {
            for phrase in Self.bannedPhrases {
                #expect(move.title.lowercased().contains(phrase) == false)
                #expect(move.instruction.lowercased().contains(phrase) == false, "\(pattern): \(move.title)")
            }
        }
    }

    @Test func resultTitlesAndBandsAreNeutralToo() {
        for pattern in Pattern.allCases {
            let result = PourResult(pattern: nil, closest: pattern, confidence: 0, score: 10,
                                    breakdown: ScoreBreakdown(shape: 0, symmetry: 0, centering: 0, size: 0, definition: 0),
                                    tip: PourTip(.stayOnGuide))
            for phrase in Self.bannedPhrases {
                #expect(result.title.lowercased().contains(phrase) == false)
            }
        }
        for band in ScoreBand.allCases {
            #expect(Self.bannedPhrases.allSatisfy { band.title.lowercased().contains($0) == false })
        }
    }
}
