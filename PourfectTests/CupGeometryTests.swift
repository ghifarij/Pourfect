//
//  CupGeometryTests.swift
//  PourfectTests
//

import CoreGraphics
import simd
import Testing
@testable import Pourfect

struct CupGeometryTests {
    let geometry = CupGeometry.fitting(CGSize(width: 393, height: 852))

    @Test(arguments: [
        SIMD2<Float>(0, 0), SIMD2(1, 0), SIMD2(0, 1), SIMD2(-0.7, 0.3), SIMD2(0.25, -0.9),
    ])
    func cupPointRoundTrips(cup: SIMD2<Float>) {
        let view = geometry.viewPoint(fromCup: cup)
        #expect(isClose(geometry.cupPoint(fromView: view), cup))
    }

    @Test func fittingFillsMostOfTheWidthAboveCentre() {
        #expect(abs(geometry.radius - 393 * 0.44) < 0.001)
        #expect(geometry.center == CGPoint(x: 196.5, y: 852 * 0.42))
    }

    @Test func cupSpaceYPointsToTheTopOfTheScreen() {
        let above = CGPoint(x: geometry.center.x, y: geometry.center.y - geometry.radius)
        #expect(isClose(geometry.cupPoint(fromView: above), SIMD2(0, 1)))
    }

    @Test(arguments: [Float(0), 10, 30, 60, 90])
    func tiltAngleMatchesGravity(degrees: Float) {
        let pose = tiltedPose(degrees: degrees)
        #expect(isClose(pose.tiltAngle * 180 / .pi, degrees, tolerance: 0.01))
    }

    @Test func levelPoseHasNoTilt() {
        #expect(CupPose.level.tiltAngle == 0)
    }
}

struct CupLevelCalibrationTests {
    /// A natural hold: phone tipped 40° toward the user.
    let hold = SIMD3<Float>(0, -sin(Float(40) * .pi / 180), -cos(Float(40) * .pi / 180))

    @Test func calibratedHoldReadsAsLevel() {
        let calibration = CupLevelCalibration(reference: hold)
        let pose = calibration.cupPose(gravity: hold, rotationRate: .zero)
        #expect(pose.tiltAngle < 1e-3)
    }

    @Test func tiltIsMeasuredFromTheCalibratedHold() {
        let calibration = CupLevelCalibration(reference: hold)
        // Rotate 20° further about the phone's x axis.
        let further = simd_quatf(angle: Float(20) * .pi / 180, axis: SIMD3(1, 0, 0)).act(hold)
        let pose = calibration.cupPose(gravity: further, rotationRate: .zero)
        #expect(isClose(pose.tiltAngle * 180 / .pi, 20, tolerance: 0.05))
    }

    @Test func identityLeavesReadingsUnchanged() {
        let gravity = simd_normalize(SIMD3<Float>(0.2, -0.3, -0.9))
        let rate = SIMD3<Float>(0.5, -1, 0.25)
        let pose = CupLevelCalibration.identity.cupPose(gravity: gravity, rotationRate: rate)
        #expect(simd_length(pose.gravity - gravity) < 1e-5)
        #expect(simd_length(pose.rotationRate - rate) < 1e-5)
    }

    @Test func rotationRateKeepsItsMagnitude() {
        let calibration = CupLevelCalibration(reference: hold)
        let rate = SIMD3<Float>(0.5, -1, 0.25)
        let pose = calibration.cupPose(gravity: hold, rotationRate: rate)
        #expect(isClose(simd_length(pose.rotationRate), simd_length(rate), tolerance: 1e-4))
    }

    @Test func screenDownHoldFallsBackToFlat() {
        let calibration = CupLevelCalibration(reference: SIMD3(0, 0, 1))
        #expect(calibration.reference == CupLevelCalibration.levelGravity)
    }
}

struct GravityLowPassTests {
    @Test func firstSamplePassesThroughNormalized() {
        var filter = GravityLowPass(timeConstant: 0.03)
        let out = filter.update(SIMD3(0, 0, -2), timestamp: 1)
        #expect(simd_length(out - SIMD3(0, 0, -1)) < 1e-6)
    }

    @Test func followsAStepWithinAFewTimeConstants() {
        var filter = GravityLowPass(timeConstant: 0.03)
        filter.update(SIMD3(0, 0, -1), timestamp: 0)
        let tilted = simd_normalize(SIMD3<Float>(0, -0.5, -0.866))
        var out = SIMD3<Float>.zero
        for i in 1...20 { out = filter.update(tilted, timestamp: Double(i) * 0.01) }
        #expect(simd_length(out - tilted) < 0.01)
        #expect(isClose(simd_length(out), 1, tolerance: 1e-5))
    }

    @Test func repeatedTimestampDoesNotFilterTwice() {
        var filter = GravityLowPass(timeConstant: 0.03)
        filter.update(SIMD3(0, 0, -1), timestamp: 0)
        let first = filter.update(SIMD3(0, -1, 0), timestamp: 0.01)
        let again = filter.update(SIMD3(0, -1, 0), timestamp: 0.01)
        #expect(first == again)
    }
}
