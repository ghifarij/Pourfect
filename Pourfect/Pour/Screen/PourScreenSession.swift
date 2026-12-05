//
//  PourScreenSession.swift
//  Pourfect
//
//  What the pour screen needs from a pour, so one screen runs both sessions: the guided pour
//  (`GuidedPourSession`, Home's pour and the tutorial) and the parked free pour
//  (`FreePourSession`, DEBUG only). Each is the renderer's step source and art overlay, the
//  stream visual's source, and says when the pour has ended and what it scored.
//

import Observation
import simd

protocol PourScreenSession: AnyObject, Observable, PourStepSource, ArtOverlaySource, PourStreamSource {
    var motion: any CupMotionSource { get }
    var geometry: CupGeometry { get set }
    /// The pour has ended: score it and show the card. Observable.
    var hasEnded: Bool { get }
    /// Reduce Motion is on: swap instead of animate.
    var reduceMotion: Bool { get set }

    func start()
    func stop()
    /// Back to a fresh cup of espresso.
    func reset()
    func handleTouch(_ event: PourTouchEvent)
    /// Builds (or fetches) the art the pour draws, at the renderer's `side`.
    func loadArt(side: Int) async
    /// The ended pour's honest result.
    func result() -> PourResult

    #if DEBUG
    /// Lines for the debug readout: label and value.
    var debugRows: [(label: String, value: String)] { get }
    #endif
}

/// How a guided engine's stream turns into the simulation's jet and the haptics, shared by
/// the guided pour and the free pour.
enum GuidedPourStream {
    static func jet(for stream: GuidedPourEngine.Stream, tracker: TouchStreamTracker, tuning: PourTuning) -> JetFrame {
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

    /// The continuous haptic for a stream; add transients for events on top.
    static func cue(for stream: GuidedPourEngine.Stream) -> PourHapticCue {
        switch stream {
        case .none: .silent
        case .fill: PourHapticCue(intensity: 0.42, sharpness: 0.35)
        case .drawing: PourHapticCue(intensity: 0.22, sharpness: 0.2)
        case .stray: PourHapticCue(intensity: 0.1, sharpness: 0.6)
        }
    }
}
