//
//  PourRecord.swift
//  Pourfect
//
//  A finished pour as the practice rules see it: when it happened, what it was recognised as,
//  its score, and whether it was a tutorial. Plain value, no SwiftData, so mastery and
//  streak rules stay pure and fast to test. `PourEntry` (the stored model) converts to it.
//

import Foundation

nonisolated struct PourRecord: Sendable, Equatable, Identifiable {
    var id: UUID
    var date: Date
    /// nil = unrecognised, or an unfinished tutorial: counts for the streak only.
    var pattern: Pattern?
    var closest: Pattern
    /// 0…100.
    var score: Int
    /// The pattern a tutorial poured, or nil for Home's pour.
    var tutorialTarget: Pattern?

    init(id: UUID = UUID(), date: Date, pattern: Pattern?, closest: Pattern, score: Int,
         tutorialTarget: Pattern? = nil) {
        self.id = id
        self.date = date
        self.pattern = pattern
        self.closest = closest
        self.score = score
        self.tutorialTarget = tutorialTarget
    }

    init(id: UUID = UUID(), result: PourResult, date: Date, tutorialTarget: Pattern? = nil) {
        self.init(id: id, date: date, pattern: result.pattern, closest: result.closest,
                  score: result.score, tutorialTarget: tutorialTarget)
    }

    var isTutorial: Bool { tutorialTarget != nil }

    /// A tutorial that reached its last move (an unfinished one records no pattern).
    var isFinishedTutorial: Bool { isTutorial && pattern != nil }

    /// The pattern this pour counts for: its pattern on Home's pour, when finished. A tutorial
    /// keeps the streak but counts for no pattern: no mastery, pour count or best pour
    /// (DECISIONS "Free Home pour, Gallery tutorials, 9 patterns", "Gallery tutorials
    /// implementation choices").
    var creditedPattern: Pattern? {
        isTutorial ? nil : pattern
    }

    /// Home's pour, finished and Good (≥ 70).
    var countsTowardMastery: Bool {
        creditedPattern != nil && score >= PourResult.goodScore
    }
}
