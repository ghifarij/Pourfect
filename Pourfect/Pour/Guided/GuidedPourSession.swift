//
//  GuidedPourSession.swift
//  Pourfect
//
//  The pour screen's step source for the two-stage guided pour (DECISIONS "Guided two-stage
//  pour"). Each fixed step it reads the finger (the milk stream, as before: landing a
//  finger-width above the fingertip) and the cup's tilt, advances `GuidedPourEngine`, and
//  turns what the stream did into a `PourStep` for the simulation:
//
//  - Base fill: a high, fast pour that dives under the crema, filling and stirring the cup.
//  - Drawing on the guide: the art comes from `GuidedPourArt` through the overlay, so the
//    simulation gets a thin, gentle stream that only stirs the surface a little.
//  - Off the guide: a real low pour, so the simulation floats stray white where it lands.
//
//  It is also the renderer's `ArtOverlaySource`. Driven on the main actor by the display loop.
//

import CoreGraphics
import Observation
import simd

@Observable
final class GuidedPourSession: PourStepSource, ArtOverlaySource, PourStreamSource {
    let choreography: PourChoreography
    let tuning: PourTuning

    /// Where the cup sits in the pour view. Set it from the same size the renderer uses.
    var geometry: CupGeometry {
        didSet { tracker.geometry = geometry }
    }

    private(set) var engine: GuidedPourEngine
    /// The step most recently returned by `nextStep()`, for the stream visual.
    private(set) var latestStep: PourStep
    /// The art, once built.
    private(set) var art: GuidedPourArt?
    /// Bumped by every reset.
    private(set) var generation = 0
    /// What the screen's chrome shows; changes only at a stage or move boundary.
    private(set) var hud = GuidedPourHUD()

    @ObservationIgnored let motion: any CupMotionSource
    @ObservationIgnored var haptics: (any PourHapticsOutput)?
    @ObservationIgnored private var tracker: TouchStreamTracker
    @ObservationIgnored private var stepIndex = 0
    /// Last on-screen state, so observers only hear about changes they show.
    @ObservationIgnored private var lastStream: GuidedPourEngine.Stream = .none

    init(choreography: PourChoreography, motion: any CupMotionSource, haptics: (any PourHapticsOutput)? = nil,
         geometry: CupGeometry = .fitting(CGSize(width: 393, height: 852)), tuning: PourTuning = .standard) {
        self.choreography = choreography
        self.motion = motion
        self.haptics = haptics
        self.geometry = geometry
        self.tuning = tuning
        engine = GuidedPourEngine(choreography: choreography)
        tracker = TouchStreamTracker(geometry: geometry, tuning: tuning)
        latestStep = PourStep(jet: .idle, pose: .level, fillFraction: PourChoreography.espressoFill, time: 0)
    }

    var pattern: Pattern { choreography.pattern }

    // MARK: Lifecycle

    func start() {
        motion.start()
        haptics?.prepare()
    }

    func stop() {
        motion.stop()
        haptics?.stopAll()
    }

    func setArt(_ art: GuidedPourArt) {
        guard art.pattern == pattern else { return }
        self.art = art
    }

    /// Back to a fresh cup of espresso. A finger still down is ignored until it lifts.
    func reset() {
        tracker.reset()
        engine = GuidedPourEngine(choreography: choreography)
        stepIndex = 0
        generation += 1
        lastStream = .none
        latestStep = PourStep(jet: .idle, pose: motion.currentPose, fillFraction: engine.fill, time: 0)
        hud = GuidedPourHUD()
        haptics?.stopAll()
    }

    // MARK: Input

    func handleTouch(_ event: PourTouchEvent) {
        tracker.ingest(event)
    }

    // MARK: PourStepSource

    func nextStep() -> PourStep {
        let dt = PourPhysics.stepDuration
        let time = Double(stepIndex) * dt
        stepIndex += 1
        tracker.advanceStep(dt: dt)
        let pose = motion.currentPose

        let output = engine.update(dt: Float(dt), isPressed: tracker.isTouching, impact: tracker.impact)
        let jet = jet(for: output.stream)
        if let haptics {
            haptics.apply(cue(for: output))
            if case .finished = engine.phase { haptics.stopAll() }
        }
        lastStream = output.stream
        let next = GuidedPourHUD(engine)
        if next != hud { hud = next }
        let step = PourStep(jet: jet, pose: pose, fillFraction: engine.fill, time: time)
        latestStep = step
        return step
    }

