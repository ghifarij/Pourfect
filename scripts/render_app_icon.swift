// Pourfect app icon renderer.
//
//   xcrun swift -O scripts/render_app_icon.swift <outDir>
//
// The installed icon is the "espresso" concept: copy <outDir>/2-espresso-{light,dark,tinted}.png
// to Pourfect/Assets.xcassets/AppIcon.appiconset/AppIcon.png, AppIcon-Dark.png, AppIcon-Tinted.png.
//
// Renders three concepts (light, dark, tinted at 1024 px), one contact sheet per concept,
// and a comparison sheet. Pure CoreGraphics + ImageIO, no dependencies.
// Geometry follows Pourfect/Brand/EspressoCupView.swift so the icon and the in-app cup
// read as one object.

import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath
let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!

func C(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor {
    CGColor(colorSpace: sRGB, components: [r, g, b, a])!
}
func G(_ v: Double, _ a: Double = 1) -> CGColor { C(v, v, v, a) }
func withAlpha(_ c: CGColor, _ a: Double) -> CGColor { c.copy(alpha: a)! }

enum Look: String, CaseIterable { case light, dark, tinted }

struct Palette {
    var bgTop: CGColor
    var bgBottom: CGColor
    var ceramic: CGColor
    var ceramicShade: CGColor
    var wall: CGColor
    var cremaLight: CGColor
    var cremaMid: CGColor
    var cremaDark: CGColor
    var milkCenter: CGColor
    var milkEdge: CGColor
    var shadow: CGColor
}

// Cup colours straight from EspressoCupView (fixed: it's a physical cup).
let appCeramic = C(0.99, 0.98, 0.96)
let appCeramicShade = C(0.87, 0.84, 0.80)
let appWall = C(0.80, 0.74, 0.68)
let appCremaLight = C(0.80, 0.55, 0.30)
let appCremaMid = C(0.62, 0.37, 0.18)
let appCremaDark = C(0.36, 0.19, 0.09)
// Asset catalog: Milk (light) and Milk (dark).
let milkLight = C(1.000, 0.992, 0.976)
let milkDark = C(0.953, 0.922, 0.875)

func basePalette(_ look: Look) -> Palette {
    switch look {
    case .light:
        return Palette(bgTop: C(0.957, 0.933, 0.902), bgBottom: C(0.957, 0.933, 0.902),
                       ceramic: appCeramic, ceramicShade: appCeramicShade, wall: appWall,
                       cremaLight: appCremaLight, cremaMid: appCremaMid, cremaDark: appCremaDark,
                       milkCenter: milkLight, milkEdge: C(0.975, 0.945, 0.90),
                       shadow: C(0.23, 0.14, 0.09, 0.30))
    case .dark:
        // Subdued: ceramic dimmed, crema and milk slightly lowered, deep shadows.
        return Palette(bgTop: C(0.165, 0.129, 0.110), bgBottom: C(0.102, 0.078, 0.067),
                       ceramic: C(0.84, 0.80, 0.75), ceramicShade: C(0.66, 0.61, 0.56), wall: C(0.58, 0.52, 0.47),
                       cremaLight: C(0.76, 0.51, 0.27), cremaMid: C(0.56, 0.33, 0.16), cremaDark: C(0.30, 0.16, 0.08),
                       milkCenter: milkDark, milkEdge: C(0.91, 0.865, 0.80),
                       shadow: C(0, 0, 0, 0.55))
    case .tinted:
        // Grayscale on black; the system maps luminance to the tint. Heart brightest.
        return Palette(bgTop: G(0.0), bgBottom: G(0.0),
                       ceramic: G(0.56), ceramicShade: G(0.42), wall: G(0.36),
                       cremaLight: G(0.30), cremaMid: G(0.20), cremaDark: G(0.10),
                       milkCenter: G(1.0), milkEdge: G(0.93),
                       shadow: C(0, 0, 0, 0.6))
    }
}

// MARK: - Drawing helpers (y-down coordinates; the context is flipped)

func circlePath(_ c: CGPoint, _ r: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r), transform: nil)
}

