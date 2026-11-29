//
//  SimulationCoreTests.swift
//  PourfectTests
//
//  Fast CPU-only tests for the pure parts of the pour simulation.
//

import Testing
import Metal
import simd
@testable import Pourfect

struct SimulationQualityTests {
    @Test func apple8AndNewerGetStandard() {
        #expect(SimulationQuality.recommended(supportsFamily: { $0 == .apple8 || $0 == .apple5 }) == .standard)
    }

    @Test func olderGPUsGetReduced() {
        // A12 = Apple5 family only.
        #expect(SimulationQuality.recommended(supportsFamily: { $0 == .apple5 }) == .reduced)
    }

    @Test func onlyMaterialResolutionScales() {
        #expect(SimulationQuality.standard.materialResolution == 1024)
        #expect(SimulationQuality.reduced.materialResolution == 512)
        #expect(SimulationQuality.velocityResolution == 256)
        #expect(SimulationQuality.bulkResolution == 128)
    }
}

struct FixedTimestepAccumulatorTests {
    @Test func sixtyHertzRunsOneStepPerFrame() {
        var acc = FixedTimestepAccumulator()
        let steps = (0..<600).map { _ in acc.advance(by: 1.0 / 60.0) }
        #expect(steps.allSatisfy { $0 == 1 })
        #expect(acc.totalSteps == 600)
    }

    @Test func oneTwentyHertzAlternates() {
        var acc = FixedTimestepAccumulator()
        let steps = (0..<240).map { _ in acc.advance(by: 1.0 / 120.0) }
        #expect(steps.reduce(0, +) == 120)
        #expect(steps.allSatisfy { $0 <= 1 })
    }

    @Test func catchUpIsCappedAndBacklogDropped() {
        var acc = FixedTimestepAccumulator(maxStepsPerFrame: 4, maxFrameDelta: 1)
        #expect(acc.advance(by: 0.2) == 4)       // 12 steps owed, 4 allowed
        #expect(acc.droppedSteps == 8)
        #expect(acc.accumulated == 0)
        #expect(acc.advance(by: 1.0 / 60.0) == 1)
    }

    @Test func longGapsAreClamped() {
        var acc = FixedTimestepAccumulator(maxStepsPerFrame: 100, maxFrameDelta: 0.25)
        #expect(acc.advance(by: 10) == 15)       // 0.25 s at 60 Hz
    }

    @Test func invalidElapsedTimeRunsNothing() {
        var acc = FixedTimestepAccumulator()
        #expect(acc.advance(by: -1) == 0)
        #expect(acc.advance(by: .nan) == 0)
        #expect(acc.advance(by: .infinity) == 0)
    }

    @Test func remainderCarriesOver() {
        var acc = FixedTimestepAccumulator()
        #expect(acc.advance(by: 0.01) == 0)
        #expect(acc.advance(by: 0.01) == 1)
        #expect(abs(acc.interpolationAlpha - (0.02 - 1.0 / 60.0) * 60) < 1e-9)
        acc.reset()
        #expect(acc.accumulated == 0 && acc.totalSteps == 0)
    }
}

struct FrameStatsWindowTests {
    @Test func percentileUsesNearestRank() {
        let values = (1...100).map(Double.init)
        #expect(FrameStatsWindow.percentile(values, 0.95) == 95)
        #expect(FrameStatsWindow.percentile([], 0.95) == 0)
        #expect(FrameStatsWindow.percentile([7], 0.95) == 7)
    }

    @Test func windowKeepsLastTwoSeconds() {
        var w = FrameStatsWindow(window: 2)
        for i in 0..<300 { w.recordFrame(at: Double(i) / 60, interval: 1.0 / 60, steps: 1) }
        #expect(w.samples.count <= 121)
        #expect(abs(w.framesPerSecond - 60) < 1e-6)
        #expect(abs(w.stepsPerSecond - 60) < 1e-6)
        #expect(abs(w.p95FrameMilliseconds - 1000.0 / 60) < 1e-6)
    }

    @Test func gpuMeansAndMissingSimTime() {
        var w = FrameStatsWindow()
        w.recordGPU(at: 0, frameMilliseconds: 2, simulationMilliseconds: nil)
        w.recordGPU(at: 0.1, frameMilliseconds: 4, simulationMilliseconds: nil)
        #expect(w.meanFrameGPUMilliseconds == 3)
        #expect(w.meanSimulationGPUMilliseconds == nil)
        w.recordGPU(at: 0.2, frameMilliseconds: 3, simulationMilliseconds: 1.5)
        #expect(w.meanSimulationGPUMilliseconds == 1.5)
    }
}

