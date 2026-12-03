//
//  PourResult.swift
//  Pourfect
//
//  What a finished pour produced: the recognised pattern (or nil), an honest 0–100 score with
//  its breakdown, and exactly one tip.
//

nonisolated struct ScoreBreakdown: Sendable, Equatable {
    /// Each component is 0…1.
    var shape: Float
    var symmetry: Float
    var centering: Float
    var size: Float
    var definition: Float

    /// Weights sum to 1. Shape dominates: matching the familiar pattern is the point.
    static let weights = (shape: Float(0.35), symmetry: Float(0.15), centering: Float(0.20),
                          size: Float(0.15), definition: Float(0.15))

    var weightedTotal: Float {
        let w = Self.weights
        return shape * w.shape + symmetry * w.symmetry + centering * w.centering
            + size * w.size + definition * w.definition
    }
}

nonisolated enum ScoreBand: String, Sendable, Equatable, CaseIterable {
    case excellent, good, fair, early

    /// 90–100 Excellent, 70–89 Good (counts toward mastery), 40–69 Fair, 0–39 Early.
    init(score: Int) {
        switch score {
        case 90...: self = .excellent
        case 70..<90: self = .good
        case 40..<70: self = .fair
        default: self = .early
        }
    }

    var title: String {
        switch self {
        case .excellent: "Excellent"
        case .good: "Good"
        case .fair: "Fair"
        case .early: "Early"
        }
    }
}

nonisolated struct PourResult: Sendable, Equatable {
    /// nil = unrecognised (counts for the streak, not for mastery).
    var pattern: Pattern?
    /// The pattern the pour looks most like, recognised or not.
    var closest: Pattern
    /// 0…1. Below `PatternRecognizer.confidenceThreshold` the pour is unrecognised.
    var confidence: Float
    /// 0…100.
    var score: Int
    var breakdown: ScoreBreakdown
    var tip: PourTip

    static let goodScore = 70

    var band: ScoreBand { ScoreBand(score: score) }

    /// Counts toward the pattern's mastery (step 3 persists this).
    var countsTowardMastery: Bool { pattern != nil && score >= Self.goodScore }

    /// "Heart", or "Heart · unfinished" when the pour stopped before the pattern was done
    /// (a guided pour whose cup filled up first).
    var title: String {
        pattern?.displayName ?? "\(closest.displayName) · unfinished"
    }
}
