//
//  JetModel.swift
//  Pourfect
//
//  The milk stream where it meets the surface: how fast it lands and how wide its footprint is.
//

import simd

nonisolated enum JetModel {
    /// Impact speed (m/s) for a free fall from `height` (m): v = √(2gH).
    static func impactSpeed(height: Float) -> Float {
        sqrt(2 * PourPhysics.gravity * max(height, 0))
    }

    /// Stream radius at the surface (cup radii). Continuity gives the free jet radius
    /// r = √(Q / (π v)) with v = √(2 g H); the footprint is a little wider than the jet.
    static func streamRadius(flowRate: Float, height: Float, footprintScale: Float) -> Float {
        guard flowRate > 0 else { return 0 }
        let speed = max(impactSpeed(height: height), 0.05)
        let area = flowRate * 1e-6 / speed  // m²
        let jetRadius = sqrt(area / .pi)    // m
        return footprintScale * jetRadius / (PourPhysics.cupDiameter / 2)
    }
}
