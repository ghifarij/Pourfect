//
//  PatternCatalogTests.swift
//  PourfectTests
//
//  The version 1 pattern set: ten patterns, four tiers, mastery thresholds 3/5/7/10.
//

import Testing
@testable import Pourfect

struct PatternCatalogTests {
    @Test func versionOneHasTenPatterns() {
        #expect(Pattern.allCases.count == 10)
        #expect(Set(Pattern.allCases.map(\.displayName)).count == 10)
    }

    @Test(arguments: [
        (Pattern.monksHead, PatternTier.one), (.heart, .one), (.rippleHeart, .one),
        (.simpleTulip, .two), (.wingedHeart, .two), (.rosetta, .two),
        (.threeLayerTulip, .three), (.fiveLayerTulip, .three), (.stackedHearts, .three),
        (.basicSwan, .four),
    ])
    func tierMatchesTheDecision(pattern: Pattern, tier: PatternTier) {
        #expect(pattern.tier == tier)
    }

    @Test func masteryThresholdsScaleWithTier() {
        #expect(PatternTier.allCases.map(\.masteryThreshold) == [3, 5, 7, 10])
        for pattern in Pattern.allCases {
            #expect(pattern.masteryThreshold == pattern.tier.masteryThreshold)
        }
    }

    @Test(arguments: Pattern.allCases)
    func howToPourListsShortPlainMovesInOrder(pattern: Pattern) {
        let moves = pattern.howToPour
        #expect((3...6).contains(moves.count))
        #expect(moves.first?.contains("half full") == true)
        #expect(moves.allSatisfy { $0.isEmpty == false && $0.count <= 110 && $0.hasSuffix(".") })
    }

    @Test func everyScriptedReferencePourIsACatalogPattern() {
        #expect(ScriptedPattern.allCases.map(\.rawValue) == Pattern.allCases.map(\.rawValue))
    }
}