struct FoamSnapshotTests {
    @Test(arguments: [
        (UInt16(0x0000), Float(0)),
        (UInt16(0x3C00), Float(1)),
        (UInt16(0xC000), Float(-2)),
        (UInt16(0x3800), Float(0.5)),
        (UInt16(0x7BFF), Float(65504)),
        (UInt16(0x0001), Float(5.9604645e-8)),
        (UInt16(0x7C00), Float.infinity),
    ])
    func halfConversion(bits: UInt16, expected: Float) {
        #expect(FoamSnapshot.float(fromHalf: bits) == expected)
    }

    @Test func halfNaNStaysNaN() {
        #expect(FoamSnapshot.float(fromHalf: 0x7E00).isNaN)
    }

    @Test func decodesInterleavedChannels() {
        // 2×1: texel 0 = (F 1, C 0.5, M 0, age 1), texel 1 = (F 0, C 1, M 0.5, age 0)
        let s = FoamSnapshot(width: 2, height: 1, halfRGBA: [0x3C00, 0x3800, 0, 0x3C00, 0, 0x3C00, 0x3800, 0])
        #expect(s.foam == [1, 0])
        #expect(s.crema == [0.5, 1])
        #expect(s.milk == [0, 0.5])
    }

    @Test func cupPointsCoverTheUnitSquareBottomUp() {
        let s = FoamSnapshot(width: 4, height: 4, foam: .init(repeating: 0, count: 16), crema: .init(repeating: 0, count: 16), milk: .init(repeating: 0, count: 16))
        #expect(s.cupPoint(column: 0, row: 0) == SIMD2(-0.75, -0.75))
        #expect(s.cupPoint(column: 3, row: 3) == SIMD2(0.75, 0.75))
    }

    /// Foam = 1 on the right half (x > 0), 0 elsewhere.
    private func halfFoam(_ n: Int) -> FoamSnapshot {
        var foam = [Float](repeating: 0, count: n * n)
        for row in 0..<n { for column in n / 2..<n { foam[row * n + column] = 1 } }
        return FoamSnapshot(width: n, height: n, foam: foam, crema: .init(repeating: 1, count: n * n), milk: .init(repeating: 0, count: n * n))
    }

    @Test func coverageAndCentroid() throws {
        let s = halfFoam(64)
        #expect(abs(s.foamCoverage() - 0.5) < 0.01)
        let c = try #require(s.foamCentroid())
        #expect(c.x > 0.4 && c.x < 0.6)
        #expect(abs(c.y) < 1e-4)
        let empty = FoamSnapshot(width: 2, height: 2, foam: [0, 0, 0, 0], crema: [1, 1, 1, 1], milk: [0, 0, 0, 0])
        #expect(empty.foamCentroid() == nil)
        #expect(empty.foamCoverage() == 0)
    }

    @Test func bilinearSampling() {
        let s = halfFoam(64)
        #expect(s.foam(at: SIMD2(0.5, 0)) == 1)
        #expect(s.foam(at: SIMD2(-0.5, 0)) == 0)
        #expect(abs(s.foam(at: SIMD2(0, 0)) - 0.5) < 1e-5)
    }

    @Test func downsamplingAverages() {
        let s = halfFoam(8).downsampled(by: 4)
        #expect(s.width == 2 && s.height == 2)
        #expect(s.foam == [0, 1, 0, 1])
        #expect(s.crema == [1, 1, 1, 1])
    }
}

struct BulkLiquidModelTests {
    @Test func bowlVolumeMatchesCapacity() {
        let grid = BowlQuadrature(radial: 80, angular: 96)
        let rim = grid.volume(offset: CupBowl.rimHeight, slope: .zero) * CupBowl.millilitresPerUnitVolume
        #expect(rim > Double(PourPhysics.cupCapacity))       // a full cup sits just below the rim
        #expect(rim < Double(PourPhysics.cupCapacity) * 1.12)
    }

    private func step(fill: Float, tiltDegrees: Float) -> PourStep {
        let a = tiltDegrees * .pi / 180
        return PourStep(jet: .idle, pose: CupPose(gravity: SIMD3(0, -sin(a), -cos(a)), rotationRate: .zero),
                        fillFraction: fill, time: 0)
    }

    @Test func fillingRaisesTheSurfaceAndWidensIt() {
        var a = BulkLiquidModel(), b = BulkLiquidModel()
        let low = a.advance(step(fill: 0, tiltDegrees: 0), dt: 1.0 / 60, tuning: .standard, reduceMotion: false)
        let high = b.advance(step(fill: 0.5, tiltDegrees: 0), dt: 1.0 / 60, tuning: .standard, reduceMotion: false)
        #expect(high.surfaceOffset > low.surfaceOffset)
        #expect(high.wetRadius > low.wetRadius)
        #expect(simd_length(low.wetCenter) < 0.01)
    }

    @Test func tiltPoolsLiquidTowardTheLowRim() {
        var m = BulkLiquidModel()
        let s = m.advance(step(fill: 0, tiltDegrees: 30), dt: 1.0 / 60, tuning: .standard, reduceMotion: false)
        // Gravity points to −y in the cup frame, so the liquid sits toward −y and the surface
        // (level in the world) rises toward −y in cup coordinates.
        #expect(s.wetCenter.y < -0.15)
        #expect(s.surfaceSlope.y < -0.5)
    }

