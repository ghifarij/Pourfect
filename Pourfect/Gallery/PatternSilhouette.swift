//
//  PatternSilhouette.swift
//  Pourfect
//
//  A pattern's display art (`PatternArt`), filled: the gallery's dark locked silhouette (its
//  crema lines left open so the pattern reads), and, in milk colour, the "how to pour it"
//  picture and the stand-in for a mastered pour whose picture was never stored. Cup space as
//  in `DrillGuide` (row 0 = top of the screen, +y away from the user).
//  Pure and nonisolated: build it off the main actor.
//

import CoreGraphics

nonisolated enum PatternSilhouette {
    /// Coverage 0…255 per pixel, `side` × `side`, with a soft antialiased edge.
    static func mask(for pattern: Pattern, side: Int) -> [UInt8] {
        PatternArt.mask(for: pattern, side: side)
    }

    /// The filled art as a white image with alpha, for template rendering.
    static func image(for pattern: Pattern, side: Int) -> CGImage? {
        DrillGuide.whiteImage(mask: mask(for: pattern, side: side), side: side)
    }
}