func gradient(_ stops: [(CGColor, CGFloat)]) -> CGGradient {
    CGGradient(colorsSpace: sRGB, colors: stops.map { $0.0 } as CFArray, locations: stops.map { $0.1 })!
}

/// Shadow offsets are in device space (y up), so a positive `down` casts the shadow downward.
func setShadow(_ ctx: CGContext, down: CGFloat, blur: CGFloat, color: CGColor) {
    ctx.setShadow(offset: CGSize(width: 0, height: -down), blur: blur, color: color)
}

func fillBackground(_ ctx: CGContext, _ S: CGFloat, _ p: Palette) {
    ctx.drawLinearGradient(gradient([(p.bgTop, 0), (p.bgBottom, 1)]),
                           start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: S), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

// MARK: - The poured heart
//
// A latte-art heart is milk, not a glyph: two lobes and a body that flow together. It is
// built like a metaball: hard shapes are blurred and re-thresholded, which gives a soft
// notch, round lobes, a rounded tip and naturally anti-aliased edges. Blurring that mask
// again gives the darker crema ring around the milk and the soft milk core.

/// An 8-bit grayscale plane, row 0 at the top.
struct Plane {
    let w: Int, h: Int
    var px: [UInt8]

    init(w: Int, h: Int, draw: (CGContext) -> Void) {
        self.w = w; self.h = h
        px = [UInt8](repeating: 0, count: w * h)
        px.withUnsafeMutableBytes { buf in
            let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
            ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: 1, y: -1)
            ctx.setFillColor(gray: 1, alpha: 1)
            draw(ctx)
        }
    }

    /// Gaussian-ish blur: three box passes.
    func blurred(sigma: CGFloat) -> Plane {
        var out = self
        var box = Int((sqrt(4 * sigma * sigma + 1)).rounded())
        if box % 2 == 0 { box += 1 }
        let r = box / 2
        var tmp = [Int](repeating: 0, count: w * h)
        for _ in 0..<3 {
            // Horizontal.
            for y in 0..<h {
                var acc = 0
                let row = y * w
                for x in -r...r { acc += Int(out.px[row + min(max(x, 0), w - 1)]) }
                for x in 0..<w {
                    tmp[row + x] = acc
                    acc += Int(out.px[row + min(x + r + 1, w - 1)]) - Int(out.px[row + max(x - r, 0)])
                }
            }
            for i in 0..<(w * h) { out.px[i] = UInt8(tmp[i] / box) }
            // Vertical.
            for x in 0..<w {
                var acc = 0
                for y in -r...r { acc += Int(out.px[min(max(y, 0), h - 1) * w + x]) }
                for y in 0..<h {
                    tmp[y * w + x] = acc
                    acc += Int(out.px[min(y + r + 1, h - 1) * w + x]) - Int(out.px[max(y - r, 0) * w + x])
                }
            }
            for i in 0..<(w * h) { out.px[i] = UInt8(tmp[i] / box) }
        }
        return out
    }

    /// Smoothstep between lo and hi (0...1).
    func threshold(_ lo: Double, _ hi: Double) -> Plane {
        var out = self
        var lut = [UInt8](repeating: 0, count: 256)
        for v in 0..<256 {
            let t = min(max((Double(v) / 255 - lo) / (hi - lo), 0), 1)
            lut[v] = UInt8((t * t * (3 - 2 * t) * 255).rounded())
        }
        for i in 0..<(w * h) { out.px[i] = lut[Int(px[i])] }
        return out
    }

    var image: CGImage {
        let data = Data(px) as CFData
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: w,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                       provider: CGDataProvider(data: data)!, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    }
}

