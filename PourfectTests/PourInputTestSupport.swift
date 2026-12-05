//
//  PourInputTestSupport.swift
//  PourfectTests
//
//  Helpers for the pour input tests. CPU only.
//

import CoreGraphics
import simd
@testable import Pourfect

func isClose(_ a: Float, _ b: Float, tolerance: Float = 1e-4) -> Bool {
    abs(a - b) <= tolerance
}

func isClose(_ a: SIMD2<Float>, _ b: SIMD2<Float>, tolerance: Float = 1e-4) -> Bool {
    simd_length(a - b) <= tolerance
}

/// Gravity for a cup tilted by `degrees` with the liquid pooling toward the bottom of the screen.
func tiltedPose(degrees: Float) -> CupPose {
    let angle = degrees * .pi / 180
    return CupPose(gravity: SIMD3(0, -sin(angle), -cos(angle)), rotationRate: .zero)
}

extension CupGeometry {
    /// Where to put the fingertip so the stream lands on `cup` (the stream is offset above the finger).
    func fingertip(for cup: SIMD2<Float>, offset: Double = PourTuning.standard.fingertipOffset) -> CGPoint {
        let landing = viewPoint(fromCup: cup)
        return CGPoint(x: landing.x, y: landing.y + offset)
    }
}
