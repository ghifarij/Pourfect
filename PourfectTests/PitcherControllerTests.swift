//
//  PitcherControllerTests.swift
//  PourfectTests
//

import Testing
@testable import Pourfect

struct PitcherControllerTests {
    let dt = PourPhysics.stepDuration
    let tuning = PourTuning.standard
    var pitcher = PitcherController()

    private static func radians(_ degrees: Float) -> Float { degrees * .pi / 180 }

    /// Runs the pitcher for `seconds` with a fixed input and returns every output.
    private mutating func run(_ input: PitcherInput, seconds: Double) -> [PitcherOutput] {
        (0..<Int((seconds / dt).rounded())).map { _ in pitcher.update(input, dt: dt) }
    }

    // MARK: Height

    @Test mutating func staysHighWhileTheCupFills() throws {
        let out = try #require(run(PitcherInput(fillFraction: 0.3, tiltAngle: 0, isPressed: true), seconds: 3).last)
        #expect(isClose(out.height, tuning.highPourHeight, tolerance: 1e-4))
    }

    @Test mutating func staysHighWhenHalfFullButStillTilted() throws {
        let input = PitcherInput(fillFraction: 0.6, tiltAngle: Self.radians(40), isPressed: true)
        let out = try #require(run(input, seconds: 3).last)
        #expect(isClose(out.height, tuning.highPourHeight, tolerance: 1e-4))
    }

    @Test mutating func dropsLowOnceHalfFullAndLevel() throws {
        let input = PitcherInput(fillFraction: 0.6, tiltAngle: Self.radians(5), isPressed: true)
        let out = try #require(run(input, seconds: 3).last)
        #expect(isClose(out.height, tuning.lowPourHeight, tolerance: 5e-4))
    }

    @Test(arguments: [
        (fill: Float(0.2), tilt: Float(0), low: false),
        (fill: 0.35, tilt: 0, low: false),
        (fill: 0.6, tilt: 0, low: true),
        (fill: 0.6, tilt: 15, low: true),
        (fill: 0.6, tilt: 35, low: false),
        (fill: 0.9, tilt: 45, low: false),
    ])
    func lowPourNeedsHalfFullAndNearLevel(fill: Float, tilt: Float, low: Bool) {
        let target = pitcher.targetLowness(fillFraction: fill, tiltAngle: Self.radians(tilt))
        #expect((target > 0.9) == low)
        #expect((target < 0.1) == (low == false))
    }

    @Test mutating func heightComesDownSmoothlyAsTheCupFills() {
        var heights: [Float] = []
        let steps = Int(10 / dt)
        for i in 0..<steps {
            let fill = 0.3 + 0.4 * Float(i) / Float(steps)
            heights.append(pitcher.update(PitcherInput(fillFraction: fill, tiltAngle: 0, isPressed: true), dt: dt).height)
        }
        let deltas = zip(heights, heights.dropFirst()).map { $1 - $0 }
        #expect(deltas.allSatisfy { $0 <= 1e-6 })   // never goes back up
        #expect(deltas.map(abs).max() ?? 0 < 0.004)  // no jumps: at most 4 mm per step
        #expect(isClose(heights.last ?? 0, tuning.lowPourHeight, tolerance: 1e-3))
    }

    @Test mutating func levellingTheCupSuddenlyStillLowersSmoothly() {
        _ = run(PitcherInput(fillFraction: 0.6, tiltAngle: Self.radians(40), isPressed: true), seconds: 1)
        let heights = run(PitcherInput(fillFraction: 0.6, tiltAngle: 0, isPressed: true), seconds: 2).map(\.height)
        let largestStep = zip(heights, heights.dropFirst()).map { abs($1 - $0) }.max() ?? 0
        #expect(largestStep < 0.004)
        #expect(isClose(heights.last ?? 0, tuning.lowPourHeight, tolerance: 1e-3))
    }

    // MARK: Flow

