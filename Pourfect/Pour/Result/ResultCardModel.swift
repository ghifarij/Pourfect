//
//  ResultCardModel.swift
//  Pourfect
//
//  What the result card says about a finished pour (DECISIONS "Pour end and result card",
//  "Make it game-like"): the pattern or "Unrecognized — closest to X", the honest score and
//  band, one tip, and mastery progress. Nothing else: no near-miss lines, no next target, no
//  personal-best banner.
//

nonisolated struct ResultCardModel: Sendable, Equatable {
    var result: PourResult
    /// What recording the pour did; nil when it couldn't be recorded.
    var outcome: MasteryOutcome?
    /// The drill's pattern, or nil for a free pour.
    var drillTarget: Pattern?

    init(result: PourResult, outcome: MasteryOutcome?, drillTarget: Pattern? = nil) {
        self.result = result
        self.outcome = outcome
        self.drillTarget = drillTarget
    }

    var title: String { result.title }
    var isRecognized: Bool { result.pattern != nil }
    var score: Int { result.score }
    var bandTitle: String { result.band.title }
    var tip: String { result.tip.text }

    /// "Drill: Heart" on a drill pour, so a different pattern reads as what it is.
    var drillLine: String? { drillTarget.map { "Drill: \($0.displayName)" } }

    /// "Heart 2 / 3", "Heart 3 / 3 · Mastered", "Heart · Mastered", or nil when the pour
    /// counts for no pattern.
    var progressLine: String? { outcome?.progressLine }

    /// The ring before and after this pour (0…1), so it can fill from where it was.
    /// nil when there is no progress line.
    var progressFractions: (from: Double, to: Double)? {
        guard let after = outcome?.after else { return nil }
        return (outcome?.before?.fraction ?? 0, after.fraction)
    }

    /// This pour mastered its pattern: play the mastery moment.
    var justMastered: Bool { outcome?.justMastered ?? false }

    /// "Heart mastered" for the mastery moment.
    var masteredLine: String? {
        guard justMastered, let pattern = outcome?.pattern else { return nil }
        return "\(pattern.displayName) mastered"
    }

    /// One sentence for VoiceOver, in reading order.
    var accessibilitySummary: String {
        var parts = [title + ".", "Score \(score), \(bandTitle)."]
        if let drillLine { parts.append(drillLine + ".") }
        if let masteredLine {
            parts.append(masteredLine + ".")
        } else if let progressLine {
            parts.append(progressLine + ".")
        }
        parts.append("Tip: \(tip)")
        return parts.joined(separator: " ")
    }
}
