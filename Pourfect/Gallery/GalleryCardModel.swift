//
//  GalleryCardModel.swift
//  Pourfect
//
//  What the gallery's two cards say. The detail card (mastered): the mastery date, best
//  score with its band, and pour count. The "how to pour it" card (locked or started): the
//  moves in order and where the pattern stands. Plain facts only; no nudges.
//

import Foundation

nonisolated struct GalleryDetailModel: Sendable, Equatable {
    var progress: PatternProgress

    var title: String { progress.pattern.displayName }

    /// "Mastered on 30 November 2026".
    func masteredLine(_ text: GalleryText) -> String? {
        progress.masteredAt.map { "Mastered on \(text.fullDate($0))" }
    }

    /// 96, or nil without a best pour.
    var bestScore: Int? { progress.bestPour?.score }

    /// "Excellent".
    var bestBand: String? { progress.bestPour.map { ScoreBand(score: $0.score).title } }

    /// "12 pours".
    func pourCountLine(_ text: GalleryText) -> String { text.pourCount(progress.pourCount) }

    /// The picture, card-wide, for VoiceOver: "Your best Heart, score 96."
    var pictureLabel: String {
        if let bestScore { "Your best \(title), score \(bestScore)." } else { "Your best \(title)." }
    }
}

nonisolated struct GalleryHowToModel: Sendable, Equatable {
    var progress: PatternProgress

    var title: String { progress.pattern.displayName }
    var steps: [String] { progress.pattern.howToPour }

    /// "Tier 2 · 5 good pours to master".
    var tierLine: String {
        let tier = progress.pattern.tier
        return "Tier \(tier.rawValue) · \(tier.masteryThreshold) good pours to master"
    }

    /// "2 of 5 good pours so far", or nil before any good pour.
    var progressLine: String? {
        guard progress.progress > 0 else { return nil }
        return "\(progress.progress) of \(progress.threshold) good pours so far"
    }

    /// How it unlocks, said once (DECISIONS "Gallery tap behavior").
    static let unlockNote = "Patterns unlock from free pours on Home. A good pour scores \(PourResult.goodScore) or more."
}
