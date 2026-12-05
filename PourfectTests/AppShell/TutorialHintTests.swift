//
//  TutorialHintTests.swift
//  PourfectTests
//
//  Home's first-time hint: shown until the first finished tutorial (any pattern), read from
//  the stored pours; it opens the monk's head tutorial.
//

import Foundation
import Testing
@testable import Pourfect

struct TutorialHintTests {
    private typealias F = PracticeFixtures
    private let day = F.date(2026, 12, 4)

    @Test func shownOnAFreshInstall() {
        #expect(TutorialHint.isShown(for: []))
    }

    @Test func homePoursDontHideIt() {
        let pours = F.dailyPours(.heart, score: 95, from: day, count: 4) + [F.pour(nil, score: 30, at: day)]
        #expect(TutorialHint.isShown(for: pours))
    }

    @Test func anUnfinishedTutorialDoesntHideIt() {
        #expect(TutorialHint.isShown(for: [F.pour(nil, score: 20, at: day, tutorial: .monksHead)]))
    }

    @Test(arguments: [Pattern.monksHead, .rosetta])
    func aFinishedTutorialOfAnyPatternHidesItForGood(_ pattern: Pattern) {
        let pours = [F.pour(pattern, score: 40, at: day, tutorial: pattern),
                     F.pour(.heart, score: 80, at: day.addingTimeInterval(60))]
        #expect(TutorialHint.isShown(for: pours) == false)
    }

    @Test func opensTheMonksHeadTutorial() {
        #expect(TutorialHint.pattern == .monksHead)
        #expect(TutorialHint.pattern == Pattern.allCases.first, "The first pattern on the ladder.")
        #expect(TutorialHint.text == "New here? Learn monk's head first")
        for phrase in GuidedPourScoreTests.bannedPhrases {
            #expect(TutorialHint.text.lowercased().contains(phrase) == false)
        }
    }
}
