//
//  FoamField.swift
//  Pourfect
//
//  The final foam field normalised for recognition: a fixed 64² grid over cup space
//  [-1, 1]² (row 0 = bottom, −y), whatever the device's material resolution was. `white` is
//  the visible whiteness of the foam (the renderer's opacity 1 − e^(−k·F)), so recognition
//  sees what the user sees. The cup wall band is cleared.
//

import simd

nonisolated struct FoamField: Sendable, Equatable {
    static let resolution = 64
    /// Texels beyond this radius (the wall band) are ignored.
    static let rimRadius: Float = 0.95
    /// Whiteness at or above this counts as "white" in masks.
    static let whiteThreshold: Float = 0.5

    let n: Int
    /// Visible whiteness 0…1.
    var white: [Float]
    /// Milk mixed into the canvas 0…1 (the surface under and around the art).
    var milk: [Float]

    init(n: Int, white: [Float], milk: [Float]) {
        precondition(white.count == n * n && milk.count == n * n)
        self.n = n
        self.white = white
        self.milk = milk
        clearRim()
    }

    /// Resamples any snapshot to `resolution`² (box filter when it divides evenly, else
    /// 2×2-supersampled bilinear), then converts foam thickness to whiteness.
    init(snapshot s: FoamSnapshot, resolution: Int = FoamField.resolution,
         foamOpacity: Float = SimulationTuning.standard.foamOpacity) {
        let n = resolution
        let foam: [Float]
        let milk: [Float]
        if s.width == n, s.height == n {
            foam = s.foam
            milk = s.milk
        } else if s.width == s.height, s.width % n == 0 {
            let d = s.downsampled(by: s.width / n)
            foam = d.foam
            milk = d.milk
        } else {
            var f = [Float](repeating: 0, count: n * n)
            var m = [Float](repeating: 0, count: n * n)
            let offsets: [Float] = [0.25, 0.75]
            for row in 0..<n {
                for column in 0..<n {
                    var sf: Float = 0, sm: Float = 0
                    for oy in offsets {
                        for ox in offsets {
                            let p = SIMD2((Float(column) + ox) / Float(n) * 2 - 1, (Float(row) + oy) / Float(n) * 2 - 1)
                            sf += s.sample(\.foam, at: p)
                            sm += s.sample(\.milk, at: p)
                        }
                    }
                    f[row * n + column] = sf / 4
                    m[row * n + column] = sm / 4
                }
            }
            foam = f
            milk = m
        }
        self.init(n: n, white: foam.map { 1 - exp(-foamOpacity * max($0, 0)) }, milk: milk)
    }

    private mutating func clearRim() {
        let r2 = Self.rimRadius * Self.rimRadius
        let n = n
        let step = 2 / Float(n)
        white.withUnsafeMutableBufferPointer { white in
            for row in 0..<n {
                let y = (Float(row) + 0.5) * step - 1
                for column in 0..<n {
                    let x = (Float(column) + 0.5) * step - 1
                    if x * x + y * y > r2 { white[row * n + column] = 0 }
                }
            }
        }
    }

    /// Size of one texel in cup radii.
    var cell: Float { 2 / Float(n) }

    func point(column: Int, row: Int) -> SIMD2<Float> {
        SIMD2((Float(column) + 0.5) / Float(n) * 2 - 1, (Float(row) + 0.5) / Float(n) * 2 - 1)
    }

    func isInside(column: Int, row: Int) -> Bool {
        simd_length_squared(point(column: column, row: row)) <= Self.rimRadius * Self.rimRadius
    }

    /// Bilinear whiteness at a cup-space point (0 outside the grid).
    func white(at p: SIMD2<Float>) -> Float {
        let x = (p.x + 1) / 2 * Float(n) - 0.5
        let y = (p.y + 1) / 2 * Float(n) - 0.5
        guard x > -1, y > -1, x < Float(n), y < Float(n) else { return 0 }
        let x0 = Int(x.rounded(.down)), y0 = Int(y.rounded(.down))
        let tx = x - Float(x0), ty = y - Float(y0)
        func v(_ c: Int, _ r: Int) -> Float {
            (c >= 0 && r >= 0 && c < n && r < n) ? white[r * n + c] : 0
        }
        let a = v(x0, y0) * (1 - tx) + v(x0 + 1, y0) * tx
        let b = v(x0, y0 + 1) * (1 - tx) + v(x0 + 1, y0 + 1) * tx
        return a * (1 - ty) + b * ty
    }

    /// Area of the disk inside the rim, in texels.
    var diskTexels: Int {
        var count = 0
        for row in 0..<n { for column in 0..<n where isInside(column: column, row: row) { count += 1 } }
        return count
    }
}
