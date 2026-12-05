//
//  GuidedPourTestSupport.swift
//  PourfectTests
//
//  A scripted hand for the guided pour engine: fixed 60 Hz steps, a base fill to just inside
//  the band, and moves followed exactly along their guides.
//

import simd
@testable import Pourfect

nonisolated struct GuidedDriver {
    static let dt: Float = 1 / 60
    /// Somewhere well off every pattern's guides.
    static let offGuide = SIMD2<Float>(0.6, 0.55)

    var engine: GuidedPourEngine
    /// Every event so far, in order.
    var events: [GuidedPourEngine.Event] = []
    var lastStream: GuidedPourEngine.Stream = .none

    init(_ pattern: Pattern) {
        engine = GuidedPourEngine(choreography: .of(pattern))
    }

    var choreography: PourChoreography { engine.choreography }

    @discardableResult
    mutating func step(pressed: Bool, at impact: SIMD2<Float> = .zero) -> GuidedPourEngine.Output {
        let out = engine.update(dt: Self.dt, isPressed: pressed, impact: impact)
        events += out.events
        lastStream = out.stream
        return out
    }

    mutating func run(seconds: Float, pressed: Bool, at impact: SIMD2<Float> = .zero) {
        for _ in 0..<Int((seconds / Self.dt).rounded()) {
            step(pressed: pressed, at: impact)
        }
    }

    /// Presses until the fill reaches `level` (or the base fill ends on its own).
    mutating func pourFill(to level: Float) {
        var steps = 0
        while engine.phase == .fill, engine.fill < level, steps < 10_000 {
            step(pressed: true)
            steps += 1
        }
    }

    /// Pours the base fill to just inside the band, then lifts.
    mutating func fillToBand(margin: Float = 0.02) {
        pourFill(to: choreography.fillBand.lowerBound + margin)
        step(pressed: false)
    }

    /// Follows the current move exactly until it is done: lifts first when the move asks for
    /// it, holds still on a push, and travels a path at `speed` (cup radii/s).
    mutating func perfectMove(speed: Float = 1.6) {
        guard let index = engine.currentMoveIndex else { return }
        if engine.awaitingLift { step(pressed: false) }
        let move = engine.moves[index]
        let path = GuidedPath(points: move.path)
        var along: Float = 0
        var steps = 0
        while engine.currentMoveIndex == index, steps < 10_000 {
            along = min(along + speed * Self.dt, path.length)
            step(pressed: true, at: move.isPush ? move.start : path.point(at: along))
            steps += 1
        }
    }

    /// The whole pour, done exactly as guided.
    mutating func perfectPour(speed: Float = 1.6) {
        fillToBand()
        var guardCount = 0
        while engine.currentMoveIndex != nil, guardCount < 100 {
            perfectMove(speed: speed)
            guardCount += 1
        }
    }

    /// Presses off the guide until the pour ends (or `limit` seconds pass).
    mutating func strayUntilFinished(limit: Float = 60) {
        var steps = 0
        while engine.isFinished == false, Float(steps) * Self.dt < limit {
            step(pressed: true, at: Self.offGuide)
            steps += 1
        }
    }
}
