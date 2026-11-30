//
//  PatternTemplates.swift
//  Pourfect
//
//  Canonical shapes: the familiar, standard version of each pattern as a barista would draw
//  it, built from a few signed-distance primitives in the pourer's cup space (point of a
//  heart toward +y). They are the truth for scoring. Proportions were checked against the
//  scripted reference pours so that a faithful pour lines up with them.
//
//  A template is rasterised once to a 128² soft mask over [-1, 1]² and sampled under a
//  similarity transform (offset, scale, rotation, optional mirror) during matching.
//

import simd

/// A tiny signed-distance shape language (negative inside).
nonisolated indirect enum Shape: Sendable {
    case circle(SIMD2<Float>, Float)
    case ellipse(SIMD2<Float>, SIMD2<Float>)
    /// Convex polygon, counter-clockwise.
    case polygon([SIMD2<Float>])
    /// Thick polyline.
    case capsule([SIMD2<Float>], Float)
    /// Points with y above the line.
    case above(Float)
    case union([Shape])
    case subtract(Shape, Shape)
    case intersect(Shape, Shape)
    case transformed(Shape, offset: SIMD2<Float>, scale: Float)
    case rounded(Shape, Float)

    func distance(_ p: SIMD2<Float>) -> Float {
        switch self {
        case let .circle(c, r):
            return simd_length(p - c) - r
        case let .ellipse(c, r):
            let q = (p - c) / r
            return (simd_length(q) - 1) * min(r.x, r.y)
        case let .polygon(points):
            var d = -Float.greatestFiniteMagnitude
            for i in points.indices {
                let a = points[i], b = points[(i + 1) % points.count]
                let e = simd_normalize(b - a)
                let outward = SIMD2(e.y, -e.x)
                d = max(d, simd_dot(p - a, outward))
            }
            return d
        case let .capsule(points, r):
            var d = Float.greatestFiniteMagnitude
            for i in 0..<(points.count - 1) {
                let a = points[i], b = points[i + 1]
                let ab = b - a
                let t = min(max(simd_dot(p - a, ab) / max(simd_dot(ab, ab), 1e-6), 0), 1)
                d = min(d, simd_length(p - (a + ab * t)))
            }
            return d - r
        case let .above(y):
            return y - p.y
        case let .union(shapes):
            return shapes.reduce(Float.greatestFiniteMagnitude) { min($0, $1.distance(p)) }
        case let .subtract(a, b):
            return max(a.distance(p), -b.distance(p))
        case let .intersect(a, b):
            return max(a.distance(p), b.distance(p))
        case let .transformed(shape, offset, scale):
            return shape.distance((p - offset) / scale) * scale
        case let .rounded(shape, r):
            return shape.distance(p) - r
        }
    }

    func placed(at offset: SIMD2<Float>, scale: Float = 1) -> Shape {
        .transformed(self, offset: offset, scale: scale)
    }

    /// Grown (positive) or shrunk outline.
    func dilated(by r: Float) -> Shape { .rounded(self, r) }
}

