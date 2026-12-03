//
//  FreePourVerdict.swift
//  Pourfect
//
//  The free pour's result (DECISIONS "Free Home pour, Gallery tutorials, 9 patterns"): the
//  closest match wins and is scored with `GuidedPourScore` as that pattern's tutorial would
//  be, fill included (against that pattern's band). Closest = every move done first, then
//  the most moves done (the pattern that explains more of the pour), then the most of the
//  current move drawn, then the higher score;
//  within `closeScores` points, the hand that stayed closer to the moves (lower mean
//  deviation). Stacked hearts and a 3-layer tulip are poured alike, so their landing spots
//  decide.
//
//  It's a match when the winner finished all its moves and scored at least `matchFloor`.
//  Otherwise the card says "Didn't match a pattern — closest to X": the pour is recorded
//  (it keeps the streak) but counts for no pattern. No curve, floor or nudge on the score.
//

nonisolated struct FreePourVerdict: Sendable, Equatable {
    /// Below this score even a finished pattern isn't a match: the hand did too much else.
    static let matchFloor = 40
    /// Scores this close (points, unrounded) are decided by how close the hand stayed.
    static let closeScores: Float = 2

    /// The closest pattern.
    let pattern: Pattern
    /// Its index in `FreePourEngine.patterns`.
    let index: Int
    let engine: GuidedPourEngine
    let score: GuidedPourScore
    let isMatch: Bool

    init(candidates: [GuidedPourEngine]) {
        precondition(candidates.isEmpty == false)
        let scores = candidates.map(GuidedPourScore.init(engine:))
        var best = 0
        for i in candidates.indices.dropFirst()
        where Self.ranks(candidates[i], scores[i], above: candidates[best], scores[best]) {
            best = i
        }
        index = best
        engine = candidates[best]
        pattern = engine.choreography.pattern
        score = scores[best]
        isMatch = score.isFinished && score.score >= Self.matchFloor
    }

    static func ranks(_ a: GuidedPourEngine, _ aScore: GuidedPourScore,
                      above b: GuidedPourEngine, _ bScore: GuidedPourScore) -> Bool {
        if aScore.isFinished != bScore.isFinished { return aScore.isFinished }
        if a.completedMoves != b.completedMoves { return a.completedMoves > b.completedMoves }
        let aUnits = FreePourLeader.Match(a).units, bUnits = FreePourLeader.Match(b).units
        if abs(aUnits - bUnits) > 0.05 { return aUnits > bUnits }
        if abs(aScore.total - bScore.total) > closeScores { return aScore.total > bScore.total }
        return a.stats.meanDeviation < b.stats.meanDeviation
    }

    var result: PourResult {
        PourResult(pattern: isMatch ? pattern : nil, closest: pattern, confidence: score.finished,
                   score: score.score, breakdown: score.breakdown, tip: score.tip(for: engine), miss: .noMatch)
    }
}
