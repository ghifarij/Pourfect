//
//  GuidedPourScore.swift
//  Pourfect
//
//  The honest 0–100 for a guided pour (DECISIONS "Guided two-stage pour"). Following the
//  guide draws the pattern exactly, so the score is about how the hand moved:
//
//  | Component | Weight | 1 when… → 0 when… |
//  |---|---|---|
//  | Trace | 0.45 | the stream sat on the guide → it drifted to the guide's edge |
//  | Fill  | 0.15 | the base fill stopped in the band → at the limit |
//  | Clean | 0.25 | no milk off the guide → 15 mL or more |
//  | Cut   | 0.15 | a quick cut-through (≥ 1.2 cup radii/s) → a slow one (≤ 0.4) |
//
//  An unfinished pour (the cup filled first) counts for no pattern and its score is scaled
//  by the share of moves done. No curve, no floor, no nudge.
//
//  Storage keeps the recognizer's five columns (`ScoreBreakdown`): shape = trace, symmetry =
//  cut, centering = fill, size = finished share, definition = clean. Nothing reads the
//  breakdown back except for display, so no migration is needed.
//

import simd

nonisolated struct GuidedPourScore: Sendable, Equatable {
    var trace: Float
    var fill: Float
    var clean: Float
    var cut: Float
    /// Share of the moves done (1 for a finished pour).
    var finished: Float

    static let weights = (trace: Float(0.45), fill: Float(0.15), clean: Float(0.25), cut: Float(0.15))
    /// Stray milk at which the clean component reaches 0 (mL).
    static let strayLimit: Float = 15

    init(trace: Float, fill: Float, clean: Float, cut: Float, finished: Float) {
        self.trace = trace
        self.fill = fill
        self.clean = clean
        self.cut = cut
        self.finished = finished
    }

    init(engine: GuidedPourEngine) {
        let stats = engine.stats
        // Deviation is a share of the tolerance: a quarter of it is still "on the line".
        trace = stats.deviationWeight > 0 ? 1 - Self.smoothstep(0.25, 1, stats.meanDeviation) : 0
        let band = engine.choreography.fillBand
        let stop = engine.fillStop ?? engine.fill
        fill = stop <= band.upperBound ? 1
            : 1 - Self.smoothstep(band.upperBound, engine.choreography.fillLimit, stop)
        clean = 1 - Self.smoothstep(0, Self.strayLimit, stats.strayVolume)
        let hasCut = engine.choreography.moves.contains(where: \.isPullThrough)
        if hasCut {
            cut = stats.cutSpeed.map { Self.smoothstep(0.4, 1.2, $0) } ?? 0
        } else {
            cut = 1
        }
        let total = max(engine.choreography.moves.count, 1)
        finished = engine.phase == .finished(.complete) ? 1 : Float(stats.completedMoves) / Float(total)
    }

    var isFinished: Bool { finished >= 1 }

    var score: Int { Int(total.rounded()) }

    /// The score before rounding (0…100).
    var total: Float {
        let w = Self.weights
        return 100 * (trace * w.trace + fill * w.fill + clean * w.clean + cut * w.cut) * finished
    }

    var breakdown: ScoreBreakdown {
        ScoreBreakdown(shape: trace, symmetry: cut, centering: fill, size: finished, definition: clean)
    }

    /// The one tip: the largest weighted shortfall, with the pour's own details.
    ///
    /// A free pour's engine gets wording without guides, and its fill tip names the pattern.
    func tip(for engine: GuidedPourEngine) -> PourTip {
        let free = engine.judging == .free
        guard isFinished else { return PourTip(free ? .pourTheMoves : .stayOnGuide) }
        let w = Self.weights
        let shortfalls: [(Float, Component)] = [
            (w.trace * (1 - trace), .trace),
            (w.clean * (1 - clean), .clean),
            (w.fill * (1 - fill), .fill),
            (w.cut * (1 - cut), .cut),
        ]
        var worst = shortfalls[0]
        for item in shortfalls.dropFirst() where item.0 > worst.0 + 1e-6 { worst = item }
        guard worst.0 > 0.02 else { return PourTip(.realCup) }
        switch worst.1 {
        case .trace:
            return engine.choreography.moves.contains { if case .wiggle = $0.kind { true } else { false } }
                ? PourTip(.evenWiggle) : PourTip(free ? .steadySpots : .followGuide)
        case .clean:
            let stats = engine.stats
            if stats.overpourVolume > stats.strayVolume / 2 { return PourTip(.stopBetweenMoves) }
            return PourTip(free ? .lessStray : .stayOnGuide)
        case .fill:
            return free ? PourTip.stopFillSooner(for: engine.choreography.pattern) : PourTip(.stopFillSooner)
        case .cut:
            return PourTip(.quickerCut)
        }
    }

    func result(for engine: GuidedPourEngine) -> PourResult {
        let pattern = engine.choreography.pattern
        return PourResult(pattern: isFinished ? pattern : nil, closest: pattern, confidence: finished,
                          score: score, breakdown: breakdown, tip: tip(for: engine))
    }

    private enum Component { case trace, clean, fill, cut }

    static func smoothstep(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(max((x - a) / (b - a), 0), 1)
        return t * t * (3 - 2 * t)
    }
}
