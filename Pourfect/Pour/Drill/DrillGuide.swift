//
//  DrillGuide.swift
//  Pourfect
//
//  The faint guide a Practice drill shows over the cup (DECISIONS "Gallery tap behavior"):
//  the pattern's display art (`PatternArt`) as a faint fill plus its edges, the crema lines
//  inside included, so you see the layers you're aiming for and can still pour over it.
//  Until the simulation can pour this art (step 3), recognition still scores against the
//  simpler canonical shapes, so the guide and the scoring shape differ in detail.
//
//  The mask covers cup space [-1, 1]² (the liquid surface), row 0 = the top of the screen
//  (+y, away from the user). Pure and nonisolated: build it off the main actor.
//

import CoreGraphics
import Foundation

nonisolated enum DrillGuide {
    /// How strongly the milk is tinted, relative to the edges.
    static let fillOpacity: Float = 0.14

    /// Coverage 0…255 per pixel, `side` × `side`, row 0 at the top of the screen. Nothing is
    /// drawn on the cup wall.
    static func mask(for pattern: Pattern, side: Int) -> [UInt8] {
        PatternArt.guideMask(for: pattern, side: side, fill: fillOpacity)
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
