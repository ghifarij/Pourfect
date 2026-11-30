//
//  DrillGuide.swift
//  Pourfect
//
//  The faint guide outline a Practice drill shows over the cup (DECISIONS "Gallery tap
//  behavior"). Drawn from the pattern's canonical shape, the same one recognition scores
//  against, so the guide and the score agree.
//
//  The mask covers cup space [-1, 1]² (the liquid surface), row 0 = the top of the screen
//  (+y, away from the user). Pure and nonisolated: build it off the main actor.
//

import CoreGraphics
import Foundation
import simd

nonisolated enum DrillGuide {
    /// Outline thickness in cup radii.
    static let lineWidth: Float = 0.022
    /// How strongly the inside of the shape is tinted, relative to the outline.
    static let fillOpacity: Float = 0.14

    /// Coverage 0…255 per pixel, `side` × `side`, row 0 at the top of the screen.
    static func mask(for pattern: Pattern, side: Int) -> [UInt8] {
        let shape = CanonicalShapes.shape(for: pattern)
        let pixel = 2 / Float(side)
        let half = lineWidth / 2
        var out = [UInt8](repeating: 0, count: side * side)
        for row in 0..<side {
            let y = 1 - (Float(row) + 0.5) * pixel
            for column in 0..<side {
                let x = -1 + (Float(column) + 0.5) * pixel
                let p = SIMD2(x, y)
                // Stay inside the liquid; the wall band is the cup.
                guard simd_length(p) < 0.98 else { continue }
                let d = shape.distance(p)
                let line = 1 - smoothstep(half, half + pixel * 1.5, abs(d))
                let fill: Float = d < 0 ? fillOpacity : 0
                let alpha = max(line, fill)
                out[row * side + column] = UInt8((alpha * 255).rounded())
            }
        }
        return out
    }

    /// The mask as a white image with alpha, for template rendering.
    static func image(for pattern: Pattern, side: Int) -> CGImage? {
        whiteImage(mask: mask(for: pattern, side: side), side: side)
    }

    /// Any `side` × `side` coverage mask as a white image with alpha (also the gallery's
    /// silhouettes).
    static func whiteImage(mask: [UInt8], side: Int) -> CGImage? {
        var rgba = [UInt8](repeating: 0, count: side * side * 4)
        for i in 0..<(side * side) {
            let a = mask[i]
            // Premultiplied white.
            rgba[i * 4] = a
            rgba[i * 4 + 1] = a
            rgba[i * 4 + 2] = a
            rgba[i * 4 + 3] = a
        }
        guard let provider = CGDataProvider(data: Data(rgba) as CFData) else { return nil }
        return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    static func smoothstep(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(max((x - a) / (b - a), 0), 1)
        return t * t * (3 - 2 * t)
    }
}
