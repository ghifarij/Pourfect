//
//  PourResult.swift
//  Pourfect
//
//  What a finished pour produced: its pattern (or nil when it stopped unfinished), an honest
//  0–100 score with its breakdown, and exactly one tip.
//

/// The score's parts as stored (five columns kept from the first scorer, so no migration).
/// A guided pour fills them as `GuidedPourScore.breakdown` describes: shape = trace,
/// symmetry = cut, centering = fill, size = finished share, definition = clean.
nonisolated struct ScoreBreakdown: Sendable, Equatable {
    /// Each component is 0…1.
    var shape: Float
    var symmetry: Float
    var centering: Float
    var size: Float
    var definition: Float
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
    /// Why a pour counts for no pattern.
    enum Miss: Sendable, Equatable {
        /// A tutorial whose cup filled before the last move.
        case unfinished
        /// A free Home pour whose hand matched no pattern well enough.
        case noMatch
    }

    /// nil = unfinished or no match (counts for the streak, not for mastery).
    var pattern: Pattern?
    /// The pattern that was poured, finished or not.
    var closest: Pattern
    /// 0…1: the share of the pattern's moves done (1 for a finished pour).
    var confidence: Float
    /// 0…100.
    var score: Int
    var breakdown: ScoreBreakdown
    var tip: PourTip
    /// Why `pattern` is nil; ignored when it isn't.
    var miss: Miss = .unfinished

    static let goodScore = 70

    var band: ScoreBand { ScoreBand(score: score) }

    /// Counts toward the pattern's mastery.
    var countsTowardMastery: Bool { pattern != nil && score >= Self.goodScore }

    /// "Heart"; "Heart · unfinished" when a tutorial stopped before the pattern was done (its
    /// cup filled up first); "Didn't match a pattern — closest to Heart" for a free pour.
    var title: String {
        if let pattern { return pattern.displayName }
        switch miss {
        case .unfinished: return "\(closest.displayName) · unfinished"
        case .noMatch: return "Didn't match a pattern — closest to \(closest.displayName)"
        }
    }
}
