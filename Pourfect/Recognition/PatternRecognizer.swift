//
//  PatternRecognizer.swift
//  Pourfect
//
//  Reads the final foam field and says which pattern it is, how sure it is, and how good it
//  is. Pure and deterministic: the same snapshot and log always give the same result.
//
//  1. Normalise: the snapshot is resampled to 64² (template fit) and 128² (shape features),
//     so the device's material resolution doesn't matter.
//  2. Evidence per pattern = 45% template overlap (canonical shape, best of a ±24° / ±12% /
//     ±0.06 search) + 55% structure (point, cleft, layers, leaves, wings, symmetry…).
//  3. Tie-break: the gesture log adds at most ±0.15 toward the pattern whose moves match
//     (pauses for tulip layers, a wiggle for ripples/rosetta, a cut or not), so it only
//     decides between patterns the picture can't tell apart.
//  4. Confidence = the winner's evidence. Below 0.55, with almost no white in the cup, or with
//     the cup flooded white (> 70%), the pour is unrecognised and reported as "closest to X".
//

import simd

nonisolated enum PatternRecognizer {
    static let fitResolution = 64
    static let featureResolution = 128
    static let confidenceThreshold: Float = 0.55
    /// Less white than this share of the cup is "no art yet".
    static let minimumCoverage: Float = 0.03
    /// More white than this share of the cup is a flood, not a pattern.
    static let maximumCoverage: Float = 0.7
    static let gestureWeight: Float = 0.3
    static let templateWeight: Float = 0.45

    struct Analysis: Sendable {
        var features: ShapeFeatures
        var fits: [Pattern: TemplateFit]
        var evidence: [Pattern: Float]
        var gestures: GestureSummary
        var definition: Float
    }

    /// Recognises, scores and picks a tip.
    static func evaluate(_ snapshot: FoamSnapshot, log: GestureLog = GestureLog()) -> PourResult {
        let analysis = analyse(snapshot, log: log)
        let (pattern, closest, confidence) = decide(analysis)
        let breakdown = PourScorer.breakdown(for: closest, recognized: pattern != nil, analysis: analysis)
        let score = PourScorer.score(breakdown, recognized: pattern != nil, coverage: analysis.features.coverage)
        let tip = PourTip.select(pattern: pattern, closest: closest, breakdown: breakdown,
                                 features: analysis.features, gestures: analysis.gestures)
        return PourResult(pattern: pattern, closest: closest, confidence: confidence,
                          score: score, breakdown: breakdown, tip: tip)
    }

    static func analyse(_ snapshot: FoamSnapshot, log: GestureLog) -> Analysis {
        let fitField = FoamField(snapshot: snapshot, resolution: fitResolution)
        let featureField = FoamField(snapshot: snapshot, resolution: featureResolution)
        let features = ShapeAnalyzer.features(of: featureField)
        let gestures = GestureSummary(log)
        let definition = PourScorer.definition(of: fitField)

        var fits: [Pattern: TemplateFit] = [:]
        var evidence: [Pattern: Float] = [:]
        let (centroid, area) = whiteMoments(fitField)
        for template in PatternTemplate.all {
            let fit = area > 0
                ? TemplateMatcher.fit(template, to: fitField, artCentroid: centroid, artArea: area)
                : TemplateFit(pattern: template.pattern, overlap: 0, rotation: 0, scale: 1, offset: .zero, mirrored: false)
            fits[template.pattern] = fit
            let overlap = clamp((fit.overlap - 0.3) / 0.55)
            evidence[template.pattern] = templateWeight * overlap
                + (1 - templateWeight) * structure(for: template.pattern, features)
        }
        return Analysis(features: features, fits: fits, evidence: evidence, gestures: gestures, definition: definition)
    }

    /// (recognised pattern or nil, closest pattern, confidence).
    static func decide(_ a: Analysis) -> (Pattern?, Pattern, Float) {
        // The gesture log moves each pattern by at most ±gestureWeight/2, so it only changes
        // the outcome when the picture is close between two patterns.
        func total(_ p: Pattern) -> Float {
            (a.evidence[p] ?? 0) + gestureWeight * (a.gestures.agreement(with: p) - 0.5)
        }
        let chosen = Pattern.allCases.reduce(Pattern.allCases[0]) { best, p in total(p) > total(best) ? p : best }
        let confidence = clamp(a.evidence[chosen] ?? 0)
        let recognised = a.features.coverage >= minimumCoverage && a.features.coverage <= maximumCoverage
            && confidence >= confidenceThreshold
        return (recognised ? chosen : nil, chosen, confidence)
    }

    // MARK: - Structure

    /// How well the measured shape has each pattern's defining structure, 0…1. Close
    /// relatives (the heart family, the tulip family) share a base and differ by a smaller
    /// factor, so when the picture can't tell them apart the gesture log can.
    static func structure(for pattern: Pattern, _ f: ShapeFeatures) -> Float {
        let symmetric = atLeast(f.symmetry, 0.86, 0.12)
        let layers = layerCount(f)
        let crisp = atMost(f.texture, 0.3, 0.15)
        let smoothOutline = atMost(f.indents, 0.5, 1)
        let ripples = atLeast(f.layerLines, 1.5, 1) * smoothOutline
        let heartBody = atMost(f.tipWidth, 0.35, 0.15) * atLeast(f.cleftDepth, 0.03, 0.03)
        let tulipFamily = atLeast(layers, 2, 0.6) * atLeast(f.indents, 1, 0.75) * symmetric * crisp
            * atLeast(f.neckWidth, 0.3, 0.2) * atMost(f.taper, 1.4, 0.3)
        func layerMatch(_ n: Float, _ tolerance: Float) -> Float { 0.6 + 0.4 * near(layers, n, tolerance, 1) }
        switch pattern {
        case .monksHead:
            return atLeast(f.tipWidth, 0.42, 0.15) * atMost(f.cleftDepth, 0.03, 0.04) * atMost(layers, 1.4, 0.6)
                * smoothOutline * symmetric * crisp * atMost(f.taper, 1.3, 0.4) * atMost(f.tail, 0.1, 0.1)
        case .heart:
            return heartBody * atMost(layers, 1.4, 0.6) * smoothOutline * symmetric * crisp * (1 - 0.2 * ripples)
        case .rippleHeart:
            // Looser outline: a ripple heart's point is often softer. The ripples must show in the
            // foam: a wiggle in the log can't stand in for them.
            return atMost(f.tipWidth, 0.55, 0.15) * smoothOutline * symmetric * crisp * ripples
        case .simpleTulip:
            return tulipFamily * layerMatch(2, 0.5) * atMost(f.texture, 0.15, 0.05)
        case .threeLayerTulip:
            return tulipFamily * layerMatch(3, 0.5)
        case .fiveLayerTulip:
            return tulipFamily * layerMatch(5, 1)
        case .stackedHearts:
            return atLeast(layers, 2.5, 0.8) * symmetric * crisp * atMost(f.neckWidth, 0.3, 0.15) * atLeast(f.taper, 1.1, 0.4)
        case .wingedHeart:
            // Wings are white bands beside the heart with brown between them and it, on both
            // sides (side pockets). Wrap or rippled edges then tell them from a tulip's crescent;
            // neither counts without the pockets.
            let wings = atLeast(f.sidePockets, 0.007, 0.004)
                * max(atLeast(f.wrap, 0.25, 0.15), atLeast(f.texture, 0.16, 0.04))
            return wings * atLeast(f.symmetry, 0.82, 0.12) * atMost(layers, 3.2, 0.8)
                * atMost(f.texture, 0.28, 0.08) * atMost(f.taper, 1.25, 0.2)
        case .rosetta:
            // Fine leaves read as part-white texture next to solid white, or as many lines.
            let leaves = max(atLeast(f.texture, 0.3, 0.1) * atMost(f.texture, 0.6, 0.15), atLeast(f.layerLines, 4, 2))
            // Leaves fold out mirrored on both sides of the stem: a lopsided mass of swings isn't one.
            return leaves * atLeast(f.symmetry, 0.87, 0.05) * atLeast(f.taper, 1.2, 0.3)
        case .basicSwan:
            // Lopsided and tall is not enough: the neck must show as a thin band split from the
            // wing by brown.
            return atMost(f.symmetry, 0.8, 0.12) * atLeast(f.height, 0.9, 0.3) * atLeast(f.texture, 0.12, 0.1)
                * atLeast(f.sideBand, 0.15, 0.07)
        }
    }

    /// Layers stacked along the axis. Three independent counts of the boundaries between
    /// layers (thin lines across the body, notches in the outline, necks in the width profile);
    /// the median is robust to any one of them over- or under-counting.
    static func layerCount(_ f: ShapeFeatures) -> Float {
        let counts = [f.layerLines, f.indents, Float(f.lobes - 1)].sorted()
        return 1 + counts[1]
    }

    // MARK: - Helpers

    static func whiteMoments(_ field: FoamField) -> (SIMD2<Float>, Float) {
        var sum = SIMD2<Float>.zero
        var total: Float = 0
        for row in 0..<field.n {
            for column in 0..<field.n {
                let w = field.white[row * field.n + column]
                guard w > 0 else { continue }
                sum += field.point(column: column, row: row) * w
                total += w
            }
        }
        guard total > 0 else { return (.zero, 0) }
        return (sum / total, total * field.cell * field.cell)
    }

    static func clamp(_ x: Float) -> Float { min(max(x, 0), 1) }

    /// 1 at or above `low`, falling linearly to 0 at `low − soft`.
    static func atLeast(_ x: Float, _ low: Float, _ soft: Float) -> Float { clamp((x - low) / soft + 1) }

    /// 1 at or below `high`, falling linearly to 0 at `high + soft`.
    static func atMost(_ x: Float, _ high: Float, _ soft: Float) -> Float { clamp((high - x) / soft + 1) }

    /// 1 within `tolerance` of `target`, falling to 0 over `soft` beyond that.
    static func near(_ x: Float, _ target: Float, _ tolerance: Float, _ soft: Float) -> Float {
        atMost(abs(x - target), tolerance, soft)
    }
}
