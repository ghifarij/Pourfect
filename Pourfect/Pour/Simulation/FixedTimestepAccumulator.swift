//
//  FixedTimestepAccumulator.swift
//  Pourfect
//
//  Decouples the display rate from the fixed physics step. Pure value type, unit-tested.
//

nonisolated struct FixedTimestepAccumulator: Sendable, Equatable {
    /// Physics step (s).
    let stepDuration: Double
    /// Most steps run for one display frame. Extra backlog is dropped (the sim slows down
    /// instead of spiralling when the GPU can't keep up).
    let maxStepsPerFrame: Int
    /// Longest elapsed time accepted for one frame (s). Longer gaps (app paused, debugger)
    /// are treated as this long.
    let maxFrameDelta: Double

    /// Time not yet consumed by a step (s). Always in `0..<stepDuration` after `advance`.
    private(set) var accumulated: Double = 0
    /// Total steps handed out since the last reset.
    private(set) var totalSteps: Int = 0
    /// Steps dropped because of the per-frame cap.
    private(set) var droppedSteps: Int = 0

    init(
        stepDuration: Double = PourPhysics.stepDuration,
        maxStepsPerFrame: Int = 4,
        maxFrameDelta: Double = 0.25
    ) {
        precondition(stepDuration > 0 && maxStepsPerFrame > 0)
        self.stepDuration = stepDuration
        self.maxStepsPerFrame = maxStepsPerFrame
        self.maxFrameDelta = maxFrameDelta
    }

    /// Adds the wall time since the previous frame and returns how many fixed steps to run now.
    mutating func advance(by elapsed: Double) -> Int {
        let delta = elapsed.isFinite ? min(max(elapsed, 0), maxFrameDelta) : 0
        accumulated += delta
        // Small tolerance so a frame of exactly one step duration never rounds down to zero.
        let tolerance = stepDuration * 1e-6
        var steps = Int(((accumulated + tolerance) / stepDuration).rounded(.down))
        if steps > maxStepsPerFrame {
            droppedSteps += steps - maxStepsPerFrame
            steps = maxStepsPerFrame
            accumulated = 0
        } else {
            accumulated = max(accumulated - Double(steps) * stepDuration, 0)
        }
        totalSteps += steps
        return steps
    }

    /// 0..<1: how far the display is between the last step and the next one.
    var interpolationAlpha: Double { min(accumulated / stepDuration, 1) }

    mutating func reset() {
        accumulated = 0
        totalSteps = 0
        droppedSteps = 0
    }
}
