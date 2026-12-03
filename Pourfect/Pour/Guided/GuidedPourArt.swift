//
//  GuidedPourArt.swift
//  Pourfect
//
//  Everything the renderer needs to draw a guided pour, built once per pattern off the main
//  actor (DECISIONS "Guided two-stage pour"):
//
//  - **States:** the cup's milk after each move, from `PatternArt`'s stages. The last state
//    is the gallery's art, exactly.
//  - **Reveals:** per move, the order in which its new milk appears (0…1 per pixel): outward
//    from a push's anchor, down a wiggle, along a cut. The renderer blends state k into
//    state k+1 behind a front that follows the move's progress.
//  - **Guides:** per move, the line to follow, drawn on the coffee under the milk: a dashed
//    ring for a push, a dashed path for a wiggle or a cut. A second channel carries the
//    distance along the path, so the part already poured can fade.
//  - **Outline:** the finished pattern's edges, very faint, so the goal is always in view.
//
//  The free Home pour shows no guide or outline, so it builds without them (`guides: false`)
//  to keep nine patterns' art light in memory.
//
//  All masks are `side` × `side`, cup space [-1, 1]², row 0 = the top of the screen (+y).
//

import Foundation
import simd

nonisolated struct GuidedPourArt: Sendable {
    let pattern: Pattern
    let side: Int
    /// Milk coverage 0…255 after each move: `states[0]` is the empty cup, `states[k]` the cup
    /// after move k.
    let states: [[UInt8]]
    /// Per move: when each pixel of its new milk appears, 0…255.
    let reveals: [[UInt8]]
    /// Per move, two channels interleaved: guide line alpha, distance along the path 0…255.
    /// Empty when built without guides.
    let guides: [[UInt8]]
    /// The finished pattern's edges, 0…255. Empty when built without guides.
    let outline: [UInt8]

    var hasGuides: Bool { guides.isEmpty == false }

    /// Half the dash period of guide lines, in cup radii.
    static let dash: Float = 0.035
    /// Guide line half-width (cup radii).
    static let lineHalfWidth: Float = 0.009

    static func build(_ choreography: PourChoreography, side: Int, guides withGuides: Bool = true) -> GuidedPourArt {
        let pattern = choreography.pattern
        let moves = choreography.moves
        let states = (0...moves.count).map { k in
            k == 0 ? [UInt8](repeating: 0, count: side * side) : PatternArt.mask(for: pattern, side: side, stage: k)
        }
        let reveals = moves.indices.map { k in
            reveal(moves[k], from: states[k], to: states[k + 1], side: side)
        }
        let guides = withGuides ? moves.map { guide(for: $0, side: side) } : []
        let outline = withGuides ? PatternArt.guideMask(for: pattern, side: side, fill: 0) : []
        return GuidedPourArt(pattern: pattern, side: side, states: states, reveals: reveals, guides: guides,
                             outline: outline)
    }

    /// Cup point at the centre of pixel (column, row).
    static func cupPoint(column: Int, row: Int, side: Int) -> SIMD2<Float> {
        let pixel = 2 / Float(side)
        return SIMD2(-1 + (Float(column) + 0.5) * pixel, 1 - (Float(row) + 0.5) * pixel)
    }

    // MARK: Overlay frames

    /// The overlay for `engine`'s drawing: the move in progress revealing over the moves done,
    /// then, once finished, whatever was poured. nil during the base fill. `keyBase` must be
    /// unique per art and per cup; the frame adds the move. With `showsGuides`, the current
    /// move's guide and the faint outline show too (the tutorial).
    func frame(for engine: GuidedPourEngine, keyBase: Int, showsGuides: Bool) -> ArtOverlayFrame? {
        let moves = engine.moves
        let guides = showsGuides && hasGuides
        switch engine.phase {
        case .fill:
            return nil
        case .draw(let index):
            let move = moves[index]
            let done = engine.moveStarted && engine.awaitingLift == false ? engine.moveProgress : 0
            return ArtOverlayFrame(
                key: keyBase + index + 1, side: side, before: states[index], after: states[index + 1],
                reveal: reveals[index], guide: guides ? self.guides[index] : nil, outline: guides ? outline : nil,
                front: Self.front(for: move, progress: engine.moveProgress),
                guideOpacity: guides ? 1 : 0, outlineOpacity: guides ? 0.5 : 0,
                guideDone: move.isPush ? 0 : done
            )
        case .finished:
            // Whatever was poured stays, a move cut short by a full cup included; the guides go.
            let k = engine.completedMoves
            if k < moves.count {
                return ArtOverlayFrame(key: keyBase + 99, side: side, before: states[k], after: states[k + 1],
                                       reveal: reveals[k], guide: nil, outline: nil,
                                       front: Self.front(for: moves[k], progress: engine.moveProgress),
                                       guideOpacity: 0, outlineOpacity: 0, guideDone: 0)
            }
            return ArtOverlayFrame(key: keyBase + 99, side: side, before: states[k], after: states[k],
                                   reveal: reveals[k - 1], guide: nil, outline: nil, front: 1,
                                   guideOpacity: 0, outlineOpacity: 0, guideDone: 0)
        }
    }

    // MARK: Reveal

    static func reveal(_ move: PourMove, from before: [UInt8], to after: [UInt8], side: Int) -> [UInt8] {
        let path = GuidedPath(points: move.path)
        // Raw order value per pixel: smaller appears first.
        func order(_ p: SIMD2<Float>) -> Float {
            switch move.reveal {
            case .radial(let centre):
                let offset = p - centre
                // A slightly uneven front reads as liquid, not a compass circle.
                let angle = atan2(offset.y, offset.x)
                return simd_length(offset) * (1 + 0.035 * sin(angle * 5 + 1.3) + 0.02 * sin(angle * 11))
            case .sweep(let from, let to):
                let axis = simd_normalize(to - from)
                let along = simd_dot(p - from, axis)
                let across = abs(simd_dot(p - from, SIMD2(-axis.y, axis.x)))
                // Near the line first, then outward: the cut drags the sides in behind it.
                return along + 0.18 * across
            case .alongPath:
                return path.nearest(to: p).along
            }
        }
        var values = [Float](repeating: 0, count: side * side)
        var lower = Float.greatestFiniteMagnitude, upper = -Float.greatestFiniteMagnitude
        for row in 0..<side {
            for column in 0..<side {
                let i = row * side + column
                guard abs(Int(after[i]) - Int(before[i])) > 2 else { continue }
                let value = order(cupPoint(column: column, row: row, side: side))
                values[i] = value
                lower = min(lower, value)
                upper = max(upper, value)
            }
        }
        guard upper > lower else { return [UInt8](repeating: 0, count: side * side) }
        if case .radial = move.reveal { lower = 0 }
        let span = upper - lower
        var out = [UInt8](repeating: 0, count: side * side)
        for i in out.indices where values[i] != 0 || abs(Int(after[i]) - Int(before[i])) > 2 {
            out[i] = UInt8((min(max((values[i] - lower) / span, 0), 1) * 255).rounded())
        }
        return out
    }

    /// Where the reveal front is for a move's progress (0…1). A push's blob grows like a
    /// spreading pool, its radius with the square root of the milk poured.
    static func front(for move: PourMove, progress: Float) -> Float {
        let p = min(max(progress, 0), 1)
        if case .radial = move.reveal { return p.squareRoot() }
        return p
    }

    // MARK: Guide

    static func guide(for move: PourMove, side: Int) -> [UInt8] {
        var out = [UInt8](repeating: 0, count: side * side * 2)
        switch move.kind {
        case .push(let anchor, _):
            // A dashed ring inside the tolerance and a small dot at the centre.
            let ring: Float = 0.085
            let count = Float(12)
            stamp(around: anchor, reach: ring + 0.03, side: side, into: &out) { p in
                let offset = p - anchor
                let r = simd_length(offset)
                let angle = atan2(offset.y, offset.x)
                let dash = 0.5 + 0.5 * cos(angle * count)
                let ringAlpha = line(abs(r - ring), side: side) * smooth(0.15, 0.45, dash)
                let dotAlpha = line(max(r - 0.016, 0), side: side)
                return (max(ringAlpha, dotAlpha), 0)
            }
        case .wiggle, .draw, .pullThrough:
            let path = GuidedPath(points: move.path)
            let length = max(path.length, 1e-4)
            for i in 1..<path.points.count {
                let a = path.points[i - 1], b = path.points[i]
                let lo = simd_min(a, b) - 0.03, hi = simd_max(a, b) + 0.03
                stamp(from: lo, to: hi, side: side, into: &out) { p in
                    let axis = b - a
                    let span = simd_length(axis)
                    guard span > 0 else { return (0, 0) }
                    let t = min(max(simd_dot(p - a, axis) / (span * span), 0), 1)
                    let distance = simd_distance(p, a + axis * t)
                    let along = path.cumulative[i - 1] + span * t
                    let phase = (along / (2 * dash)).truncatingRemainder(dividingBy: 1)
                    let dashAlpha = smooth(0.0, 0.08, phase) * (1 - smooth(0.55, 0.63, phase))
                    return (line(distance, side: side) * dashAlpha, along / length)
                }
            }
            // A solid dot where the path starts.
            let start = path.points[0]
            stamp(around: start, reach: 0.04, side: side, into: &out) { p in
                (line(max(simd_distance(p, start) - 0.014, 0), side: side), 0)
            }
        }
        return out
    }

    /// Antialiased line alpha for a distance from its centre.
    private static func line(_ distance: Float, side: Int) -> Float {
        let pixel = 2 / Float(side)
        return 1 - smooth(lineHalfWidth - pixel, lineHalfWidth + pixel, distance)
    }

    private static func stamp(around centre: SIMD2<Float>, reach: Float, side: Int, into out: inout [UInt8],
                              _ shade: (SIMD2<Float>) -> (alpha: Float, along: Float)) {
        stamp(from: centre - reach, to: centre + reach, side: side, into: &out, shade)
    }

    /// Shades the pixels inside the cup-space box `lower`…`upper`, keeping the stronger line
    /// where two overlap.
    private static func stamp(from lower: SIMD2<Float>, to upper: SIMD2<Float>, side: Int, into out: inout [UInt8],
                              _ shade: (SIMD2<Float>) -> (alpha: Float, along: Float)) {
        let s = Float(side)
        let c0 = max(Int(((lower.x + 1) / 2 * s).rounded(.down)), 0)
        let c1 = min(Int(((upper.x + 1) / 2 * s).rounded(.up)), side - 1)
        let r0 = max(Int(((1 - upper.y) / 2 * s).rounded(.down)), 0)
        let r1 = min(Int(((1 - lower.y) / 2 * s).rounded(.up)), side - 1)
        guard c0 <= c1, r0 <= r1 else { return }
        for row in r0...r1 {
            for column in c0...c1 {
                let (alpha, along) = shade(cupPoint(column: column, row: row, side: side))
                let i = (row * side + column) * 2
                let a = UInt8((min(max(alpha, 0), 1) * 255).rounded())
                guard a > out[i] else { continue }
                out[i] = a
                out[i + 1] = UInt8((min(max(along, 0), 1) * 255).rounded())
            }
        }
    }

    private static func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(max((x - a) / (b - a), 0), 1)
        return t * t * (3 - 2 * t)
    }
}
