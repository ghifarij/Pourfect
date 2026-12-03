//
//  PourChoreography.swift
//  Pourfect
//
//  How each pattern is poured, as the moves a barista makes after the base fill
//  (DECISIONS "Guided two-stage pour"; research: docs/research/pour-choreography.md):
//
//  - **Push**: hold the stream on one spot and let a blob grow.
//  - **Wiggle**: rock the stream side to side along a zigzag while moving back.
//  - **Draw**: follow a curve (the swan's body and neck).
//  - **Cut through** (also called pull-through or strike-through): one straight line through the art toward the far side, the cut
//    that turns blobs into hearts and gives a rosetta its spine.
//
//  Some moves start only after the finger lifts (a tulip's separate pushes); the rest
//  continue from where the stream already is, as they do with a real pitcher.
//
//  Pour frame, cup space: +y is the far side of the cup (top of the screen), the pitcher
//  and the user's hand at −y. Positions line up with `PatternArt`'s stages: after move k
//  the cup shows `PatternArt` stage k.
//

import simd

nonisolated struct PourMove: Sendable, Equatable {
    enum Kind: Sendable, Equatable {
        /// Hold the stream within `PourMove.tolerance` of `anchor` for `duration` seconds.
        case push(anchor: SIMD2<Float>, duration: Float)
        /// Follow `path` from start to end.
        case wiggle(path: [SIMD2<Float>])
        case draw(path: [SIMD2<Float>])
        case pullThrough(from: SIMD2<Float>, to: SIMD2<Float>)
    }

    /// How the new milk spreads while the move is poured, for the art reveal.
    enum Reveal: Sendable, Equatable {
        /// Outward from a point, like a blob growing.
        case radial(from: SIMD2<Float>)
        /// Along a direction, from one point toward another.
        case sweep(from: SIMD2<Float>, to: SIMD2<Float>)
        /// Along the move's own path (a curve).
        case alongPath
    }

    var kind: Kind
    /// Short name, shown while pouring ("Push the base").
    var title: String
    /// One sentence on how to do it, shown under the title.
    var instruction: String
    /// The finger must lift (stop pouring) before this move starts.
    var liftBefore: Bool
    var reveal: Reveal
    /// How far the stream may stray from the guide and still draw (cup radii).
    var tolerance: Float = 0.15
    /// Share of the drawing stage's milk this move pours (relative; normalised per pattern).
    var volumeShare: Float

    /// The guide's points: the anchor for a push, the path otherwise.
    var path: [SIMD2<Float>] {
        switch kind {
        case .push(let anchor, _): [anchor]
        case .wiggle(let path), .draw(let path): path
        case .pullThrough(let from, let to): [from, to]
        }
    }

    var isPullThrough: Bool {
        if case .pullThrough = kind { return true }
        return false
    }

    var isPush: Bool {
        if case .push = kind { return true }
        return false
    }

    /// Where the stream should start this move.
    var start: SIMD2<Float> { path[0] }
    /// Where the stream is when this move is done.
    var end: SIMD2<Float> { path[path.count - 1] }
}

