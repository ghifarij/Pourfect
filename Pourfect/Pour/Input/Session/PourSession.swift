//
//  PourSession.swift
//  Pourfect
//
//  The input side's `PourStepSource`. Owns the fixed-step clock and the fill integration,
//  and composes touch, cup motion, pitcher and jet into one `PourStep` per step.
//  Driven by the simulation's display loop on the main actor.
//

import CoreGraphics
import Observation
import simd

/// Numbers for a debug overlay. Updated once per step.
nonisolated struct PourDebugState: Sendable, Equatable {
    var fillFraction: Float = PourPhysics.espressoVolume / PourPhysics.cupCapacity
    var height: Float = 0
    var flowRate: Float = 0
    var impactSpeed: Float = 0
    var streamRadius: Float = 0
    var floatFraction: Float = 0
    var sinkStrength: Float = 0
    var tiltDegrees: Float = 0
    var lowness: Float = 0
    var cutAmount: Float = 0
    /// Sustained stream speed across the surface (cup radii/s).
    var surfaceSpeed: Float = 0
    /// ρv²A of the stream (mN).
    var momentumFluxMilliNewtons: Float = 0
}

@Observable
final class PourSession: PourStepSource {
    nonisolated static let espressoFill = PourPhysics.espressoVolume / PourPhysics.cupCapacity

    let tuning: PourTuning

    /// Where the cup sits in the pour view. Set it from the same size the renderer uses.
    var geometry: CupGeometry {
        didSet { tracker.geometry = geometry }
    }

    /// The step most recently returned by `nextStep()`.
    private(set) var latestStep: PourStep
    private(set) var debugState = PourDebugState()
    private(set) var gestureLog = GestureLog()
    /// The cup is full; the pour has stopped until `reset()`.
    private(set) var isFull = false
    /// Set once when the pour is over (lift after the cut, or a full cup). The stream stays
    /// off until `reset()`, so the result describes exactly what was poured.
    private(set) var endReason: PourEndReason?

    @ObservationIgnored let motion: any CupMotionSource
    @ObservationIgnored var haptics: (any PourHapticsOutput)?

    @ObservationIgnored private var tracker: TouchStreamTracker
    @ObservationIgnored private var pitcher: PitcherController
    @ObservationIgnored private let jetModel: JetModel
    @ObservationIgnored private var logger: GestureLogger
    @ObservationIgnored private var cueMapper: PourHapticCueMapper
    @ObservationIgnored private var stepIndex = 0
    /// Liquid in the cup (mL): espresso plus ∫Q dt.
    @ObservationIgnored private(set) var liquidVolume: Float = PourPhysics.espressoVolume

    init(
        motion: any CupMotionSource,
        haptics: (any PourHapticsOutput)? = nil,
        geometry: CupGeometry = .fitting(CGSize(width: 393, height: 852)),
        tuning: PourTuning = .standard
    ) {
        self.motion = motion
        self.haptics = haptics
        self.geometry = geometry
        self.tuning = tuning
        tracker = TouchStreamTracker(geometry: geometry, tuning: tuning)
        pitcher = PitcherController(tuning: tuning)
        jetModel = JetModel(tuning: tuning)
        logger = GestureLogger(tuning: tuning)
        cueMapper = PourHapticCueMapper(tuning: tuning)
        latestStep = PourStep(jet: .idle, pose: .level, fillFraction: Self.espressoFill, time: 0)
    }

    var fillFraction: Float { liquidVolume / PourPhysics.cupCapacity }

    /// Seconds on the fixed-step clock.
    var time: Double { Double(stepIndex) * PourPhysics.stepDuration }

    // MARK: - Lifecycle

    func start() {
        motion.start()
        haptics?.prepare()
    }

    func stop() {
        motion.stop()
        haptics?.stopAll()
    }

    func calibrateLevel() {
        motion.calibrateLevel()
    }

