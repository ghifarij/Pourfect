//
//  PourMath.swift
//  Pourfect
//
//  Small numeric helpers shared by the pour input types.
//

import Foundation

nonisolated enum PourMath {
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
