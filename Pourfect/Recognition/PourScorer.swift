//
//  PourScorer.swift
//  Pourfect
//
//  The 0–100 score. Honest and reproducible: a fixed weighted sum of five measured components,
//  rounded once. No curve toward 70, no randomness, no bonus for streaks.
//
//  Components (each 0…1, then weighted 35/15/20/15/15):
//  - shape: overlap with the canonical shape of the recognised pattern, 0.45 → 0, 0.85 → 1
//    (0 when the pour is unrecognised, so it can't reach Good).
//  - symmetry: mirror symmetry about the pour axis, 0.75 → 0, 0.97 → 1 (the swan is
//    one-sided by design, so it uses its shape overlap here instead).
//  - centering: distance of the art's centre from the cup's centre, ≤ 0.1 → 1, ≥ 0.35 → 0.
//  - size: half the art's larger extent, 1 within 0.5…0.82 of the cup radius, 0 at 0.3/0.95.
//  - definition: share of the white that is crisp rather than a haze of mixed foam, times
//    the contrast left (a cup more than ~55% white starts to lose it).
//

import simd

nonisolated enum PourScorer {
    static func breakdown(for pattern: Pattern, recognized: Bool, analysis a: PatternRecognizer.Analysis) -> ScoreBreakdown {
        let f = a.features
        guard f.coverage > 0 else {
            return ScoreBreakdown(shape: 0, symmetry: 0, centering: 0, size: 0, definition: 0)
        }
        // No pattern recognised means no credit for its shape.
        let overlap = recognized ? (a.fits[pattern]?.overlap ?? 0) : 0
        let shape = ramp(overlap, from: 0.45, to: 0.85)
        let symmetry = pattern == .basicSwan ? shape : ramp(f.symmetry, from: 0.75, to: 0.97)
        let centering = 1 - ramp(simd_length(artCentre(f)), from: 0.1, to: 0.35)
        let span = max(f.height, f.maxWidth) / 2
        let size = min(ramp(span, from: 0.3, to: 0.5), 1 - ramp(span, from: 0.82, to: 0.95))
        // Latte art is white on brown: a cup flooded white has no contrast left.
        let contrast = 1 - ramp(f.coverage, from: 0.55, to: 0.8)
        return ScoreBreakdown(shape: shape, symmetry: symmetry, centering: centering, size: size,
                              definition: a.definition * contrast)
    }

    /// Final score. An empty cup scores 0.
    static func score(_ b: ScoreBreakdown, recognized: Bool, coverage: Float) -> Int {
        guard coverage >= PatternRecognizer.minimumCoverage else { return 0 }
        return Int((min(max(b.weightedTotal, 0), 1) * 100).rounded())
    }

    /// The art's centre: the centroid of the white.
    static func artCentre(_ f: ShapeFeatures) -> SIMD2<Float> { f.centroid }

    /// Share of the visible white that is crisp: solid texels against solid plus "haze" (faint
    /// foam with no solid white nearby, the look of milk mixed in). Fine leaves and ripples
    /// sit next to solid white, so they don't count as haze. 0.55 → 0, 0.95 → 1.
    static func definition(of field: FoamField) -> Float {
        let n = field.n
        var solid = 0
        var haze = 0
        let reach = 2
        for row in 0..<n {
            for column in 0..<n {
                let w = field.white[row * n + column]
                if w >= 0.75 {
                    solid += 1
                } else if w > 0.15 {
                    var nearSolid = false
                    search: for dy in -reach...reach {
                        for dx in -reach...reach {
                            let r = row + dy, c = column + dx
                            guard r >= 0, c >= 0, r < n, c < n else { continue }
                            if field.white[r * n + c] >= 0.75 { nearSolid = true; break search }
                        }
                    }
                    if nearSolid == false { haze += 1 }
                }
            }
        }
        guard solid + haze > 0 else { return 0 }
        return ramp(Float(solid) / Float(solid + haze), from: 0.55, to: 0.95)
    }

    static func ramp(_ x: Float, from a: Float, to b: Float) -> Float {
        min(max((x - a) / (b - a), 0), 1)
    }
}
