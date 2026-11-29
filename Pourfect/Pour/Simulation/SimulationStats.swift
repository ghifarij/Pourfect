//
//  SimulationStats.swift
//  Pourfect
//
//  Performance numbers reported by `PourMetalView`, plus the pure rolling window that
//  produces them.
//

import Foundation

nonisolated struct SimulationStats: Sendable, Equatable {
    /// Displayed frames per second over the window.
    var framesPerSecond: Double
    /// Fixed physics steps per second over the window (60 when keeping up).
    var stepsPerSecond: Double
    /// Mean GPU time of the simulation passes per frame (ms). `nil` when the GPU has no
    /// stage-boundary timestamp counters (for example the Simulator).
    var simulationGPUMilliseconds: Double?
    /// Mean GPU time of a whole frame command buffer, simulation + render (ms).
    var frameGPUMilliseconds: Double
    /// 95th percentile of frame-to-frame time over the last 2 s (ms).
    var p95FrameMilliseconds: Double
    var thermalState: ProcessInfo.ThermalState

    static let zero = SimulationStats(
        framesPerSecond: 0, stepsPerSecond: 0, simulationGPUMilliseconds: nil,
        frameGPUMilliseconds: 0, p95FrameMilliseconds: 0, thermalState: .nominal
    )
}

/// Rolling window of frame samples (default 2 s). Pure, unit-tested.
nonisolated struct FrameStatsWindow: Sendable {
    struct Sample: Sendable, Equatable {
        var time: Double
        var frameInterval: Double
        var steps: Int
    }

    let window: Double
    private(set) var samples: [Sample] = []
    private var gpuFrame: [(time: Double, ms: Double)] = []
    private var gpuSim: [(time: Double, ms: Double)] = []

    init(window: Double = 2.0) { self.window = window }

    mutating func recordFrame(at time: Double, interval: Double, steps: Int) {
        samples.append(Sample(time: time, frameInterval: interval, steps: steps))
        trim(now: time)
    }

    mutating func recordGPU(at time: Double, frameMilliseconds: Double, simulationMilliseconds: Double?) {
        gpuFrame.append((time, frameMilliseconds))
        if let simulationMilliseconds { gpuSim.append((time, simulationMilliseconds)) }
        trim(now: time)
    }

    private mutating func trim(now: Double) {
        let cutoff = now - window
        samples.removeAll { $0.time < cutoff }
        gpuFrame.removeAll { $0.time < cutoff }
        gpuSim.removeAll { $0.time < cutoff }
    }

    /// Frames per second across the window.
    var framesPerSecond: Double {
        let total = samples.reduce(0) { $0 + $1.frameInterval }
        return total > 0 ? Double(samples.count) / total : 0
    }

    var stepsPerSecond: Double {
        let total = samples.reduce(0) { $0 + $1.frameInterval }
        return total > 0 ? Double(samples.reduce(0) { $0 + $1.steps }) / total : 0
    }

    /// Nearest-rank 95th percentile of frame intervals, in milliseconds.
    var p95FrameMilliseconds: Double {
        Self.percentile(samples.map { $0.frameInterval * 1000 }, 0.95)
    }

    var meanFrameGPUMilliseconds: Double {
        gpuFrame.isEmpty ? 0 : gpuFrame.reduce(0) { $0 + $1.ms } / Double(gpuFrame.count)
    }

    var meanSimulationGPUMilliseconds: Double? {
        gpuSim.isEmpty ? nil : gpuSim.reduce(0) { $0 + $1.ms } / Double(gpuSim.count)
    }

    func stats(thermalState: ProcessInfo.ThermalState) -> SimulationStats {
        SimulationStats(
            framesPerSecond: framesPerSecond,
            stepsPerSecond: stepsPerSecond,
            simulationGPUMilliseconds: meanSimulationGPUMilliseconds,
            frameGPUMilliseconds: meanFrameGPUMilliseconds,
            p95FrameMilliseconds: p95FrameMilliseconds,
            thermalState: thermalState
        )
    }

    /// Nearest-rank percentile (p in 0...1). Empty input → 0.
    static func percentile(_ values: [Double], _ p: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        let rank = Int((p * Double(sorted.count)).rounded(.up))
        return sorted[min(max(rank - 1, 0), sorted.count - 1)]
    }
}
