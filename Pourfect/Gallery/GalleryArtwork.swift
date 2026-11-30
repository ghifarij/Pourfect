//
//  GalleryArtwork.swift
//  Pourfect
//
//  The pictures the gallery draws, built once and kept for the session: pattern silhouettes
//  and guide outlines (computed from the canonical shapes off the main actor), and best-pour
//  pictures (the stored PNG plus a decoded thumbnail), keyed by pour so a new best pour
//  replaces the old one.
//

import SwiftUI
import UIKit

/// A stored best-pour picture, ready to show and to share.
struct BestPourArt {
    let png: Data
    let thumbnail: UIImage
}

@MainActor
final class GalleryArtwork {
    static let shared = GalleryArtwork()

    /// Shape masks: sharp enough for a tile's cup, and for a card's larger cup.
    enum MaskSize: Int {
        case tile = 256
        case card = 512
    }

    /// Tile thumbnails, in pixels.
    private let thumbnailSide: CGFloat = 480

    private struct Key: Hashable {
        var pattern: Pattern
        var size: MaskSize
    }

    private var silhouettes: [Key: CGImage] = [:]
    private var outlines: [Pattern: CGImage] = [:]
    private var pours: [UUID: BestPourArt] = [:]

    func cachedSilhouette(_ pattern: Pattern, size: MaskSize) -> CGImage? { silhouettes[Key(pattern: pattern, size: size)] }
    func cachedPour(_ id: UUID) -> BestPourArt? { pours[id] }

    func silhouette(_ pattern: Pattern, size: MaskSize) async -> CGImage? {
        let key = Key(pattern: pattern, size: size)
        if let image = silhouettes[key] { return image }
        let side = size.rawValue
        let image = await Task.detached(priority: .userInitiated) {
            PatternSilhouette.image(for: pattern, side: side)
        }.value
        silhouettes[key] = image
        return image
    }

    /// The faint guide outline, for the "how to pour it" card.
    func outline(_ pattern: Pattern) async -> CGImage? {
        if let image = outlines[pattern] { return image }
        let side = MaskSize.card.rawValue
        let image = await Task.detached(priority: .userInitiated) {
            DrillGuide.image(for: pattern, side: side)
        }.value
        outlines[pattern] = image
        return image
    }

    /// The best pour's stored picture, or nil when none was stored (older pours) or it can't
    /// be decoded.
    func bestPour(_ id: UUID, store: PracticeStore) async -> BestPourArt? {
        if let art = pours[id] { return art }
        guard let png = store.entry(id: id)?.image,
              let image = UIImage(data: png),
              let thumbnail = await image.byPreparingThumbnail(ofSize: CGSize(width: thumbnailSide, height: thumbnailSide))
        else { return nil }
        let art = BestPourArt(png: png, thumbnail: thumbnail)
        pours[id] = art
        return art
    }
}