/// Paint `color` through a grayscale mask covering the whole (flipped) canvas.
func paint(_ ctx: CGContext, through mask: Plane, _ color: CGColor) {
    let r = CGRect(x: 0, y: 0, width: mask.w, height: mask.h)
    ctx.saveGState()
    // The context is y-down; masks are drawn upright, so flip just for the clip.
    ctx.translateBy(x: 0, y: r.height); ctx.scaleBy(x: 1, y: -1)
    ctx.clip(to: r, mask: mask.image)
    ctx.translateBy(x: 0, y: r.height); ctx.scaleBy(x: 1, y: -1)
    ctx.setFillColor(color); ctx.fill(r)
    ctx.restoreGState()
}

/// The hard shapes the milk flows from, in unit space (half-width ~1, notch up, tip down).
func heartSeed(_ g: CGContext, center: CGPoint, k: CGFloat, tilt: CGFloat) {
    g.translateBy(x: center.x, y: center.y); g.rotate(by: tilt); g.scaleBy(x: k, y: k)
    // Lobes: the left one a touch smaller, as a real pour rarely lands dead centre.
    let lobes: [(c: CGPoint, r: CGFloat)] = [(CGPoint(x: 0.49, y: -0.36), 0.52), (CGPoint(x: -0.47, y: -0.34), 0.50)]
    for l in lobes { g.fillEllipse(in: CGRect(x: l.c.x - l.r, y: l.c.y - l.r, width: 2 * l.r, height: 2 * l.r)) }
    // Body: flanks run from the tip tangent to each lobe, bowed out a little like poured milk.
    let tip = CGPoint(x: 0.0, y: 1.10)
    func tangent(_ c: CGPoint, _ r: CGFloat, outward sign: CGFloat) -> CGPoint {
        let dx = tip.x - c.x, dy = tip.y - c.y, d = sqrt(dx * dx + dy * dy)
        let base = atan2(dy, dx), off = acos(r / d)
        let a = base + sign * off
        return CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
    }
    let pr = tangent(lobes[0].c, lobes[0].r, outward: -1)
    let pl = tangent(lobes[1].c, lobes[1].r, outward: 1)
    func bow(_ a: CGPoint, _ b: CGPoint, _ amount: CGFloat, _ side: CGFloat) -> CGPoint {
        let m = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        let dx = b.x - a.x, dy = b.y - a.y, len = sqrt(dx * dx + dy * dy)
        return CGPoint(x: m.x + side * -dy / len * amount, y: m.y + side * dx / len * amount)
    }
    let body = CGMutablePath()
    body.move(to: lobes[1].c)
    body.addLine(to: lobes[0].c)
    body.addLine(to: pr)
    body.addQuadCurve(to: tip, control: bow(pr, tip, 0.10, -1))
    body.addQuadCurve(to: pl, control: bow(tip, pl, 0.10, -1))
    body.closeSubpath()
    g.addPath(body); g.fillPath()
}

func drawHeart(_ ctx: CGContext, center: CGPoint, scale k: CGFloat, p: Palette) {
    let n = ctx.width
    let seed = Plane(w: n, h: n) { heartSeed($0, center: center, k: k, tilt: -0.04) }
    // Blur + re-threshold: the flow. Band ~0.06 keeps the edge ~1.5 px wide at 1024.
    let heart = seed.blurred(sigma: k * 0.05).threshold(0.47, 0.53)
    let ring = heart.blurred(sigma: k * 0.045)
    let core = heart.blurred(sigma: k * 0.10).threshold(0.5, 1.0)
    // Milk pushes the crema aside, leaving a darker brown edge.
    paint(ctx, through: ring, withAlpha(p.cremaDark, 0.6))
    paint(ctx, through: heart, p.milkEdge)
    paint(ctx, through: core, p.milkCenter)
}

struct CupSpec {
    var center: CGPoint
    var cupR: CGFloat
    var innerR: CGFloat
    var saucerR: CGFloat?
    var handle: Bool
    var heartScale: CGFloat   // relative to innerR
}