nonisolated struct PourChoreography: Sendable, Equatable {
    let pattern: Pattern
    let moves: [PourMove]

    // MARK: Base fill (stage 1)

    /// Fill (share of the cup) when the espresso is in and nothing is poured yet.
    static let espressoFill: Float = PourPhysics.espressoVolume / PourPhysics.cupCapacity
    /// Stop the base fill between these (share of the cup). Baristas fill about half for a
    /// heart or tulip, a little less for wiggled patterns (they need more room), and less
    /// again for many thin layers.
    var fillBand: ClosedRange<Float> {
        switch pattern {
        case .monksHead, .heart, .simpleTulip, .threeLayerTulip, .stackedHearts: 0.45...0.6
        case .rippleHeart, .wingedHeart, .rosetta, .basicSwan: 0.4...0.55
        case .fiveLayerTulip: 0.35...0.5
        }
    }
    /// Pouring on past this ends the base fill on its own: the cup is getting too full to draw.
    var fillLimit: Float { fillBand.upperBound + 0.1 }
    /// Base-fill flow (mL/s): high and steady, about 3 s to the band.
    static let fillFlowRate: Float = 34
    /// The drawing ends the cup at this fill when nothing is spilled off the guide.
    static let drawingEndFill: Float = 0.93
    /// Milk poured off the guide while drawing (mL/s). It shows as stray white and fills the cup.
    static let strayFlowRate: Float = 5

    // MARK: Patterns

    static func of(_ pattern: Pattern) -> PourChoreography {
        PourChoreography(pattern: pattern, moves: moves(for: pattern))
    }

    private static func moves(for pattern: Pattern) -> [PourMove] {
        switch pattern {
        case .monksHead:
            return [
                push(at: 0, -0.3, for: 2.4, title: "Push the dot",
                     "Hold the stream still on the circle and let a round dot grow.", lift: true),
            ]
        case .heart:
            return [
                push(at: 0, -0.36, for: 2.2, title: "Push the blob",
                     "Hold the stream on the circle and let the blob grow forward.", lift: true),
                pull(from: -0.46, to: 0.76),
            ]
        case .rippleHeart:
            return [
                wiggle(zigzag(from: SIMD2(0, -0.26), to: SIMD2(0, -0.38), swings: 9, width: 0.3, endWidth: 0.26),
                       title: "Wiggle in place", "Rock the stream gently side to side on the zigzag as the blob grows.",
                       lift: true, reveal: .radial(from: SIMD2(0, -0.22)), share: 1.4),
                pull(from: -0.42, to: 0.74),
            ]
        case .simpleTulip:
            return [
                push(at: 0, -0.2, for: 1.6, title: "Push the base",
                     "Hold the stream on the circle and let the first blob grow forward.", lift: true),
                push(at: 0, -0.46, for: 1.3, title: "Push the heart",
                     "Stop, then start again on the new circle, just behind, and push into the first blob.", lift: true),
                pull(from: -0.5, to: 0.68),
            ]
        case .wingedHeart:
            return [
                wiggle(zigzag(from: SIMD2(0, -0.24), to: SIMD2(0, 0.0), swings: 6, width: 0.36, endWidth: 0.28),
                       title: "Wiggle the wings", "Rock side to side along the zigzag, drifting forward.",
                       lift: true, reveal: .radial(from: SIMD2(0, -0.2)), share: 1.4),
                push(at: 0, -0.38, for: 1.3, title: "Push the heart",
                     "Stop, then hold on the circle so the heart pushes the wings apart.", lift: true),
                pull(from: -0.42, to: 0.78),
            ]
        case .rosetta:
            return [
                wiggle(zigzag(from: SIMD2(0, 0.3), to: SIMD2(0, -0.54), swings: 11, width: 0.4, endWidth: 0.12),
                       title: "Wiggle back", "Rock side to side along the zigzag while you move back toward you.",
                       lift: true, reveal: .sweep(from: SIMD2(0, 0.62), to: SIMD2(0, -0.58)), share: 2),
                push(at: 0, -0.63, for: 0.6, title: "Small heart",
                     "Pause on the circle for a small heart at the end.", lift: false),
                pull(from: -0.66, to: 0.8),
            ]
        case .threeLayerTulip:
            return [
                push(at: 0, -0.16, for: 1.4, title: "Push the base",
                     "Hold the stream on the circle and let the first blob grow forward.", lift: true),
                push(at: 0, -0.35, for: 1.1, title: "Push layer two",
                     "Stop, then start again on the new circle and push into the first blob.", lift: true),
                push(at: 0, -0.53, for: 0.9, title: "Push the heart",
                     "Stop, then once more just behind, a little smaller.", lift: true),
                pull(from: -0.57, to: 0.66),
            ]
        case .fiveLayerTulip:
            return [
                push(at: 0, -0.05, for: 1.2, title: "Push the base",
                     "Hold the stream on the circle and let the first blob grow forward.", lift: true),
                push(at: 0, -0.2, for: 1.0, title: "Push layer two",
                     "Stop, then push again on the new circle.", lift: true),
                push(at: 0, -0.37, for: 0.9, title: "Push layer three",
                     "Keep each push short so the layers stay thin.", lift: true),
                push(at: 0, -0.52, for: 0.8, title: "Push layer four",
                     "Stop, then a short push just behind.", lift: true),
                push(at: 0, -0.64, for: 0.6, title: "Push the heart",
                     "The last and smallest push.", lift: true),
                pull(from: -0.68, to: 0.76),
            ]
        case .stackedHearts:
            return [
                push(at: 0, -0.15, for: 1.5, title: "Push the first heart",
                     "Hold the stream on the circle and let a round blob grow forward.", lift: true),
                push(at: -0.03, -0.28, for: 1.1, title: "Push the second",
                     "Stop, then push again on the new circle so it slides into the first.", lift: true),
                push(at: -0.06, -0.4, for: 0.9, title: "Push the third",
                     "Stop, then one smaller push inside the second.", lift: true),
                pull(from: -0.44, to: 0.74),
            ]
        case .basicSwan:
            return [
                wiggle(Self.swanWing, title: "Wiggle the wing",
                       "Rock along the zigzag on the right while you move back toward you.",
                       lift: true, reveal: .sweep(from: SIMD2(0.25, 0.16), to: SIMD2(0.25, -0.62)), share: 1.6),
                PourMove(kind: .draw(path: Self.swanNeck), title: "Body and neck",
                         instruction: "Start on the far right, sweep around the top and draw the neck down.",
                         liftBefore: true, reveal: .alongPath, volumeShare: 1.1),
                push(at: -0.2, -0.42, for: 0.7, title: "Push the head",
                     "Pause on the circle for the head.", lift: false),
                PourMove(kind: .pullThrough(from: SIMD2(-0.21, -0.38), to: SIMD2(-0.19, -0.2)),
                         title: "Pull the beak", instruction: "A short, quick line forward through the head.",
                         liftBefore: false, reveal: .sweep(from: SIMD2(-0.21, -0.38), to: SIMD2(-0.19, -0.2)),
                         volumeShare: 0.15),
            ]
        }
    }

    // MARK: Building blocks

    private static func push(at x: Float, _ y: Float, for duration: Float, title: String, _ instruction: String,
                             lift: Bool) -> PourMove {
        let anchor = SIMD2(x, y)
        return PourMove(kind: .push(anchor: anchor, duration: duration), title: title, instruction: instruction,
                        liftBefore: lift, reveal: .radial(from: anchor), volumeShare: duration / 1.6)
    }

    private static func wiggle(_ path: [SIMD2<Float>], title: String, _ instruction: String, lift: Bool,
                               reveal: PourMove.Reveal, share: Float) -> PourMove {
        PourMove(kind: .wiggle(path: path), title: title, instruction: instruction, liftBefore: lift,
                 reveal: reveal, tolerance: 0.16, volumeShare: share)
    }

    /// The cut: straight along x = 0 from the near side to the far side, continuing from the
    /// last move without a lift.
    private static func pull(from y0: Float, to y1: Float) -> PourMove {
        let from = SIMD2<Float>(0, y0), to = SIMD2<Float>(0, y1)
        return PourMove(kind: .pullThrough(from: from, to: to), title: "Cut through",
                        instruction: "Lift a little and draw one quick line straight through to the far side.",
                        liftBefore: false, reveal: .sweep(from: from, to: to), volumeShare: 0.3)
    }

    /// A side-to-side zigzag from `start` to `end`, `swings` half-waves, its full width
    /// narrowing from `width` to `endWidth`. Starts and ends on the centre line.
    static func zigzag(from start: SIMD2<Float>, to end: SIMD2<Float>, swings: Int, width: Float,
                       endWidth: Float) -> [SIMD2<Float>] {
        var points = [start]
        let axis = end - start
        let side = simd_normalize(SIMD2(-axis.y, axis.x))
        for i in 0..<swings {
            let t = (Float(i) + 0.5) / Float(swings)
            let half = (width + (endWidth - width) * t) / 2
            let sign: Float = i.isMultiple(of: 2) ? 1 : -1
            points.append(start + axis * t + side * half * sign)
        }
        points.append(end)
        return points
    }

    /// The swan's wing: from the spine out to the leaf tips on the right and back, moving
    /// toward the user, each swing a little shorter.
    static let swanWing: [SIMD2<Float>] = {
        let rows: [(spine: SIMD2<Float>, tip: SIMD2<Float>)] = [
            (SIMD2(0.06, 0.08), SIMD2(0.43, 0.04)),
            (SIMD2(0.09, -0.03), SIMD2(0.43, -0.07)),
            (SIMD2(0.11, -0.13), SIMD2(0.41, -0.18)),
            (SIMD2(0.14, -0.24), SIMD2(0.38, -0.29)),
            (SIMD2(0.16, -0.34), SIMD2(0.33, -0.39)),
            (SIMD2(0.18, -0.44), SIMD2(0.28, -0.48)),
        ]
        var path: [SIMD2<Float>] = []
        for row in rows {
            path.append(row.spine)
            path.append(row.tip)
        }
        path.append(SIMD2(0.2, -0.53))
        return path
    }()

    /// The swan's body and neck (`PatternArt` swan strokes, in the pour frame): from the right
    /// of the wing, round the far side, then down the neck toward the user.
    static let swanNeck: [SIMD2<Float>] = [
        SIMD2(0.54, -0.15), SIMD2(0.52, 0.02), SIMD2(0.35, 0.2), SIMD2(0.1, 0.28), SIMD2(-0.08, 0.23),
        SIMD2(-0.13, 0.12), SIMD2(-0.06, 0.02), SIMD2(-0.02, -0.19), SIMD2(-0.03, -0.38),
        SIMD2(-0.07, -0.49), SIMD2(-0.13, -0.52), SIMD2(-0.17, -0.48),
    ]
}