nonisolated enum CanonicalShapes {
    /// Heart about the origin, ~1.05 wide and ~0.95 tall, point toward +y, cleft toward −y.
    static let heart: Shape = .union([
        .circle(SIMD2(-0.2, 0), 0.32),
        .circle(SIMD2(0.2, 0), 0.32),
        .ellipse(SIMD2(0, 0.12), SIMD2(0.45, 0.3)),
        .polygon([SIMD2(-0.42, 0.15), SIMD2(0.42, 0.15), SIMD2(0, 0.62)]),
    ])

    /// An arch (∩) that wraps the layer below it: horns point toward the pitcher (−y).
    static func crescent(radius r: Float) -> Shape {
        .subtract(.circle(.zero, r), .circle(SIMD2(0, -0.8 * r), 0.6 * r))
    }

    /// A thin leaf arch of a rosetta.
    static func leaf(halfWidth r: Float) -> Shape {
        .intersect(
            .subtract(.ellipse(.zero, SIMD2(r, r * 0.55)), .ellipse(SIMD2(0, -0.095), SIMD2(r * 0.97, r * 0.55))),
            .above(-r * 0.42)
        )
    }

    /// A fern: leaves narrowing toward −y, with the stem pulled through the middle.
    static func rosetta(leaves: Int = 7) -> Shape {
        var parts: [Shape] = []
        for i in 0..<leaves {
            let k = Float(i)
            parts.append(leaf(halfWidth: 0.5 - 0.045 * k).placed(at: SIMD2(0, 0.42 - 0.12 * k)))
        }
        parts.append(.capsule([SIMD2(0, -0.62), SIMD2(0, 0.35)], 0.025))
        return .union(parts)
    }

    /// Layers stacked along the axis, first = farthest (+y). Each later layer pushes into the
    /// one before it, leaving a thin crema line between them.
    static func nested(_ layers: [Shape], line: Float = 0.035) -> Shape {
        var parts: [Shape] = []
        for (i, layer) in layers.enumerated() {
            let later = layers[(i + 1)...]
            parts.append(later.isEmpty ? layer : .subtract(layer, Shape.union(Array(later)).dilated(by: line)))
        }
        return .union(parts)
    }

    static func shape(for pattern: Pattern) -> Shape {
        switch pattern {
        case .monksHead:
            return .intersect(.circle(SIMD2(0, 0.03), 0.5), .above(-0.4))
        case .heart:
            return heart
        case .rippleHeart:
            // Concentric ripples from the gentle wiggle, as thin crema arcs across the body.
            let centre = SIMD2<Float>(0, -0.3)
            let rings: [Shape] = [0.26, 0.4, 0.54].map { r in
                .subtract(.circle(centre, r + 0.018), .circle(centre, r - 0.018))
            }
            return .subtract(heart, .intersect(.union(rings), .above(-0.18)))
        case .simpleTulip:
            return nested([
                crescent(radius: 0.38).placed(at: SIMD2(0, 0.26)),
                heart.placed(at: SIMD2(0, -0.2), scale: 0.66),
            ])
        case .threeLayerTulip:
            return nested([
                crescent(radius: 0.36).placed(at: SIMD2(0, 0.4)),
                crescent(radius: 0.34).placed(at: SIMD2(0, 0.12)),
                heart.placed(at: SIMD2(0, -0.22), scale: 0.56),
            ])
        case .fiveLayerTulip:
            var parts: [Shape] = []
            for i in 0..<4 {
                parts.append(crescent(radius: 0.33 - 0.01 * Float(i)).placed(at: SIMD2(0, 0.56 - 0.18 * Float(i))))
            }
            parts.append(heart.placed(at: SIMD2(0, -0.24), scale: 0.48))
            return nested(parts)
        case .stackedHearts:
            return .union([
                heart.placed(at: SIMD2(0, 0.46), scale: 0.48),
                heart.placed(at: SIMD2(0, 0.0), scale: 0.42),
                heart.placed(at: SIMD2(0, -0.42), scale: 0.38),
            ])
        case .wingedHeart:
            // Wings hug the top of the heart and reach down its sides.
            let heartShape = heart.placed(at: SIMD2(0, -0.08), scale: 0.72)
            let wings: Shape = .intersect(
                .subtract(.circle(SIMD2(0, 0.12), 0.6), .circle(SIMD2(0, 0.0), 0.5)),
                .above(-0.12)
            )
            return .union([.subtract(wings, heartShape.dilated(by: 0.035)), heartShape])
        case .rosetta:
            return rosetta()
        case .basicSwan:
            let neck: [SIMD2<Float>] = [
                SIMD2(0.18, -0.3), SIMD2(0.04, -0.46), SIMD2(-0.16, -0.46), SIMD2(-0.32, -0.28),
                SIMD2(-0.36, -0.02), SIMD2(-0.3, 0.2),
            ]
            return .union([
                rosetta(leaves: 6).placed(at: SIMD2(0.22, 0.14), scale: 0.8),
                .capsule(neck, 0.075),
                heart.placed(at: SIMD2(-0.28, 0.3), scale: 0.36),
            ])
        }
    }
}

/// A rasterised canonical shape, ready for matching.
nonisolated struct PatternTemplate: Sendable {
    static let resolution = 128

    let pattern: Pattern
    /// The swan may be poured with the wing on either side.
    let allowsMirror: Bool
    /// Soft mask 0…1, row 0 = −y, over [-1, 1]².
    let mask: [Float]
    let centroid: SIMD2<Float>
    /// Area in cup radii².
    let area: Float
    /// Bounding box of the non-zero mask (template space).
    let lower: SIMD2<Float>
    let upper: SIMD2<Float>

    init(pattern: Pattern) {
        self.pattern = pattern
        allowsMirror = pattern == .basicSwan
        let n = Self.resolution
        let shape = CanonicalShapes.shape(for: pattern)
        let cell = 2 / Float(n)
        var mask = [Float](repeating: 0, count: n * n)
        var sum = SIMD2<Float>.zero
        var total: Float = 0
        var lower = SIMD2<Float>(repeating: 1)
        var upper = SIMD2<Float>(repeating: -1)
        for row in 0..<n {
            for column in 0..<n {
                let p = SIMD2((Float(column) + 0.5) * cell - 1, (Float(row) + 0.5) * cell - 1)
                let v = min(max(0.5 - shape.distance(p) / cell, 0), 1)
                mask[row * n + column] = v
                sum += p * v
                total += v
                if v > 0 {
                    lower = simd_min(lower, p - cell)
                    upper = simd_max(upper, p + cell)
                }
            }
        }
        self.mask = mask
        centroid = total > 0 ? sum / total : .zero
        area = total * cell * cell
        self.lower = lower
        self.upper = upper
    }

    /// Nearest-texel lookup at a template-space point (0 outside).
    @inline(__always)
    func value(at q: SIMD2<Float>) -> Float {
        let n = Self.resolution
        let x = Int((q.x + 1) * 0.5 * Float(n))
        let y = Int((q.y + 1) * 0.5 * Float(n))
        guard x >= 0, y >= 0, x < n, y < n else { return 0 }
        return mask[y * n + x]
    }

    /// All canonical templates, built once.
    static let all: [PatternTemplate] = Pattern.allCases.map(PatternTemplate.init(pattern:))

    static func template(for pattern: Pattern) -> PatternTemplate {
        all.first { $0.pattern == pattern }!
    }
}