func drawCup(_ ctx: CGContext, _ s: CupSpec, _ p: Palette) {
    let c = s.center
    let u = s.cupR // proportions below follow EspressoCupView (cup r = 0.32 side)
    if let sr = s.saucerR {
        ctx.saveGState()
        setShadow(ctx, down: u * 0.035, blur: u * 0.11, color: p.shadow)
        ctx.addPath(circlePath(c, sr)); ctx.setFillColor(p.ceramic); ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState()
        ctx.addPath(circlePath(c, sr * 0.855)); ctx.setStrokeColor(withAlpha(p.ceramicShade, 0.6))
        ctx.setLineWidth(u * 0.018); ctx.strokePath()
        ctx.restoreGState()
    }
    if s.handle {
        let h = CGRect(x: c.x + u * 0.90, y: c.y - u * 0.13, width: u * 0.47, height: u * 0.26)
        ctx.saveGState()
        setShadow(ctx, down: u * 0.02, blur: u * 0.06, color: p.shadow)
        ctx.addPath(CGPath(roundedRect: h, cornerWidth: h.height / 2, cornerHeight: h.height / 2, transform: nil))
        ctx.setFillColor(p.ceramic); ctx.fillPath()
        ctx.restoreGState()
    }
    // Cup body.
    ctx.saveGState()
    setShadow(ctx, down: u * 0.04, blur: u * 0.10, color: p.shadow)
    ctx.addPath(circlePath(c, u)); ctx.setFillColor(p.ceramic); ctx.fillPath()
    ctx.restoreGState()
    // Glazed ceramic: light from the top left, a soft fall-off toward the bottom right.
    ctx.saveGState()
    ctx.addPath(circlePath(c, u)); ctx.clip()
    ctx.drawLinearGradient(gradient([(withAlpha(p.ceramicShade, 0), 0.35), (withAlpha(p.ceramicShade, 0.55), 1)]),
                           start: CGPoint(x: c.x - u * 0.7, y: c.y - u * 0.7), end: CGPoint(x: c.x + u * 0.7, y: c.y + u * 0.7),
                           options: [.drawsAfterEndLocation])
    ctx.restoreGState()
    drawCremaWell(ctx, center: c, innerR: s.innerR, rimWidth: u * 0.025, p: p)
    drawHeart(ctx, center: CGPoint(x: c.x, y: c.y - s.innerR * 0.02), scale: s.innerR * s.heartScale, p: p)
}

/// Inner wall + crema surface + rim line + a soft inner shadow under the lip.
func drawCremaWell(_ ctx: CGContext, center c: CGPoint, innerR r: CGFloat, rimWidth: CGFloat, p: Palette) {
    let inner = circlePath(c, r)
    ctx.saveGState()
    ctx.addPath(inner); ctx.clip()
    let hc = CGPoint(x: c.x - r * 0.15, y: c.y - r * 0.18)
    ctx.drawRadialGradient(gradient([(p.cremaLight, 0), (p.cremaMid, 0.62), (p.cremaDark, 1)]),
                           startCenter: hc, startRadius: 0, endCenter: hc, endRadius: r * 1.1,
                           options: [.drawsAfterEndLocation])
    // Lip shadow on the liquid.
    ctx.drawRadialGradient(gradient([(withAlpha(p.cremaDark, 0), 0.86), (withAlpha(p.cremaDark, 0.45), 1)]),
                           startCenter: c, startRadius: 0, endCenter: c, endRadius: r,
                           options: [])
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(inner); ctx.setStrokeColor(p.ceramicShade); ctx.setLineWidth(rimWidth); ctx.strokePath()
    ctx.restoreGState()
}

// MARK: - Concepts

struct Concept {
    let id: String
    let title: String
    let draw: (CGContext, CGFloat, Look) -> Void
}

/// 1. "Saucer": the Home screen cup, saucer and all, on warm milk paper.
let saucer = Concept(id: "1-saucer", title: "1 · Saucer (Home cup on milk paper)") { ctx, S, look in
    var p = basePalette(look)
    if look == .light { p.bgTop = C(0.945, 0.915, 0.875); p.bgBottom = C(0.900, 0.855, 0.795) }
    fillBackground(ctx, S, p)
    // Shift left so cup + handle are optically centred (the saucer stays a circle around the cup).
    let c = CGPoint(x: S * 0.5, y: S * 0.5)
    drawCup(ctx, CupSpec(center: c, cupR: S * 0.30, innerR: S * 0.253, saucerR: S * 0.43, handle: true, heartScale: 0.62), p)
}

