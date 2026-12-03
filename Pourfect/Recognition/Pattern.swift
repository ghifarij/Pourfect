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
}
