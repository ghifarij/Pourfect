//
//  PourRequest.swift
//  Pourfect
//
//  One trip to the pour screen (DECISIONS "Free Home pour, Gallery tutorials, 9 patterns"):
//  a free pour from Home, which names no pattern (the hand is read; a match counts toward
//  mastery), or the tutorial of one pattern, the step-by-step guided pour, which keeps the
//  streak but counts for no pattern. Each request is a new identity, so starting another
//  pour always presents a fresh cup.
//

import Foundation

nonisolated struct PourRequest: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        /// Home's free pour.
        case free
        /// The step-by-step guided pour of one pattern (from the Gallery or Home's hint).
        case tutorial(Pattern)
    }

    let id: UUID
    let kind: Kind

    init(id: UUID = UUID(), kind: Kind) {
        self.id = id
        self.kind = kind
    }

    /// The pattern a tutorial pours; nil for a free pour. Recorded as the pour's tutorial
    /// target (stored in the `drillTarget` column).
    var tutorialPattern: Pattern? {
        if case .tutorial(let pattern) = kind { return pattern }
        return nil
    }

    var isTutorial: Bool { tutorialPattern != nil }

    static func free() -> PourRequest { PourRequest(kind: .free) }
    static func tutorial(_ pattern: Pattern) -> PourRequest { PourRequest(kind: .tutorial(pattern)) }
}
