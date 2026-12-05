//
//  PourRequest.swift
//  Pourfect
//
//  One trip to the pour screen (DECISIONS "Home pours the picked pattern, guided"): Home's
//  pour of the pattern picked above the cup, guided step by step, which counts toward
//  mastery; or the tutorial of one pattern (Gallery, Home's first-time hint), the same
//  guided pour, which keeps the streak but counts for no pattern. Each request is a new
//  identity, so starting another pour always presents a fresh cup.
//
//  `free` is the parked free pour (the hand read against every pattern). Nothing in the app
//  opens it; only the DEBUG launch argument `-startPour free` does.
//

import Foundation

nonisolated struct PourRequest: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        /// Home's guided pour of one pattern; it counts toward that pattern's mastery.
        case pour(Pattern)
        /// The step-by-step guided pour of one pattern (from the Gallery or Home's hint).
        case tutorial(Pattern)
        /// The parked free pour (DEBUG only).
        case free
    }

    let id: UUID
    let kind: Kind

    init(id: UUID = UUID(), kind: Kind) {
        self.id = id
        self.kind = kind
    }

    /// The pattern being poured; nil only for the free pour.
    var pattern: Pattern? {
        switch kind {
        case .pour(let pattern), .tutorial(let pattern): pattern
        case .free: nil
        }
    }

    /// The pattern a tutorial pours; nil for any other pour. Recorded as the pour's tutorial
    /// target (stored in the `drillTarget` column).
    var tutorialPattern: Pattern? {
        if case .tutorial(let pattern) = kind { return pattern }
        return nil
    }

    var isTutorial: Bool { tutorialPattern != nil }

    static func pour(_ pattern: Pattern) -> PourRequest { PourRequest(kind: .pour(pattern)) }
    static func tutorial(_ pattern: Pattern) -> PourRequest { PourRequest(kind: .tutorial(pattern)) }
    static func free() -> PourRequest { PourRequest(kind: .free) }
}