/// 2. "Espresso tile": the cup alone, larger, on an espresso-brown ground.
let espresso = Concept(id: "2-espresso", title: "2 · Espresso tile (cup on espresso)") { ctx, S, look in
    var p = basePalette(look)
    switch look {
    case .light: p.bgTop = C(0.300, 0.190, 0.122); p.bgBottom = C(0.200, 0.120, 0.075)
    case .dark: p.bgTop = C(0.135, 0.098, 0.080); p.bgBottom = C(0.075, 0.055, 0.045)
    case .tinted: break
    }
    p.shadow = C(0, 0, 0, look == .light ? 0.45 : 0.6)
    fillBackground(ctx, S, p)
    let cupR = S * 0.34
    let c = CGPoint(x: S * 0.5 - cupR * 0.18, y: S * 0.5)
    drawCup(ctx, CupSpec(center: c, cupR: cupR, innerR: cupR * 0.84, saucerR: nil, handle: true, heartScale: 0.62), p)
}

/// 3. "Crema": the tile is the cup's inside; the lip frames the corners, the heart fills it.
let crema = Concept(id: "3-crema", title: "3 · Crema (inside the cup)") { ctx, S, look in
    let p = basePalette(look)
    // The ceramic is the background layer.
    // Dark mode gets a dark stoneware cup so the big rim area stays subdued.
    let rimTop: CGColor, rimBottom: CGColor
    switch look {
    case .light: rimTop = p.ceramic; rimBottom = p.ceramicShade
    case .dark: rimTop = C(0.24, 0.19, 0.165); rimBottom = C(0.13, 0.10, 0.085)
    case .tinted: rimTop = G(0.42); rimBottom = G(0.30)
    }
    ctx.drawLinearGradient(gradient([(rimTop, 0), (rimBottom, 1)]),
                           start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: S), options: [])
    let c = CGPoint(x: S / 2, y: S / 2)
    let r = S * 0.405
    // Lip shadow onto the inner wall, then the liquid.
    ctx.saveGState()
    setShadow(ctx, down: S * 0.006, blur: S * 0.03, color: withAlpha(p.shadow, 0.5))
    ctx.addPath(circlePath(c, r)); ctx.setFillColor(p.cremaDark); ctx.fillPath()
    ctx.restoreGState()
    var wellP = p
    if look == .dark { wellP.ceramicShade = C(0.30, 0.24, 0.20) }
    drawCremaWell(ctx, center: c, innerR: r, rimWidth: S * 0.008, p: wellP)
    drawHeart(ctx, center: CGPoint(x: c.x, y: c.y - r * 0.02), scale: r * 0.58, p: p)
}

let concepts = [saucer, espresso, crema]

// MARK: - Bitmap plumbing

func makeContext(_ w: Int, _ h: Int, opaque: Bool) -> CGContext {
    let info = opaque ? CGImageAlphaInfo.noneSkipLast.rawValue : CGImageAlphaInfo.premultipliedLast.rawValue
    let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: sRGB, bitmapInfo: info)!
    ctx.setShouldAntialias(true); ctx.setAllowsAntialiasing(true)
    ctx.interpolationQuality = .high
    return ctx
}

func flip(_ ctx: CGContext, _ h: CGFloat) { ctx.translateBy(x: 0, y: h); ctx.scaleBy(x: 1, y: -1) }

func render(_ concept: Concept, _ look: Look, size: Int = 1024) -> CGImage {
    let ctx = makeContext(size, size, opaque: true)
    flip(ctx, CGFloat(size))
    concept.draw(ctx, CGFloat(size), look)
    return ctx.makeImage()!
}

