//
//  JetModelTests.swift
//  PourfectTests
//

import Testing
@testable import Pourfect

struct JetModelTests {
    @Test(arguments: [Float(0.02), 0.05, 0.10, 0.15])
    func impactSpeedIsFreeFall(height: Float) {
        #expect(isClose(JetModel.impactSpeed(height: height), (2 * 9.81 * height).squareRoot(), tolerance: 1e-5))
    }

    @Test func noFlowHasNoStream() {
        #expect(JetModel.streamRadius(flowRate: 0, height: 0.1, footprintScale: 1) == 0)
    }

    @Test func moreFlowWidensAndAHigherPourThinsTheStream() {
        let base = JetModel.streamRadius(flowRate: 8, height: 0.05, footprintScale: 1)
        #expect(JetModel.streamRadius(flowRate: 16, height: 0.05, footprintScale: 1) > base)
        #expect(JetModel.streamRadius(flowRate: 8, height: 0.10, footprintScale: 1) < base)
    }
}
