//
//  TemplateMatcher.swift
//  Pourfect
//
//  Fits a canonical template to the foam field under a similarity transform and reports the
//  soft intersection-over-union at the best fit. The search starts from moment alignment
//  (centroids matched, scale from the area ratio) and then tries a modest range around it:
//  rotation ±24°, scale ±12%, offset ±0.06 cup radii, and a mirror image where allowed.
//

import simd

nonisolated struct TemplateFit: Sendable, Equatable {
    var pattern: Pattern
    /// Soft IoU at the best transform, 0…1.
    var overlap: Float
    /// Rotation of the template (radians, counter-clockwise).
    var rotation: Float
    var scale: Float
    var offset: SIMD2<Float>
    var mirrored: Bool
}

nonisolated enum TemplateMatcher {
    static let rotations: [Float] = stride(from: -24, through: 24, by: 6).map { Float($0) * .pi / 180 }
    static let scales: [Float] = [0.88, 0.94, 1, 1.06, 1.12]
    static let offsets: [Float] = [-0.06, 0, 0.06]

    /// Best fit of `template` to `field`, whose white texels have `artCentroid` and `artArea`.
    static func fit(_ template: PatternTemplate, to field: FoamField,
                    artCentroid: SIMD2<Float>, artArea: Float) -> TemplateFit {
        let baseScale = (artArea / max(template.area, 1e-4)).squareRoot()
        let art = artBounds(field)
        var best = TemplateFit(pattern: template.pattern, overlap: -1, rotation: 0, scale: baseScale,
                               offset: artCentroid, mirrored: false)
        let mirrors = template.allowsMirror ? [false, true] : [false]

        // Coarse: rotation × scale at the moment-aligned offset.
        var candidates: [(Float, Float, Bool)] = []
        for mirrored in mirrors {
            for rotation in rotations {
                for k in scales {
                    candidates.append((rotation, baseScale * k, mirrored))
                }
            }
        }
        var coarse: [(TemplateFit)] = []
        for (rotation, scale, mirrored) in candidates {
            let offset = alignedOffset(template: template, artCentroid: artCentroid,
                                       rotation: rotation, scale: scale, mirrored: mirrored)
            let o = overlap(template, field, rotation: rotation, scale: scale, offset: offset, mirrored: mirrored, art: art)
            coarse.append(TemplateFit(pattern: template.pattern, overlap: o, rotation: rotation, scale: scale,
                                      offset: offset, mirrored: mirrored))
        }
        // Fine: offsets around the best few.
        coarse.sort { $0.overlap > $1.overlap }
        for seed in coarse.prefix(3) {
            for dy in offsets {
                for dx in offsets {
                    let offset = seed.offset + SIMD2(dx, dy)
                    let o = (dx == 0 && dy == 0) ? seed.overlap
                        : overlap(template, field, rotation: seed.rotation, scale: seed.scale, offset: offset,
                                  mirrored: seed.mirrored, art: art)
                    if o > best.overlap {
                        best = TemplateFit(pattern: template.pattern, overlap: o, rotation: seed.rotation,
                                           scale: seed.scale, offset: offset, mirrored: seed.mirrored)
                    }
                }
            }
        }
        return best
    }

    /// Offset that puts the transformed template centroid on the art centroid.
    static func alignedOffset(template: PatternTemplate, artCentroid: SIMD2<Float>,
                              rotation: Float, scale: Float, mirrored: Bool) -> SIMD2<Float> {
        var c = template.centroid
        if mirrored { c.x = -c.x }
        return artCentroid - scale * rotate(c, by: rotation)
    }

    /// Texel bounds (inclusive column/row ranges) of the white in a field.
    struct Bounds: Sendable {
        var columns: ClosedRange<Int>
        var rows: ClosedRange<Int>
    }

    static func artBounds(_ field: FoamField) -> Bounds? {
        let n = field.n
        var c0 = n, c1 = -1, r0 = n, r1 = -1
        for row in 0..<n {
            for column in 0..<n where field.white[row * n + column] > 0 {
                c0 = min(c0, column); c1 = max(c1, column)
                r0 = min(r0, row); r1 = max(r1, row)
            }
        }
        return c1 >= 0 ? Bounds(columns: c0...c1, rows: r0...r1) : nil
    }

    /// Soft IoU of the field and the template placed by (rotation, scale, offset). Only the
    /// texels inside the art's bounds or the placed template's bounds can contribute.
    static func overlap(_ template: PatternTemplate, _ field: FoamField,
                        rotation: Float, scale: Float, offset: SIMD2<Float>, mirrored: Bool,
                        art: Bounds? = nil) -> Float {
        let n = field.n
        let cosR = cos(-rotation), sinR = sin(-rotation)
        let inverseScale = 1 / scale
        var intersection: Float = 0
        var union: Float = 0

        // Placed template bounds in texels.
        var lower = SIMD2<Float>(repeating: .greatestFiniteMagnitude)
        var upper = SIMD2<Float>(repeating: -.greatestFiniteMagnitude)
        for corner in [template.lower, template.upper, SIMD2(template.lower.x, template.upper.y), SIMD2(template.upper.x, template.lower.y)] {
            var q = corner
            if mirrored { q.x = -q.x }
            let p = offset + scale * rotate(q, by: rotation)
            lower = simd_min(lower, p)
            upper = simd_max(upper, p)
        }
        func texel(_ v: Float) -> Int { Int(((v + 1) / 2 * Float(n)).rounded(.down)) }
        var c0 = max(texel(lower.x), 0), c1 = min(texel(upper.x), n - 1)
        var r0 = max(texel(lower.y), 0), r1 = min(texel(upper.y), n - 1)
        if let art {
            c0 = min(c0, art.columns.lowerBound); c1 = max(c1, art.columns.upperBound)
            r0 = min(r0, art.rows.lowerBound); r1 = max(r1, art.rows.upperBound)
        } else {
            c0 = 0; c1 = n - 1; r0 = 0; r1 = n - 1
        }
        guard c0 <= c1, r0 <= r1 else { return 0 }

        // Scalar arithmetic and raw buffers: this loop runs ~70 times per template, and must
        // stay quick in unoptimised (Debug/test) builds too.
        let ox = offset.x, oy = offset.y
        let flip: Float = mirrored ? -1 : 1
        let tn = PatternTemplate.resolution
        let tScale = 0.5 * Float(tn)
        let step = 2 / Float(n)
        field.white.withUnsafeBufferPointer { white in
            template.mask.withUnsafeBufferPointer { mask in
                var row = r0
                while row <= r1 {
                    let dy = (Float(row) + 0.5) * step - 1 - oy
                    var column = c0
                    while column <= c1 {
                        let dx = (Float(column) + 0.5) * step - 1 - ox
                        let qx = (cosR * dx - sinR * dy) * inverseScale * flip
                        let qy = (sinR * dx + cosR * dy) * inverseScale
                        let tx = Int((qx + 1) * tScale), ty = Int((qy + 1) * tScale)
                        let t: Float = (qx > -1 && qy > -1 && tx < tn && ty < tn) ? mask[ty * tn + tx] : 0
                        let w = white[row * n + column]
                        if t > w {
                            intersection += w
                            union += t
                        } else {
                            intersection += t
                            union += w
                        }
                        column += 1
                    }
                    row += 1
                }
            }
        }
        return union > 0 ? intersection / union : 0
    }

    /// Renders a template into a field-sized whiteness grid (for tests and previews).
    static func render(_ template: PatternTemplate, n: Int = FoamField.resolution, rotation: Float = 0,
                       scale: Float = 1, offset: SIMD2<Float> = .zero, mirrored: Bool = false) -> [Float] {
        var out = [Float](repeating: 0, count: n * n)
        let cosR = cos(-rotation), sinR = sin(-rotation)
        for row in 0..<n {
            let py = (Float(row) + 0.5) / Float(n) * 2 - 1
            for column in 0..<n {
                let px = (Float(column) + 0.5) / Float(n) * 2 - 1
                let dx = px - offset.x, dy = py - offset.y
                var qx = (cosR * dx - sinR * dy) / scale
                let qy = (sinR * dx + cosR * dy) / scale
                if mirrored { qx = -qx }
                out[row * n + column] = template.value(at: SIMD2(qx, qy))
            }
        }
        return out
    }

    @inline(__always)
    static func rotate(_ v: SIMD2<Float>, by angle: Float) -> SIMD2<Float> {
        let c = cos(angle), s = sin(angle)
        return SIMD2(c * v.x - s * v.y, s * v.x + c * v.y)
    }
}
