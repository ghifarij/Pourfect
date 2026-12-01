//
//  PatternArtTests.swift
//  PourfectTests
//
//  The display art: every pattern sits inside the liquid at a real pour's size, in the pour
//  frame (heart point toward +y), and shows its inside structure as crema lines.
//

import Testing
@testable import Pourfect

struct PatternArtTests {
    private let side = 128

    private func cover(_ pattern: Pattern) -> [Float] { PatternArt.coverage(for: pattern, side: side) }

    /// Separate milk runs met along a row (constant y) or a column (constant x).
    private func runs(_ c: [Float], row y: Float? = nil, column x: Float? = nil) -> Int {
        let values: [Float] = (0..<side).map { i in
            let t = -1 + (Float(i) + 0.5) * 2 / Float(side)
            let px = x ?? t, py = y ?? t
            let column = min(max(Int((px + 1) / 2 * Float(side)), 0), side - 1)
            let row = min(max(Int((1 - py) / 2 * Float(side)), 0), side - 1)
            return c[row * side + column]
        }
        var count = 0
        var inMilk = false
        for v in values {
            if v > 0.6, inMilk == false { count += 1; inMilk = true }
            if v < 0.3 { inMilk = false }
        }
        return count
    }

    @Test(arguments: Pattern.allCases)
    func fillsAPlausibleShareOfTheLiquidAndStaysOffTheWall(_ pattern: Pattern) {
        let c = cover(pattern)
        let cell = 2 / Float(side)
        var milk: Float = 0, liquid: Float = 0
        for row in 0..<side {
            for column in 0..<side {
                let x = -1 + (Float(column) + 0.5) * cell, y = 1 - (Float(row) + 0.5) * cell
                let r = (x * x + y * y).squareRoot()
                if r < 1 { liquid += 1 }
                if r > 0.9 { #expect(c[row * side + column] < 0.05, "\(pattern) touches the wall") }
                milk += c[row * side + column]
            }
        }
        let share = milk / liquid
        #expect(share > 0.08 && share < 0.55, "\(pattern): \(share)")
    }

    @Test func theMonksHeadIsOneSolidDisc() {
        let c = cover(.monksHead)
        #expect(runs(c, row: 0) == 1)
        #expect(c[(side / 2) * side + side / 2] > 0.99)
    }

    @Test func theHeartsPointFacesTheTopOfTheScreen() {
        let c = cover(.heart)
        // Narrow near the point (+y), wide across the lobes (−y).
        func width(_ y: Float) -> Int {
            let row = Int((1 - y) / 2 * Float(side))
            return (0..<side).filter { c[row * side + $0] > 0.5 }.count
        }
        #expect(width(0.3) < width(-0.3))
        // The thin cut tail runs past the point.
        #expect(c[Int((1 - 0.58) / 2 * Float(side)) * side + side / 2] > 0.2)
    }

    @Test func layeredPatternsShowTheirCremaLines() {
        // Across the middle: rings on both sides of the ripple heart, bands of the stacked hearts.
        #expect(runs(cover(.rippleHeart), row: 0) >= 8)
        #expect(runs(cover(.stackedHearts), row: -0.05) >= 4)
        #expect(runs(cover(.wingedHeart), row: -0.1) >= 8)
        // Down the side of the tulips, each layer is its own band.
        #expect(runs(cover(.threeLayerTulip), column: 0.08) >= 3)
        #expect(runs(cover(.fiveLayerTulip), column: 0.06) >= 5)
    }

    @Test func theRosettaHasManyLeaves() {
        #expect(runs(cover(.rosetta), column: 0.12) >= 8)
    }

    @Test func theSwansWingIsOnTheRightInThePourFrame() {
        let c = cover(.basicSwan)
        // Turned 180° from the photo: the wing's leaves stack along the right, so a column
        // through the wing crosses more milk bands than one through the neck and head.
        #expect(runs(c, column: 0.28) >= 6)
        #expect(runs(c, column: 0.28) > runs(c, column: -0.28))
    }
}
