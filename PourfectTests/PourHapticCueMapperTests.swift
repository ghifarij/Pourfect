//
//  PourHapticCueMapperTests.swift
//  PourfectTests
//

import Testing
@testable import Pourfect

struct PourHapticCueMapperTests {
    var mapper = PourHapticCueMapper()

    private func pouring(flow: Float = 12, height: Float = 0.015, float: Float = 1) -> JetFrame {
        var jet = JetFrame.idle
        jet.isPouring = true
        jet.flowRate = flow
        jet.height = height
        jet.impactSpeed = JetModel.impactSpeed(height: height)
        jet.floatFraction = float
        return jet
    }

    @Test mutating func silentWhenNotPouring() {
        let cue = mapper.cue(for: .idle, signals: GestureSignals(), time: 0)
        #expect(cue.intensity == 0)
        #expect(cue.transients.isEmpty)
    }

    @Test func intensityHasAFloorAndRisesWithFlow() {
        let flows: [Float] = [0.1, 2, 6, 10, 14]
        let intensities = flows.map(mapper.intensity(forFlow:))
        #expect(intensities.allSatisfy { $0 >= PourTuning.standard.hapticMinIntensity })
        #expect(zip(intensities, intensities.dropFirst()).allSatisfy { $1 >= $0 })
        #expect(isClose(intensities.last ?? 0, 1))
    }

    @Test func higherStreamIsSharper() {
        let low = mapper.sharpness(forImpactSpeed: JetModel.impactSpeed(height: 0.015))
        let high = mapper.sharpness(forImpactSpeed: JetModel.impactSpeed(height: 0.10))
        #expect(high > low)
    }

    @Test mutating func foamCatchFiresOncePerPour() {
        // Lowering, a cut-through that sinks everything, then floating again.
        let floats: [Float] = [0, 0, 0.3, 0.6, 1, 1, 0, 0.1, 0.9, 1]
        var catches = 0
        for (i, float) in floats.enumerated() {
            catches += mapper.cue(for: pouring(float: float), signals: GestureSignals(), time: Double(i)).transients
                .count(where: { $0 == .foamSurfaced })
        }
        #expect(catches == 1)
        mapper.reset()
        let nextPour = mapper.cue(for: pouring(float: 1), signals: GestureSignals(), time: 20)
        #expect(nextPour.transients.contains(.foamSurfaced))
    }

    @Test mutating func cutThroughOnsetTaps() {
        _ = mapper.cue(for: pouring(), signals: GestureSignals(), time: 0)
        let cue = mapper.cue(for: pouring(), signals: GestureSignals(cutThroughBegan: true), time: 0.1)
        #expect(cue.transients == [.cutThrough])
    }

    @Test mutating func fastWiggleReversalsAreRateLimited() {
        _ = mapper.cue(for: pouring(), signals: GestureSignals(), time: 0)   // spend the foam catch
        let reversal = GestureSignals(wiggleReversal: true)
        let times = [1.0, 1.05, 1.2, 1.25, 1.4]
        let taps = times.map { mapper.cue(for: pouring(), signals: reversal, time: $0).transients.contains(.wiggleReversal) }
        #expect(taps == [true, false, true, false, true])
    }
}