    private func jet(for stream: GuidedPourEngine.Stream) -> JetFrame {
        let (height, flow, floatShare): (Float, Float, Float)
        switch stream {
        case .none:
            var idle = JetFrame.idle
            idle.impact = tracker.impact
            return idle
        case .fill:
            // High and fast: it dives under the crema.
            (height, flow, floatShare) = (tuning.highPourHeight, PourChoreography.fillFlowRate, 0)
        case .drawing:
            // The art draws the milk; the simulation only feels a thin stream going under.
            (height, flow, floatShare) = (tuning.lowPourHeight, 2.5, 0)
        case .stray:
            // A real low pour: white floats where it lands.
            (height, flow, floatShare) = (tuning.lowPourHeight, PourChoreography.strayFlowRate, 1)
        }
        let radius = PitcherController.streamRadius(flowRate: max(flow, 8), height: height,
                                                    footprintScale: tuning.streamFootprintScale)
        return JetFrame(isPouring: true, impact: tracker.impact, impactVelocity: tracker.velocity, flowRate: flow,
                        height: height, impactSpeed: JetModel.impactSpeed(height: height), streamRadius: radius,
                        floatFraction: floatShare, sinkStrength: 0)
    }

    private func cue(for output: GuidedPourEngine.Output) -> PourHapticCue {
        var cue: PourHapticCue
        switch output.stream {
        case .none: cue = .silent
        case .fill: cue = PourHapticCue(intensity: 0.42, sharpness: 0.35)
        case .drawing: cue = PourHapticCue(intensity: 0.22, sharpness: 0.2)
        case .stray: cue = PourHapticCue(intensity: 0.1, sharpness: 0.6)
        }
        for event in output.events {
            switch event {
            case .fillReachedBand: cue.transients.append(.wiggleReversal)
            case .moveCompleted: cue.transients.append(.foamSurfaced)
            case .fillStopped, .moveStarted, .finished: break
            }
        }
        return cue
    }

    // MARK: ArtOverlaySource

    func artOverlayFrame() -> ArtOverlayFrame? {
        guard let art else { return nil }
        let moves = choreography.moves
        switch engine.phase {
        case .fill:
            // While filling, only the goal's outline, faintly.
            return ArtOverlayFrame(key: generation * 100, side: art.side, before: art.states[0], after: art.states[0],
                                   reveal: art.states[0], guide: nil, outline: art.outline, front: 0,
                                   guideOpacity: 0, outlineOpacity: 0.35, guideDone: 0)
        case .draw(let index):
            let move = moves[index]
            let done = engine.moveStarted && engine.awaitingLift == false ? engine.moveProgress : 0
            return ArtOverlayFrame(
                key: generation * 100 + index + 1, side: art.side, before: art.states[index],
                after: art.states[index + 1], reveal: art.reveals[index], guide: art.guides[index],
                outline: art.outline, front: GuidedPourArt.front(for: move, progress: engine.moveProgress),
                guideOpacity: 1, outlineOpacity: 0.5, guideDone: move.isPush ? 0 : done
            )
        case .finished:
            // Whatever was poured stays, a move cut short by a full cup included; the guides go.
            let k = engine.completedMoves
            if k < moves.count {
                return ArtOverlayFrame(key: generation * 100 + 99, side: art.side, before: art.states[k],
                                       after: art.states[k + 1], reveal: art.reveals[k], guide: nil, outline: nil,
                                       front: GuidedPourArt.front(for: moves[k], progress: engine.moveProgress),
                                       guideOpacity: 0, outlineOpacity: 0, guideDone: 0)
            }
            return ArtOverlayFrame(key: generation * 100 + 99, side: art.side, before: art.states[k],
                                   after: art.states[k], reveal: art.reveals[k - 1], guide: nil, outline: nil,
                                   front: 1, guideOpacity: 0, outlineOpacity: 0, guideDone: 0)
        }
    }
}

/// The guided pour's state as the screen's chrome shows it.
nonisolated struct GuidedPourHUD: Sendable, Equatable {
    /// Drawing move index, or nil during the base fill or after the end.
    var move: Int?
    var awaitingLift = false
    var fillInBand = false
    var ending: GuidedPourEngine.Ending?

    init() {}

    init(_ engine: GuidedPourEngine) {
        move = engine.currentMoveIndex
        awaitingLift = engine.awaitingLift
        fillInBand = engine.isFillInBand
        if case .finished(let ending) = engine.phase { self.ending = ending }
    }

    var isFilling: Bool { move == nil && ending == nil }
}
