//
//  Mastery.swift
//  Pourfect
//
//  Mastery rules (DECISIONS "Mastery threshold scales with tier", "What counts", "Gallery tap
//  behavior"). Pure functions of the pour history; nothing is cached, so progress can never
//  drift from the pours that earned it.
//
//  - A free pour counts toward its pattern when it is recognised and scores ≥ 70.
//  - The threshold comes from the tier (3/5/7/10). The mastered date is the date of the pour
//    that reached it. Later pours never unlock it again.
//  - Best pour = the highest score of any pour of the pattern (free or a drill hit); ties go
//    to the earliest.
//  - A drill never counts toward mastery. A drill whose pour comes out as another pattern is
//    a miss and counts for no pattern; a drill hit can still replace the best pour.
//

import Foundation

nonisolated struct PatternProgress: Sendable, Equatable, Identifiable {
    var pattern: Pattern
    /// Every pour that counted toward mastery, including any after it was mastered.
    var qualifyingPours: Int
    /// Pours of this pattern at any score (free pours and drill hits), for the detail card.
    var pourCount: Int
    var masteredAt: Date?
    var bestPour: PourRecord?

    var id: Pattern { pattern }
    var threshold: Int { pattern.masteryThreshold }
    /// 0…threshold: what the gallery ring shows.
    var progress: Int { min(qualifyingPours, threshold) }
    var isMastered: Bool { masteredAt != nil }
    /// Has at least one pour of it, so the gallery shows a ring instead of a bare silhouette.
    var isStarted: Bool { pourCount > 0 }
    /// 0…1, for a progress ring.
    var fraction: Double { Double(progress) / Double(threshold) }

    /// "2 / 3".
    var progressText: String { "\(progress) / \(threshold)" }

    static func empty(_ pattern: Pattern) -> PatternProgress {
        PatternProgress(pattern: pattern, qualifyingPours: 0, pourCount: 0, masteredAt: nil, bestPour: nil)
    }
}

/// What a newly recorded pour did, for the result card.
nonisolated struct MasteryOutcome: Sendable, Equatable {
    var pour: PourRecord
    /// The credited pattern's progress before and after this pour (nil when the pour counts
    /// for no pattern: unrecognised, or a drill miss).
    var before: PatternProgress?
    var after: PatternProgress?

    var pattern: Pattern? { after?.pattern }
    var countedTowardMastery: Bool {
        guard let before, let after else { return false }
        return before.isMastered == false && after.qualifyingPours > before.qualifyingPours
    }
    /// This pour reached the threshold: play the reveal.
    var justMastered: Bool { before?.isMastered == false && after?.isMastered == true }
    var isNewBest: Bool { after?.bestPour?.id == pour.id }
    var isDrillMiss: Bool { pour.isDrillMiss }

    /// One short line for the result card: "Heart 2 / 3", "Heart 3 / 3 · Mastered" on the pour
    /// that masters it, "Heart · Mastered" afterwards, or nil when the pour counts for no pattern.
    var progressLine: String? {
        guard let after else { return nil }
        let name = after.pattern.displayName
        if justMastered { return "\(name) \(after.progressText) · Mastered" }
        if after.isMastered { return "\(name) · Mastered" }
        return "\(name) \(after.progressText)"
    }
}

nonisolated enum MasteryRules {
    /// Progress for every pattern in catalog order. `pours` may be in any order.
    static func progress(from pours: [PourRecord]) -> [PatternProgress] {
        let sorted = chronological(pours)
        var byPattern = Dictionary(uniqueKeysWithValues: Pattern.allCases.map { ($0, PatternProgress.empty($0)) })
        for pour in sorted {
            guard let pattern = pour.creditedPattern, var entry = byPattern[pattern] else { continue }
            apply(pour, to: &entry)
            byPattern[pattern] = entry
        }
        return Pattern.allCases.map { byPattern[$0]! }
    }

    static func progress(for pattern: Pattern, from pours: [PourRecord]) -> PatternProgress {
        var entry = PatternProgress.empty(pattern)
        for pour in chronological(pours) where pour.creditedPattern == pattern {
            apply(pour, to: &entry)
        }
        return entry
    }

    /// What `pour` does on top of `history` (which must not already contain it).
    static func outcome(of pour: PourRecord, history: [PourRecord]) -> MasteryOutcome {
        guard let pattern = pour.creditedPattern else {
            return MasteryOutcome(pour: pour, before: nil, after: nil)
        }
        let earlier = history.filter { $0.id != pour.id }
        let before = progress(for: pattern, from: earlier)
        let after = progress(for: pattern, from: earlier + [pour])
        return MasteryOutcome(pour: pour, before: before, after: after)
    }

    /// Oldest first; equal dates keep a stable order by id so results are deterministic.
    private static func chronological(_ pours: [PourRecord]) -> [PourRecord] {
        pours.sorted { a, b in
            a.date != b.date ? a.date < b.date : a.id.uuidString < b.id.uuidString
        }
    }

    /// Pours must arrive oldest first.
    private static func apply(_ pour: PourRecord, to entry: inout PatternProgress) {
        entry.pourCount += 1
        if pour.countsTowardMastery {
            entry.qualifyingPours += 1
            if entry.masteredAt == nil, entry.qualifyingPours >= entry.threshold {
                entry.masteredAt = pour.date
            }
        }
        // Strictly higher replaces, so a tie keeps the earlier pour.
        if pour.score > (entry.bestPour?.score ?? -1) {
            entry.bestPour = pour
        }
    }
}
