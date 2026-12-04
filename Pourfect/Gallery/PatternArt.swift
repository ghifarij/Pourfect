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
//  layers, ripple rings, rosetta leaf chevrons, and the cut-through that pulls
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

    /// A fern of five leaf pairs under a small heart, held in a tulip cup of two bands, traced
    /// from the author's vector reference (`.art-refs/rosetta/`, mirrored so both halves match).
    /// Each leaf pair is one chevron: round, pointed leaves rising out from a V on the axis,
    /// widest low down. The outer band is thick, hugs the rim and ends in a pointed tip beside
    /// the heart; the thin inner band ends lower, beside the second leaf pair. Both come to a
    /// point on the axis below the fern. No tail: the reference has none.
    /// Moves: the bloom (a rippled blob), the wiggle back (the same picture with every V pushed
    /// up into a round wave, and a round dot where the heart will be), the cut (the V's, the
    /// bands' points and the heart).
    private static func rosetta(_ p: P, _ s: Float, _ k: Int) -> Float {
        guard k >= 2 else {
            // The bloom: three ripples around a solid middle, ahead of the spout.
            let lean = p.rotated(-0.03)
            let r = P(lean.x, (lean.y + 0.3) / 1.1).length
            let ripples = max(0.015 - abs(r - (r / 0.08).rounded() * 0.08), r - 0.37)
            return fill(min(ripples, r - 0.12), s)
        }
        let isCut = k >= 3
        // Before the cut nothing is pulled down along the axis yet: sample the cut picture
        // lower there, which rounds every V into a wave.
        let q = isCut ? p : P(p.x, p.y - 0.09 * exp(-abs(p.x) / 0.12))
        var d = Float.greatestFiniteMagnitude
        for outline in rosettaOutlines {
            d = min(d, outline.distance(q))
        }
        let heart = isCut ? rosettaHeart.distance(p) : ellipse(p, P(0, 0.6), 0.11, 0.1)
        return fill(min(d, heart), s)
    }

    /// The rosetta's shapes in the photo frame (+y toward the heart), cup radii.
    private static let rosettaOutlines = [
        // The outer band.
        Outline([
            -0.538, 0.499, -0.554, 0.493, -0.578, 0.479, -0.607, 0.457, -0.630, 0.433, -0.668, 0.384,
            -0.702, 0.325, -0.741, 0.235, -0.762, 0.166, -0.775, 0.107, -0.788, -0.000, -0.788, -0.076,
            -0.780, -0.150, -0.762, -0.239, -0.741, -0.303, -0.715, -0.363, -0.680, -0.423, -0.629, -0.492,
            -0.592, -0.528, -0.544, -0.566, -0.490, -0.601, -0.404, -0.648, -0.330, -0.682, -0.233, -0.722,
            -0.138, -0.756, -0.014, -0.794, 0.002, -0.796, 0.099, -0.768, 0.198, -0.735, 0.330, -0.682,
            0.404, -0.648, 0.490, -0.601, 0.544, -0.566, 0.592, -0.528, 0.629, -0.492, 0.667, -0.444,
            0.701, -0.388, 0.728, -0.334, 0.754, -0.265, 0.775, -0.183, 0.781, -0.142, 0.788, -0.073,
            0.788, -0.004, 0.782, 0.060, 0.768, 0.142, 0.749, 0.212, 0.728, 0.269, 0.702, 0.325,
            0.668, 0.384, 0.633, 0.431, 0.595, 0.467, 0.554, 0.493, 0.538, 0.499, 0.534, 0.498,
            0.535, 0.496, 0.590, 0.393, 0.624, 0.310, 0.643, 0.244, 0.652, 0.197, 0.656, 0.159,
            0.659, 0.099, 0.656, 0.034, 0.643, -0.043, 0.623, -0.108, 0.596, -0.175, 0.568, -0.228,
            0.531, -0.286, 0.484, -0.347, 0.433, -0.403, 0.382, -0.451, 0.318, -0.502, 0.266, -0.536,
            0.158, -0.600, 0.119, -0.626, 0.091, -0.649, 0.065, -0.674, 0.038, -0.708, 0.019, -0.744,
            0.004, -0.785, -0.001, -0.788, -0.019, -0.744, -0.038, -0.708, -0.065, -0.674, -0.091, -0.649,
            -0.119, -0.626, -0.158, -0.600, -0.266, -0.536, -0.325, -0.497, -0.382, -0.451, -0.444, -0.392,
            -0.496, -0.333, -0.543, -0.268, -0.581, -0.204, -0.609, -0.145, -0.637, -0.065, -0.652, 0.004,
            -0.659, 0.087, -0.656, 0.167, -0.643, 0.244, -0.617, 0.330, -0.582, 0.410, -0.535, 0.496,
            -0.534, 0.498
        ]),
        // The inner band.
        Outline([
            -0.521, 0.275, -0.535, 0.239, -0.548, 0.192, -0.561, 0.124, -0.565, 0.060, -0.564, 0.007,
            -0.555, -0.065, -0.541, -0.120, -0.522, -0.174, -0.488, -0.240, -0.461, -0.281, -0.416, -0.338,
            -0.367, -0.389, -0.317, -0.433, -0.254, -0.481, -0.181, -0.528, -0.099, -0.575, -0.009, -0.622,
            0.009, -0.622, 0.162, -0.540, 0.254, -0.481, 0.331, -0.421, 0.389, -0.367, 0.439, -0.311,
            0.488, -0.240, 0.522, -0.174, 0.541, -0.120, 0.555, -0.065, 0.562, -0.026, 0.566, 0.043,
            0.562, 0.116, 0.556, 0.156, 0.535, 0.239, 0.521, 0.275, 0.518, 0.266, 0.502, 0.124,
            0.482, 0.029, 0.469, -0.014, 0.444, -0.079, 0.397, -0.170, 0.350, -0.239, 0.290, -0.307,
            0.250, -0.344, 0.138, -0.434, 0.098, -0.471, 0.066, -0.504, 0.031, -0.550, 0.019, -0.572,
            0.003, -0.613, -0.001, -0.616, -0.020, -0.570, -0.054, -0.518, -0.098, -0.471, -0.138, -0.434,
            -0.252, -0.342, -0.301, -0.296, -0.363, -0.221, -0.410, -0.148, -0.436, -0.097, -0.457, -0.049,
            -0.482, 0.029, -0.502, 0.124, -0.518, 0.266
        ]),
        // Leaf pairs, from the widest at the bottom to the smallest under the heart.
        Outline([
            -0.340, -0.082, -0.343, -0.094, -0.342, -0.120, -0.333, -0.153, -0.315, -0.194, -0.282, -0.243,
            -0.227, -0.300, -0.099, -0.404, -0.001, -0.503, 0.006, -0.500, 0.058, -0.444, 0.104, -0.400,
            0.224, -0.302, 0.272, -0.255, 0.295, -0.226, 0.321, -0.183, 0.334, -0.150, 0.342, -0.123,
            0.343, -0.107, 0.342, -0.083, 0.339, -0.082, 0.334, -0.085, 0.294, -0.139, 0.254, -0.176,
            0.205, -0.210, 0.124, -0.253, 0.075, -0.290, 0.053, -0.315, 0.032, -0.349, 0.019, -0.384,
            0.004, -0.438, -0.001, -0.442, -0.032, -0.349, -0.044, -0.327, -0.067, -0.298, -0.091, -0.276,
            -0.121, -0.254, -0.205, -0.210, -0.254, -0.176, -0.292, -0.141, -0.329, -0.089
        ]),
        Outline([
            -0.311, 0.095, -0.316, 0.090, -0.317, 0.073, -0.315, 0.054, -0.307, 0.023, -0.282, -0.029,
            -0.247, -0.080, -0.223, -0.107, -0.185, -0.142, -0.059, -0.239, -0.044, -0.254, -0.007, -0.311,
            -0.002, -0.315, 0.007, -0.311, 0.039, -0.262, 0.061, -0.237, 0.185, -0.142, 0.223, -0.107,
            0.245, -0.082, 0.269, -0.050, 0.294, -0.007, 0.308, 0.026, 0.317, 0.073, 0.315, 0.093,
            0.309, 0.094, 0.264, 0.045, 0.245, 0.030, 0.186, -0.010, 0.106, -0.059, 0.077, -0.082,
            0.056, -0.107, 0.037, -0.140, 0.019, -0.186, 0.004, -0.244, -0.001, -0.249, -0.029, -0.158,
            -0.044, -0.126, -0.067, -0.093, -0.103, -0.060, -0.186, -0.010, -0.245, 0.030, -0.270, 0.052,
            -0.300, 0.086
        ]),
        Outline([
            -0.272, 0.275, -0.275, 0.270, -0.276, 0.253, -0.268, 0.208, -0.248, 0.156, -0.221, 0.109,
            -0.195, 0.075, -0.173, 0.051, -0.081, -0.030, -0.046, -0.063, -0.001, -0.134, 0.006, -0.130,
            0.032, -0.083, 0.046, -0.063, 0.081, -0.030, 0.162, 0.040, 0.185, 0.064, 0.212, 0.097,
            0.234, 0.130, 0.259, 0.183, 0.273, 0.225, 0.276, 0.253, 0.274, 0.274, 0.267, 0.273,
            0.229, 0.226, 0.214, 0.211, 0.156, 0.166, 0.093, 0.122, 0.066, 0.097, 0.043, 0.064,
            0.029, 0.035, 0.019, 0.003, 0.004, -0.060, 0.001, -0.066, -0.001, -0.066, -0.019, 0.003,
            -0.029, 0.035, -0.043, 0.064, -0.064, 0.095, -0.093, 0.122, -0.156, 0.166, -0.214, 0.211,
            -0.229, 0.226, -0.265, 0.271
        ]),
        Outline([
            -0.238, 0.446, -0.242, 0.440, -0.242, 0.427, -0.234, 0.383, -0.221, 0.349, -0.194, 0.299,
            -0.173, 0.269, -0.148, 0.242, -0.045, 0.148, -0.032, 0.131, -0.006, 0.084, -0.001, 0.080,
            0.006, 0.084, 0.030, 0.128, 0.047, 0.150, 0.148, 0.242, 0.187, 0.289, 0.221, 0.349,
            0.234, 0.383, 0.243, 0.430, 0.242, 0.442, 0.236, 0.446, 0.189, 0.390, 0.081, 0.309,
            0.057, 0.286, 0.043, 0.266, 0.029, 0.237, 0.019, 0.209, 0.004, 0.146, -0.001, 0.141,
            -0.028, 0.234, -0.041, 0.263, -0.054, 0.281, -0.081, 0.309, -0.189, 0.390, -0.204, 0.405,
            -0.232, 0.442
        ]),
        Outline([
            -0.207, 0.582, -0.209, 0.575, -0.208, 0.559, -0.200, 0.525, -0.186, 0.492, -0.162, 0.452,
            -0.126, 0.411, -0.038, 0.332, -0.001, 0.277, 0.006, 0.281, 0.023, 0.312, 0.038, 0.332,
            0.126, 0.411, 0.162, 0.452, 0.186, 0.492, 0.195, 0.513, 0.207, 0.553, 0.209, 0.571,
            0.207, 0.582, 0.201, 0.581, 0.163, 0.537, 0.078, 0.476, 0.053, 0.453, 0.040, 0.437,
            0.028, 0.415, 0.018, 0.390, 0.004, 0.335, -0.001, 0.329, -0.020, 0.396, -0.030, 0.420,
            -0.047, 0.446, -0.078, 0.476, -0.161, 0.535, -0.178, 0.552, -0.198, 0.579
        ]),
    ]

    /// The small heart on top of the rosetta's fern.
    private static let rosettaHeart = Outline([
            -0.083, 0.739, -0.100, 0.734, -0.115, 0.724, -0.133, 0.699, -0.140, 0.669, -0.135, 0.641,
            -0.122, 0.616, -0.101, 0.590, -0.025, 0.524, -0.004, 0.503, 0.001, 0.501, 0.090, 0.579,
            0.120, 0.614, 0.134, 0.639, 0.139, 0.659, 0.140, 0.673, 0.135, 0.693, 0.126, 0.710,
            0.115, 0.724, 0.100, 0.734, 0.079, 0.740, 0.058, 0.741, 0.034, 0.734, 0.018, 0.720,
            0.001, 0.694, -0.004, 0.696, -0.020, 0.723, -0.034, 0.734, -0.058, 0.741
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

    /// A closed outline (x, y pairs, cup radii) for a shape traced from a reference: signed
    /// distance, negative inside.
    struct Outline {
        private let xs: [Float], ys: [Float]
        private let low: P, high: P

        init(_ flat: [Float]) {
            xs = stride(from: 0, to: flat.count, by: 2).map { flat[$0] }
            ys = stride(from: 1, to: flat.count, by: 2).map { flat[$0] }
            low = P(xs.min()!, ys.min()!)
            high = P(xs.max()!, ys.max()!)
        }

        func distance(_ p: P) -> Float {
            // Far from the shape only "outside" matters.
            let margin: Float = 0.05
            if p.x < low.x - margin || p.x > high.x + margin || p.y < low.y - margin || p.y > high.y + margin {
                return margin
            }
            var nearest = Float.greatestFiniteMagnitude
            var inside = false
            var j = xs.count - 1
            for i in 0..<xs.count {
                let ax = xs[j], ay = ys[j], bx = xs[i], by = ys[i]
                let ex = bx - ax, ey = by - ay, wx = p.x - ax, wy = p.y - ay
                let h = min(max((wx * ex + wy * ey) / (ex * ex + ey * ey), 0), 1)
                let dx = wx - ex * h, dy = wy - ey * h
                nearest = min(nearest, dx * dx + dy * dy)
                if (ay > p.y) != (by > p.y), p.x < ax + (p.y - ay) / (by - ay) * ex {
                    inside.toggle()
                }
                j = i
            }
            let d = nearest.squareRoot()
            return inside ? -d : d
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