    /// Back to a fresh cup of espresso. Keeps the level calibration.
    /// A finger still on the screen is ignored until it lifts.
    func reset() {
        tracker.reset()
        pitcher.reset()
        logger.reset()
        cueMapper.reset()
        stepIndex = 0
        liquidVolume = PourPhysics.espressoVolume
        isFull = false
        endReason = nil
        gestureLog = GestureLog()
        debugState = PourDebugState()
        latestStep = PourStep(jet: .idle, pose: motion.currentPose, fillFraction: Self.espressoFill, time: 0)
        haptics?.stopAll()
    }

    // MARK: - Input

    func handleTouch(_ event: PourTouchEvent) {
        tracker.ingest(event)
    }

    // MARK: - PourStepSource

    func nextStep() -> PourStep {
        let dt = PourPhysics.stepDuration
        let stepTime = time
        tracker.advanceStep(dt: dt)
        let pose = motion.currentPose
        let tilt = pose.tiltAngle
        let surfaceSpeed = simd_length(tracker.sustainedVelocity)

        var pitcherOutput = pitcher.update(
            PitcherInput(
                fillFraction: fillFraction,
                tiltAngle: tilt,
                isPressed: tracker.isTouching && isFull == false && endReason == nil,
                touchRadiusRatio: tracker.touchRadiusRatio,
                surfaceSpeed: surfaceSpeed
            ),
            dt: dt
        )

        // Fill: the cup holds what it holds. The last step pours only what fits.
        let remaining = max(PourPhysics.cupCapacity - liquidVolume, 0)
        if pitcherOutput.flowRate * Float(dt) > remaining {
            pitcherOutput.flowRate = remaining / Float(dt)
            pitcherOutput.streamRadius = PitcherController.streamRadius(
                flowRate: pitcherOutput.flowRate,
                height: pitcherOutput.height,
                footprintScale: tuning.streamFootprintScale
            )
        }
        liquidVolume = min(liquidVolume + pitcherOutput.flowRate * Float(dt), PourPhysics.cupCapacity)
        let becameFull = isFull == false && liquidVolume >= PourPhysics.cupCapacity - 1e-3
        if becameFull {
            liquidVolume = PourPhysics.cupCapacity
            isFull = true
        }

        let jet = jetModel.frame(
            pitcher: pitcherOutput,
            impact: tracker.impact,
            impactVelocity: tracker.velocity,
            surfaceSpeed: surfaceSpeed
        )

        let signals = logger.update(GestureSample(
            time: stepTime,
            isPressed: tracker.isTouching && jet.isPouring,
            lowness: pitcherOutput.lowness,
            tiltAngle: tilt,
            impact: tracker.impact,
            cutAmount: pitcherOutput.cutAmount,
            isFull: isFull
        ))
        if logger.log != gestureLog {
            gestureLog = logger.log
        }
        if endReason == nil, let reason = PourEndDetector.reason(log: gestureLog, isFull: isFull) {
            endReason = reason
        }

        if let haptics {
            haptics.apply(cueMapper.cue(for: jet, signals: signals, time: stepTime))
            if becameFull { haptics.stopAll() }
        }

        stepIndex += 1
        let step = PourStep(jet: jet, pose: pose, fillFraction: fillFraction, time: stepTime)
        latestStep = step
        debugState = PourDebugState(
            fillFraction: step.fillFraction,
            height: jet.height,
            flowRate: jet.flowRate,
            impactSpeed: jet.impactSpeed,
            streamRadius: jet.streamRadius,
            floatFraction: jet.floatFraction,
            sinkStrength: jet.sinkStrength,
            tiltDegrees: tilt * 180 / .pi,
            lowness: pitcherOutput.lowness,
            cutAmount: pitcherOutput.cutAmount,
            surfaceSpeed: surfaceSpeed,
            momentumFluxMilliNewtons: jetModel.momentumFlux(flowRate: jet.flowRate, height: jet.height) * 1000
        )
        return step
    }
}
