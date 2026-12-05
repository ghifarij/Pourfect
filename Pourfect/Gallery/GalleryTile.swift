//
//  GalleryTile.swift
//  Pourfect
//
//  One pattern in the gallery as the grid shows it (DECISIONS "Gallery = locked silhouettes,
//  your own best pour revealed"): locked (a dark silhouette), started (silhouette, ring and
//  "2 / 5") or mastered (your best pour, its name and mastery date). Pure, derived from
//  `PatternProgress`, so it can never disagree with the pours that earned it.
//

import Foundation

nonisolated enum GalleryTileState: Sendable, Equatable {
    /// No pour of it yet.
    case locked
    /// At least one pour of it, not mastered. `progress` is 0…threshold.
    case started(progress: Int, threshold: Int)
    /// `bestPourID` is nil only if the history has no best pour (it always should).
    case mastered(on: Date, bestScore: Int?, bestPourID: UUID?)
}

/// What the tile's cup shows right now.
nonisolated enum GalleryTileFace: Sendable, Equatable {
    /// The dark canonical shape, with a progress ring when `ringFraction` is set.
    case silhouette(ringFraction: Double?)
    /// The user's best pour (or the shape in milk colour when no picture was stored).
    case bestPour
}

nonisolated struct GalleryTile: Sendable, Equatable, Identifiable {
    var pattern: Pattern
    var state: GalleryTileState

    init(pattern: Pattern, state: GalleryTileState) {
        self.pattern = pattern
        self.state = state
    }

    init(progress: PatternProgress) {
        pattern = progress.pattern
        if let masteredAt = progress.masteredAt {
            state = .mastered(on: masteredAt, bestScore: progress.bestPour?.score, bestPourID: progress.bestPour?.id)
        } else if progress.isStarted {
            state = .started(progress: progress.progress, threshold: progress.threshold)
        } else {
            state = .locked
        }
    }

    var id: Pattern { pattern }
    var name: String { pattern.displayName }

    var isMastered: Bool {
        if case .mastered = state { true } else { false }
    }

    var masteredAt: Date? {
        if case let .mastered(date, _, _) = state { date } else { nil }
    }

    var bestPourID: UUID? {
        if case let .mastered(_, _, id) = state { id } else { nil }
    }

    /// "2 / 5" under a started tile; nil otherwise.
    var progressText: String? {
        if case let .started(progress, threshold) = state { "\(progress) / \(threshold)" } else { nil }
    }

    /// What the cup shows. A mastered pattern whose reveal hasn't played yet still shows its
    /// silhouette, with the ring nearly closed, until the reveal swaps in the pour.
    func face(isRevealed: Bool) -> GalleryTileFace {
        switch state {
        case .locked:
            .silhouette(ringFraction: nil)
        case let .started(progress, threshold):
            .silhouette(ringFraction: Double(progress) / Double(max(threshold, 1)))
        case .mastered:
            isRevealed ? .bestPour : .silhouette(ringFraction: Self.preRevealRing(pattern))
        }
    }

    /// The ring a pending reveal starts from: one good pour short of closed.
    static func preRevealRing(_ pattern: Pattern) -> Double {
        let threshold = Double(pattern.masteryThreshold)
        return (threshold - 1) / threshold
    }

    /// VoiceOver: "Heart, mastered on 30 November, best score 96", "Rosetta, locked, 2 of 5
    /// good pours", "Stacked hearts, locked".
    func accessibilityLabel(_ text: GalleryText) -> String {
        switch state {
        case .locked:
            return "\(name), locked"
        case let .started(progress, threshold):
            return "\(name), locked, \(progress) of \(threshold) good pours"
        case let .mastered(date, bestScore, _):
            var parts = ["\(name)", "mastered on \(text.spokenDate(date))"]
            if let bestScore { parts.append("best score \(bestScore)") }
            return parts.joined(separator: ", ")
        }
    }
}
