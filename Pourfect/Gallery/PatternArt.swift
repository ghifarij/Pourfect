//
//  PatternArt.swift
//  Pourfect
//
//  What each pattern looks like when a barista pours it, for display: the gallery's locked
//  silhouettes and milk stand-ins, the "how to pour it" picture and the drill guide.
//  Built from the anatomy in docs/research/real-latte-art-reference.md and checked side by
//  side against reference photos (scripts/render_pattern_art.swift renders the comparison).
//
//  Unlike `CanonicalShapes` (one plain outline per pattern, the truth for scoring), the art
//  shows the inside of a pour: thin crema lines between nested layers, ripple rings, rosetta
//  leaves on a hairline spine, and the cut-through that pulls every layer into a small V.
//  Scoring still uses the canonical shapes until the simulation can pour these (step 3).
//
//  Each pattern is authored as the reference photos show it (heart lobes up, cut-through
//  ending at the bottom) and turned 180° into the pour frame: cup space [-1, 1]², +y = top
//  of the screen = away from the user, so a heart's point sits toward +y and the pitcher
//  side (the last heart, the crescents' horns) toward −y.
//
//  Pure and nonisolated: build it off the main actor.
//

import Foundation

nonisolated enum PatternArt {
    /// Edge softness in cup radii: crisp but not vector-sharp.
    static let edgeSoftness: Float = 0.012

    /// Milk coverage 0…255 per pixel, `side` × `side`, row 0 = top of the screen. The liquid
    /// is the unit circle; nothing is drawn on the wall.
    static func mask(for pattern: Pattern, side: Int, stage: Int = finalStage) -> [UInt8] {
        coverage(for: pattern, side: side, stage: stage).map { UInt8(($0 * 255).rounded()) }
    }

    /// `stage` = how many of the pattern's moves (`PourChoreography`) have been poured: 0 is an
    /// empty cup, `moveCount(for:)` (or anything larger) the finished pattern. Earlier stages
    /// show the cup as it looks partway: round blobs that the cut-through later turns into
    /// hearts, layers not yet pushed in, no cut and no tail.
    static let finalStage = Int.max

    /// The drill's guide: a faint fill of the milk plus every edge of it (the outline and the
    /// crema lines inside), so the pattern reads without hiding the pour underneath.
    static func guideMask(for pattern: Pattern, side: Int, fill: Float = 0.14) -> [UInt8] {
        let cover = coverage(for: pattern, side: side)
        let pixel = 2 / Float(side)
        let soft = max(edgeSoftness, pixel * 1.25)
        // A full-contrast edge changes coverage by about pixel / soft per pixel.
        let full = pixel / soft
        var out = [UInt8](repeating: 0, count: side * side)
        for row in 1..<(side - 1) {
            for column in 1..<(side - 1) {
                let i = row * side + column
                let gx = (cover[i + 1] - cover[i - 1]) * 0.5
                let gy = (cover[i + side] - cover[i - side]) * 0.5
                let slope = (gx * gx + gy * gy).squareRoot()
                let edge = smoothstep(0.12 * full, 0.75 * full, slope)
                let alpha = max(edge, fill * cover[i])
                out[i] = UInt8((min(alpha, 1) * 255).rounded())
            }
        }
        return out
    }

    /// Coverage 0…1 per pixel (row 0 = top of the screen).
    static func coverage(for pattern: Pattern, side: Int, stage: Int = finalStage) -> [Float] {
        let pixel = 2 / Float(side)
        let soft = max(edgeSoftness, pixel * 1.25)
        // Rows are independent: spread them over the cores in bands.
        let bands = 16
        return [Float](unsafeUninitializedCapacity: side * side) { buffer, count in
            // Each band writes only its own rows.
            nonisolated(unsafe) let base = buffer.baseAddress!
            DispatchQueue.concurrentPerform(iterations: bands) { band in
                for row in stride(from: band, to: side, by: bands) {
                    let y = 1 - (Float(row) + 0.5) * pixel
                    for column in 0..<side {
                        let x = -1 + (Float(column) + 0.5) * pixel
                        let inside = x * x + y * y < 0.985 * 0.985
                        (base + row * side + column).initialize(to: inside ? coverage(pattern, x: x, y: y, soft: soft, stage: stage) : 0)
                    }
                }
            }
            count = side * side
        }
    }

    /// Milk coverage 0…1 at a point in the pour frame.
    static func coverage(_ pattern: Pattern, x: Float, y: Float, soft: Float = edgeSoftness,
                         stage: Int = finalStage) -> Float {
        guard stage > 0 else { return 0 }
        // Authored as in the photos, turned 180° into the pour frame.
        let p = P(-x, -y)
        let k = stage
        let c: Float
        switch pattern {
        case .monksHead: c = monksHead(p, soft)
        case .heart: c = heart(p, soft, k)
        case .rippleHeart: c = rippleHeart(p, soft, k)
        case .simpleTulip: c = simpleTulip(p, soft, k)
        case .wingedHeart: c = wingedHeart(p, soft, k)
        case .rosetta: c = rosetta(p, soft, k)
        case .threeLayerTulip: c = threeLayerTulip(p, soft, k)
        case .fiveLayerTulip: c = fiveLayerTulip(p, soft, k)
        case .stackedHearts: c = stackedHearts(p, soft, k)
        case .basicSwan: c = swan(p, soft, k)
        }
        return min(max(c, 0), 1)
    }

    /// Moves in each pattern's pour, the stages its art is drawn in (see `finalStage`). Must
    /// match `PourChoreography`; a test checks it.
    static func moveCount(for pattern: Pattern) -> Int {
        switch pattern {
        case .monksHead: 1
        case .heart, .rippleHeart: 2
        case .simpleTulip, .wingedHeart, .rosetta: 3
        case .threeLayerTulip, .stackedHearts, .basicSwan: 4
        case .fiveLayerTulip: 6
        }
    }

    // MARK: Patterns (photo frame: lobes up, cut ends at −y)

    /// A round, slightly egg-shaped disc, its far side a little flattened where it was pushed,
    /// with the thin crescent of first-poured foam hugging its near half.
    private static func monksHead(_ p: P, _ s: Float) -> Float {
        let q = p.rotated(0.05)
        var d = ellipse(q, P(0, -0.03), 0.49, 0.52)
        d = smax(d, q.y - 0.45, 0.16)
        // The leftover-foam crescent, behind a thin crema line, fading up the sides.
        let reach = smoothstep(0.12, -0.38, q.y)
        let width = 0.04 * reach
        let crescent = abs(d - (0.024 + width / 2)) - width / 2
        return max(fill(d, s), fill(crescent, s * 1.6) * reach * 0.85)
    }

    /// A wide heart with a real notch, sides converging to the cut's sharp point and a thin
    /// tail, wrapped below by a thin crescent of the first-poured foam.
    /// Moves: the blob, the cut. Before the cut the blob is round.
    private static func heart(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 2
        let q = isCut ? cut(p.rotated(-0.03), depth: 0.06, width: 0.03) : p.rotated(-0.03)
        let h = heartOrBlob(q, x: 0.01, top: 0.52, bottom: -0.45, width: 1.26, lobeBias: 0.04, isCut: isCut)
        let reach = smoothstep(0.12, -0.32, q.y)
        let width = 0.06 * reach
        let wrap = abs(h - (0.028 + width / 2)) - width / 2
        let body = min(h, smax(wrap, -0.012 - reach, 0.02))
        guard isCut else { return fill(body, s) }
        return max(fill(body, s), tail(p, from: -0.47, to: -0.74, s))
    }

    /// Eight nested heart-shaped rings, wide apart at the lobes and pinched into one point,
    /// around a small solid heart in the upper middle.
    /// Moves: the wiggle (round rings), the cut.
    private static func rippleHeart(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 2
        let lean = p.rotated(-0.02)
        let depth = 0.035 + 0.08 * smoothstep(0.2, -0.45, lean.y)
        let q = isCut ? cut(lean, depth: depth, width: 0.04) : lean
        let rings = 8
        var result: Float = .greatestFiniteMagnitude
        var inner: Float = .greatestFiniteMagnitude
        for k in 0..<rings {
            // t = 0: the small heart in the middle; t = 1: the outer outline.
            let t = Float(k) / Float(rings - 1)
            let d = heartOrBlob(q, x: 0.0, top: mix(0.3, 0.62, t), bottom: mix(0.04, -0.5, pow(t, 0.85)),
                                width: mix(0.24, 1.24, t), lobeBias: 0.03 * t, isCut: isCut)
            let visible = k == 0 ? d : layered(d, over: inner, line: 0.019, round: 0.008)
            result = min(result, visible)
            inner = min(inner, d)
        }
        guard isCut else { return fill(result, s) }
        return max(fill(result, s), tail(p, from: -0.52, to: -0.7, s))
    }

    /// A heart pushed into a base blob: the base's arms rise to the heart's middle.
    /// Moves: the base, the heart pushed into it, the cut.
    private static func simpleTulip(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 3
        let q = isCut ? cut(p.rotated(0.02), depth: 0.06, width: 0.035) : p.rotated(0.02)
        let base = cupShape(q, top: 0.4, bottom: -0.48, width: 1.12, roundness: 1)
        guard k >= 2 else { return fill(base, s) }
        let top = heartOrBlob(q, x: 0, top: 0.56, bottom: 0.1, width: 0.58, lobeBias: -0.03, isCut: isCut)
        let d = layered(base, over: top, line: 0.026, round: 0.05)
        guard isCut else { return fill(min(d, top), s) }
        return max(fill(min(d, top), s), tail(p, from: -0.52, to: -0.66, s))
    }

    /// A heart in the cup of six thin wing bands: each band is the heart's outline pushed
    /// outward, open at the top, its arms rising past the heart and flaring out at the tips.
    /// Moves: the wiggle (a rippled blob), the heart pushed into its middle (the ripples
    /// part into wing bands), the cut.
    private static func wingedHeart(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 3
        let lean = p.rotated(-0.02)
        let q = isCut ? cut(lean, depth: 0.05, width: 0.03) : lean
        let heartTop: Float = 0.48
        let heartD = heartOrBlob(q, x: 0, top: heartTop, bottom: -0.04, width: 0.5, lobeBias: 0.02, isCut: isCut)
        // The arms flare outward up high.
        let flare = 1 + 0.12 * smoothstep(0.25, 0.7, q.y)
        let w = P(q.x / flare, q.y)
        let centre = P(0, 0.2)
        // Close to the heart the bands follow it; further out they round into U's.
        let heartField = heartShape(w, x: 0, top: heartTop, bottom: -0.04, width: 0.5, lobeBias: 0.02)
        let roundField = P(w.x - centre.x, (w.y - centre.y) * 0.95).length - 0.25
        let bandField = mix(heartField, roundField, 0.45)
        let angle = atan2(abs(w.x - centre.x), -(w.y - centre.y))  // 0 = straight down, π = up
        var bands: Float = .greatestFiniteMagnitude
        let count = 6
        let thick: Float = 0.052
        for k in 0..<count {
            let offset = 0.026 + thick / 2 + Float(k) * (thick + 0.021)
            // Outer bands reach higher; every band tapers to a rounded tip.
            let reach = 1.58 + 0.07 * Float(k)
            let taper = sqrt(max(0, 1 - pow(min(angle / reach, 1), 8)))
            let band = abs(bandField - offset) - thick * 0.5 * taper
            bands = min(bands, smax(band, (angle - reach) * 0.25, 0.015))
        }
        guard k >= 2 else {
            // Before the heart goes in, the middle is still milk.
            return fill(min(bands, smax(bandField - 0.03, angle - 1.62, 0.04)), s)
        }
        let d = min(heartD, layered(bands, over: heartD, line: 0.024, round: 0.01))
        guard isCut else { return fill(d, s) }
        return max(fill(d, s), tail(p, from: -0.56, to: -0.76, s))
    }

    /// A fern of twelve chevron leaves on a hairline spine, widest low down, ending in a tiny
    /// heart at the far tip, with a wrap of first-poured foam under the lowest leaves.
    /// Moves: the wiggle (the leaves, no spine yet), the small heart at the end, the cut
    /// (the spine and tail).
    private static func rosetta(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 3
        let lean = p.rotated(-0.04)
        let q = isCut ? cut(lean, depth: 0.02, width: 0.018) : lean
        let leaves = 12
        let pitch: Float = 0.1
        let first: Float = -0.5
        let ax = abs(q.x)
        var best: Float = .greatestFiniteMagnitude
        var featherAt: Float = 0
        for i in 0..<leaves {
            let t = Float(i) / Float(leaves - 1)
            let vertex = first + pitch * Float(i)
            let span = (0.1 + 0.52 * pow(1 - t, 0.9)) * (0.82 + 0.18 * smoothstep(0, 0.3, t))
            guard ax < span + 0.05 else { continue }
            let slope = mix(0.62, 1.15, t)
            let curve: Float = 0.45
            let u = min(ax / span, 1)
            let centre = vertex + slope * ax + curve * ax * ax + 0.06 * span * pow(u, 3)
            let grad = slope + 2 * curve * ax
            let norm = (1 + grad * grad).squareRoot()
            let thickness = (pitch - 0.018 * norm) * pow(max(1 - pow(u, 2.2), 0), 0.5)
            let d = (abs(q.y - centre) - thickness * 0.5) / norm
            let leaf = max(d, ax - span)
            if leaf < best { best = leaf; featherAt = u * (1 - t) }
        }
        let tip = k >= 2 ? heartOrBlob(q, x: 0, top: 0.76, bottom: 0.56, width: 0.17, lobeBias: 0, isCut: isCut)
            : Float.greatestFiniteMagnitude
        let spine = isCut ? max(ax - 0.007, max(q.y - 0.62, first - 0.04 - q.y)) : Float.greatestFiniteMagnitude
        let leavesD = min(min(best, tip), spine)
        // Base wrap: an arc under the lowest leaves, up both sides.
        let rel = P(q.x, (q.y + 0.14) / 0.8)
        let angle = atan2(abs(rel.x), -rel.y)
        let reach: Float = q.x > 0 ? 1.85 : 1.7
        let taper = sqrt(max(0, 1 - pow(min(angle / reach, 1), 4)))
        let arc = smax(abs(rel.length - 0.63) - 0.055 * taper, angle - reach, 0.02)
        let wrap = layered(arc, over: min(best, tip), line: 0.03, round: 0.02)
        // The outer ends of the long low leaves feather a little.
        let leafSoft = s * (1 + 0.8 * smoothstep(0.5, 0.9, featherAt))
        let milk = max(fill(leavesD, leafSoft), fill(wrap, s * 1.6))
        guard isCut else { return milk }
        return max(milk, tail(p, from: first - 0.04, to: -0.78, s))
    }

    /// A heart cupped by two crescents, each wrapping the layer above it.
    /// Moves: the base, the middle layer, the heart, the cut.
    private static func threeLayerTulip(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 4
        let q = isCut ? cut(p.rotated(0.03), depth: 0.06, width: 0.035) : p.rotated(0.03)
        let base = cupShape(q, top: 0.5, bottom: -0.42, width: 1.24, roundness: 0.85)
        guard k >= 2 else { return fill(base, s) }
        let middle = cupShape(q, top: 0.55, bottom: -0.04, width: 0.84, roundness: 0.6)
        guard k >= 3 else { return fill(min(layered(base, over: middle, line: 0.032, round: 0.06), middle), s) }
        let top = heartOrBlob(q, x: 0.01, top: 0.66, bottom: 0.25, width: 0.54, lobeBias: 0.03, isCut: isCut)
        let inner = layered(middle, over: top, line: 0.03, round: 0.05)
        let outer = layered(base, over: min(middle, top), line: 0.032, round: 0.06)
        let milk = fill(min(min(outer, inner), top), s)
        guard isCut else { return milk }
        return max(milk, tail(p, from: -0.44, to: -0.62, s))
    }

    /// A small heart on four crescents that widen toward the base: chevrons up top, rounder
    /// cups below, all pulled into one arrowhead by the long cut.
    /// Moves: four crescents from the base inward, the heart, the cut.
    private static func fiveLayerTulip(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 6
        let q = isCut ? cut(p.rotated(-0.02), depth: 0.055, width: 0.03) : p.rotated(-0.02)
        // (width, top, bottom, roundness), from the layer under the heart to the base.
        let crescents: [(Float, Float, Float, Float)] = [
            (0.52, 0.68, 0.31, 0.1),
            (0.76, 0.58, 0.09, 0.3),
            (1.0, 0.47, -0.16, 0.55),
            (1.26, 0.36, -0.46, 0.8),
        ]
        // Poured from the base inward: after k moves the last k crescents (and, at 5, the
        // heart) are in, the newest one still whole.
        var layers: [Float] = crescents.suffix(min(k, 4)).map { width, layerTop, bottom, round in
            cupShape(q, top: layerTop, bottom: bottom, width: width, roundness: round)
        }
        if k >= 5 {
            layers.insert(heartOrBlob(q, x: 0, top: 0.76, bottom: 0.5, width: 0.3, lobeBias: 0.02, isCut: isCut), at: 0)
        }
        var result = layers[0]
        var inner = layers[0]
        for d in layers.dropFirst() {
            result = min(result, layered(d, over: inner, line: 0.028, round: 0.04))
            inner = min(inner, d)
        }
        guard isCut else { return fill(result, s) }
        return max(fill(result, s), tail(p, from: -0.48, to: -0.74, s))
    }

    /// Three hearts poured into each other: two heart-shaped bands, thick at the sides and
    /// thin over the lobes, around a solid heart sitting high and a little to one side.
    /// Moves: the outer heart, the middle one pushed into it, the inner one, the cut. Before
    /// the cut each is a round blob.
    private static func stackedHearts(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 4
        let q = isCut ? cut(p.rotated(0.03), depth: 0.075, width: 0.04) : p.rotated(0.03)
        let outer = heartOrBlob(q, x: 0, top: 0.6, bottom: -0.52, width: 1.32, lobeBias: -0.03, isCut: isCut)
        guard k >= 2 else { return fill(outer, s) }
        let middle = heartOrBlob(q, x: 0.03, top: 0.53, bottom: -0.3, width: 0.98, lobeBias: 0.02, isCut: isCut)
        guard k >= 3 else { return fill(min(layered(outer, over: middle, line: 0.032, round: 0.02), middle), s) }
        let inner = heartOrBlob(q, x: 0.06, top: 0.46, bottom: -0.02, width: 0.56, lobeBias: 0.03, isCut: isCut)
        let mid = layered(middle, over: inner, line: 0.03, round: 0.02)
        let out = layered(outer, over: min(middle, inner), line: 0.032, round: 0.02)
        let milk = fill(min(min(out, mid), inner), s)
        guard isCut else { return milk }
        return max(milk, tail(p, from: -0.54, to: -0.72, s))
    }

    /// A one-sided rosetta for the wing, a body crescent sweeping under it with two thin wraps,
    /// and a thin neck rising on the other side to a small heart head. Wing on the left, as in
    /// the reference photo (it lands on the right once turned into the pour frame).
    /// Moves: the wing (with the first-poured wraps), the body and neck, the head, the beak.
    private static func swan(_ p: P, _ s: Float, _ k: Int) -> Float {
        // The strokes were traced at a slightly larger size; scale and centre them.
        let scale: Float = 0.86
        let q = P(p.x / scale + 0.03, p.y / scale + 0.14)
        let wraps = min(Swan.outerWrap.distance(q), Swan.innerWrap.distance(q))
        let body = Swan.body.distance(q)
        var wing = Swan.spine.distance(q)
        var pushed: Float = .greatestFiniteMagnitude
        // Lower leaves were poured first; each later one pushes into it.
        for leaf in Swan.leaves.reversed() {
            let d = leaf.distance(q)
            wing = min(layered(wing, over: d, line: 0.022, round: 0.01), d)
            pushed = min(pushed, d)
        }
        guard k >= 2 else {
            let wrapD = layered(wraps, over: wing, line: 0.03, round: 0.02)
            return max(fill(wing * scale, s), fill(wrapD * scale, s * 1.3))
        }
        let neck = Swan.neck.distance(q)
        let headQ = P(q.x - 0.27, q.y - 0.6).rotated(-0.3)
        let head = k >= 3 ? heartShape(headQ, x: 0, top: 0.13, bottom: -0.14, width: 0.27, lobeBias: -0.03)
            : Float.greatestFiniteMagnitude
        let beak = k >= 4 ? Swan.beak.distance(q) : Float.greatestFiniteMagnitude
        let neckHead = min(k >= 3 ? smin(neck, head, 0.03) : neck, beak)
        let wingBody = min(layered(body, over: wing, line: 0.028, round: 0.02), wing)
        let figure = min(layered(wingBody, over: neckHead, line: 0.03, round: 0.02), neckHead)
        let wrapD = layered(wraps, over: figure, line: 0.03, round: 0.02)
        return max(fill(figure * scale, s), fill(wrapD * scale, s * 1.3))
    }

    /// The swan's strokes, traced from a reference pour (photo frame, before scaling).
    private enum Swan {
        static let outerWrap = Stroke([
            (-0.8, 0.2, 0.006), (-0.75, -0.05, 0.03), (-0.5, -0.34, 0.036), (-0.05, -0.46, 0.038),
            (0.34, -0.38, 0.036), (0.61, -0.14, 0.032), (0.7, 0.12, 0.026), (0.66, 0.32, 0.016), (0.57, 0.41, 0.004),
        ])
        static let innerWrap = Stroke([
            (-0.66, 0.42, 0.006), (-0.68, 0.22, 0.03), (-0.6, -0.04, 0.04), (-0.38, -0.25, 0.045),
            (-0.05, -0.34, 0.046), (0.27, -0.27, 0.044), (0.49, -0.09, 0.04), (0.56, 0.12, 0.032),
            (0.52, 0.28, 0.02), (0.43, 0.36, 0.005),
        ])
        static let body = Stroke([
            (-0.6, 0.32, 0.008), (-0.58, 0.12, 0.05), (-0.38, -0.1, 0.07), (-0.08, -0.19, 0.075),
            (0.13, -0.13, 0.07), (0.18, 0.0, 0.06),
        ])
        static let spine = Stroke([(-0.02, 0.06, 0.022), (-0.1, 0.45, 0.018), (-0.19, 0.78, 0.012)])
        /// Bottom leaf first: from the spine out to the left, sagging, the tip curling up.
        static let leaves: [Stroke] = {
            let rows: [(spineX: Float, spineY: Float, tipX: Float, tipY: Float, width: Float)] = [
                (-0.02, 0.08, -0.47, 0.16, 0.058),
                (-0.05, 0.21, -0.48, 0.31, 0.056),
                (-0.08, 0.34, -0.46, 0.45, 0.052),
                (-0.11, 0.47, -0.42, 0.58, 0.047),
                (-0.14, 0.59, -0.36, 0.7, 0.04),
                (-0.17, 0.7, -0.29, 0.8, 0.032),
            ]
            var strokes = rows.map { r in
                let midX = r.spineX * 0.6 + r.tipX * 0.4
                let midY = r.spineY - 0.04
                let bendX = r.spineX * 0.2 + r.tipX * 0.8
                return Stroke([
                    (r.spineX + 0.01, r.spineY + 0.01, r.width * 0.6), (midX, midY, r.width),
                    (bendX, r.tipY - 0.07, r.width * 0.9), (r.tipX, r.tipY - 0.01, r.width * 0.55),
                    (r.tipX + 0.01, r.tipY + 0.04, 0.006),
                ])
            }
            // The wing's tip: a small teardrop at the top of the spine.
            strokes.append(Stroke([(-0.18, 0.75, 0.03), (-0.21, 0.82, 0.026), (-0.23, 0.88, 0.006)]))
            return strokes
        }()
        static let neck = Stroke([
            (0.2, -0.08, 0.062), (0.1, 0.12, 0.056), (0.05, 0.36, 0.048), (0.06, 0.58, 0.04),
            (0.11, 0.71, 0.034), (0.18, 0.74, 0.03), (0.22, 0.7, 0.026),
        ])
        static let beak = Stroke([(0.29, 0.48, 0.012), (0.26, 0.4, 0.004)])
    }

    // MARK: Building blocks

    /// An earlier layer as it shows once a later layer was pushed into it: everything the later
    /// layer covers, plus a thin crema line around it, is gone, and the horns are rounded.
    private static func layered(_ earlier: Float, over later: Float, line: Float, round: Float) -> Float {
        smax(earlier, line - later, round)
    }

    /// The cut-through: material near the axis is dragged toward −y, pulling every edge into a
    /// small downward V. Returns where to sample the uncut pattern.
    private static func cut(_ p: P, depth: Float, width: Float) -> P {
        P(p.x, p.y + depth * exp(-abs(p.x) / width))
    }

    /// The thin white tail the cut leaves below the art, fading out.
    private static func tail(_ p: P, from start: Float, to end: Float, _ s: Float) -> Float {
        guard p.y < start + 0.02, p.y > end - 0.02 else { return 0 }
        let t = min(max((start - p.y) / (start - end), 0), 1)
        let radius = mix(0.011, 0.003, t)
        let d = max(abs(p.x) - radius, max(p.y - start, end - p.y))
        return fill(d, s * 0.8) * (1 - 0.6 * t * t)
    }

    /// A heart layer as the cut leaves it, or before the cut: the round blob that was poured,
    /// a little narrower than the heart's lobes and centred a little above its middle.
    private static func heartOrBlob(_ p: P, x cx: Float, top: Float, bottom: Float, width: Float,
                                    lobeBias: Float, isCut: Bool) -> Float {
        if isCut {
            return heartShape(p, x: cx, top: top, bottom: bottom, width: width, lobeBias: lobeBias)
        }
        let height = top - bottom
        return ellipse(p, P(cx, bottom + height * 0.54), width * 0.46, height * 0.49)
    }

    /// A heart with its lobes up, spanning `top`…`bottom` and `width` across, centred on `x`.
    /// `lobeBias` makes the left lobe that much larger than the right (natural asymmetry).
    private static func heartShape(_ p: P, x cx: Float, top: Float, bottom: Float, width: Float,
                                   lobeBias: Float) -> Float {
        let height = (top - bottom) / 0.835
        let u = (p.x - cx) / width
        let v = (p.y - bottom) / height - 0.5
        let scale = min(width, height)
        return unitHeart(u, v, bias: lobeBias) * scale
    }

    /// Unit heart, lobes up: x in −0.5…0.5, y from −0.5 (point) to 0.335 (lobe tops). Two
    /// round lobes on a body whose slightly convex sides meet at the point.
    private static func unitHeart(_ u: Float, _ v: Float, bias: Float) -> Float {
        let side: Float = u < 0 ? 1 + bias : 1 - bias
        let ax = abs(u)
        let lobe = P(ax - 0.235, v - 0.07).length - 0.265 * side
        return smin(lobe, unitBody(ax, v), 0.05)
    }

    /// The heart's lower body: two wide arcs meeting at the point.
    private static func unitBody(_ ax: Float, _ v: Float) -> Float {
        max(P(ax + 0.451, v - 0.4).length - 1.007, v - 0.04)
    }

    /// A blob that a later layer was pushed into: a shield (the heart without its notch) for
    /// `roundness` 0, an ellipse for 1. Spans `top`…`bottom` and `width`, centred on x = 0.
    private static func cupShape(_ p: P, top: Float, bottom: Float, width: Float, roundness: Float) -> Float {
        let height = (top - bottom) / 0.835
        let u = p.x / width
        let v = (p.y - bottom) / height - 0.5
        let scale = min(width, height)
        let shield = smin(ellipse(P(u, v), P(0, 0.07), 0.5, 0.265), unitBody(abs(u), v), 0.05) * scale
        let oval = ellipse(p, P(0, (top + bottom) / 2), width / 2, (top - bottom) / 2)
        return mix(shield, oval, roundness)
    }

    /// A smooth stroke through control points (x, y, half-width), sampled once as a fine
    /// polyline; the half-width runs smoothly between the points.
    struct Stroke: Sendable {
        /// Per sample: x, y, half-width, and the length of the segment to the next sample.
        private let samples: [Float]
        private let count: Int
        private let maxRadius: Float
        private let lower: P, upper: P

        init(_ controls: [(Float, Float, Float)]) {
            var points: [(Float, Float, Float)] = []
            let n = controls.count
            let steps = 6
            for i in 0..<(n - 1) {
                let a = controls[max(i - 1, 0)], b = controls[i], c = controls[i + 1], d = controls[min(i + 2, n - 1)]
                for k in 0..<steps {
                    let t = Float(k) / Float(steps)
                    points.append((PatternArt.catmullRom(a.0, b.0, c.0, d.0, t),
                                   PatternArt.catmullRom(a.1, b.1, c.1, d.1, t),
                                   b.2 + (c.2 - b.2) * t * t * (3 - 2 * t)))
                }
            }
            points.append(controls[n - 1])
            var samples: [Float] = []
            for (i, point) in points.enumerated() {
                let next = points[min(i + 1, points.count - 1)]
                let length = P(next.0 - point.0, next.1 - point.1).length
                samples += [point.0, point.1, point.2, length]
            }
            self.samples = samples
            count = points.count
            maxRadius = points.map(\.2).max() ?? 0
            let margin = maxRadius + 0.06
            lower = P((points.map(\.0).min() ?? 0) - margin, (points.map(\.1).min() ?? 0) - margin)
            upper = P((points.map(\.0).max() ?? 0) + margin, (points.map(\.1).max() ?? 0) + margin)
        }

        func distance(_ p: P) -> Float {
            // Far away: the distance to the bounds is enough.
            let ox = max(lower.x - p.x, p.x - upper.x, 0), oy = max(lower.y - p.y, p.y - upper.y, 0)
            if ox > 0 || oy > 0 { return P(ox, oy).length + 0.06 }
            let maxRadius = maxRadius, count = count
            return samples.withUnsafeBufferPointer { s in
                var best: Float = .greatestFiniteMagnitude
                for i in 0..<(count - 1) {
                    let j = i * 4
                    let apx = p.x - s[j], apy = p.y - s[j + 1]
                    // Skip segments that can't come closer than the best so far.
                    let reach = best + s[j + 3] + maxRadius
                    if apx * apx + apy * apy > reach * reach { continue }
                    let abx = s[j + 4] - s[j], aby = s[j + 5] - s[j + 1]
                    let h = min(max((apx * abx + apy * aby) / max(abx * abx + aby * aby, 1e-9), 0), 1)
                    let dx = apx - abx * h, dy = apy - aby * h
                    let d = (dx * dx + dy * dy).squareRoot() - (s[j + 2] + (s[j + 6] - s[j + 2]) * h)
                    best = min(best, d)
                }
                return best
            }
        }
    }

    fileprivate static func catmullRom(_ a: Float, _ b: Float, _ c: Float, _ d: Float, _ t: Float) -> Float {
        let t2 = t * t, t3 = t2 * t
        return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (3 * b - a - 3 * c + d) * t3)
    }

    /// Approximate signed distance to an ellipse.
    private static func ellipse(_ p: P, _ c: P, _ rx: Float, _ ry: Float) -> Float {
        let qx = (p.x - c.x) / rx, qy = (p.y - c.y) / ry
        let k0 = (qx * qx + qy * qy).squareRoot()
        let k1 = ((qx / rx) * (qx / rx) + (qy / ry) * (qy / ry)).squareRoot()
        guard k1 > 1e-6 else { return -min(rx, ry) }
        return k0 * (k0 - 1) / k1
    }

    private static func smin(_ a: Float, _ b: Float, _ k: Float) -> Float {
        guard k > 0 else { return min(a, b) }
        let h = max(k - abs(a - b), 0) / k
        return min(a, b) - h * h * k * 0.25
    }

    private static func smax(_ a: Float, _ b: Float, _ k: Float) -> Float { -smin(-a, -b, k) }

    private static func fill(_ d: Float, _ soft: Float) -> Float {
        1 - smoothstep(-soft * 0.5, soft * 0.5, d)
    }

    private static func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }

    static func smoothstep(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(max((x - a) / (b - a), 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// A plain 2D point (scalar maths keeps unoptimised builds quick).
    struct P {
        var x: Float
        var y: Float
        init(_ x: Float, _ y: Float) { self.x = x; self.y = y }
        var length: Float { (x * x + y * y).squareRoot() }
        func rotated(_ angle: Float) -> P {
            let c = cos(angle), s = sin(angle)
            return P(c * x - s * y, s * x + c * y)
        }
    }
}
