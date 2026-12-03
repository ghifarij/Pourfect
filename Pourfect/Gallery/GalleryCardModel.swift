//
//  GalleryCardModel.swift
//  Pourfect
//
//  What a mastered pattern's detail card says: the mastery date, best score with its band,
//  and pour count. Plain facts only; no nudges. (Locked and started tiles open the tutorial,
//  which has no card.)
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
