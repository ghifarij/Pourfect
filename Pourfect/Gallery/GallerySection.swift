//
//  GallerySection.swift
//  Pourfect
//
//  The gallery's grouping: one section per tier, in tier order, each pattern in catalog
//  order, with its quiet mastery rule ("3 good pours to master").
//

nonisolated struct GallerySection: Sendable, Equatable, Identifiable {
    var tier: PatternTier
    var tiles: [GalleryTile]

    var id: PatternTier { tier }

    /// "Tier 1 · Beginner".
    var title: String { "Tier \(tier.rawValue) · \(tier.levelName)" }

    /// "3 good pours to master".
    var rule: String { "\(tier.masteryThreshold) good pours to master" }

    /// Every tier that has a pattern, in order. `progress` may be in any order.
    static func sections(from progress: [PatternProgress]) -> [GallerySection] {
        let byPattern = Dictionary(progress.map { ($0.pattern, $0) }, uniquingKeysWith: { first, _ in first })
        return PatternTier.withPatterns.map { tier in
            GallerySection(tier: tier, tiles: tier.patterns.map { GalleryTile(progress: byPattern[$0] ?? .empty($0)) })
        }
    }
}

nonisolated extension PatternTier {
    /// The learning stage, as the gallery headers name it.
    var levelName: String {
        switch self {
        case .one: "Beginner"
        case .two: "Easy"
        case .three: "Intermediate"
        case .four: "Advanced"
        }
    }
}
