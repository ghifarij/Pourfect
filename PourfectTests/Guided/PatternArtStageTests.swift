//
//  PatternArtStageTests.swift
//  PourfectTests
//
//  The art drawn in stages, one per move: the final stage is exactly the gallery art (from
//  before the guided pour, or from the 2026-12-04 redraw), stage 0 is an empty cup, and every
//  move changes the picture.
//

import Testing
@testable import Pourfect

struct PatternArtStageTests {
    private let side = 64

    /// FNV-1a over `PatternArt.mask(for:side: 64)`. If the art is changed on purpose,
    /// regenerate these from the new art.
    private static let fingerprints: [Pattern: UInt64] = [
        // As drawn before stages existed (commit c2929b1).
        .monksHead: 0x134da98df9e31ed2,
        .heart: 0x22ae95cf6adfdb47,
        .threeLayerTulip: 0xd6cb074bb4b23084,
        .stackedHearts: 0x735191a1d6bc85a2,
        // Redrawn from the author's reference photos (DECISIONS "Five patterns redrawn from
        // the author's photos"); the author approved these two.
        .rippleHeart: 0x8e6305f0f8b54d6b,
        .simpleTulip: 0xa58c29af894cdd26,
        // Traced from the author's photo: a heart, two leaf pairs, an inner band and an outer
        // band with curled tips (DECISIONS "5-layer tulip traced from the author's photo").
        .fiveLayerTulip: 0xddd464651c416e46,
        // Traced from the author's vector reference: five leaf chevrons under a small heart
        // in a two-band tulip cup (DECISIONS "Rosetta traced from the vector reference"),
        // read from a distance grid since "5-layer tulip traced from the author's photo".
        .rosetta: 0xb53019ed62ff1425,
        // Redrawn as one big heart, every wing ending on the heart (DECISIONS "Winged heart
        // is one big heart").
        .wingedHeart: 0x53b602d90c43e74c,
    ]

    private static func fingerprint(_ bytes: [UInt8]) -> UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in bytes { hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3 }
        return hash
    }

    @Test(arguments: Pattern.allCases)
    func theFinalStageIsTheGalleryArt(_ pattern: Pattern) {
        let mask = PatternArt.mask(for: pattern, side: side, stage: PatternArt.finalStage)
        #expect(Self.fingerprint(mask) == Self.fingerprints[pattern])
    }

    @Test(arguments: Pattern.allCases)
    func theLastMoveDrawsTheFinalStage(_ pattern: Pattern) {
        let final = PatternArt.coverage(for: pattern, side: side)
        #expect(PatternArt.coverage(for: pattern, side: side, stage: PatternArt.finalStage) == final)
        #expect(PatternArt.coverage(for: pattern, side: side, stage: PourChoreography.of(pattern).moves.count) == final)
        #expect(PatternArt.coverage(for: pattern, side: side, stage: PourChoreography.of(pattern).moves.count + 3) == final)
    }

    @Test(arguments: Pattern.allCases)
    func stageZeroIsAnEmptyCup(_ pattern: Pattern) {
        #expect(PatternArt.mask(for: pattern, side: side, stage: 0).allSatisfy { $0 == 0 })
    }

    @Test(arguments: Pattern.allCases)
    func everyMoveChangesThePicture(_ pattern: Pattern) {
        var previous = PatternArt.coverage(for: pattern, side: side, stage: 0)
        for stage in 1...PourChoreography.of(pattern).moves.count {
            let current = PatternArt.coverage(for: pattern, side: side, stage: stage)
            #expect(current.reduce(0, +) > 0, "\(pattern) stage \(stage) shows no milk")
            #expect(current != previous, "\(pattern): move \(stage) changes nothing")
            previous = current
        }
    }
}
