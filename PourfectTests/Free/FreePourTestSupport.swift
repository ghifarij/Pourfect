//
//  FreePourTestSupport.swift
//  PourfectTests
//
//  A scripted hand for the free pour: fixed 60 Hz steps, a base fill, and a pattern's moves
//  poured from memory, the way someone who learned the tutorial would pour them on Home
//  (holds on the landing spots, side-to-side wiggles in their own rhythm, a straight cut).
//

import simd
@testable import Pourfect

nonisolated struct FreeHand {
    static let dt: Float = 1 / 60

    var engine = FreePourEngine()
    var events: [FreePourEngine.Event] = []
    /// Every leader the pour showed, in order.
    var leaders: [Pattern?] = []
    var lastStream: GuidedPourEngine.Stream = .none

    var verdict: FreePourVerdict? { engine.verdict }
    var result: PourResult? { verdict?.result }

    @discardableResult
    mutating func step(pressed: Bool, at impact: SIMD2<Float> = .zero) -> FreePourEngine.Output {
        let out = engine.update(dt: Self.dt, isPressed: pressed, impact: impact)
        events += out.events
        for case .leaderChanged(let pattern) in out.events { leaders.append(pattern) }
        lastStream = out.stream
        return out
    }

    mutating func run(seconds: Float, pressed: Bool, at impact: SIMD2<Float> = .zero) {
        for _ in 0..<Int((seconds / Self.dt).rounded()) where engine.isFinished == false {
            step(pressed: pressed, at: impact)
        }
    }

    /// Pours the base fill to `level`, then lifts.
    mutating func fill(to level: Float = 0.5) {
        var steps = 0
        while engine.phase == .fill, engine.fill < level, steps < 10_000 {
            step(pressed: true)
            steps += 1
        }
        step(pressed: false)
    }

    mutating func lift(_ seconds: Float = 0.25) { run(seconds: seconds, pressed: false) }

    mutating func hold(at point: SIMD2<Float>, for seconds: Float) { run(seconds: seconds, pressed: true, at: point) }

    /// A straight drag from `a` to `b` at `speed` (cup radii/s).
    mutating func drag(from a: SIMD2<Float>, to b: SIMD2<Float>, speed: Float = 1.4) {
        let steps = max(Int((simd_distance(a, b) / speed / Self.dt).rounded()), 1)
        for i in 1...steps where engine.isFinished == false {
            step(pressed: true, at: a + (b - a) * Float(i) / Float(steps))
        }
    }

    /// Wiggles side to side around the line from `a` to `b`: `swings` half-waves of half-width
    /// `halfWidth`, at `rate` swings per second.
    mutating func wiggle(from a: SIMD2<Float>, to b: SIMD2<Float>, swings: Int, halfWidth: Float, rate: Float = 2.6) {
        let seconds = Float(swings) / rate
        let steps = max(Int((seconds / Self.dt).rounded()), 1)
        let axis = b - a
        let length = simd_length(axis)
        let side = length > 0 ? SIMD2(-axis.y, axis.x) / length : SIMD2<Float>(1, 0)
        for i in 1...steps where engine.isFinished == false {
            let t = Float(i) / Float(steps)
            let lateral = halfWidth * sin(t * Float(swings) * .pi)
            step(pressed: true, at: a + axis * t + side * lateral)
        }
    }

    /// Lifts and waits until the pour ends (or `limit` seconds pass).
    mutating func liftUntilFinished(limit: Float = 5) {
        var steps = 0
        while engine.isFinished == false, Float(steps) * Self.dt < limit {
            step(pressed: false)
            steps += 1
        }
    }

    /// Pours `pattern`'s moves from memory: same spots and shapes as its tutorial, `offset`
    /// shifted, holds `timing` times as long, wiggles of the guide's width in a steady rhythm.
    mutating func pour(_ pattern: Pattern, offset: SIMD2<Float> = .zero, timing: Float = 1, fillTo level: Float? = nil) {
        let choreography = PourChoreography.of(pattern)
        fill(to: level ?? choreography.fillBand.lowerBound + 0.03)
        lift(0.3)
        var previousEnd: SIMD2<Float>?
        for move in choreography.moves {
            if move.liftBefore, previousEnd != nil { lift(0.25) }
            switch move.kind {
            case .push(let anchor, let duration):
                if let from = previousEnd, move.liftBefore == false { drag(from: from, to: anchor + offset) }
                hold(at: anchor + offset, for: duration * timing)
                previousEnd = anchor + offset
            case .wiggle(let path):
                let shape = WiggleShape(move)
                wiggle(from: move.start + offset, to: move.end + offset, swings: path.count - 2,
                       halfWidth: (shape.startHalfWidth + shape.endHalfWidth) / 2)
                previousEnd = move.end + offset
            case .draw(let path):
                for i in 1..<path.count { drag(from: path[i - 1] + offset, to: path[i] + offset) }
                previousEnd = move.end + offset
            case .pullThrough(_, let to):
                // A real cut starts from wherever the last move left the stream.
                drag(from: previousEnd ?? move.start + offset, to: to + offset)
                previousEnd = to + offset
            }
        }
        liftUntilFinished()
    }
}