    @Test func tiltChangeStartsASloshThatDecays() {
        var m = BulkLiquidModel()
        _ = m.advance(step(fill: 0.5, tiltDegrees: 10), dt: 1.0 / 60, tuning: .standard, reduceMotion: false)
        var peak: Float = 0
        var last = BulkState.empty
        for _ in 0..<300 {
            last = m.advance(step(fill: 0.5, tiltDegrees: 0), dt: 1.0 / 60, tuning: .standard, reduceMotion: false)
            peak = max(peak, simd_length(last.sloshVelocity))
        }
        #expect(peak > 0.01)
        #expect(simd_length(last.sloshVelocity) < peak * 0.05)
        #expect(simd_length(last.surfaceSlope) < 0.01)
    }
}

struct JetSubmodelTests {
    private func jet(height: Float, flow: Float, float: Float, radius: Float, sink: Float) -> JetFrame {
        JetFrame(isPouring: true, impact: .zero, impactVelocity: .zero, flowRate: flow, height: height,
                 impactSpeed: (2 * PourPhysics.gravity * height).squareRoot(), streamRadius: radius,
                 floatFraction: float, sinkStrength: sink)
    }

    @Test func highPourSinksLowPourFloats() {
        let high = JetSubmodel.parameters(for: jet(height: 0.10, flow: 8, float: 0.05, radius: 0.04, sink: 0), tuning: .standard)
        let low = JetSubmodel.parameters(for: jet(height: 0.015, flow: 12, float: 0.9, radius: 0.08, sink: 0), tuning: .standard)
        #expect(high.sinkRate > high.floatRate * 3)
        #expect(low.floatRate > low.sinkRate * 3)
        #expect(low.plungeRate < high.plungeRate)
        #expect(simd_length(low.push) > simd_length(high.push))
    }

    @Test func nearThresholdPoursMixMost() {
        let clean = JetSubmodel.parameters(for: jet(height: 0.02, flow: 10, float: 0.95, radius: 0.08, sink: 0), tuning: .standard)
        let muddy = JetSubmodel.parameters(for: jet(height: 0.04, flow: 10, float: 0.5, radius: 0.06, sink: 0), tuning: .standard)
        #expect(muddy.mixRate > clean.mixRate * 10)
    }

    @Test func sweepingStreamFloatsLessAndCutsMore() {
        var still = jet(height: 0.015, flow: 12, float: 0.9, radius: 0.08, sink: 0)
        var sweeping = still
        sweeping.impactVelocity = SIMD2(4, 0)
        still.impactVelocity = .zero
        let a = JetSubmodel.parameters(for: still, tuning: .standard)
        let b = JetSubmodel.parameters(for: sweeping, tuning: .standard)
        #expect(b.floatRate < a.floatRate * 0.6)
        #expect(b.sinkConsume > a.sinkConsume * 5)
        #expect(simd_length(b.push) < simd_length(a.push))
    }

    @Test func idleStreamDoesNothing() {
        var j = jet(height: 0.1, flow: 8, float: 0.05, radius: 0.04, sink: 0)
        j.isPouring = false
        #expect(JetSubmodel.parameters(for: j, tuning: .standard) == .idle)
    }
}

struct ScriptedPourTests {
    @Test(arguments: ScriptedPattern.allCases)
    func highPourFillsAboutHalfTiltedThenLevels(pattern: ScriptedPattern) {
        let script = ScriptedPour(pattern: pattern)
        let dt = PourPhysics.stepDuration
        var fill: Float = 0
        var t = 0.0
        while t < ScriptedPour.highEnd {
            let h = script.hand(at: t)
            if h.pouring { fill += h.flowRate * Float(dt) / (PourPhysics.cupCapacity - PourPhysics.espressoVolume) }
            t += dt
        }
        #expect(abs(fill - 0.5) < 0.03)
        #expect(script.hand(at: 2).cupTilt == 30)
        #expect(script.hand(at: 2).height == 0.10)
        let low = script.hand(at: script.lowStart + 0.2)
        #expect(low.height < 0.02 && low.floatFraction > 0.85)
        #expect(script.hand(at: script.duration + 1).pouring == false)
        #expect(script.tilt(at: script.duration) == 0)
    }

    @Test(arguments: [ScriptedPattern.heart, .rosetta])
    func cutThroughMovesForwardAtCutSpeed(pattern: ScriptedPattern) {
        let script = ScriptedPour(pattern: pattern)
        let a = script.hand(at: script.duration - 0.2)
        let b = script.hand(at: script.duration - 0.1)
        #expect(a.sinkStrength > 0.8 && a.height > 0.05)
        #expect(abs((b.impact.y - a.impact.y) / 0.1 - 1.5) < 0.05)
    }
}
