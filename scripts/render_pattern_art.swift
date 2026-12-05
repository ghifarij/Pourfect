// Pattern art renderer: one picture per pattern from Pourfect/Gallery/PatternArt.swift, for
// checking the art against reference photos.
//
//   xcrun swiftc -O -parse-as-library Pourfect/Recognition/Pattern.swift \
//     Pourfect/Gallery/PatternArt.swift scripts/render_pattern_art.swift \
//     -o "$TMPDIR/render_pattern_art" && "$TMPDIR/render_pattern_art" <outDir>
//
// (Run from the repo root. It compiles this file with the app's Pattern.swift and PatternArt.swift.)
//
// Writes, per pattern, at 512 px:
//   <pattern>.png         the art in milk on crema, with the darker ring at the cup wall
//   <pattern>-locked.png  the gallery's locked look: dark ink on the cup's crema
//   <pattern>-guide.png   the drill guide over crema
// plus sheet.png, every pattern side by side (milk, locked, guide rows), and
// sheet-photo-frame.png, the milk row turned 180° to match the reference photos.
// Pure CoreGraphics + ImageIO, no dependencies.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

@main
struct RenderPatternArt {
    static let side = 512

    struct RGB {
        var r: Float, g: Float, b: Float
        init(_ r: Float, _ g: Float, _ b: Float) { self.r = r; self.g = g; self.b = b }
        init(hex: UInt32) {
            r = Float((hex >> 16) & 0xFF) / 255
            g = Float((hex >> 8) & 0xFF) / 255
            b = Float(hex & 0xFF) / 255
        }
        func mix(_ o: RGB, _ t: Float) -> RGB { RGB(r + (o.r - r) * t, g + (o.g - g) * t, b + (o.b - b) * t) }
    }

    static let milk = RGB(hex: 0xF6EFE4)
    static let crema = RGB(hex: 0xB8814F)
    static let wallRing = RGB(hex: 0x7A4A28)
    static let ceramic = RGB(0.97, 0.96, 0.94)
    static let table = RGB(0.93, 0.90, 0.86)
    // The app's cup (EspressoCupView) for the locked look.
    static let appCremaLight = RGB(0.80, 0.55, 0.30)
    static let appCremaMid = RGB(0.62, 0.37, 0.18)
    static let appCremaDark = RGB(0.36, 0.19, 0.09)
    static let ink = RGB(0.16, 0.08, 0.04)
    static let inkOpacity: Float = 0.78

    /// The liquid's radius in pixels.
    static var radius: Float { Float(side) * 0.45 }

    static func main() throws {
        let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath
        try FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
        var sheet: [[CGImage]] = [[], [], []]
        for pattern in Pattern.allCases {
            let start = Date()
            // The art fills the liquid; render it at the liquid's size, then frame it in a cup.
            let liquidSide = Int(radius * 2)
            let cover = PatternArt.coverage(for: pattern, side: liquidSide)
            let guide = PatternArt.guideMask(for: pattern, side: liquidSide)
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            let milkImage = render { r, t, i in
                guard let i else { return r }
                let wall = smooth(0.82, 1.0, t)
                let base = crema.mix(wallRing, wall * 0.9)
                return base.mix(milk, cover[i])
            }
            let lockedImage = render { r, t, i in
                guard let i else { return r }
                let base = appCrema(t)
                return base.mix(ink, cover[i] * inkOpacity)
            }
            let guideImage = render { r, t, i in
                guard let i else { return r }
                let base = appCrema(t)
                return base.mix(RGB(1, 1, 1), Float(guide[i]) / 255 * 0.55)
            }
            try write(milkImage, to: "\(out)/\(pattern.fileName).png")
            try write(lockedImage, to: "\(out)/\(pattern.fileName)-locked.png")
            try write(guideImage, to: "\(out)/\(pattern.fileName)-guide.png")
            sheet[0].append(milkImage)
            sheet[1].append(lockedImage)
            sheet[2].append(guideImage)
            print("\(pattern.fileName): \(ms) ms for coverage + guide at \(liquidSide)²")
        }
        try writeSheet(sheet, to: "\(out)/sheet.png")
        // The milk row again, turned 180° to sit the way the reference photos do.
        try writeSheet([sheet[0]], to: "\(out)/sheet-photo-frame.png", turned: true)
    }

    static func appCrema(_ t: Float) -> RGB {
        t < 0.62 ? appCremaLight.mix(appCremaMid, t / 0.62) : appCremaMid.mix(appCremaDark, (t - 0.62) / 0.38)
    }

    static func smooth(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = min(max((x - a) / (b - a), 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// Calls `color(background, t, index)` per pixel: t = distance from the centre in liquid
    /// radii, index into the liquid-sized mask (nil outside the liquid).
    static func render(_ color: (RGB, Float, Int?) -> RGB) -> CGImage {
        let liquidSide = Int(radius * 2)
        let half = Float(side) / 2
        let lip = radius * 1.14
        var rgba = [UInt8](repeating: 255, count: side * side * 4)
        for row in 0..<side {
            for column in 0..<side {
                let dx = Float(column) + 0.5 - half
                let dy = Float(row) + 0.5 - half
                let r = (dx * dx + dy * dy).squareRoot()
                var c = table
                if r < lip { c = ceramic.mix(RGB(0.85, 0.82, 0.78), max(0, (r - radius) / (lip - radius)) * 0.3) }
                var index: Int?
                if r < radius {
                    let lc = Int(dx + radius), lr = Int(dy + radius)
                    if lc >= 0, lr >= 0, lc < liquidSide, lr < liquidSide { index = lr * liquidSide + lc }
                }
                if index != nil || r < radius { c = color(c, r / radius, index) }
                let i = (row * side + column) * 4
                rgba[i] = UInt8(min(max(c.r, 0), 1) * 255)
                rgba[i + 1] = UInt8(min(max(c.g, 0), 1) * 255)
                rgba[i + 2] = UInt8(min(max(c.b, 0), 1) * 255)
            }
        }
        let provider = CGDataProvider(data: Data(rgba) as CFData)!
        return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: side * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }

    static func write(_ image: CGImage, to path: String) throws {
        let url = URL(fileURLWithPath: path) as CFURL
        guard let dest = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
    }

    static func writeSheet(_ rows: [[CGImage]], to path: String, turned: Bool = false) throws {
        let cell = 300
        let columns = rows[0].count
        let width = cell * columns, height = cell * rows.count
        let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.interpolationQuality = .high
        for (r, row) in rows.enumerated() {
            for (c, image) in row.enumerated() {
                let rect = CGRect(x: c * cell, y: height - (r + 1) * cell, width: cell, height: cell)
                ctx.saveGState()
                if turned {
                    ctx.translateBy(x: rect.midX, y: rect.midY)
                    ctx.rotate(by: .pi)
                    ctx.translateBy(x: -rect.midX, y: -rect.midY)
                }
                ctx.draw(image, in: rect)
                ctx.restoreGState()
            }
        }
        try write(ctx.makeImage()!, to: path)
    }
}

extension Pattern {
    /// Kebab-case, as the reference photo folders are named.
    var fileName: String {
        switch self {
        case .monksHead: "monks-head"
        case .heart: "heart"
        case .rippleHeart: "ripple-heart"
        case .simpleTulip: "simple-tulip"
        case .wingedHeart: "winged-heart"
        case .rosetta: "rosetta"
        case .threeLayerTulip: "tulip-3"
        case .fiveLayerTulip: "tulip-5"
        case .stackedHearts: "stacked-hearts"
        }
    }
}