    @Test mutating func flowRampsUpOverAboutAThirdOfASecond() {
        let flows = run(PitcherInput(fillFraction: 0.2, tiltAngle: 0, isPressed: true), seconds: 0.5).map(\.flowRate)
        let atStart = flows[0]
        let halfway = flows[Int(0.15 / dt) - 1]
        let atRampEnd = flows[Int(0.3 / dt) - 1]
        #expect(atStart < 0.1)
        #expect(halfway > 0.35 * tuning.highPourFlow && halfway < 0.65 * tuning.highPourFlow)
        #expect(isClose(atRampEnd, tuning.highPourFlow, tolerance: 0.01))
        #expect(zip(flows, flows.dropFirst()).allSatisfy { $1 >= $0 })
    }

    @Test mutating func flowStopsShortlyAfterLift() throws {
        _ = run(PitcherInput(fillFraction: 0.2, tiltAngle: 0, isPressed: true), seconds: 1)
        let after = run(PitcherInput(fillFraction: 0.2, tiltAngle: 0, isPressed: false), seconds: tuning.flowRampDownTime + 2 * dt)
        let last = try #require(after.last)
        #expect(last.flowRate < 1e-3)
        #expect((after.first?.flowRate ?? 0) > 1)   // tips back, doesn't snap off
    }

    // MARK: Defaults

    @Test mutating func highPourDefaults() throws {
        let out = try #require(run(PitcherInput(fillFraction: 0.2, tiltAngle: 0, isPressed: true), seconds: 1).last)
        #expect(isClose(out.height, 0.10, tolerance: 1e-4))
        #expect(isClose(out.flowRate, 8, tolerance: 0.01))
        #expect(isClose(out.streamRadius, 0.04, tolerance: 0.005))
    }

    @Test mutating func lowPourDefaults() throws {
        let out = try #require(run(PitcherInput(fillFraction: 0.7, tiltAngle: 0, isPressed: true), seconds: 4).last)
        #expect(isClose(out.height, 0.015, tolerance: 5e-4))
        #expect(out.flowRate >= 10 && out.flowRate <= 14)
        #expect(isClose(out.streamRadius, 0.08, tolerance: 0.008))
    }

    @Test mutating func fastPassWhileLowIsACutThrough() throws {
        _ = run(PitcherInput(fillFraction: 0.7, tiltAngle: 0, isPressed: true), seconds: 4)
        let cutting = PitcherInput(fillFraction: 0.7, tiltAngle: 0, isPressed: true, surfaceSpeed: 4)
        let out = try #require(run(cutting, seconds: 0.5).last)
        #expect(isClose(out.height, 0.06, tolerance: 1e-3))
        #expect(isClose(out.flowRate, 4, tolerance: 0.1))
        #expect(out.streamRadius < 0.04)   // thinner than either pour
        #expect(out.cutAmount > 0.95)
    }

    @Test mutating func fastMovesWhileFillingHighAreNotACut() throws {
        let input = PitcherInput(fillFraction: 0.2, tiltAngle: 0, isPressed: true, surfaceSpeed: 4)
        let out = try #require(run(input, seconds: 1).last)
        #expect(isClose(out.height, tuning.highPourHeight, tolerance: 1e-4))
        #expect(isClose(out.flowRate, tuning.highPourFlow, tolerance: 0.01))
    }

    // MARK: Finger pressure

    @Test(arguments: [
        (ratio: Float(1), expected: Float(1)),
        (ratio: 1.05, expected: 1),          // inside the dead zone
        (ratio: 0.95, expected: 1),
        (ratio: 1.33, expected: 1.3),        // full scale
        (ratio: 2.0, expected: 1.3),         // clamped
        (ratio: 0.5, expected: 0.7),
        (ratio: .nan, expected: 1),          // noisy input never breaks flow
    ])
    func fingerPressureModulatesFlowWithinThirtyPercent(ratio: Float, expected: Float) {
        #expect(isClose(pitcher.pressureMultiplier(ratio), expected, tolerance: 1e-3))
    }

    @Test func fingerPressureCanBeTurnedOff() {
        var tuning = PourTuning.standard
        tuning.touchRadiusModulatesFlow = false
        #expect(PitcherController(tuning: tuning).pressureMultiplier(1.5) == 1)
    }
}
