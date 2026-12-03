//
//  PatternCatalogTests.swift
//  PourfectTests
//
//  The pattern set: nine patterns in tiers one to three (basic swan dropped 2026-12-03).
//  Tier four stays, empty, with its threshold of 10.
//

import Testing
@testable import Pourfect

struct PatternCatalogTests {
    @Test func theSetHasNinePatterns() {
        #expect(Pattern.allCases.count == 9)
        #expect(Set(Pattern.allCases.map(\.displayName)).count == 9)
    }

    @Test func basicSwanIsGone() {
        #expect(Pattern(rawValue: "basicSwan") == nil)
    }

    @Test func onlyTiersWithPatternsAreListed() {
        #expect(PatternTier.withPatterns == [.one, .two, .three])
        #expect(PatternTier.four.patterns.isEmpty)
        #expect(PatternTier.withPatterns.flatMap(\.patterns) == Pattern.allCases)
    }

    @Test(arguments: [
        (Pattern.monksHead, PatternTier.one), (.heart, .one), (.rippleHeart, .one),
        (.simpleTulip, .two), (.wingedHeart, .two), (.rosetta, .two),
        (.threeLayerTulip, .three), (.fiveLayerTulip, .three), (.stackedHearts, .three),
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

    @Test func everyScriptedPourIsACatalogPattern() {
        #expect(ScriptedPattern.allCases.map(\.rawValue) == Pattern.allCases.map(\.rawValue))
    }
}
