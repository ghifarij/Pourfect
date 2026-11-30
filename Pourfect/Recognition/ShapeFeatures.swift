//
//  ShapeFeatures.swift
//  Pourfect
//
//  Shape measurements of the white art in a normalised foam field. Everything along the
//  pour axis is measured in the "art frame": the field rotated about the art's centroid so its
//  best mirror-symmetry axis is vertical (searched within ±24°), +y still away from the pitcher.
//

import simd

nonisolated struct ShapeFeatures: Sendable, Equatable {
    /// Share of the cup disk that is white (whiteness-weighted).
    var coverage: Float
    /// Whiteness-weighted centroid (cup space).
    var centroid: SIMD2<Float>
    /// White area (cup radii²), whiteness-weighted.
    var area: Float
    /// Radius of a disk with the same area (cup radii).
    var equivalentRadius: Float
    /// Rotation of the symmetry axis from vertical (radians, counter-clockwise).
    var axisAngle: Float
    /// Mirror symmetry about that axis, 0…1 (1 = perfect).
    var symmetry: Float
    /// Height and largest width of the white mask in the art frame (cup radii).
    var height: Float
    var maxWidth: Float
    /// Width 10% of the height below the top, relative to `maxWidth` (small = pointed top).
    var tipWidth: Float
    /// How far the bottom edge on the axis sits above the bottom edge of the two lobes, relative
    /// to `height` (a heart's cleft; ≤ 0 = no cleft).
    var cleftDepth: Float
    /// Separate white bodies stacked along the axis (counting the necks in the width profile).
    var lobes: Int
    /// Narrowest neck between lobes relative to `maxWidth` (1 when there is a single lobe).
    var neckWidth: Float
    /// Width of the top lobe relative to the widest lobe below it (wings > 1.2).
    var topLobeSpread: Float
    /// Notches in the outline between stacked layers (mean of both sides). A tulip of n layers
    /// has n − 1 on each side.
    var indents: Float
    /// Thin darker lines crossing the body between layers or leaves, counted along lines
    /// parallel to the axis either side of it (median).
    var layerLines: Float
    /// Share of body rows that cross three or more separate white runs (wings or a neck
    /// beside a body).
    var wrap: Float
    /// Brown enclosed within the art's rows away from the axis, on the side that has less of
    /// it (cup radii²). Wings, tulip crescents and the gap beside a swan's neck leave brown
    /// pockets between a white band and the body on both sides; a solid blob leaves none.
    var sidePockets: Float
    /// Longest run of rows (relative to `height`) with a thin white band at one edge, split
    /// from the body by a brown gap: a swan's neck.
    var sideBand: Float
    /// Share of the art's rows below the main body that are only a thin line (stem/tail).
    var tail: Float
    /// Width of the top third relative to the bottom third of the body (fan > 1).
    var taper: Float
    /// Share of the art that is part-white (fine leaves/ripples or haze), 0…1.
    var texture: Float
    /// Separate white bodies anywhere (connected components above a minimum size).
    var components: Int
    /// White mass right of the axis minus left, relative to the total (−1…1).
    var sideBalance: Float
}

