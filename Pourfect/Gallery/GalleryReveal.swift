//
//  GalleryReveal.swift
//  Pourfect
//
//  Which mastered patterns still owe their reveal (silhouette → your best pour). It plays
//  once per pattern, the first time the gallery shows that tile after it was mastered; the
//  set of revealed patterns is kept in `PracticeSettings`.
//

nonisolated enum GalleryReveal {
    /// Mastered and not yet revealed, in catalog order.
    static func pending(_ tiles: [GalleryTile], revealed: Set<Pattern>) -> [Pattern] {
        tiles.filter { needsReveal($0, revealed: revealed) }.map(\.pattern)
    }

    static func needsReveal(_ tile: GalleryTile, revealed: Set<Pattern>) -> Bool {
        tile.isMastered && revealed.contains(tile.pattern) == false
    }
}
