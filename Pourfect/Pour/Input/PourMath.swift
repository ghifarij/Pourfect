//
//  PourMath.swift
//  Pourfect
//
//  Small numeric helpers shared by the pour input types.
//

import Foundation

nonisolated enum PourMath {
    /// Hermite smoothstep: 0 at or below `edge0`, 1 at or above `edge1`, smooth in between.
    static func smoothstep(_ edge0: Float, _ edge1: Float, _ x: Float) -> Float {
        guard edge1 != edge0 else { return x < edge0 ? 0 : 1 }
        let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
        return t * t * (3 - 2 * t)
    }

    static func clamp01(_ x: Float) -> Float { min(max(x, 0), 1) }

    static func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }

    /// Blend factor for a first-order low-pass with time constant `tau` over `dt`.
    /// Exact for any step size, so filters behave the same at 60, 100 or 240 Hz.
    static func lowPassAlpha(timeConstant tau: Double, dt: Double) -> Double {
        guard dt > 0 else { return 0 }
        guard tau > 0 else { return 1 }
        return 1 - exp(-dt / tau)
    }

    /// Blend factor for a low-pass with a cutoff frequency (Hz) over `dt`.
    static func lowPassAlpha(cutoff: Double, dt: Double) -> Double {
        guard cutoff > 0 else { return 0 }
        return lowPassAlpha(timeConstant: 1 / (2 * .pi * cutoff), dt: dt)
    }
}
