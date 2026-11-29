//
//  JetModelTests.swift
//  PourfectTests
//

import Testing
@testable import Pourfect

struct JetModelTests {
    let jet = JetModel()

    @Test(arguments: [Float(0.02), 0.05, 0.10, 0.15])
    func impactSpeedIsFreeFall(height: Float) {
        #expect(isClose(JetModel.impactSpeed(height: height), (2 * 9.81 * height).squareRoot(), tolerance: 1e-5))
    }

    @Test func higherPourNeverFloatsMore() {
        let fractions = stride(from: Float(0), through: 0.15, by: 0.001).map(jet.floatFraction(height:))
        #expect(zip(fractions, fractions.dropFirst()).allSatisfy { $1 <= $0 })
        #expect(zip(fractions, fractions.dropFirst()).contains { $1 < $0 })
    }

    @Test func highPourDivesAndLowPourFloats() {
        #expect(jet.floatFraction(height: 0.10) == 0)
        #expect(jet.floatFraction(height: 0.015) == 1)
    }

    @Test func nearThresholdPourIsPartialAndMuddy() {
        let fraction = jet.floatFraction(height: 0.037)
        #expect(fraction > 0.2 && fraction < 0.8)
    }

    @Test func stillStreamDoesNotSlice() {
        #expect(jet.sinkStrength(surfaceSpeed: 0, streamRadius: 0.03, height: 0.06) == 0)
    }

    @Test func cutThroughDefaultsGiveAStrongSink() {
        let sink = jet.sinkStrength(surfaceSpeed: 4, streamRadius: 0.032, height: 0.06)
        #expect(isClose(sink, 0.9, tolerance: 0.01))
    }

    @Test func fasterPassSinksMore() {
        let speeds: [Float] = [1, 2, 2.5, 3, 4]
        let sinks = speeds.map { jet.sinkStrength(surfaceSpeed: $0, streamRadius: 0.032, height: 0.06) }
        #expect(zip(sinks, sinks.dropFirst()).allSatisfy { $1 >= $0 })
        #expect((sinks.first ?? 1) < (sinks.last ?? 0))
    }

    @Test func thickStreamSlicesLess() {
        let thin = jet.sinkStrength(surfaceSpeed: 4, streamRadius: 0.03, height: 0.06)
        let thick = jet.sinkStrength(surfaceSpeed: 4, streamRadius: 0.09, height: 0.06)
        #expect(thick < thin)
        #expect(thick > 0)
    }

    @Test func lowStreamSlicesLess() {
        let low = jet.sinkStrength(surfaceSpeed: 4, streamRadius: 0.03, height: 0.015)
        let lifted = jet.sinkStrength(surfaceSpeed: 4, streamRadius: 0.03, height: 0.06)
        #expect(low < lifted)
    }

    @Test func momentumFluxIsDensityTimesFlowTimesSpeed() {
        let flux = jet.momentumFlux(flowRate: 8, height: 0.10)
        let expected = 1030 * 8e-6 * JetModel.impactSpeed(height: 0.10)
        #expect(isClose(flux, expected, tolerance: 1e-6))
    }

    @Test func noFlowIsIdle() {
        let pitcher = PitcherOutput(height: 0.1, flowRate: 0, streamRadius: 0, lowness: 0, cutAmount: 0)
        let frame = jet.frame(pitcher: pitcher, impact: SIMD2(0.1, 0.2), impactVelocity: .zero, surfaceSpeed: 0)
        #expect(frame.isPouring == false)
        #expect(frame.flowRate == 0)
        #expect(frame.floatFraction == 0)
    }

    @Test func pouringFrameCarriesThePitcher() {
        let pitcher = PitcherOutput(height: 0.015, flowRate: 12, streamRadius: 0.08, lowness: 1, cutAmount: 0)
        let frame = jet.frame(pitcher: pitcher, impact: SIMD2(0.1, 0.2), impactVelocity: SIMD2(0.5, 0), surfaceSpeed: 0.5)
        #expect(frame.isPouring)
        #expect(frame.flowRate == 12)
        #expect(frame.streamRadius == 0.08)
        #expect(frame.impact == SIMD2(0.1, 0.2))
        #expect(frame.impactVelocity == SIMD2(0.5, 0))
        #expect(frame.floatFraction == 1)
        #expect(isClose(frame.impactSpeed, JetModel.impactSpeed(height: 0.015)))
    }
}
