//
//  GestureSummary.swift
//  Pourfect
//
//  What the gesture log says about the moves, condensed for recognition tie-breaks and tips.
//  Only the drawing phase counts: everything after the pitcher first went low.
//

nonisolated struct GestureSummary: Sendable, Equatable {
    /// The log has any events at all (scripted or real input). An empty log gives no evidence.
    var hasLog: Bool
    var hasCut: Bool
    /// Pushes in the drawing phase.
    var pushes: Int
    /// Stops between pushes (a lift followed by another press).
    var pauses: Int
    /// Direction changes of all wiggles before the cut.
    var wiggleSwings: Int
    /// A wiggle came before a later push (winged heart, swan).
    var wiggleThenPush: Bool
    /// Seconds the cut-through took, and its path length (cup radii).
    var cutDuration: Double
    var cutLength: Float
    /// Seconds from the cup going level to the first low push (0 when unknown).
    var levelToPush: Double
    /// The cup filled up before the pour ended.
    var filledUp: Bool

    init(_ log: GestureLog) {
        let events = log.events
        hasLog = events.isEmpty == false
        let firstLow = events.firstIndex { event in
            switch event.token {
            case .push, .wiggle: true
            default: false
            }
        }
        let drawing = firstLow.map { Array(events[$0...]) } ?? []
        let cutIndex = drawing.firstIndex { $0.token == .cutThrough }
        let beforeCut = cutIndex.map { Array(drawing[..<$0]) } ?? drawing
        hasCut = cutIndex != nil
        pushes = beforeCut.filter { $0.token == .push }.count
        pauses = beforeCut.filter { $0.token == .pause }.count
        var swings = 0
        var sawWiggle = false
        var wiggleThenPush = false
        for event in beforeCut {
            switch event.token {
            case .wiggle(let count):
                swings += count
                sawWiggle = true
            case .push where sawWiggle:
                wiggleThenPush = true
            default:
                break
            }
        }
        wiggleSwings = swings
        self.wiggleThenPush = wiggleThenPush
        if let cutIndex {
            cutDuration = drawing[cutIndex].duration
            cutLength = drawing[cutIndex].pathLength
        } else {
            cutDuration = 0
            cutLength = 0
        }
        if let level = events.first(where: { $0.token == .level }), let first = drawing.first {
            levelToPush = max(first.start - level.start, 0)
        } else {
            levelToPush = 0
        }
        filledUp = events.contains { $0.token == .full }
    }

    /// How well the moves fit the way a pattern is poured, 0…1 (0.5 = no evidence either way).
    func agreement(with pattern: Pattern) -> Float {
        guard hasLog else { return 0.5 }
        let wiggled = wiggleSwings >= 3
        switch pattern {
        case .monksHead:
            return hasCut ? 0.2 : (wiggled ? 0.4 : 1)
        case .heart:
            guard hasCut else { return 0.3 }
            return wiggled || pauses > 0 ? 0.4 : 1
        case .rippleHeart:
            guard hasCut else { return 0.3 }
            return wiggled && wiggleThenPush == false && pauses == 0 ? 1 : 0.3
        case .simpleTulip:
            return pauses == 1 ? 1 : (pauses == 0 ? 0.2 : 0.3)
        case .threeLayerTulip:
            return pauses == 2 ? 1 : (pauses == 0 ? 0.1 : 0.4)
        case .fiveLayerTulip:
            return pauses >= 4 ? 1 : (pauses == 3 ? 0.6 : 0.1)
        case .stackedHearts:
            return pauses >= 2 ? 0.9 : 0.2
        case .wingedHeart:
            return wiggleThenPush ? 1 : (wiggled ? 0.5 : 0.2)
        case .rosetta:
            return wiggled && wiggleThenPush == false ? 1 : (wiggled ? 0.5 : 0.1)
        case .basicSwan:
            return wiggleThenPush ? 0.9 : (wiggled ? 0.5 : 0.1)
        }
    }
}
