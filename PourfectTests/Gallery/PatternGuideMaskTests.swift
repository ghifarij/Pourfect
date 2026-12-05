//
//  PatternGuideMaskTests.swift
//  PourfectTests
//
//  The guide mask (`PatternArt.guideMask`, the tutorial's outline) follows the pattern's
//  display art in cup space, top of the screen = far side of the cup: a faint fill with every
//  edge (outline and inner crema lines) drawn strong.
//

import CoreGraphics
import Testing
@testable import Pourfect

struct PatternGuideMaskTests {
    private let side = 128

    private func alpha(_ mask: [UInt8], x: Float, y: Float) -> UInt8 {
        // Cup space → pixel; row 0 is the top of the screen (+y).
        let column = min(max(Int((x + 1) / 2 * Float(side)), 0), side - 1)
        let row = min(max(Int((1 - y) / 2 * Float(side)), 0), side - 1)
        return mask[row * side + column]
    }

    @Test func outlinesTheHeartWithAFaintFill() {
        let mask = PatternArt.guideMask(for: .heart, side: side)
        #expect(mask.count == side * side)
        // Inside the heart: faint fill, not an edge.
        let inside = alpha(mask, x: 0, y: -0.1)
        #expect(inside > 0 && inside < 80)
        // The heart's side, about 0.6 out from the axis: a strong edge.
        let edge = (50...75).map { alpha(mask, x: Float($0) / 100, y: -0.1) }.max() ?? 0
        #expect(edge > 200)
        // Far outside: nothing.
        #expect(alpha(mask, x: 0.8, y: 0.5) == 0)
    }

    @Test func thePointFacesTheTopOfTheScreen() {
        let mask = PatternArt.guideMask(for: .heart, side: side)
        // The point and its tail run up to about y = +0.7; the lobes stop near y = −0.55.
        let top = (40...70).map { alpha(mask, x: 0, y: Float($0) / 100) }.max() ?? 0
        #expect(top > 150)
        #expect(alpha(mask, x: 0, y: -0.7) == 0)
    }

    @Test func drawsTheInnerCremaLines() {
        // Across the stacked hearts, the guide crosses many more edges than a plain outline's two.
        let mask = PatternArt.guideMask(for: .stackedHearts, side: side)
        let row = (0..<side).map { alpha(mask, x: -1 + (Float($0) + 0.5) * 2 / Float(side), y: -0.05) }
        var peaks = 0
        var high = false
        for value in row {
            if value > 160, high == false { peaks += 1 }
            high = value > 160 ? true : (value < 100 ? false : high)
        }
        #expect(peaks >= 6)
    }

    @Test func staysInsideTheLiquid() {
        for pattern in Pattern.allCases {
            let mask = PatternArt.guideMask(for: pattern, side: 64)
            #expect(mask[0] == 0, "\(pattern)")
            #expect(mask.contains { $0 > 200 }, "\(pattern) has an outline")
        }
    }

    @Test func makesAnImage() throws {
        let image = try #require(PatternSilhouette.image(for: .simpleTulip, side: 96))
        #expect(image.width == 96)
        #expect(image.height == 96)
    }
}