func savePNG(_ img: CGImage, _ path: String) {
    let url = URL(fileURLWithPath: path) as CFURL
    let dest = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil)
    precondition(CGImageDestinationFinalize(dest), "write failed: \(path)")
}

func resample(_ img: CGImage, _ px: Int) -> CGImage {
    let ctx = makeContext(px, px, opaque: true)
    ctx.interpolationQuality = .high
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: px, height: px))
    return ctx.makeImage()!
}

/// What the tinted appearance roughly looks like: luminance × tint over black.
func simulateTint(_ img: CGImage, _ tint: CGColor) -> CGImage {
    let w = img.width
    let ctx = makeContext(w, w, opaque: true)
    let r = CGRect(x: 0, y: 0, width: w, height: w)
    ctx.draw(img, in: r)
    ctx.setBlendMode(.multiply); ctx.setFillColor(tint); ctx.fill(r)
    return ctx.makeImage()!
}

// MARK: - Sheets (y-down after flip)

func iconMask(_ r: CGRect) -> CGPath {
    // Close to the iOS continuous-corner squircle (radius ≈ 22.4% of the side).
    CGPath(roundedRect: r, cornerWidth: r.width * 0.2237, cornerHeight: r.width * 0.2237, transform: nil)
}

func drawIcon(_ ctx: CGContext, _ img: CGImage, _ r: CGRect) {
    ctx.saveGState()
    ctx.addPath(iconMask(r)); ctx.clip()
    // Images draw upside down in a flipped context; undo locally.
    ctx.translateBy(x: r.minX, y: r.maxY); ctx.scaleBy(x: 1, y: -1)
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: r.width, height: r.height))
    ctx.restoreGState()
}

func label(_ ctx: CGContext, _ text: String, at p: CGPoint, size: CGFloat, color: CGColor) {
    let font = CTFontCreateWithName("Helvetica Neue" as CFString, size, nil)
    let attr = NSAttributedString(string: text, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
    ])
    let line = CTLineCreateWithAttributedString(attr)
    ctx.saveGState()
    ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
    ctx.textPosition = p
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

let tint = C(1.0, 0.70, 0.35)
let wallpaperFor: [Look: (CGColor, CGColor)] = [
    .light: (C(0.80, 0.85, 0.93), C(0.93, 0.86, 0.80)),
    .dark: (C(0.06, 0.07, 0.10), C(0.16, 0.12, 0.12)),
    .tinted: (C(0.10, 0.06, 0.02), C(0.20, 0.12, 0.05)),
]

func conceptSheet(_ concept: Concept, _ imgs: [Look: CGImage]) -> CGImage {
    let colW: CGFloat = 400, W = colW * 3, H: CGFloat = 640
    let ctx = makeContext(Int(W), Int(H), opaque: true)
    flip(ctx, H)
    for (i, look) in Look.allCases.enumerated() {
        let x0 = CGFloat(i) * colW
        let (a, b) = wallpaperFor[look]!
        ctx.saveGState()
        ctx.clip(to: CGRect(x: x0, y: 0, width: colW, height: H))
        ctx.drawLinearGradient(gradient([(a, 0), (b, 1)]), start: CGPoint(x: x0, y: 0), end: CGPoint(x: x0 + colW, y: H), options: [])
        ctx.restoreGState()
        let text = look == .light ? G(0.15) : G(0.9)
        label(ctx, look.rawValue.capitalized + (look == .tinted ? "  (raw grayscale above, simulated tint below)" : ""),
              at: CGPoint(x: x0 + 24, y: 34), size: look == .tinted ? 13 : 18, color: text)
        let big = imgs[look]!
        drawIcon(ctx, big, CGRect(x: x0 + 40, y: 52, width: 320, height: 320))
        let shown = look == .tinted ? simulateTint(big, tint) : big
        let s120 = resample(shown, 120), s58 = resample(shown, 58), s40 = resample(shown, 40)
        drawIcon(ctx, s120, CGRect(x: x0 + 40, y: 420, width: 120, height: 120))
        drawIcon(ctx, s58, CGRect(x: x0 + 190, y: 451, width: 58, height: 58))
        drawIcon(ctx, s40, CGRect(x: x0 + 280, y: 460, width: 40, height: 40))
        label(ctx, "120 px (60pt@2x)", at: CGPoint(x: x0 + 40, y: 570), size: 12, color: text)
        label(ctx, "58 px (29pt@2x)", at: CGPoint(x: x0 + 175, y: 570), size: 12, color: text)
        label(ctx, "40 px", at: CGPoint(x: x0 + 283, y: 570), size: 12, color: text)
    }
    label(ctx, concept.title, at: CGPoint(x: 24, y: H - 22), size: 16, color: G(0.5))
    return ctx.makeImage()!
}

