//
//  Pattern.swift
//  Pourfect
//
//  The version 1 pattern set (DECISIONS 2026-11-30): ten familiar free-pour patterns in four
//  tiers. A tier sets how many Good pours (score ≥ 70) master a pattern.
//
//  Orientation used everywhere in recognition: cup space as the pourer sees it. The pitcher
//  is at −y (near the user), pushes travel toward +y, and the cut-through runs −y → +y, so a
//  heart's point sits toward +y and its cleft toward −y.
//

nonisolated enum PatternTier: Int, CaseIterable, Sendable, Codable, Comparable {
    case one = 1, two, three, four

    /// Good pours needed to master a pattern of this tier.
    var masteryThreshold: Int {
        switch self {
        case .one: 3
        case .two: 5
        case .three: 7
        case .four: 10
        }
    }

    static func < (a: PatternTier, b: PatternTier) -> Bool { a.rawValue < b.rawValue }
}

nonisolated enum Pattern: String, CaseIterable, Sendable, Codable, Identifiable {
    case monksHead
    case heart
    case rippleHeart
    case simpleTulip
    case wingedHeart
    case rosetta
    case threeLayerTulip
    case fiveLayerTulip
    case stackedHearts
    case basicSwan

    var id: String { rawValue }

    var tier: PatternTier {
        switch self {
        case .monksHead, .heart, .rippleHeart: .one
        case .simpleTulip, .wingedHeart, .rosetta: .two
        case .threeLayerTulip, .fiveLayerTulip, .stackedHearts: .three
        case .basicSwan: .four
        }
    }

    var masteryThreshold: Int { tier.masteryThreshold }

    var displayName: String {
        switch self {
        case .monksHead: "Monk's head"
        case .heart: "Heart"
        case .rippleHeart: "Ripple heart"
        case .simpleTulip: "Simple tulip"
        case .wingedHeart: "Winged heart"
        case .rosetta: "Rosetta"
        case .threeLayerTulip: "3-layer tulip"
        case .fiveLayerTulip: "5-layer tulip"
        case .stackedHearts: "Stacked hearts"
        case .basicSwan: "Basic swan"
        }
    }

    /// The moves in order, short and plain, for the gallery's "how to pour it" card. They
    /// follow the guided pour's choreography (`PourChoreography`), so the card and the pour
    /// teach the same moves.
    var howToPour: [String] {
        let start = "Tilt the cup and pour high into the middle until it's about half full, then stop."
        let low = "Level the cup and bring the pitcher close to the surface."
        switch self {
        case .monksHead:
            return [start, low, "Hold the stream in one spot and let a round white dot grow.",
                    "Lift straight up to stop."]
        case .heart:
            return [start, low, "Hold the stream in one spot until a round blob grows.",
                    "Lift a little and draw a thin line straight through it, away from you."]
        case .rippleHeart:
            return [start, low, "Hold low and rock the pitcher gently in a small wiggle.",
                    "Let the rings grow into a round blob.",
                    "Lift a little and draw a thin line straight through it."]
        case .simpleTulip:
            return [start, low, "Push a blob, then stop pouring.",
                    "Push a second blob just behind the first so it wraps around it.",
                    "Lift a little and draw a thin line through both."]
        case .wingedHeart:
            return [start, low, "Wiggle side to side in the middle for a moment to lay the wings.",
                    "Stop wiggling and push a blob into the middle of them.",
                    "Lift a little and draw a thin line through the heart."]
        case .rosetta:
            return [start, low, "Start wiggling side to side in the middle.",
                    "Keep wiggling while you slowly move back toward yourself.",
                    "Pause at the end for a small heart.",
                    "Lift a little and draw a thin line through to the far side."]
        case .threeLayerTulip:
            return [start, low, "Push a blob, then stop pouring.",
                    "Push a second blob just behind it, then stop.",
                    "Push a third blob behind that one.",
                    "Lift a little and draw a thin line through all three."]
        case .fiveLayerTulip:
            return [start, low, "Push a small blob, then stop pouring.",
                    "Repeat four more times, each blob just behind the last.",
                    "Keep each push short so the layers stay thin.",
                    "Lift a little and draw a thin line through all five."]
        case .stackedHearts:
            return [start, low, "Push a round blob, then stop pouring.",
                    "Push a second blob just behind so it slides into the first, then stop.",
                    "Push a third, smaller one inside the second.",
                    "Lift a little and draw one thin line through all three."]
        case .basicSwan:
            return [start, low, "Wiggle down one side while moving back toward yourself: that's the wing.",
                    "Start on the far right, sweep around the top and draw the neck down the other side.",
                    "Push a small blob at the top of the neck for the head.",
                    "Lift a little and pull a short line through the head."]
        }
    }
}
