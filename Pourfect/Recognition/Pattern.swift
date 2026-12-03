//
//  Pattern.swift
//  Pourfect
//
//  The pattern set (DECISIONS 2026-11-30, basic swan dropped 2026-12-03): nine familiar
//  free-pour patterns in three tiers. A tier sets how many Good pours (score ≥ 70) master a
//  pattern. Tier four has no pattern for now; it stays so a harder pattern can return to it.
//
//  Orientation: cup space as the pourer sees it. The pitcher is at −y (near the user), pushes
//  travel toward +y, and the cut-through runs −y → +y, so a heart's point sits toward +y and
//  its cleft toward −y.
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

    /// This tier's patterns in catalog order; empty for a tier with none in the current set.
    var patterns: [Pattern] { Pattern.allCases.filter { $0.tier == self } }

    /// The tiers that have a pattern, in order. Lists grouped by tier use this, so an empty
    /// tier never shows up as an empty group.
    static var withPatterns: [PatternTier] { allCases.filter { $0.patterns.isEmpty == false } }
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

    var id: String { rawValue }

    var tier: PatternTier {
        switch self {
        case .monksHead, .heart, .rippleHeart: .one
        case .simpleTulip, .wingedHeart, .rosetta: .two
        case .threeLayerTulip, .fiveLayerTulip, .stackedHearts: .three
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
        }
    }

    /// The name in a sentence: "a heart", "stacked hearts".
    var withArticle: String {
        switch self {
        case .stackedHearts: "stacked hearts"
        default: "a " + displayName.lowercased()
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
        }
    }
}
