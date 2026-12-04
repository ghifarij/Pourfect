//
//  PatternArt.swift
//  Pourfect
//
//  What each pattern looks like when a barista pours it, for display: the gallery's locked
//  silhouettes and milk stand-ins, and the tutorial's guide outline.
//  Built from the anatomy in docs/research/real-latte-art-reference.md and checked side by
//  side against reference photos (scripts/render_pattern_art.swift renders the comparison).
//
//  The art shows the inside of a pour, not just an outline: thin crema lines between nested
//  layers, ripple rings, rosetta leaves on a hairline spine, and the cut-through that pulls
//  every layer into a small V.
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

    /// The guide: a faint fill of the milk plus every edge of it (the outline and the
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
        case .threeLayerTulip, .stackedHearts: 4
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

    /// A wide heart of eight nested heart-shaped rings around a small solid heart: rings wide
    /// apart in the lobes, thin crema lines between them, all converging into the cut's point.
    /// Moves: the wiggle (round rings), the cut.
    private static func rippleHeart(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 2
        let lean = p.rotated(-0.03)
        let q = isCut ? cut(lean, depth: 0.1, width: 0.05) : lean
        let rings = 8
        var result: Float = .greatestFiniteMagnitude
        var inner: Float = .greatestFiniteMagnitude
        for k in 0..<rings {
            // t = 0: the small heart in the middle; t = 1: the outer outline.
            let t = Float(k) / Float(rings - 1)
            let d: Float
            if isCut {
                d = roundHeart(q, halfWidth: mix(0.29, 0.77, t), lobe: mix(0.16, 0.38, t), lobeY: mix(-0.03, 0.29, t),
                               pointY: mix(-0.46, -0.78, t), bias: -0.04 * t)
            } else {
                d = ellipse(q, P(0, mix(-0.1, -0.02, t)), mix(0.27, 0.74, t), mix(0.26, 0.68, t))
            }
            let visible = k == 0 ? d : layered(d, over: inner, line: 0.022, round: 0.006)
            result = min(result, visible)
            inner = min(inner, d)
        }
        guard isCut else { return fill(result, s) }
        return max(fill(result, s), tail(p, from: -0.78, to: -0.86, s))
    }

    /// A full, round heart, lobes up: two round lobes of radius `lobe` whose outer sides reach
    /// `halfWidth` at height `lobeY`, on a body whose convex sides run from there to the point
    /// at `pointY`. Lobes that only just meet on the axis make a deep notch. `bias` grows the
    /// left half and shrinks the right by that share.
    private static func roundHeart(_ p: P, halfWidth w: Float, lobe r: Float, lobeY: Float, pointY: Float,
                                   bias: Float = 0) -> Float {
        let side: Float = p.x < 0 ? 1 + bias : 1 - bias
        let ax = abs(p.x) / side
        let lobes = P(ax - (w - r), p.y - lobeY).length - r
        // The body: each side an arc through the widest point (upright there) and the point.
        let h = lobeY - pointY
        let big = (w * w + h * h) / (2 * w)
        let body = max(P(ax - (w - big), p.y - lobeY).length - big, p.y - lobeY)
        return min(lobes, body) * side
    }

    /// A heart with straight sides, lobes up: two round lobes of radius `lobe` whose outer
    /// sides reach `halfWidth` at height `lobeY`, on a V whose sides run tangent from them to
    /// the point at `pointY`. Offsets of it stay sharp V's: the chevrons of a stacked tulip.
    private static func pointyHeart(_ p: P, halfWidth w: Float, lobe r: Float, lobeY: Float, pointY: Float,
                                    bias: Float = 0) -> Float {
        let side: Float = p.x < 0 ? 1 + bias : 1 - bias
        let ax = abs(p.x) / side
        let centre = P(w - r, lobeY)
        let lobes = P(ax - centre.x, p.y - centre.y).length - r
        // The outer tangent from the point to the lobe.
        let toCentre = P(centre.x, centre.y - pointY)
        let reach = toCentre.length
        let along = P(toCentre.x / reach, toCentre.y / reach).rotated(-asin(min(r / reach, 1)))
        let normal = P(along.y, -along.x)
        // Between the two tangents, up to where they touch the lobes and no higher than the
        // lobes' middle (the notch is theirs).
        let beyond = (ax - centre.x) * along.x + (p.y - centre.y) * along.y
        let body = max(ax * normal.x + (p.y - pointY) * normal.y, max(beyond, p.y - lobeY))
        return min(lobes, body) * side
    }

    /// A notched heart pushed into a broad, round base: the base's arms rise to the heart's
    /// shoulders, and the cut drags a slit through both and a long tail out of the base.
    /// Moves: the base, the heart pushed into it, the cut.
    private static func simpleTulip(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 3
        let lean = p.rotated(0.03)
        // The cut drags deepest through the heart, where the pitcher entered.
        let q = isCut ? cut(lean, depth: 0.1 + 0.2 * smoothstep(-0.1, 0.45, lean.y), width: 0.014) : lean
        let base = ellipse(q.rotated(-0.08), P(0.01, -0.06), 0.55, 0.49)
        guard k >= 2 else { return fill(base, s) }
        // The heart: tall lobes, the left one a little fuller.
        let h = P(q.x + 0.01, 0.3 + (q.y - 0.3) / 1.2)
        let top = isCut
            ? roundHeart(h, halfWidth: 0.255, lobe: 0.14, lobeY: 0.5, pointY: 0.05, bias: 0.1) * 1.1
            : ellipse(q, P(-0.01, 0.36), 0.26, 0.32)
        // The gap is wider on one side, where the heart pushed the base furthest.
        let gap = 0.03 + 0.035 * smoothstep(0.05, -0.3, q.x)
        let d = min(layered(base, over: top, line: gap, round: 0.05), top)
        guard isCut else { return fill(d, s) }
        return max(fill(d, s), tail(p, from: -0.52, to: -0.82, s, width: 0.03))
    }

    /// A solid heart held in seven thin nested wing bands, the whole art one big heart: each
    /// band starts at the shared point below, sweeps up and out round the side, then curls
    /// back in over its own lobe and ends against the heart's side, inner bands low on it,
    /// outer bands up at its shoulder. The heart's top sits in the big heart's notch.
    /// Moves: the wiggle (a rippled blob), the heart pushed into its middle (the ripples part
    /// into round bands that end on the heart), the cut (the bands' shared point).
    private static func wingedHeart(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 3
        let lean = p.rotated(-0.02)
        let q = isCut ? cut(lean, depth: 0.08, width: 0.04) : lean
        let bandCount = 7
        guard k >= 2 else {
            // The wiggled blob: round ripples around a solid middle.
            let pitch: Float = 0.078, line: Float = 0.026
            let r = P(q.x, (q.y - 0.02) / 1.08).length
            let g = r - 0.24
            let d = max(line / 2 - abs(g - (g / pitch).rounded() * pitch), g - (Float(bandCount - 1) * pitch - line / 2))
            return fill(min(d, r - 0.24 + line / 2), s)
        }
        let heart = isCut
            ? roundHeart(q, halfWidth: 0.25, lobe: 0.14, lobeY: 0.24, pointY: -0.1, bias: 0.04)
            : ellipse(q, P(0, 0.2), 0.22, 0.19)
        var bands: Float = .greatestFiniteMagnitude
        var inner = heart
        for i in 0..<bandCount {
            // t = 0: the band hugging the heart's lower sides; t = 1: the outer wing, whose
            // lobes are the big heart's.
            let t = Float(i) / Float(bandCount - 1)
            let w = mix(0.32, 0.64, t), r = mix(0.11, 0.26, t), lobeY = mix(0.07, 0.15, t)
            let d = isCut
                ? roundHeart(q, halfWidth: w, lobe: r, lobeY: lobeY, pointY: mix(-0.2, -0.62, t), bias: 0.03 * t)
                : wingBlob(q, halfWidth: w, lobe: r, lobeY: lobeY, bottom: mix(-0.14, -0.56, t))
            // Thin crema lines; the outer wings are a little thinner foam.
            bands = min(bands, layered(d, over: inner, line: 0.022 + 0.004 * t, round: 0.008))
            inner = min(inner, d)
        }
        let d = min(heart, bands)
        guard isCut else { return fill(d, s) }
        return max(fill(d, s), tail(p, from: -0.63, to: -0.8, s))
    }

    /// A winged heart's band before the cut: two round lobes on a round-bottomed body.
    private static func wingBlob(_ p: P, halfWidth w: Float, lobe r: Float, lobeY: Float, bottom: Float) -> Float {
        let lobes = P(abs(p.x) - (w - r), p.y - lobeY).length - r
        let body = max(ellipse(p, P(0, lobeY), w, lobeY - bottom), p.y - lobeY)
        return min(lobes, body)
    }

    /// A fern of nine pointed leaf pairs on a hairline spine, ending in a round bud at the far
    /// tip, cupped by the bloom poured first: a thick outer band and a thin inner one that
    /// meet in a point below the fern, rise up both sides and end beside its upper leaves in
    /// horn tips that flick outward.
    /// Moves: the bloom (a rippled blob), the wiggle back (the bloom pushed out into the two
    /// round-bottomed bands, round waves with no spine yet), the cut (the waves pulled into
    /// V leaves on the spine, the bands' point, the tail).
    private static func rosetta(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 3
        let lean = p.rotated(-0.03)
        guard k >= 2 else {
            // The bloom: three ripples around a solid middle, ahead of the spout.
            let r = P(lean.x, (lean.y + 0.3) / 1.1).length
            let ripples = max(0.015 - abs(r - (r / 0.08).rounded() * 0.08), r - 0.37)
            return fill(min(ripples, r - 0.12), s)
        }
        let q = isCut ? cut(lean, depth: 0.025, width: 0.016) : lean
        let ax = abs(q.x)
        let leaves = 9
        let first: Float = -0.53
        var best: Float = .greatestFiniteMagnitude
        var vertex = first
        for i in 0..<leaves {
            let t = Float(i) / Float(leaves - 1)
            // Leaves crowd closer toward the tip.
            let pitch = mix(0.145, 0.11, t)
            defer { vertex += pitch }
            // A flame: widest low down, the lowest leaves a little shorter, a long taper.
            let span = (0.33 * (1 - pow(t, 1.5)) + 0.12) * (0.9 + 0.1 * smoothstep(0, 0.3, t))
            guard ax < span + 0.05 else { continue }
            // The cut pulls each round wave into a V on the spine; the leaves rise steeply low
            // down, flatter near the tip, and curl up at their ends.
            let slope = mix(0.95, 0.6, t) * (isCut ? 1 : 0.2)
            let curve: Float = isCut ? 0.5 : 1.6
            let u = min(ax / span, 1)
            let centre = vertex + slope * ax + curve * ax * ax
            let grad = slope + 2 * curve * ax
            let norm = (1 + grad * grad).squareRoot()
            // Full near the spine, swelling a little, then narrowing to a point; a thin crema
            // line to the next leaf.
            let shape = pow(max(1 - u * u, 0), 0.45) * (0.85 + 0.4 * u * (1 - u))
            let thickness = (pitch - 0.02 * norm) * shape
            let d = (abs(q.y - centre) - thickness * 0.5) / norm
            best = min(best, max(d, ax - span))
        }
        // The round bud at the far tip, and the spine the cut draws through every leaf.
        let bud = ellipse(q, P(0, vertex + 0.04), 0.075, 0.1)
        let spine = isCut ? max(ax - 0.006, max(q.y - vertex, first - 0.06 - q.y)) : Float.greatestFiniteMagnitude
        let fern = min(min(best, bud), spine)
        // The bloom, pushed out into two bands: round-bottomed before the cut, pulled into a
        // point by it.
        // Drawn 0.9 × the size the curves give, a little up the cup, clear of the wall.
        let f = isCut ? cut(lean, depth: 0.1, width: 0.07) : lean
        let scale: Float = 0.9
        let b = P(abs(f.x) / scale, (f.y - 0.04) / scale)
        let outer = rosettaOuterBand.distance(b) { s in
            // Thinner where the halves meet, thickest up the sides, tapering to the horn tip.
            mix(0.045, 0.085, smoothstep(0, 0.45, s)) * pow(max(1 - pow(max(s - 0.6, 0) / 0.4, 2), 0), 0.8)
        }
        let inner = rosettaInnerBand.distance(b) { s in
            0.028 * pow(max(1 - pow(max(s - 0.55, 0) / 0.45, 2), 0), 0.8)
        }
        let milk = min(fern, min(outer, inner) * scale)
        guard isCut else { return fill(milk, s) }
        return max(fill(milk, s), tail(p, from: -0.8, to: -0.87, s))
    }

    /// The centreline of the rosetta's outer band, right half: from the axis under the fern,
    /// round the side, up to the horn tip that flicks outward.
    private static let rosettaOuterBand = Curve([
        P(-0.3, -0.75), P(0, -0.8), P(0.3, -0.75), P(0.56, -0.58), P(0.71, -0.33), P(0.76, -0.04),
        P(0.74, 0.24), P(0.71, 0.42), P(0.745, 0.54), P(0.775, 0.58),
    ])

    /// The thin inner band's centreline, inside the outer one, ending lower and curling in.
    private static let rosettaInnerBand = Curve([
        P(-0.27, -0.64), P(0, -0.685), P(0.27, -0.64), P(0.48, -0.5), P(0.595, -0.29), P(0.625, -0.04),
        P(0.59, 0.2), P(0.535, 0.34), P(0.5, 0.42),
    ])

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

    /// Five smooth layers: a small heart on top, a second heart tucked under its point, a
    /// big full heart, then two U bands (the first layers poured, pushed out by the rest)
    /// whose arms hug the big heart's shoulders and curl in at round tips. Thin, even crema
    /// lines between them; the cut is a hairline that only pulls each layer's bottom into a
    /// small V, and leaves a thin tail.
    /// Moves: the base and three more layers pushed in from behind, the top heart, the cut.
    /// Before the cut every layer is a round blob.
    private static func fiveLayerTulip(_ p: P, _ s: Float, _ k: Int) -> Float {
        let isCut = k >= 6
        let lean = p.rotated(-0.02)
        let q = isCut ? cut(lean, depth: 0.045, width: 0.022) : lean
        // (half width, lobe radius, lobe height, point, where the arms end), from the top
        // heart to the base. The U bands' arms end at round tips this far from the axis.
        let hearts: [(Float, Float, Float, Float, Float)] = [
            (0.18, 0.1, 0.76, 0.53, 0),
            (0.245, 0.13, 0.5, 0.24, 0),
            (0.36, 0.18, 0.11, -0.3, 0),
            (0.52, 0.2, 0.1, -0.48, 0.26),
            (0.7, 0.26, 0.14, -0.68, 0.4),
        ]
        // Poured from the base inward: after k moves the last k layers are in, the newest
        // one still whole.
        let poured = hearts.suffix(min(k, 5))
        var result: Float = .greatestFiniteMagnitude
        var inner: Float = .greatestFiniteMagnitude
        for (w, r, lobeY, pointY, armEnd) in poured {
            let d: Float
            if isCut {
                d = roundHeart(q, halfWidth: w, lobe: r, lobeY: lobeY, pointY: pointY, bias: 0.02)
            } else {
                // The blob as poured: round, a little above the heart's middle.
                let top = lobeY + r
                d = ellipse(q, P(0, (top + pointY) / 2 + 0.03), w * 0.95, (top - pointY) / 2)
            }
            var visible = inner == .greatestFiniteMagnitude ? d : layered(d, over: inner, line: 0.038, round: 0.05)
            if isCut && armEnd > 0 {
                visible = smax(visible, armEnd - abs(q.x) - 0.6 * (1 - smoothstep(lobeY - 0.1, lobeY + 0.05, q.y)), 0.06)
            }
            inner = min(inner, d)
            result = min(result, visible)
        }
        guard isCut else { return fill(result, s) }
        return max(fill(result, s), tail(p, from: -0.67, to: -0.9, s, width: 0.016))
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
    private static func tail(_ p: P, from start: Float, to end: Float, _ s: Float, width: Float = 0.011) -> Float {
        guard p.y < start + 0.02, p.y > end - 0.02 else { return 0 }
        let t = min(max((start - p.y) / (start - end), 0), 1)
        let radius = mix(width, 0.003, t)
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

    /// A smooth open curve (Catmull-Rom through the points, the first point only setting the
    /// start's direction), sampled into short segments, for bands of varying width.
    struct Curve {
        private let points: [P]
        /// Arc length from the start to each point, as a fraction of the whole.
        private let along: [Float]
        private let low: P, high: P

        init(_ controls: [P], samples: Int = 10) {
            var points: [P] = []
            let c = controls + [controls[controls.count - 1]]
            for i in 1..<(c.count - 2) {
                let (a, b, d, e) = (c[i - 1], c[i], c[i + 1], c[i + 2])
                for j in 0..<samples {
                    let t = Float(j) / Float(samples), t2 = t * t, t3 = t2 * t
                    func f(_ a: Float, _ b: Float, _ d: Float, _ e: Float) -> Float {
                        0.5 * (2 * b + (d - a) * t + (2 * a - 5 * b + 4 * d - e) * t2 + (3 * b - a - 3 * d + e) * t3)
                    }
                    points.append(P(f(a.x, b.x, d.x, e.x), f(a.y, b.y, d.y, e.y)))
                }
            }
            points.append(c[c.count - 2])
            var along: [Float] = [0]
            for i in 1..<points.count {
                along.append(along[i - 1] + P(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y).length)
            }
            let total = along[along.count - 1]
            self.points = points
            self.along = along.map { $0 / total }
            low = P(points.map(\.x).min()!, points.map(\.y).min()!)
            high = P(points.map(\.x).max()!, points.map(\.y).max()!)
        }

        /// Signed distance to the band around the curve whose half width at `s` (0 at the
        /// start, 1 at the end) is `halfWidth(s)`.
        func distance(_ p: P, halfWidth: (Float) -> Float) -> Float {
            let margin: Float = 0.2
            if p.x < low.x - margin || p.x > high.x + margin || p.y < low.y - margin || p.y > high.y + margin {
                return margin
            }
            var nearest: Float = .greatestFiniteMagnitude
            var at: Float = 0
            for i in 1..<points.count {
                let a = points[i - 1], b = points[i]
                let ab = P(b.x - a.x, b.y - a.y), ap = P(p.x - a.x, p.y - a.y)
                let h = min(max((ap.x * ab.x + ap.y * ab.y) / (ab.x * ab.x + ab.y * ab.y), 0), 1)
                let d = P(ap.x - ab.x * h, ap.y - ab.y * h).length
                if d < nearest {
                    nearest = d
                    at = mix(along[i - 1], along[i], h)
                }
            }
            return nearest - halfWidth(at)
        }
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
