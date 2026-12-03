//
//  PatternSilhouette.swift
//  Pourfect
//
//  A pattern's display art (`PatternArt`), filled: the gallery's dark locked silhouette (its
//  crema lines left open so the pattern reads), and, in milk colour, the stand-in for a
//  mastered pour whose picture was never stored. Cup space [-1, 1]² (the liquid surface),
//  row 0 = top of the screen (+y, away from the user).
//  Pure and nonisolated: build it off the main actor.
//

import CoreGraphics
import Foundation

nonisolated enum PatternSilhouette {
    /// Coverage 0…255 per pixel, `side` × `side`, with a soft antialiased edge.
    static func mask(for pattern: Pattern, side: Int) -> [UInt8] {
        PatternArt.mask(for: pattern, side: side)
    }

    /// The filled art as a white image with alpha, for template rendering.
    static func image(for pattern: Pattern, side: Int) -> CGImage? {
        whiteImage(mask: mask(for: pattern, side: side), side: side)
    }

    /// Any `side` × `side` coverage mask as a white image with alpha.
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
}
