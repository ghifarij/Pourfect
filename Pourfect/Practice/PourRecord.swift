//
//  PourRecord.swift
//  Pourfect
//
//  A finished pour as the practice rules see it: when it happened, what it was recognised as,
//  its score, and whether it was a Practice drill. Plain value, no SwiftData, so mastery and
//  streak rules stay pure and fast to test. `PourEntry` (the stored model) converts to it.
//

import Foundation

nonisolated struct PourRecord: Sendable, Equatable, Identifiable {
    var id: UUID
    var date: Date
    /// nil = unrecognised: counts for the streak only.
    var pattern: Pattern?
    var closest: Pattern
    /// 0…100.
    var score: Int
    /// The pattern a Practice drill asked for, or nil for a free pour on Home.
    var drillTarget: Pattern?

    init(id: UUID = UUID(), date: Date, pattern: Pattern?, closest: Pattern, score: Int,
         drillTarget: Pattern? = nil) {
        self.id = id
        self.date = date
        self.pattern = pattern
        self.closest = closest
        self.score = score
        self.drillTarget = drillTarget
    }

    init(id: UUID = UUID(), result: PourResult, date: Date, drillTarget: Pattern? = nil) {
        self.init(id: id, date: date, pattern: result.pattern, closest: result.closest,
                  score: result.score, drillTarget: drillTarget)
    }

    var isDrill: Bool { drillTarget != nil }

    /// A drill pour that came out as a different pattern (or unrecognised). It still keeps
    /// the streak, but it counts for no pattern.
    var isDrillMiss: Bool {
        guard let drillTarget else { return false }
        return pattern != drillTarget
    }

    /// Recognised and Good (≥ 70). Patterns unlock only through free pours on Home, so a
    /// drill never qualifies (DECISIONS "Gallery tap behavior").
    var countsTowardMastery: Bool {
        isDrill == false && pattern != nil && score >= PourResult.goodScore
    }

    /// The pattern this pour is a pour *of*: its recognised pattern, unless it was a drill
    /// miss. Used for pour counts and best pours.
    var creditedPattern: Pattern? {
        isDrillMiss ? nil : pattern
    }
}
