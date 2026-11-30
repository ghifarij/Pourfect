//
//  DrillGuideTests.swift
//  PourfectTests
//
//  The drill's guide outline follows the pattern's canonical shape in cup space, top of the
//  screen = far side of the cup.
//

import CoreGraphics
import Testing
@testable import Pourfect

struct DrillGuideTests {
    private let side = 128

    private func alpha(_ mask: [UInt8], x: Float, y: Float) -> UInt8 {
        // Cup space → pixel; row 0 is the top of the screen (+y).
        let column = min(max(Int((x + 1) / 2 * Float(side)), 0), side - 1)
        let row = min(max(Int((1 - y) / 2 * Float(side)), 0), side - 1)
        return mask[row * side + column]
    }

    @Test func outlinesTheHeartWithAFaintFill() {
        let mask = DrillGuide.mask(for: .heart, side: side)
        #expect(mask.count == side * side)
        // Inside the heart: faint fill, not the outline.
        let inside = alpha(mask, x: 0, y: 0.1)
        #expect(inside > 0 && inside < 80)
        // On the heart's edge: the strong outline. The canonical heart's widest point is
        // near x = ±0.52 at y = 0.
        let edge = (40...56).map { alpha(mask, x: Float($0) / 100, y: 0) }.max() ?? 0
        #expect(edge > 200)
        // Far outside: nothing.
        #expect(alpha(mask, x: 0.8, y: -0.5) == 0)
    }

    @Test func thePointFacesTheTopOfTheScreen() {
        let mask = DrillGuide.mask(for: .heart, side: side)
        // The heart's point is at about y = +0.62; nothing of it reaches y = -0.62.
        let top = (50...66).map { alpha(mask, x: 0, y: Float($0) / 100) }.max() ?? 0
        #expect(top > 200)
        #expect(alpha(mask, x: 0, y: -0.62) == 0)
    }

    @Test func staysInsideTheLiquid() {
        for pattern in Pattern.allCases {
            let mask = DrillGuide.mask(for: pattern, side: 64)
            #expect(mask[0] == 0, "\(pattern)")
            #expect(mask.contains { $0 > 200 }, "\(pattern) has an outline")
        }
    }

    @Test func makesAnImage() throws {
        let image = try #require(DrillGuide.image(for: .simpleTulip, side: 96))
        #expect(image.width == 96)
        #expect(image.height == 96)
    }
}