nonisolated enum ShapeAnalyzer {
    static let axisAngles: [Float] = stride(from: -24, through: 24, by: 4).map { Float($0) * .pi / 180 }

    static func features(of field: FoamField) -> ShapeFeatures {
        let n = field.n
        let cell = field.cell
        var total: Float = 0
        var sumX: Float = 0, sumY: Float = 0
        var diskTexels = 0
        let rim2 = FoamField.rimRadius * FoamField.rimRadius
        field.white.withUnsafeBufferPointer { white in
            for row in 0..<n {
                let y = (Float(row) + 0.5) * cell - 1
                for column in 0..<n {
                    let x = (Float(column) + 0.5) * cell - 1
                    guard x * x + y * y <= rim2 else { continue }
                    diskTexels += 1
                    let w = white[row * n + column]
                    total += w
                    sumX += x * w
                    sumY += y * w
                }
            }
        }
        let centroid = total > 0 ? SIMD2(sumX, sumY) / total : .zero
        let area = total * cell * cell
        let empty = ShapeFeatures(
            coverage: 0, centroid: .zero, area: 0, equivalentRadius: 0, axisAngle: 0, symmetry: 0,
            height: 0, maxWidth: 0, tipWidth: 1, cleftDepth: 0, lobes: 0, neckWidth: 1, topLobeSpread: 1,
            indents: 0, layerLines: 0, wrap: 0, sidePockets: 0, sideBand: 0, tail: 0, taper: 1, texture: 0, components: 0, sideBalance: 0
        )
        guard total > 4 else { return empty }

        // Symmetry axis.
        var bestAngle: Float = 0
        var bestSymmetry: Float = -1
        for angle in axisAngles {
            let s = symmetry(of: field, centroid: centroid, angle: angle)
            if s > bestSymmetry + 1e-4 || (abs(s - bestSymmetry) <= 1e-4 && abs(angle) < abs(bestAngle)) {
                bestSymmetry = s
                bestAngle = angle
            }
        }

        // Art frame: u = R(−angle)(p − centroid), sampled on the same grid spacing.
        let frame = artFrame(field, centroid: centroid, angle: bestAngle)
        var features = empty
        features.coverage = total / Float(max(diskTexels, 1))
        features.centroid = centroid
        features.area = area
        features.equivalentRadius = (area / .pi).squareRoot()
        features.axisAngle = bestAngle
        features.symmetry = max(bestSymmetry, 0)
        measureProfile(frame, n: n, cell: cell, into: &features)
        features.texture = texture(field)
        features.components = components(field, minTexels: max(Int(0.006 / (cell * cell)), 4))
        return features
    }

    // MARK: - Symmetry

    // Scalar math on raw buffers throughout: these loops must stay quick in unoptimised builds.

    private static func symmetry(of field: FoamField, centroid: SIMD2<Float>, angle: Float) -> Float {
        let n = field.n
        let nx = cos(angle), ny = sin(angle)   // normal to the axis
        let cx = centroid.x, cy = centroid.y
        let step = 2 / Float(n)
        let haze: Float = 0.15
        var overlap: Float = 0
        var total: Float = 0
        field.white.withUnsafeBufferPointer { white in
            var i = 0
            while i < n * n {
                let w = white[i]
                // Faint haze (below 0.15) isn't part of the drawing; leave it out on both sides.
                if w > haze {
                    let px = (Float(i % n) + 0.5) * step - 1
                    let py = (Float(i / n) + 0.5) * step - 1
                    let d = (px - cx) * nx + (py - cy) * ny
                    let m = bilinear(white, n: n, x: px - 2 * d * nx, y: py - 2 * d * ny)
                    total += w
                    if m > haze { overlap += min(w, m) }
                }
                i += 1
            }
        }
        return total > 0 ? overlap / total : 0
    }

    private static func artFrame(_ field: FoamField, centroid: SIMD2<Float>, angle: Float) -> [Float] {
        let n = field.n
        let c = cos(angle), s = sin(angle)
        let step = 2 / Float(n)
        var out = [Float](repeating: 0, count: n * n)
        field.white.withUnsafeBufferPointer { white in
            out.withUnsafeMutableBufferPointer { frame in
                var i = 0
                while i < n * n {
                    let ux = (Float(i % n) + 0.5) * step - 1
                    let uy = (Float(i / n) + 0.5) * step - 1
                    frame[i] = bilinear(white, n: n, x: centroid.x + c * ux - s * uy, y: centroid.y + s * ux + c * uy)
                    i += 1
                }
            }
        }
        return out
    }

    /// Bilinear sample of an n×n grid over [-1, 1]² at (x, y); 0 outside.
    @inline(__always)
    static func bilinear(_ a: UnsafeBufferPointer<Float>, n: Int, x: Float, y: Float) -> Float {
        let fx = (x + 1) * 0.5 * Float(n) - 0.5
        let fy = (y + 1) * 0.5 * Float(n) - 0.5
        guard fx > -1, fy > -1, fx < Float(n), fy < Float(n) else { return 0 }
        let x0 = Int(fx + 1) - 1, y0 = Int(fy + 1) - 1   // floor for fx > -1
        let tx = fx - Float(x0), ty = fy - Float(y0)
        let x1 = x0 + 1, y1 = y0 + 1
        let inX0 = x0 >= 0, inX1 = x1 < n, inY0 = y0 >= 0, inY1 = y1 < n
        let v00: Float = inX0 && inY0 ? a[y0 * n + x0] : 0
        let v10: Float = inX1 && inY0 ? a[y0 * n + x1] : 0
        let v01: Float = inX0 && inY1 ? a[y1 * n + x0] : 0
        let v11: Float = inX1 && inY1 ? a[y1 * n + x1] : 0
        return (v00 * (1 - tx) + v10 * tx) * (1 - ty) + (v01 * (1 - tx) + v11 * tx) * ty
    }

    // MARK: - Profile along the axis

    private static func measureProfile(_ a: [Float], n: Int, cell: Float, into f: inout ShapeFeatures) {
        let threshold = FoamField.whiteThreshold
        var widths = [Float](repeating: 0, count: n)
        var left = [Int](repeating: n, count: n)
        var right = [Int](repeating: -1, count: n)
        var rightMass: Float = 0, leftMass: Float = 0
        a.withUnsafeBufferPointer { a in
            var row = 0
            while row < n {
                var count = 0
                var lo = n, hi = -1
                var column = 0
                while column < n {
                    let w = a[row * n + column]
                    if column >= n / 2 { rightMass += w } else { leftMass += w }
                    if w >= threshold {
                        count += 1
                        if column < lo { lo = column }
                        hi = column
                    }
                    column += 1
                }
                left[row] = lo
                right[row] = hi
                widths[row] = Float(count) * cell
                row += 1
            }
        }
        f.sideBalance = (rightMass - leftMass) / max(rightMass + leftMass, 1e-6)
        guard let top = widths.lastIndex(where: { $0 > 0 }), let bottom = widths.firstIndex(where: { $0 > 0 }) else { return }
        let maxWidth = widths.max() ?? 0
        f.maxWidth = maxWidth
        f.height = Float(top - bottom + 1) * cell
        let rows = top - bottom + 1

        // Pointed top: width a tenth of the height below the top.
        let tipRow = top - max(Int((Float(rows) * 0.1).rounded()), 1)
        f.tipWidth = maxWidth > 0 ? widths[max(tipRow, bottom)] / maxWidth : 1

        // Smoothed profile; the body is where the width is at least 20% of the maximum.
        var smooth = widths
        for i in 1..<(n - 1) { smooth[i] = (widths[i - 1] + 2 * widths[i] + widths[i + 1]) / 4 }
        let bodyRows = (bottom...top).filter { smooth[$0] >= 0.2 * maxWidth }
        let bodyBottom = bodyRows.first ?? bottom
        let bodyTop = bodyRows.last ?? top
        f.tail = Float(max(bodyBottom - bottom, 0)) / Float(rows)

        // Lobes: necks are local minima well below the peaks on either side.
        var necks: [(row: Int, width: Float)] = []
        var row = bodyBottom + 1
        while row < bodyTop {
            let w = smooth[row]
            if w <= smooth[row - 1], w <= smooth[row + 1] {
                let below = smooth[bodyBottom..<row].max() ?? 0
                let above = smooth[(row + 1)...bodyTop].max() ?? 0
                let peak = min(below, above)
                if peak > 0, w < 0.86 * peak, peak - w > 0.05 {
                    if let last = necks.last, row - last.row <= 2 {
                        if w < last.width { necks[necks.count - 1] = (row, w) }
                    } else {
                        necks.append((row, w))
                    }
                }
            }
            row += 1
        }
        f.lobes = necks.count + 1
        f.neckWidth = necks.map(\.width).min().map { $0 / max(maxWidth, 1e-6) } ?? 1
        if let firstNeck = necks.last {
            let topLobe = smooth[firstNeck.row...bodyTop].max() ?? 0
            let below = smooth[bodyBottom...firstNeck.row].max() ?? 0
            f.topLobeSpread = below > 0 ? topLobe / below : 1
        }

        // Taper: mean width of the top third of the body vs the bottom third.
        let third = max((bodyTop - bodyBottom + 1) / 3, 1)
        let upper = smooth[(bodyTop - third + 1)...bodyTop].reduce(0, +)
        let lower = smooth[bodyBottom..<(bodyBottom + third)].reduce(0, +)
        f.taper = lower > 0 ? upper / lower : 1

        // Indents: local minima of each side's outer extent between the body's ends.
        let minimumNotch = max(2, Int((0.04 / cell).rounded()))
        func indents(_ extent: [Int]) -> Int {
            var count = 0
            var lastRow = -10
            for r in (bodyBottom + 1)..<max(bodyTop, bodyBottom + 1) where extent[r] <= extent[r - 1] && extent[r] <= extent[r + 1] {
                let below = extent[bodyBottom..<r].max() ?? 0
                let above = extent[(r + 1)...bodyTop].max() ?? 0
                guard min(below, above) - extent[r] >= minimumNotch, r - lastRow > minimumNotch else { continue }
                count += 1
                lastRow = r
            }
            return count
        }
        let centreColumn = n / 2
        let rightExtent = (0..<n).map { right[$0] >= 0 ? right[$0] - centreColumn + 1 : 0 }
        let leftExtent = (0..<n).map { left[$0] < n ? centreColumn - left[$0] : 0 }
        f.indents = Float(indents(rightExtent) + indents(leftExtent)) / 2

        // Layer lines: dips in whiteness (or gaps) along columns at ±15%, ±30% and ±45% of the width.
        var lineCounts: [Int] = []
        for fraction: Float in [-0.45, -0.3, -0.15, 0.15, 0.3, 0.45] {
            let x = fraction * maxWidth / 2
            lineCounts.append(dips(alongColumnAt: x, in: a, n: n, cell: cell,
                                   from: Float(bodyBottom), to: Float(bodyTop)))
        }
        lineCounts.sort()
        f.layerLines = Float(lineCounts[2] + lineCounts[3]) / 2

        let centre = n / 2
        // Wrap: rows with three or more white runs. Side pockets: brown enclosed between white
        // runs of a row, away from the axis. Side band: a thin edge run split off by brown.
        let brown: Float = 0.3
        let axisMargin = max(Int((maxWidth / cell * 0.5 * 0.15).rounded()), 2)
        let thinBand = Int((0.22 / cell).rounded())
        let minimumGap = max(Int((0.05 / cell).rounded()), 2)
        var wrapped = 0
        var pocketLeft = 0, pocketRight = 0
        var bandRun = 0, longestBand = 0
        a.withUnsafeBufferPointer { a in
            var r = bodyBottom
            while r <= bodyTop {
                // White runs of this row.
                var starts: [Int] = [], ends: [Int] = []
                var inside = false
                var column = 0
                while column < n {
                    let white = a[r * n + column] >= threshold
                    if white, inside == false { starts.append(column) }
                    if white == false, inside { ends.append(column - 1) }
                    inside = white
                    column += 1
                }
                if inside { ends.append(n - 1) }
                if starts.count >= 3 { wrapped += 1 }
                if starts.count >= 2 {
                    var c = ends[0] + 1
                    while c < starts[starts.count - 1] {
                        if a[r * n + c] < brown {
                            if c < centre - axisMargin { pocketLeft += 1 } else if c > centre + axisMargin { pocketRight += 1 }
                        }
                        c += 1
                    }
                }
                // A thin band at either edge, split off by a clear brown gap.
                var band = false
                if starts.count >= 2 {
                    for (outer, next, gapRange) in [
                        (ends[0] - starts[0] + 1, ends[1] - starts[1] + 1, (ends[0] + 1)..<starts[1]),
                        (ends[ends.count - 1] - starts[starts.count - 1] + 1, ends[ends.count - 2] - starts[starts.count - 2] + 1,
                         (ends[ends.count - 2] + 1)..<starts[starts.count - 1]),
                    ] where outer <= thinBand && next > outer {
                        let gap = gapRange.filter { a[r * n + $0] < brown }.count
                        if gap >= minimumGap { band = true }
                    }
                }
                bandRun = band ? bandRun + 1 : 0
                longestBand = max(longestBand, bandRun)
                r += 1
            }
        }
        f.wrap = Float(wrapped) / Float(max(bodyTop - bodyBottom + 1, 1))
        f.sidePockets = Float(min(pocketLeft, pocketRight)) * cell * cell
        f.sideBand = Float(longestBand) * cell / max(f.height, 1e-6)

        // Cleft: bottom edge on the axis vs the lobes at ±35% of the half width.
        let halfWidthCells = Int((maxWidth / cell / 2).rounded())
        let offset = max(Int((Float(halfWidthCells) * 0.4).rounded()), 2)
        func lowestWhite(column: Int) -> Int? {
            guard column >= 0, column < n else { return nil }
            return (bodyBottom...top).first { a[$0 * n + column] >= threshold }
        }
        if let axisBottom = [centre - 1, centre].compactMap(lowestWhite).min(),
           let l = lowestWhite(column: centre - offset), let r = lowestWhite(column: centre + offset - 1) {
            f.cleftDepth = Float(axisBottom - max(l, r)) * cell / max(f.height, 1e-6)
        }
    }

    /// Counts dips along a vertical line of the art frame: places where the whiteness drops by
    /// at least 0.12 below the white on both sides (a thin line between layers, or a gap).
    private static func dips(alongColumnAt x: Float, in a: [Float], n: Int, cell: Float, from bottomRow: Float, to topRow: Float) -> Int {
        let step: Float = 0.5
        var values: [Float] = []
        var row = bottomRow
        while row <= topRow {
            values.append(a.withUnsafeBufferPointer { bilinear($0, n: n, x: x, y: (row + 0.5) * cell - 1) })
            row += step
        }
        guard values.count > 4 else { return 0 }
        var count = 0
        var i = 1
        var lastDip = -100
        while i < values.count - 1 {
            let v = values[i]
            if v <= values[i - 1], v <= values[i + 1] {
                // Nearest white peaks within ~5 texels on each side.
                let window = max(Int(0.12 / (cell * step)), 4)
                let before = values[max(0, i - window)..<i].max() ?? 0
                let after = values[(i + 1)...min(values.count - 1, i + window)].max() ?? 0
                if min(before, after) >= 0.6, min(before, after) - v >= 0.12, Float(i - lastDip) * cell * step > 0.05 {
                    count += 1
                    lastDip = i
                }
            }
            i += 1
        }
        return count
    }

    // MARK: - Texture and components

    /// Share of the art (whiteness > 0.15) that is only part-white.
    private static func texture(_ field: FoamField) -> Float {
        var art = 0, partial = 0
        for w in field.white where w > 0.15 {
            art += 1
            if w < 0.75 { partial += 1 }
        }
        return art > 0 ? Float(partial) / Float(art) : 0
    }

    static func components(_ field: FoamField, minTexels: Int) -> Int {
        let n = field.n
        let threshold = FoamField.whiteThreshold
        var label = [Bool](repeating: false, count: n * n)
        var count = 0
        var stack: [Int] = []
        stack.reserveCapacity(n * n)
        field.white.withUnsafeBufferPointer { white in
            label.withUnsafeMutableBufferPointer { seen in
                for start in 0..<(n * n) where seen[start] == false && white[start] >= threshold {
                    var size = 0
                    seen[start] = true
                    stack.append(start)
                    while let i = stack.popLast() {
                        size += 1
                        let r = i / n, c = i % n
                        if c + 1 < n, seen[i + 1] == false, white[i + 1] >= threshold { seen[i + 1] = true; stack.append(i + 1) }
                        if c > 0, seen[i - 1] == false, white[i - 1] >= threshold { seen[i - 1] = true; stack.append(i - 1) }
                        if r + 1 < n, seen[i + n] == false, white[i + n] >= threshold { seen[i + n] = true; stack.append(i + n) }
                        if r > 0, seen[i - n] == false, white[i - n] >= threshold { seen[i - n] = true; stack.append(i - n) }
                    }
                    if size >= minTexels { count += 1 }
                }
            }
        }
        return count
    }
}
