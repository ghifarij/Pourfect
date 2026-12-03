//
//  PourRequest.swift
//  Pourfect
//
//  One trip to the pour screen: a pour of one pattern, from Home (counts toward mastery), or
//  a Practice drill of a mastered pattern from the gallery. Every pour is guided, so every
//  request names its pattern (DECISIONS "Guided two-stage pour"). Each request is a new
//  identity, so starting another pour always presents a fresh cup.
//

import Foundation

nonisolated struct PourRequest: Identifiable, Hashable, Sendable {
    let id: UUID
    /// The pattern being poured.
    let pattern: Pattern
    /// A Practice drill from the gallery: recorded with `drillTarget`, never counts toward
    /// mastery.
    let isDrill: Bool

    init(id: UUID = UUID(), pattern: Pattern, isDrill: Bool = false) {
        self.id = id
        self.pattern = pattern
        self.isDrill = isDrill
    }

    /// The pattern to record as the drill's target, or nil for a pour from Home.
    var drillTarget: Pattern? { isDrill ? pattern : nil }

    static func pour(_ pattern: Pattern) -> PourRequest { PourRequest(pattern: pattern) }
    static func drill(_ pattern: Pattern) -> PourRequest { PourRequest(pattern: pattern, isDrill: true) }
}
