//
//  MotionJitterTests.swift
//  PourfectTests
//
//  The haptic–gyro probe's statistics and verdict.
//

import Foundation
import simd
import Testing
@testable import Pourfect

struct MotionJitterTests {
    private let flat = SIMD3<Double>(0, 0, -1)

    @Test func stillSamplesHaveNoJitter() {
        let jitter = MotionJitter(
            rotationRates: Array(repeating: SIMD3(0.01, 0, 0), count: 100),
            gravities: Array(repeating: flat, count: 100)
        )
        #expect(jitter.rotationRMS < 1e-12)
        #expect(jitter.gravityJitterDegrees < 1e-6)
        #expect(jitter.sampleCount == 100)
    }

    @Test func rotationNoiseIsRMSAboutTheMean() {
        // Alternating ±0.1 rad/s around a 0.05 bias: RMS deviation 0.1.
        let rates = (0..<100).map { SIMD3<Double>($0.isMultiple(of: 2) ? 0.15 : -0.05, 0, 0) }
        let jitter = MotionJitter(rotationRates: rates, gravities: Array(repeating: flat, count: 100))
        #expect(abs(jitter.rotationRMS - 0.1) < 1e-9)
    }

    @Test func gravityJitterIsMeasuredInDegrees() {
        let angle = 1.0 * .pi / 180
        let gravities = (0..<100).map { i -> SIMD3<Double> in
            let a = i.isMultiple(of: 2) ? angle : -angle
            return SIMD3(sin(a), 0, -cos(a))
        }
        let jitter = MotionJitter(rotationRates: Array(repeating: .zero, count: 100), gravities: gravities)
        #expect(abs(jitter.gravityJitterDegrees - 1) < 1e-3)
    }

    @Test func tooFewSamplesAreEmpty() {
        #expect(MotionJitter(rotationRates: [.zero], gravities: [flat]) == .empty)
    }

    @Test(arguments: [
        (off: 0.010, on: 0.015, gravityOn: 0.05, verdict: HapticGyroReport.Verdict.negligible),
        (off: 0.010, on: 0.050, gravityOn: 0.05, verdict: .minor),
        (off: 0.010, on: 0.200, gravityOn: 0.05, verdict: .significant),
        (off: 0.010, on: 0.012, gravityOn: 1.50, verdict: .significant),
    ])
    func verdictComparesTheAddedNoise(off: Double, on: Double, gravityOn: Double, verdict: HapticGyroReport.Verdict) {
        let report = HapticGyroReport(
            hapticsOff: MotionJitter(rotationRMS: off, gravityJitterDegrees: 0.05, sampleCount: 300),
            hapticsOn: MotionJitter(rotationRMS: on, gravityJitterDegrees: gravityOn, sampleCount: 300)
        )
        #expect(report.verdict == verdict)
    }

    @Test func noSamplesIsInconclusive() {
        let report = HapticGyroReport(hapticsOff: .empty, hapticsOn: .empty)
        #expect(report.verdict == .inconclusive)
    }
}
