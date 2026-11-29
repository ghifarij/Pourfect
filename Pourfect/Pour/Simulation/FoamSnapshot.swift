//
//  FoamSnapshot.swift
//  Pourfect
//
//  CPU copy of the material field at the end of a pour, for pattern recognition.
//  Plain value type: no Metal, unit-testable.
//
//  Layout: row-major, `width` columns × `height` rows. Row 0 is the bottom of the cup
//  (cup-space y = -1), column 0 is the left edge (x = -1). The grid covers cup space
//  [-1, 1]², so the rim is the inscribed circle.
//

import simd

nonisolated struct FoamSnapshot: Sendable, Equatable {
    let width: Int
    let height: Int
    /// F: microfoam thickness. ~1 = fully opaque white, 0 = none.
    var foam: [Float]
    /// C: crema concentration. 1 = fresh crema, < 1 broken/diluted, > 1 compressed (darker ring).
    var crema: [Float]
    /// M: milk mixed under the surface. 0 = espresso canvas, 1 = fully milky canvas.
    var milk: [Float]

    init(width: Int, height: Int, foam: [Float], crema: [Float], milk: [Float]) {
        precondition(width > 0 && height > 0)
        precondition(foam.count == width * height && crema.count == foam.count && milk.count == foam.count)
        self.width = width
        self.height = height
        self.foam = foam
        self.crema = crema
        self.milk = milk
    }

    /// Builds a snapshot from interleaved RGBA half floats (R = F, G = C, B = M, A = age),
    /// as blitted from the GPU material texture.
    init(width: Int, height: Int, halfRGBA: [UInt16]) {
        precondition(halfRGBA.count == width * height * 4)
        let count = width * height
        var f = [Float](repeating: 0, count: count)
        var c = [Float](repeating: 0, count: count)
        var m = [Float](repeating: 0, count: count)
        for i in 0..<count {
            f[i] = Self.float(fromHalf: halfRGBA[i * 4])
            c[i] = Self.float(fromHalf: halfRGBA[i * 4 + 1])
            m[i] = Self.float(fromHalf: halfRGBA[i * 4 + 2])
        }
        self.init(width: width, height: height, foam: f, crema: c, milk: m)
    }

    func index(column: Int, row: Int) -> Int { row * width + column }

    /// Cup-space centre of a texel.
    func cupPoint(column: Int, row: Int) -> SIMD2<Float> {
        SIMD2(
            (Float(column) + 0.5) / Float(width) * 2 - 1,
            (Float(row) + 0.5) / Float(height) * 2 - 1
        )
    }

    /// Bilinear sample of a channel at a cup-space point (clamped to the grid).
    func sample(_ channel: KeyPath<FoamSnapshot, [Float]>, at p: SIMD2<Float>) -> Float {
        let values = self[keyPath: channel]
        let x = min(max((p.x + 1) / 2 * Float(width) - 0.5, 0), Float(width - 1))
        let y = min(max((p.y + 1) / 2 * Float(height) - 0.5, 0), Float(height - 1))
        let x0 = Int(x), y0 = Int(y)
        let x1 = min(x0 + 1, width - 1), y1 = min(y0 + 1, height - 1)
        let tx = x - Float(x0), ty = y - Float(y0)
        let a = values[index(column: x0, row: y0)] * (1 - tx) + values[index(column: x1, row: y0)] * tx
        let b = values[index(column: x0, row: y1)] * (1 - tx) + values[index(column: x1, row: y1)] * tx
        return a * (1 - ty) + b * ty
    }

    func foam(at p: SIMD2<Float>) -> Float { sample(\.foam, at: p) }

    /// Fraction of the cup disk (|p| < radius) whose foam is at least `threshold`.
    func foamCoverage(threshold: Float = 0.5, withinRadius radius: Float = 1) -> Float {
        var inside = 0, covered = 0
        for row in 0..<height {
            for column in 0..<width {
                let p = cupPoint(column: column, row: row)
                guard simd_length_squared(p) < radius * radius else { continue }
                inside += 1
                if foam[index(column: column, row: row)] >= threshold { covered += 1 }
            }
        }
        return inside > 0 ? Float(covered) / Float(inside) : 0
    }

    /// Cup-space centroid of texels with foam ≥ threshold, or nil when there are none.
    func foamCentroid(threshold: Float = 0.5) -> SIMD2<Float>? {
        var sum = SIMD2<Float>.zero
        var count = 0
        for row in 0..<height {
            for column in 0..<width where foam[index(column: column, row: row)] >= threshold {
                sum += cupPoint(column: column, row: row)
                count += 1
            }
        }
        return count > 0 ? sum / Float(count) : nil
    }

    /// Box-filtered copy at 1/factor resolution (factor must divide width and height).
    func downsampled(by factor: Int) -> FoamSnapshot {
        precondition(factor > 0 && width % factor == 0 && height % factor == 0)
        let w = width / factor, h = height / factor
        func reduce(_ values: [Float]) -> [Float] {
            var out = [Float](repeating: 0, count: w * h)
            let norm = 1 / Float(factor * factor)
            for row in 0..<h {
                for column in 0..<w {
                    var s: Float = 0
                    for dy in 0..<factor {
                        for dx in 0..<factor {
                            s += values[(row * factor + dy) * width + column * factor + dx]
                        }
                    }
                    out[row * w + column] = s * norm
                }
            }
            return out
        }
        return FoamSnapshot(width: w, height: h, foam: reduce(foam), crema: reduce(crema), milk: reduce(milk))
    }

    /// IEEE 754 binary16 → Float. Portable (no reliance on the `Float16` type).
    static func float(fromHalf bits: UInt16) -> Float {
        let sign = UInt32(bits & 0x8000) << 16
        let exponent = UInt32(bits >> 10) & 0x1F
        let mantissa = UInt32(bits & 0x03FF)
        let result: UInt32
        if exponent == 0 {
            if mantissa == 0 {
                result = sign
            } else {
                // Subnormal: normalise.
                var e: UInt32 = 127 - 15 + 1
                var m = mantissa
                while m & 0x0400 == 0 { m <<= 1; e -= 1 }
                result = sign | (e << 23) | ((m & 0x03FF) << 13)
            }
        } else if exponent == 0x1F {
            result = sign | 0x7F80_0000 | (mantissa << 13)
        } else {
            result = sign | ((exponent + 127 - 15) << 23) | (mantissa << 13)
        }
        return Float(bitPattern: result)
    }
}
