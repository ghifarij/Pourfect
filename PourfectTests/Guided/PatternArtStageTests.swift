//
//  PatternArtStageTests.swift
//  PourfectTests
//
//  The art drawn in stages, one per move: the final stage is exactly the gallery art from
//  before the guided pour, stage 0 is an empty cup, and every move changes the picture.
//

import Testing
@testable import Pourfect

struct PatternArtStageTests {
    private let side = 64

    /// FNV-1a over `PatternArt.mask(for:side: 64)` as drawn before stages existed (commit
    /// c2929b1). If the art is changed on purpose, regenerate these from the new art.
    private static let preGuidedFingerprints: [Pattern: UInt64] = [
        .monksHead: 0x134da98df9e31ed2,
        .heart: 0x22ae95cf6adfdb47,
        .rippleHeart: 0x9fe9e00aeaa2a341,
        .simpleTulip: 0xea1841380fb11291,
        .wingedHeart: 0xcf410d053046f112,
        .rosetta: 0xc34066e3aaa3e3f4,
        .threeLayerTulip: 0xd6cb074bb4b23084,
        .fiveLayerTulip: 0x2e4d50750f53f325,
        .stackedHearts: 0x735191a1d6bc85a2,
        .basicSwan: 0xcfe38e3de78d3a95,
    ]

    private static func fingerprint(_ bytes: [UInt8]) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in bytes { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
        return hash
    }

    @Test(arguments: Pattern.allCases)
    func theFinalStageIsTheArtFromBeforeStages(_ pattern: Pattern) {
        let mask = PatternArt.mask(for: pattern, side: side, stage: PatternArt.finalStage)
        #expect(Self.fingerprint(mask) == Self.preGuidedFingerprints[pattern])
    }

    @Test(arguments: Pattern.allCases)
    func theLastMoveDrawsTheFinalStage(_ pattern: Pattern) {
        let final = PatternArt.coverage(for: pattern, side: side)
        #expect(PatternArt.coverage(for: pattern, side: side, stage: PatternArt.finalStage) == final)
        #expect(PatternArt.coverage(for: pattern, side: side, stage: PatternArt.moveCount(for: pattern)) == final)
        #expect(PatternArt.coverage(for: pattern, side: side, stage: PatternArt.moveCount(for: pattern) + 3) == final)
    }

    @Test(arguments: Pattern.allCases)
    func stageZeroIsAnEmptyCup(_ pattern: Pattern) {
        #expect(PatternArt.mask(for: pattern, side: side, stage: 0).allSatisfy { $0 == 0 })
    }

    @Test(arguments: Pattern.allCases)
    func everyMoveChangesThePicture(_ pattern: Pattern) {
        var previous = PatternArt.coverage(for: pattern, side: side, stage: 0)
        for stage in 1...PatternArt.moveCount(for: pattern) {
            let current = PatternArt.coverage(for: pattern, side: side, stage: stage)
            #expect(current.reduce(0, +) > 0, "\(pattern) stage \(stage) shows no milk")
            #expect(current != previous, "\(pattern): move \(stage) changes nothing")
            previous = current
        }
    }
}
