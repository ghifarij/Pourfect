//
//  GestureLog.swift
//  Pourfect
//
//  A compact record of what the hands did, as tokens with times, for recognition tie-breaks
//  and coaching (research §5.4). Example: highFill level push wiggle×6 cutThrough lift.
//

import simd

nonisolated enum GestureToken: Sendable, Equatable, Hashable {
    /// Pouring while the pitcher is high, filling the cup under the crema.
    case highFill
    /// The cup came down to level.
    case level
    /// A low pour held roughly in place: foam pushes out from the stream.
    case push
    /// A low pour swinging side to side; `count` = direction changes (about one per leaf).
    case wiggle(count: Int)
    /// The stream stopped, then started again (between tulip layers).
    case pause
    /// The finger lifted and the pour stopped.
    case lift
    /// A quick thin pass across the surface.
    case cutThrough
    /// The cup filled up.
    case full

    var label: String {
        switch self {
        case .highFill: "highFill"
        case .level: "level"
        case .push: "push"
        case .wiggle(let count): "wiggle×\(count)"
        case .pause: "pause"
        case .lift: "lift"
        case .cutThrough: "cutThrough"
        case .full: "full"
        }
    }
}

nonisolated struct GestureEvent: Sendable, Equatable {
    var token: GestureToken
    /// Session time (s) when it started.
    var start: Double
    /// Seconds it lasted (0 for instant tokens).
    var duration: Double = 0
    /// Path length of the stream during it (cup radii).
    var pathLength: Float = 0
    /// Net movement of the stream from start to end (cup space).
    var drift: SIMD2<Float> = .zero
}

nonisolated struct GestureLog: Sendable, Equatable {
    /// In order of start time.
    private(set) var events: [GestureEvent] = []

    var tokens: [GestureToken] { events.map(\.token) }

    /// One-line form, for debug display and logs.
    var summary: String { tokens.map(\.label).joined(separator: " ") }

    /// Inserts keeping start-time order; equal times keep arrival order. Returns the index.
    @discardableResult
    mutating func insert(_ event: GestureEvent) -> Int {
        let index = events.lastIndex { $0.start <= event.start }.map { $0 + 1 } ?? 0
        events.insert(event, at: index)
        return index
    }

    mutating func replace(at index: Int, with event: GestureEvent) {
        guard events.indices.contains(index) else { return }
        events[index] = event
    }

    mutating func removeAll() {
        events.removeAll()
    }
}
