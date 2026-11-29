//
//  TouchStreamTrackerTests.swift
//  PourfectTests
//

import CoreGraphics
import simd
import Testing
@testable import Pourfect

struct TouchStreamTrackerTests {
    let geometry = CupGeometry.fitting(CGSize(width: 393, height: 852))
    var tracker: TouchStreamTracker

    init() {
        tracker = TouchStreamTracker(geometry: geometry)
    }

    private func sample(_ point: CGPoint, at time: Double, radius: Double = 20) -> TouchSample {
        TouchSample(location: point, majorRadius: radius, timestamp: time)
    }

    /// Drags in a straight line at `speed` cup radii/s along +x with 120 Hz samples,
    /// advancing one fixed step per two samples.
    private mutating func dragAlongX(speed: Float, seconds: Double, from start: SIMD2<Float>) {
        let rate = 120.0
        tracker.ingest(PourTouchEvent(phase: .began, samples: [sample(geometry.fingertip(for: start), at: 0)]))
        for i in 1...Int(seconds * rate) {
            let t = Double(i) / rate
            let cup = start + SIMD2(speed * Float(t), 0)
            tracker.ingest(PourTouchEvent(phase: .moved, samples: [sample(geometry.fingertip(for: cup), at: t)]))
            if i.isMultiple(of: 2) { tracker.advanceStep(dt: PourPhysics.stepDuration) }
        }
    }

    @Test mutating func streamLandsAFingerWidthAboveTheFingertip() {
        let target = SIMD2<Float>(0.2, -0.3)
        tracker.ingest(PourTouchEvent(phase: .began, samples: [sample(geometry.fingertip(for: target), at: 0)]))
        #expect(isClose(tracker.impact, target))
    }

    @Test func offsetIs44PointsUpward() {
        let landing = tracker.cupPoint(forFingertip: geometry.center)
        #expect(isClose(landing.x, 0))
        #expect(isClose(landing.y, Float(44 / geometry.radius)))
    }

    @Test func fingerPastTheRimKeepsTheStreamInsideTheCup() {
        let landing = tracker.cupPoint(forFingertip: CGPoint(x: geometry.center.x + 400, y: geometry.center.y))
        #expect(isClose(simd_length(landing), PourTuning.standard.maxImpactRadius))
    }

    @Test mutating func velocityMatchesAConstantDrag() {
        dragAlongX(speed: 1.5, seconds: 0.5, from: SIMD2(-0.5, 0))
        #expect(isClose(tracker.velocity.x, 1.5, tolerance: 0.08))
        #expect(isClose(tracker.velocity.y, 0, tolerance: 0.02))
        #expect(isClose(tracker.sustainedVelocity.x, 1.5, tolerance: 0.08))
    }

    @Test mutating func smoothedPathStaysCloseToTheFinger() {
        dragAlongX(speed: 1.5, seconds: 0.5, from: SIMD2(-0.5, 0))
        // One Euro lag at 1.5 r/s is a few hundredths of a radius at most.
        #expect(isClose(tracker.impact.x, 0.25, tolerance: 0.03))
    }

    @Test mutating func velocityDecaysWhenTheFingerStops() {
        dragAlongX(speed: 1.5, seconds: 0.5, from: SIMD2(-0.5, 0))
        for _ in 0..<30 { tracker.advanceStep(dt: PourPhysics.stepDuration) }
        #expect(simd_length(tracker.velocity) < 0.05)
        #expect(simd_length(tracker.sustainedVelocity) < 0.05)
    }

    @Test mutating func tracksPressDuration() {
        dragAlongX(speed: 0.5, seconds: 0.75, from: .zero)
        #expect(isClose(Float(tracker.pressDuration), 0.75, tolerance: 1e-3))
    }

    @Test mutating func flatterFingerRaisesTheRadiusRatio() {
        let start = geometry.fingertip(for: .zero)
        tracker.ingest(PourTouchEvent(phase: .began, samples: [sample(start, at: 0, radius: 20)]))
        for i in 1...120 {
            let t = Double(i) / 120
            let radius: Double = t < 0.15 ? 20 : 26
            tracker.ingest(PourTouchEvent(phase: .moved, samples: [sample(CGPoint(x: start.x + CGFloat(i) * 0.01, y: start.y), at: t, radius: radius)]))
        }
        #expect(isClose(tracker.touchRadiusRatio, 1.3, tolerance: 0.03))
    }

    @Test mutating func liftEndsThePress() {
        tracker.ingest(PourTouchEvent(phase: .began, samples: [sample(geometry.center, at: 0)]))
        tracker.ingest(PourTouchEvent(phase: .ended, samples: [sample(geometry.center, at: 0.1)]))
        #expect(tracker.isTouching == false)
        #expect(tracker.velocity == .zero)
    }

    @Test mutating func movesWithoutAPressAreIgnored() {
        tracker.ingest(PourTouchEvent(phase: .moved, samples: [sample(geometry.center, at: 0)]))
        #expect(tracker.isTouching == false)
    }

    @Test mutating func resetIgnoresTheFingerUntilItLifts() {
        tracker.ingest(PourTouchEvent(phase: .began, samples: [sample(geometry.center, at: 0)]))
        tracker.reset()
        tracker.ingest(PourTouchEvent(phase: .moved, samples: [sample(geometry.center, at: 0.1)]))
        #expect(tracker.isTouching == false)
        tracker.ingest(PourTouchEvent(phase: .ended, samples: [sample(geometry.center, at: 0.2)]))
        tracker.ingest(PourTouchEvent(phase: .began, samples: [sample(geometry.center, at: 0.3)]))
        #expect(tracker.isTouching)
    }
}
