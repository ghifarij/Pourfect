//
//  ResultCardModelTests.swift
//  PourfectTests
//
//  What the result card says, from a pour's result and what recording it did.
//

import Foundation
import Testing
@testable import Pourfect

@MainActor
struct ResultCardModelTests {
    private typealias F = PracticeFixtures

    private func outcome(_ pattern: Pattern, before: Int, after: Int) -> MasteryOutcome {
        let pour = F.pour(pattern, at: F.date(2026, 11, 30))
        func progress(_ n: Int) -> PatternProgress {
            PatternProgress(pattern: pattern, qualifyingPours: n, pourCount: n,
                            masteredAt: n >= pattern.masteryThreshold ? F.date(2026, 11, 30) : nil, bestPour: pour)
        }
        return MasteryOutcome(pour: pour, before: progress(before), after: progress(after))
    }

    @Test func aRecognisedPourWithProgress() {
        let model = ResultCardModel(result: F.result(.heart, score: 82), outcome: outcome(.heart, before: 1, after: 2))
        #expect(model.title == "Heart")
        #expect(model.isRecognized)
        #expect(model.score == 82)
        #expect(model.bandTitle == "Good")
        #expect(model.progressLine == "Heart 2 / 3")
        #expect(model.progressFractions?.from == 1.0 / 3)
        #expect(model.progressFractions?.to == 2.0 / 3)
        #expect(model.justMastered == false)
        #expect(model.masteredLine == nil)
        #expect(model.isTutorial == false)
        #expect(model.practiceLine == nil)
        #expect(model.actions == .pourAgainAndSave)
        #expect(model.accessibilitySummary == "Heart. Score 82, Good. Heart 2 / 3. Tip: \(PourTip(.followGuide).text)")
    }

    @Test func thePourThatMasters() {
        let model = ResultCardModel(result: F.result(.heart, score: 91), outcome: outcome(.heart, before: 2, after: 3))
        #expect(model.justMastered)
        #expect(model.masteredLine == "Heart mastered")
        #expect(model.progressLine == "Heart 3 / 3 · Mastered")
        #expect(model.accessibilitySummary.contains("Heart mastered."))
    }

    @Test func afterMasteryNoMomentAgain() {
        let model = ResultCardModel(result: F.result(.heart, score: 88), outcome: outcome(.heart, before: 3, after: 4))
        #expect(model.justMastered == false)
        #expect(model.progressLine == "Heart · Mastered")
    }

    @Test func anUnrecognisedPourHasNoProgress() {
        let unrecognised = MasteryOutcome(pour: F.pour(nil, score: 41, at: F.date(2026, 11, 30)), before: nil, after: nil)
        let model = ResultCardModel(result: F.result(nil, score: 41, closest: .monksHead), outcome: unrecognised)
        #expect(model.title == "Monk's head · unfinished")
        #expect(model.isRecognized == false)
        #expect(model.bandTitle == "Fair")
        #expect(model.progressLine == nil)
        #expect(model.progressFractions == nil)
        #expect(model.justMastered == false)
    }

    @Test func aTutorialHasNoMasteryNoPhotoButtonAndSaysItIsPractice() {
        let recorded = MasteryOutcome(pour: F.pour(.heart, at: F.date(2026, 11, 30), tutorial: .heart), before: nil, after: nil)
        let model = ResultCardModel(result: F.result(.heart, score: 85), outcome: recorded, tutorial: .heart)
        #expect(model.isTutorial)
        #expect(model.title == "Heart")
        #expect(model.score == 85)
        #expect(model.tip == PourTip(.followGuide).text)
        #expect(model.progressLine == nil)
        #expect(model.progressFractions == nil)
        #expect(model.justMastered == false)
        #expect(model.masteredLine == nil)
        #expect(model.actions == .againAndDone, "Again / Done, no Save to Photos.")
        #expect(model.practiceLine == "Tutorials are practice. Pour it on Home to count it.")
        #expect(model.accessibilitySummary
                == "Heart. Score 85, Good. Tip: \(PourTip(.followGuide).text) Tutorials are practice. Pour it on Home to count it.")
    }

    @Test func aTutorialNeverShowsProgressEvenIfAnOutcomeHadSome() {
        // Defensive: the card ignores progress on a tutorial whatever recording reported.
        let model = ResultCardModel(result: F.result(.heart, score: 91), outcome: outcome(.heart, before: 2, after: 3),
                                    tutorial: .heart)
        #expect(model.progressLine == nil)
        #expect(model.progressFractions == nil)
        #expect(model.justMastered == false)
        #expect(model.masteredLine == nil)
    }

    @Test func anUnfinishedTutorialIsSaidNeutrally() {
        let unfinished = MasteryOutcome(pour: F.pour(nil, score: 34, at: F.date(2026, 11, 30), tutorial: .rosetta),
                                        before: nil, after: nil)
        let model = ResultCardModel(result: F.result(nil, score: 34, closest: .rosetta), outcome: unfinished,
                                    tutorial: .rosetta)
        #expect(model.title == "Rosetta · unfinished")
        #expect(model.actions == .againAndDone)
        let words = model.accessibilitySummary.lowercased()
        for phrase in GuidedPourScoreTests.bannedPhrases {
            #expect(words.contains(phrase) == false, "\(phrase) in \(words)")
        }
    }

    @Test func aPourThatCouldNotBeRecordedStillShowsItsResult() {
        let model = ResultCardModel(result: F.result(.heart, score: 75), outcome: nil)
        #expect(model.title == "Heart")
        #expect(model.progressLine == nil)
        #expect(model.justMastered == false)
    }

    @Test func noExtraLayers() {
        // DECISIONS "Make it game-like": no near-miss, next-target or personal-best wording.
        let models = [
            ResultCardModel(result: F.result(.heart, score: 69), outcome: outcome(.heart, before: 1, after: 1)),
            ResultCardModel(result: F.result(.heart, score: 99), outcome: outcome(.heart, before: 2, after: 3)),
            ResultCardModel(result: F.result(.heart, score: 99), outcome: nil, tutorial: .heart),
        ]
        for model in models {
            let words = model.accessibilitySummary.lowercased()
            for banned in ["so close", "almost", "next", "best", "record", "!"] {
                #expect(words.contains(banned) == false, "\(banned) in \(words)")
            }
        }
    }
}
