//
//  TouchStreamTracker.swift
//  Pourfect
//
//  Turns raw touches into the milk stream's landing point in cup space: offset above the
//  fingertip, smoothed, with its velocity across the surface.
//  Pure value logic. Times are touch timestamps (s); the session advances it once per fixed step.
//

import CoreGraphics
import simd

nonisolated struct TouchStreamTracker: Sendable, Equatable {
    var tuning: PourTuning
    var geometry: CupGeometry

    /// A finger is on the surface and counts as pouring.
    private(set) var isTouching = false
    /// Smoothed landing point (cup space).
    private(set) var impact: SIMD2<Float> = .zero
    /// Landing point velocity across the surface (cup radii/s).
    private(set) var velocity: SIMD2<Float> = .zero
    /// Timestamp of the newest sample.
    private(set) var lastSampleTime: Double?

    private var positionFilter: OneEuroFilter2D
    private var stepsWithoutSamples = 0
    /// After a reset during a press, that press is ignored until the finger lifts.
    private var ignoringCurrentTouch = false

    init(geometry: CupGeometry, tuning: PourTuning = .standard) {
        self.geometry = geometry
        self.tuning = tuning
        positionFilter = OneEuroFilter2D(
            minCutoff: tuning.positionMinCutoff,
            beta: tuning.positionBeta,
            derivativeCutoff: tuning.positionDerivativeCutoff
        )
    }

    /// Where the stream lands for a fingertip at `point` (view points): offset upward, then into cup space.
    func cupPoint(forFingertip point: CGPoint) -> SIMD2<Float> {
        let offset = CGPoint(x: point.x, y: point.y - CGFloat(tuning.fingertipOffset))
        let cup = geometry.cupPoint(fromView: offset)
        let length = simd_length(cup)
        guard length > tuning.maxImpactRadius else { return cup }
        return cup / length * tuning.maxImpactRadius
    }

    mutating func ingest(_ event: PourTouchEvent) {
        switch event.phase {
        case .began:
            guard let first = event.samples.first else { return }
            ignoringCurrentTouch = false
            beginPress(first)
            for sample in event.samples.dropFirst() { process(sample) }
        case .moved:
            guard isTouching else { return }
            for sample in event.samples { process(sample) }
        case .ended, .cancelled:
            ignoringCurrentTouch = false
            guard isTouching else { return }
            for sample in event.samples { process(sample) }
            isTouching = false
            velocity = .zero
        }
    }

    /// Call once per fixed step. When no sample arrived for a couple of steps the finger
    /// is still (UIKit reports only moves), so the velocity decays toward zero.
    mutating func advanceStep(dt: Double) {
        guard isTouching else { return }
        stepsWithoutSamples += 1
        guard stepsWithoutSamples >= tuning.stillStepsBeforeDecay else { return }
        velocity -= velocity * Float(PourMath.lowPassAlpha(cutoff: tuning.velocityCutoff, dt: dt))
    }

    /// Forgets the current stroke. A finger that is still down is ignored until it lifts.
    mutating func reset() {
        ignoringCurrentTouch = isTouching || ignoringCurrentTouch
        isTouching = false
        impact = .zero
        velocity = .zero
        lastSampleTime = nil
        positionFilter.reset()
        stepsWithoutSamples = 0
    }

    private mutating func beginPress(_ sample: TouchSample) {
        isTouching = true
        lastSampleTime = sample.timestamp
        let point = cupPoint(forFingertip: sample.location)
        positionFilter.reset(to: SIMD2<Double>(Double(point.x), Double(point.y)))
        impact = point
        velocity = .zero
        stepsWithoutSamples = 0
    }

    private mutating func process(_ sample: TouchSample) {
        guard isTouching, ignoringCurrentTouch == false, let last = lastSampleTime else { return }
        let dt = sample.timestamp - last
        guard dt > 0 else { return }
        lastSampleTime = sample.timestamp
        stepsWithoutSamples = 0

        let raw = cupPoint(forFingertip: sample.location)
        let filtered = positionFilter.filter(SIMD2<Double>(Double(raw.x), Double(raw.y)), dt: dt)
        let point = SIMD2<Float>(Float(filtered.x), Float(filtered.y))
        let rawVelocity = (point - impact) / Float(dt)
        impact = point
        velocity += (rawVelocity - velocity) * Float(PourMath.lowPassAlpha(cutoff: tuning.velocityCutoff, dt: dt))
    }
}
