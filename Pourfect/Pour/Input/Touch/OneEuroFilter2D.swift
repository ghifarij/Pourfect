//
//  OneEuroFilter2D.swift
//  Pourfect
//
//  Speed-adaptive low-pass (Casiez, Roussel & Vogel, CHI 2012): heavy smoothing when the
//  finger is still (no jitter), light smoothing when it moves fast (no lag).
//

import simd

nonisolated struct OneEuroFilter2D: Sendable, Equatable {
    var minCutoff: Double
    var beta: Double
    var derivativeCutoff: Double

    private(set) var value: SIMD2<Double>?
    private var derivative: SIMD2<Double> = .zero

    init(minCutoff: Double, beta: Double, derivativeCutoff: Double) {
        self.minCutoff = minCutoff
        self.beta = beta
        self.derivativeCutoff = derivativeCutoff
    }

    @discardableResult
    mutating func filter(_ x: SIMD2<Double>, dt: Double) -> SIMD2<Double> {
        guard let previous = value, dt > 0 else {
            if value == nil { value = x }
            return value ?? x
        }
        let rawDerivative = (x - previous) / dt
        derivative += (rawDerivative - derivative) * PourMath.lowPassAlpha(cutoff: derivativeCutoff, dt: dt)
        let cutoff = minCutoff + beta * simd_length(derivative)
        let next = previous + (x - previous) * PourMath.lowPassAlpha(cutoff: cutoff, dt: dt)
        value = next
        return next
    }

    mutating func reset(to x: SIMD2<Double>? = nil) {
        value = x
        derivative = .zero
    }
}
