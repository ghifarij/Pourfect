//
//  PourRequest.swift
//  Pourfect
//
//  One trip to the pour screen (DECISIONS "Free Home pour, Gallery tutorials, 9 patterns"):
//  a free pour from Home, which names no pattern (the hand is read; a match counts toward
//  mastery), or a drill of one pattern from the Gallery, the step-by-step guided pour, which
//  never counts toward mastery. Each request is a new identity, so starting another pour
//  always presents a fresh cup.
//

import Foundation

nonisolated struct PourRequest: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        /// Home's free pour.
        case free
        /// The Gallery's guided pour of one pattern.
        case drill(Pattern)
    }

    let id: UUID
    let kind: Kind

    init(id: UUID = UUID(), kind: Kind) {
        self.id = id
        self.kind = kind
    }

    /// The pattern a drill pours; nil for a free pour.
    var pattern: Pattern? {
        if case .drill(let pattern) = kind { return pattern }
        return nil
    }

    var isDrill: Bool { pattern != nil }

    /// The pattern to record as the drill's target, or nil for a free pour from Home.
    var drillTarget: Pattern? { pattern }

    static func free() -> PourRequest { PourRequest(kind: .free) }
    static func drill(_ pattern: Pattern) -> PourRequest { PourRequest(kind: .drill(pattern)) }
}
