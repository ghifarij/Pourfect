//
//  GestureLogger.swift
//  Pourfect
//
//  Tokenizes the per-step pour state into a `GestureLog`. Pure value logic, fed once per
//  fixed step, so a recorded trace always gives the same log.
//

import simd

/// What the logger needs from one fixed step.
nonisolated struct GestureSample: Sendable, Equatable {
    /// Session time (s).
    var time: Double
    /// A finger is pouring.
    var isPressed: Bool
    /// Pitcher lowness, 0 = high fill pour, 1 = low pour.
    var lowness: Float
    /// Cup tilt from level (radians).
    var tiltAngle: Float
    /// Stream landing point (cup space).
    var impact: SIMD2<Float>
    /// 0…1 cut-through amount from the pitcher.
    var cutAmount: Float
    var isFull: Bool
}

/// Moments within a step that other outputs (haptics) react to.
nonisolated struct GestureSignals: Sendable, Equatable {
    var wiggleReversal = false
    var cutThroughBegan = false
}

/// Detects direction changes of a 1-D signal with hysteresis, so jitter isn't a reversal.
nonisolated struct ZigzagDetector: Sendable, Equatable {
    var threshold: Float
    private var direction = 0
    private var extreme: Float = 0

    init(threshold: Float) {
        self.threshold = threshold
    }

    mutating func reset(at x: Float) {
        direction = 0
        extreme = x
    }

    /// Returns true when the signal turned around by at least `threshold`.
    mutating func update(_ x: Float) -> Bool {
        switch direction {
        case 1:
            if x > extreme { extreme = x; return false }
            guard extreme - x >= threshold else { return false }
            direction = -1
            extreme = x
            return true
        case -1:
            if x < extreme { extreme = x; return false }
            guard x - extreme >= threshold else { return false }
            direction = 1
            extreme = x
            return true
        default:
            if x - extreme >= threshold {
                direction = 1
                extreme = x
            } else if extreme - x >= threshold {
                direction = -1
                extreme = x
            }
            return false
        }
    }
}

nonisolated struct GestureLogger: Sendable {
    var tuning: PourTuning
    private(set) var log = GestureLog()

    private enum SegmentKind: Sendable, Equatable {
        case highFill, push, wiggle, cut
    }

    private struct Segment: Sendable, Equatable {
        var kind: SegmentKind
        var start: Double
        var startPoint: SIMD2<Float>
        var lastPoint: SIMD2<Float>
        var pathLength: Float = 0
        var reversals = 0
    }

    private var segment: Segment?
    private var wasPressed = false
    private var isLevel: Bool?
    private var isCutting = false
    private var isFinished = false
    private var pendingLift: (index: Int, time: Double)?
    private var zigzag: ZigzagDetector
    /// Times of the latest direction changes that belong together.
    private var reversalRun: [Double] = []

    init(tuning: PourTuning = .standard) {
        self.tuning = tuning
        zigzag = ZigzagDetector(threshold: tuning.wiggleMinSwing)
    }

    private var levelAngle: Float { (tuning.levelTiltFull + tuning.levelTiltStart) / 2 }

    mutating func update(_ sample: GestureSample) -> GestureSignals {
        var signals = GestureSignals()
        guard isFinished == false else { return signals }
        updateLevel(sample)

        if sample.isFull {
            closeSegment(at: sample.time)
            log.insert(GestureEvent(token: .full, start: sample.time))
            isFinished = true
            return signals
        }

        if sample.isPressed, wasPressed == false {
            beginPress(sample)
        } else if sample.isPressed == false, wasPressed {
            endPress(sample)
        }
        wasPressed = sample.isPressed
        if sample.isPressed {
            track(sample, signals: &signals)
        }
        return signals
    }

    mutating func reset() {
        self = GestureLogger(tuning: tuning)
    }

    // MARK: - Steps

    private mutating func updateLevel(_ sample: GestureSample) {
        guard let level = isLevel else {
            isLevel = sample.tiltAngle < levelAngle
            return
        }
        if level == false, sample.tiltAngle < levelAngle {
            isLevel = true
            log.insert(GestureEvent(token: .level, start: sample.time))
        } else if level, sample.tiltAngle > levelAngle + tuning.levelHysteresis {
            isLevel = false
        }
    }

    private mutating func beginPress(_ sample: GestureSample) {
        // A lift followed by another press was a pause, not the end of the pour.
        if let lift = pendingLift {
            log.replace(at: lift.index, with: GestureEvent(token: .pause, start: lift.time, duration: sample.time - lift.time))
            pendingLift = nil
        }
        isCutting = false
        segment = nil
        zigzag.reset(at: sample.impact.x)
        reversalRun = []
    }

    private mutating func endPress(_ sample: GestureSample) {
        closeSegment(at: sample.time)
        isCutting = false
        let index = log.insert(GestureEvent(token: .lift, start: sample.time))
        pendingLift = (index, sample.time)
    }

    private mutating func track(_ sample: GestureSample, signals: inout GestureSignals) {
        if var current = segment {
            current.pathLength += simd_length(sample.impact - current.lastPoint)
            current.lastPoint = sample.impact
            segment = current
        }

        guard sample.lowness >= tuning.lowPhaseLowness else {
            open(.highFill, at: sample.time, point: sample.impact)
            return
        }

        if isCutting {
            if sample.cutAmount < tuning.cutReleaseAmount { isCutting = false }
        } else if sample.cutAmount >= tuning.cutOnsetAmount {
            isCutting = true
            signals.cutThroughBegan = true
        }
        if isCutting {
            open(.cut, at: sample.time, point: sample.impact)
            return
        }

        if segment == nil || segment?.kind == .highFill || segment?.kind == .cut {
            open(.push, at: sample.time, point: sample.impact)
            zigzag.reset(at: sample.impact.x)
            reversalRun = []
        }

        // A wiggle ends when the swinging stops; what follows is a push again.
        if segment?.kind == .wiggle, let last = reversalRun.last,
           sample.time - last > tuning.wiggleMaxReversalInterval {
            open(.push, at: last, point: sample.impact)
            reversalRun = []
        }

        if zigzag.update(sample.impact.x) {
            signals.wiggleReversal = true
            if let last = reversalRun.last, sample.time - last > tuning.wiggleMaxReversalInterval {
                reversalRun = []
            }
            reversalRun.append(sample.time)
            if segment?.kind == .wiggle {
                segment?.reversals += 1
            } else if reversalRun.count >= 2 {
                // Two quick direction changes: the push turned into a wiggle at the first one.
                let wiggleStart = reversalRun[reversalRun.count - 2]
                open(.wiggle, at: wiggleStart, point: sample.impact)
                segment?.reversals = 2
            }
        }

    }

    // MARK: - Segments

    private mutating func open(_ kind: SegmentKind, at time: Double, point: SIMD2<Float>) {
        guard segment?.kind != kind else { return }
        closeSegment(at: time)
        segment = Segment(kind: kind, start: time, startPoint: point, lastPoint: point)
    }

    private mutating func closeSegment(at time: Double) {
        guard let current = segment else { return }
        segment = nil
        let duration = max(time - current.start, 0)
        let token: GestureToken
        switch current.kind {
        case .highFill: token = .highFill
        case .push: token = .push
        case .wiggle: token = .wiggle(count: current.reversals)
        case .cut: token = .cutThrough
        }
        if current.kind == .highFill || current.kind == .push, duration < tuning.minSegmentDuration {
            return
        }
        log.insert(GestureEvent(
            token: token,
            start: current.start,
            duration: duration,
            pathLength: current.pathLength,
            drift: current.lastPoint - current.startPoint
        ))
    }
}
