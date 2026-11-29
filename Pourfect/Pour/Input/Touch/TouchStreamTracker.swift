//
//  TouchStreamTracker.swift
//  Pourfect
//
//  Turns raw touches into the milk stream's landing point in cup space: offset above the
//  fingertip, smoothed, with its velocity across the surface, press duration and contact radius.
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
    /// Velocity averaged over about 0.1 s. A wiggle averages out, a cut-through doesn't.
    private(set) var sustainedVelocity: SIMD2<Float> = .zero
    /// Touch timestamp of the current press.
    private(set) var pressStartTime: Double?
    /// Timestamp of the newest sample.
    private(set) var lastSampleTime: Double?
    /// Smoothed contact radius (pt).
    private(set) var touchRadius: Double = 0
    /// Resting contact radius measured at the start of the press (pt).
    private(set) var baselineRadius: Double = 0

    private var positionFilter: OneEuroFilter2D
    private var baselineSum: Double = 0
    private var baselineCount = 0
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

    /// Seconds the current press has lasted, by touch timestamps.
    var pressDuration: Double {
        guard isTouching, let start = pressStartTime, let last = lastSampleTime else { return 0 }
        return max(last - start, 0)
    }

    /// Current contact radius relative to the resting one (1 = unchanged).
    var touchRadiusRatio: Float {
        guard isTouching, baselineRadius > 0.5, touchRadius > 0 else { return 1 }
        return Float(touchRadius / baselineRadius)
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
            pressStartTime = nil
            velocity = .zero
            sustainedVelocity = .zero
        }
    }

    /// Call once per fixed step. When no sample arrived for a couple of steps the finger
    /// is still (UIKit reports only moves), so the velocity decays toward zero.
    mutating func advanceStep(dt: Double) {
        guard isTouching else { return }
        stepsWithoutSamples += 1
        guard stepsWithoutSamples >= tuning.stillStepsBeforeDecay else { return }
        let fast = Float(PourMath.lowPassAlpha(cutoff: tuning.velocityCutoff, dt: dt))
        let slow = Float(PourMath.lowPassAlpha(timeConstant: tuning.sustainedVelocityTimeConstant, dt: dt))
        velocity -= velocity * fast
        sustainedVelocity -= sustainedVelocity * slow
    }

    /// Forgets the current stroke. A finger that is still down is ignored until it lifts.
    mutating func reset() {
        ignoringCurrentTouch = isTouching || ignoringCurrentTouch
        isTouching = false
        impact = .zero
        velocity = .zero
        sustainedVelocity = .zero
        pressStartTime = nil
        lastSampleTime = nil
        touchRadius = 0
        baselineRadius = 0
        positionFilter.reset()
        stepsWithoutSamples = 0
    }

    private mutating func beginPress(_ sample: TouchSample) {
        isTouching = true
        pressStartTime = sample.timestamp
        lastSampleTime = sample.timestamp
        let point = cupPoint(forFingertip: sample.location)
        positionFilter.reset(to: SIMD2<Double>(Double(point.x), Double(point.y)))
        impact = point
        velocity = .zero
        sustainedVelocity = .zero
        stepsWithoutSamples = 0
        touchRadius = sample.majorRadius
        baselineRadius = sample.majorRadius
        baselineSum = sample.majorRadius
        baselineCount = 1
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
        sustainedVelocity += (rawVelocity - sustainedVelocity)
            * Float(PourMath.lowPassAlpha(timeConstant: tuning.sustainedVelocityTimeConstant, dt: dt))

        updateRadius(sample, dt: dt)
    }

    private mutating func updateRadius(_ sample: TouchSample, dt: Double) {
        guard sample.majorRadius > 0, let start = pressStartTime else { return }
        if sample.timestamp - start <= tuning.touchRadiusBaselineWindow {
            baselineSum += sample.majorRadius
            baselineCount += 1
            baselineRadius = baselineSum / Double(baselineCount)
            touchRadius = baselineRadius
        } else {
            touchRadius += (sample.majorRadius - touchRadius)
                * PourMath.lowPassAlpha(timeConstant: tuning.touchRadiusTimeConstant, dt: dt)
        }
    }
}