func comparisonSheet(_ all: [(Concept, [Look: CGImage])]) -> CGImage {
    let rowH: CGFloat = 300, W: CGFloat = 1500, H = rowH * CGFloat(all.count) + 20
    let ctx = makeContext(Int(W), Int(H), opaque: true)
    flip(ctx, H)
    // Left half light wallpaper, right half dark wallpaper.
    ctx.setFillColor(C(0.90, 0.89, 0.88)); ctx.fill(CGRect(x: 0, y: 0, width: 760, height: H))
    ctx.setFillColor(C(0.08, 0.08, 0.09)); ctx.fill(CGRect(x: 760, y: 0, width: W - 760, height: H))
    for (row, (concept, imgs)) in all.enumerated() {
        let y0 = CGFloat(row) * rowH + 20
        label(ctx, concept.title, at: CGPoint(x: 24, y: y0 + 16), size: 16, color: G(0.2))
        let light = imgs[.light]!, dark = imgs[.dark]!, tinted = simulateTint(imgs[.tinted]!, tint)
        drawIcon(ctx, light, CGRect(x: 24, y: y0 + 32, width: 240, height: 240))
        drawIcon(ctx, resample(light, 120), CGRect(x: 300, y: y0 + 92, width: 120, height: 120))
        drawIcon(ctx, resample(light, 58), CGRect(x: 450, y: y0 + 123, width: 58, height: 58))
        drawIcon(ctx, resample(light, 40), CGRect(x: 530, y: y0 + 132, width: 40, height: 40))
        drawIcon(ctx, resample(light, 29), CGRect(x: 600, y: y0 + 138, width: 29, height: 29))
        drawIcon(ctx, dark, CGRect(x: 784, y: y0 + 32, width: 240, height: 240))
        drawIcon(ctx, resample(dark, 120), CGRect(x: 1050, y: y0 + 32, width: 120, height: 120))
        drawIcon(ctx, resample(dark, 58), CGRect(x: 1190, y: y0 + 63, width: 58, height: 58))
        drawIcon(ctx, resample(tinted, 120), CGRect(x: 1050, y: y0 + 160, width: 120, height: 120))
        drawIcon(ctx, resample(tinted, 58), CGRect(x: 1190, y: y0 + 191, width: 58, height: 58))
        drawIcon(ctx, resample(dark, 29), CGRect(x: 1280, y: y0 + 78, width: 29, height: 29))
        drawIcon(ctx, resample(tinted, 29), CGRect(x: 1280, y: y0 + 206, width: 29, height: 29))
    }
    return ctx.makeImage()!
}

// MARK: - Main

try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)
var all: [(Concept, [Look: CGImage])] = []
for concept in concepts {
    var imgs: [Look: CGImage] = [:]
    for look in Look.allCases {
        let img = render(concept, look)
        imgs[look] = img
        savePNG(img, "\(outDir)/\(concept.id)-\(look.rawValue).png")
    }
    savePNG(conceptSheet(concept, imgs), "\(outDir)/sheet-\(concept.id).png")
    all.append((concept, imgs))
}
savePNG(comparisonSheet(all), "\(outDir)/sheet-comparison.png")
print("wrote to \(outDir)")
