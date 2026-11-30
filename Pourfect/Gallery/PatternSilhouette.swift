//
//  PatternSilhouette.swift
//  Pourfect
//
//  A pattern's canonical shape, filled: the gallery's dark locked silhouette and, in milk
//  colour, the stand-in for a mastered pour whose picture was never stored. Same canonical
//  shape and cup space as `DrillGuide` (row 0 = top of the screen, +y away from the user).
//  Pure and nonisolated: build it off the main actor.
//

import CoreGraphics
import simd

nonisolated enum PatternSilhouette {
    /// Coverage 0…255 per pixel, `side` × `side`, with a soft antialiased edge.
    static func mask(for pattern: Pattern, side: Int) -> [UInt8] {
        let shape = CanonicalShapes.shape(for: pattern)
        let pixel = 2 / Float(side)
        var out = [UInt8](repeating: 0, count: side * side)
        for row in 0..<side {
            let y = 1 - (Float(row) + 0.5) * pixel
            for column in 0..<side {
                let x = -1 + (Float(column) + 0.5) * pixel
                let p = SIMD2(x, y)
                guard simd_length(p) < 0.98 else { continue }
                let d = shape.distance(p)
                let alpha = 1 - DrillGuide.smoothstep(-pixel, pixel * 1.5, d)
                out[row * side + column] = UInt8((alpha * 255).rounded())
            }
        }
        return out
    }

    /// The filled shape as a white image with alpha, for template rendering.
    static func image(for pattern: Pattern, side: Int) -> CGImage? {
        DrillGuide.whiteImage(mask: mask(for: pattern, side: side), side: side)
    }
}
