//
//  GalleryLayout.swift
//  Pourfect
//
//  How wide a gallery tile may get before the grid adds a column. Adaptive, so the grid
//  reflows on wide windows (iPhone Duo's inner display, iPad) and drops to fewer columns at
//  accessibility text sizes, where captions need the width.
//

import CoreGraphics

nonisolated enum GalleryLayout {
    static func minimumTileWidth(isAccessibilitySize: Bool) -> CGFloat {
        isAccessibilitySize ? 280 : 150
    }

    /// Columns the adaptive grid ends up with in `width` (spacing between tiles included).
    static func columns(in width: CGFloat, isAccessibilitySize: Bool, spacing: CGFloat = 16) -> Int {
        let minimum = minimumTileWidth(isAccessibilitySize: isAccessibilitySize)
        return max(1, Int((width + spacing) / (minimum + spacing)))
    }
}
