//
//  PourRequest.swift
//  Pourfect
//
//  One trip to the pour screen: a free pour from Home, or a Practice drill of one pattern
//  from the gallery. Each request is a new identity, so starting another pour always
//  presents a fresh cup.
//

import Foundation

nonisolated struct PourRequest: Identifiable, Hashable, Sendable {
    let id: UUID
    /// The pattern a drill asks for (faint guide outline, recorded as `drillTarget`), or nil
    /// for a free pour.
    let target: Pattern?

    init(id: UUID = UUID(), target: Pattern? = nil) {
        self.id = id
        self.target = target
    }

    var isDrill: Bool { target != nil }

    static func free() -> PourRequest { PourRequest() }
    static func drill(_ pattern: Pattern) -> PourRequest { PourRequest(target: pattern) }
}
