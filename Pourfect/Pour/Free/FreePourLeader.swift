//
//  FreePourLeader.swift
//  Pourfect
//
//  Which pattern the free pour shows while it's poured: the best live match among the
//  per-pattern engines, held steady so the art doesn't flicker. It only decides what's on
//  screen; the result is decided by `FreePourVerdict`.
//
//  A match's live value is the moves it has drawn so far (done moves plus the current one's
//  progress), less its stray milk, with a nudge for the share of the pattern done and for
//  how close the hand stayed. The leader changes when another pattern is ahead by
//  `switchMargin`, ahead for `switchDelay` seconds, or finished while the leader isn't.
//

nonisolated struct FreePourLeader: Sendable, Equatable {
    /// One pattern's live match.
    struct Match: Sendable, Equatable {
        /// Moves drawn: completed moves plus the current move's progress.
        var units: Float
        /// `units` as a share of the pattern's moves.
        var share: Float
        /// Milk off this pattern's moves (mL).
        var stray: Float
        /// Mean distance from its moves, as a share of the tolerance (0 when nothing measured).
        var deviation: Float
        /// Every move done.
        var isComplete: Bool

        init(units: Float, share: Float, stray: Float, deviation: Float, isComplete: Bool) {
            self.units = units
            self.share = share
            self.stray = stray
            self.deviation = deviation
            self.isComplete = isComplete
        }

        init(_ engine: GuidedPourEngine) {
            let count = Float(max(engine.moves.count, 1))
            switch engine.phase {
            case .fill: units = 0
            case .draw: units = Float(engine.completedMoves) + engine.moveProgress
            case .finished(let ending):
                units = ending == .complete ? count : Float(engine.completedMoves) + engine.moveProgress
            }
            share = units / count
            stray = engine.stats.strayVolume
            deviation = engine.stats.deviationWeight > 0 ? engine.stats.meanDeviation : 0
            isComplete = engine.phase == .finished(.complete)
        }

        /// Stray milk worth one move (mL).
        static let strayPerMove: Float = 8

        var value: Float { units + 0.1 * share - stray / Self.strayPerMove - 0.1 * deviation }

        /// Something has been drawn for this pattern.
        var hasDrawn: Bool { units > 0 }
    }

    /// A challenger ahead by this much (in `Match.value`) leads at once.
    static let switchMargin: Float = 0.15
    /// A challenger ahead by less leads after this long (s).
    static let switchDelay: Float = 0.3

    /// The leading pattern's index, nil until something is drawn.
    private(set) var index: Int?
    private var challenger: Int?
    private var challengerTime: Float = 0

    init() {}

    mutating func update(dt: Float, matches: [Match]) {
        guard let best = Self.best(matches) else { return }
        guard let current = index, current < matches.count else {
            if matches[best].hasDrawn { index = best }
            return
        }
        guard best != current else {
            challenger = nil
            challengerTime = 0
            return
        }
        let lead = matches[current], next = matches[best]
        if next.value >= lead.value + Self.switchMargin || (next.isComplete && lead.isComplete == false) {
            take(best)
            return
        }
        if challenger == best {
            challengerTime += dt
        } else {
            challenger = best
            challengerTime = dt
        }
        if challengerTime >= Self.switchDelay { take(best) }
    }

    /// The pour ended: the result's pattern leads, whatever the live values say.
    mutating func settle(on newIndex: Int) {
        take(newIndex)
    }

    private mutating func take(_ newIndex: Int) {
        index = newIndex
        challenger = nil
        challengerTime = 0
    }

    /// The highest live value; ties go to the earlier pattern.
    static func best(_ matches: [Match]) -> Int? {
        var best: Int?
        for i in matches.indices where best.map({ matches[i].value > matches[$0].value }) ?? true {
            best = i
        }
        return best
    }
}
