//
//  PourChoreographyTests.swift
//  PourfectTests
//
//  The moves per pattern agree with the art's stages and stay inside the cup.
//

import simd
import Testing
@testable import Pourfect

struct PourChoreographyTests {
    @Test(arguments: Pattern.allCases)
    func movesMatchTheArtsStages(_ pattern: Pattern) {
        let choreography = PourChoreography.of(pattern)
        #expect(choreography.pattern == pattern)
        #expect(choreography.moves.count == PatternArt.moveCount(for: pattern))
    }

    /// Pour frame: the liquid is the unit circle centred on the origin.
    @Test(arguments: Pattern.allCases)
    func everyGuidePointLiesInsideTheCup(_ pattern: Pattern) {
        for (index, move) in PourChoreography.of(pattern).moves.enumerated() {
            #expect(move.path.isEmpty == false)
            for point in move.path {
                #expect(simd_length(point) < 1, "\(pattern) move \(index) (\(move.title)) at \(point)")
            }
            switch move.reveal {
            case .radial(let from):
                #expect(simd_length(from) < 1, "\(pattern) move \(index) reveal")
            case .sweep(let from, let to):
                #expect(simd_length(from) < 1 && simd_length(to) < 1, "\(pattern) move \(index) reveal")
            case .alongPath:
                break
            }
        }
    }

    @Test(arguments: Pattern.allCases)
    func everyMoveIsDrawable(_ pattern: Pattern) {
        for move in PourChoreography.of(pattern).moves {
            #expect(move.title.isEmpty == false)
            #expect(move.instruction.hasSuffix("."))
            #expect(move.tolerance > 0)
            #expect(move.volumeShare > 0)
            if move.isPush == false {
                #expect(move.path.count >= 2)
                #expect(GuidedPath(points: move.path).length > 0.1, "\(pattern): \(move.title)")
            }
        }
    }

    @Test(arguments: Pattern.allCases)
    func everyPatternButTheMonksHeadEndsWithACut(_ pattern: Pattern) {
        let moves = PourChoreography.of(pattern).moves
        #expect(moves.last?.isPullThrough == (pattern != .monksHead))
        #expect(moves.first?.liftBefore == true, "The first move starts after the base fill's lift.")
    }

    @Test(arguments: Pattern.allCases)
    func theFillBandLeavesRoomToDraw(_ pattern: Pattern) {
        let choreography = PourChoreography.of(pattern)
        let band = choreography.fillBand
        #expect(band.lowerBound > PourChoreography.espressoFill)
        #expect(band.upperBound < choreography.fillLimit)
        #expect(choreography.fillLimit < PourChoreography.drawingEndFill)
    }

    @Test func aZigzagStartsAndEndsOnItsAxis() {
        let start = SIMD2<Float>(0, 0.3), end = SIMD2<Float>(0, -0.5)
        let points = PourChoreography.zigzag(from: start, to: end, swings: 5, width: 0.4, endWidth: 0.2)
        #expect(points.count == 7)
        #expect(points.first == start)
        #expect(points.last == end)
        // Swings alternate sides and narrow toward the end.
        let offsets = points.dropFirst().dropLast().map(\.x)
        for (a, b) in zip(offsets, offsets.dropFirst()) {
            #expect(a * b < 0)
            #expect(abs(b) < abs(a))
        }
    }
}
