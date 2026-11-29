//
//  PourHapticCueMapper.swift
//  Pourfect
//
//  Maps a step's jet and gesture signals to a haptic cue (research §6.1):
//  intensity follows flow, sharpness follows the stream's impact speed (a high thin stream
//  is crisp, a low heavy one a softer hum), plus transients for the foam catch,
//  the cut-through and wiggle reversals. Pure value logic.
//

import Foundation

nonisolated struct PourHapticCueMapper: Sendable, Equatable {
    var tuning: PourTuning

    /// Ready to fire the foam "catch". It fires the first time foam surfaces in a pour.
    private var foamArmed = true
    private var lastReversalTransient: Double?

    init(tuning: PourTuning = .standard) {
        self.tuning = tuning
    }

    mutating func cue(for jet: JetFrame, signals: GestureSignals, time: Double) -> PourHapticCue {
        guard jet.isPouring else {
            return PourHapticCue(intensity: 0, sharpness: sharpness(forImpactSpeed: 0))
        }
        var transients: [PourHapticTransient] = []

        // Once per pour: a cut-through briefly sinks everything, and that isn't foam surfacing again.
        if foamArmed, jet.floatFraction >= tuning.foamSurfaceThreshold {
            foamArmed = false
            transients.append(.foamSurfaced)
        }

        if signals.cutThroughBegan {
            transients.append(.cutThrough)
        }

        if signals.wiggleReversal,
           lastReversalTransient.map({ time - $0 >= tuning.wiggleTransientMinInterval }) ?? true {
            lastReversalTransient = time
            transients.append(.wiggleReversal)
        }

        return PourHapticCue(
            intensity: intensity(forFlow: jet.flowRate),
            sharpness: sharpness(forImpactSpeed: jet.impactSpeed),
            transients: transients
        )
    }

    mutating func reset() {
        foamArmed = true
        lastReversalTransient = nil
    }

    func intensity(forFlow flow: Float) -> Float {
        guard flow > 0 else { return 0 }
        let normalized = PourMath.clamp01(flow / tuning.hapticReferenceFlow)
        return max(tuning.hapticMinIntensity, pow(normalized, tuning.hapticIntensityExponent))
    }

    func sharpness(forImpactSpeed speed: Float) -> Float {
        let low = JetModel.impactSpeed(height: tuning.lowPourHeight)
        let high = JetModel.impactSpeed(height: tuning.highPourHeight)
        let t = PourMath.clamp01((speed - low) / max(high - low, 1e-3))
        return PourMath.mix(tuning.hapticMinSharpness, tuning.hapticMaxSharpness, t)
    }
}
