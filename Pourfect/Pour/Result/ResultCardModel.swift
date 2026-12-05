//
//  ResultCardModel.swift
//  Pourfect
//
//  What the result card says about a finished pour (DECISIONS "Pour end and result card",
//  "Make it game-like", "Home pours the picked pattern, guided"): the pattern or
//  "Heart · unfinished", the honest score and band, one tip, and mastery progress. A
//  tutorial shows no progress, says once that it's practice, and offers Again / Done instead
//  of Pour again / Save to Photos. Nothing else: no near-miss lines, no next target, no
//  personal-best banner.
//

nonisolated struct ResultCardModel: Sendable, Equatable {
    /// The card's buttons.
    enum Actions: Sendable, Equatable {
        /// Home's pour (it counts toward mastery): **Pour again** (primary) and **Save to
        /// Photos**.
        case pourAgainAndSave
        /// A tutorial: **Again** (primary) and **Done**, which closes the pour.
        case againAndDone
    }

    var result: PourResult
    /// What recording the pour did; nil when it couldn't be recorded.
    var outcome: MasteryOutcome?
    /// The tutorial's pattern, or nil for Home's pour.
    var tutorial: Pattern?

    init(result: PourResult, outcome: MasteryOutcome?, tutorial: Pattern? = nil) {
        self.result = result
        self.outcome = outcome
        self.tutorial = tutorial
    }

    static let tutorialPracticeLine = "Tutorials are practice. Pour it on Home to count it."

    var isTutorial: Bool { tutorial != nil }
    var actions: Actions { isTutorial ? .againAndDone : .pourAgainAndSave }
    /// One neutral line on a tutorial's card; nil on Home's pour.
    var practiceLine: String? { isTutorial ? Self.tutorialPracticeLine : nil }

    var title: String { result.title }
    var isRecognized: Bool { result.pattern != nil }
    var score: Int { result.score }
    var bandTitle: String { result.band.title }
    var tip: String { result.tip.text }

    /// "Heart 2 / 3", "Heart 3 / 3 · Mastered", "Heart · Mastered", or nil when the pour
    /// counts for no pattern (always on a tutorial).
    var progressLine: String? { isTutorial ? nil : outcome?.progressLine }

    /// The ring before and after this pour (0…1), so it can fill from where it was.
    /// nil when there is no progress line.
    var progressFractions: (from: Double, to: Double)? {
        guard progressLine != nil, let after = outcome?.after else { return nil }
        return (outcome?.before?.fraction ?? 0, after.fraction)
    }

    /// This pour mastered its pattern: play the mastery moment. Never on a tutorial.
    var justMastered: Bool { isTutorial == false && (outcome?.justMastered ?? false) }

    /// "Heart mastered" for the mastery moment.
    var masteredLine: String? {
        guard justMastered, let pattern = outcome?.pattern else { return nil }
        return "\(pattern.displayName) mastered"
    }

    /// One sentence for VoiceOver, in reading order.
    var accessibilitySummary: String {
        var parts = [title + ".", "Score \(score), \(bandTitle)."]
        if let masteredLine {
            parts.append(masteredLine + ".")
        } else if let progressLine {
            parts.append(progressLine + ".")
        }
        parts.append("Tip: \(tip)")
        if let practiceLine { parts.append(practiceLine) }
        return parts.joined(separator: " ")
    }
}
