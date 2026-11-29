//
//  PourHaptics.swift
//  Pourfect
//
//  Core Haptics for the pour. One long continuous event on an advanced pattern player,
//  modulated every step (intensity = flow, sharpness = stream speed), plus short transients.
//  The engine starts once per pour session; starting and stopping it is expensive,
//  pattern players are cheap. Honors `isEnabled` (the Settings toggle).
//

import CoreHaptics
import Observation

@Observable
final class PourHaptics: PourHapticsOutput {
    /// When false nothing plays, and anything playing stops at once.
    var isEnabled: Bool {
        didSet {
            if isEnabled == false { stopAll() }
        }
    }

    /// False in the Simulator and on hardware without a Taptic Engine.
    let supportsHaptics: Bool

    @ObservationIgnored private var engine: CHHapticEngine?
    @ObservationIgnored private var isEngineRunning = false
    @ObservationIgnored private var continuousPlayer: CHHapticAdvancedPatternPlayer?
    @ObservationIgnored private var isContinuousPlaying = false
    @ObservationIgnored private var lastSent: (intensity: Float, sharpness: Float)?

    /// The continuous event is authored at full intensity (the intensity control can only
    /// scale it down) and mid sharpness (the sharpness control adds −1…+1).
    private static let authoredSharpness: Float = 0.5
    /// Long enough for any pour; the player also loops.
    private static let continuousDuration: TimeInterval = 100

    init(isEnabled: Bool = true) {
        self.isEnabled = isEnabled
        supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    }

    func prepare() {
        guard isEnabled, supportsHaptics else { return }
        startEngineIfNeeded()
    }

    func apply(_ cue: PourHapticCue) {
        guard isEnabled, supportsHaptics, startEngineIfNeeded() else { return }
        updateContinuous(intensity: cue.intensity, sharpness: cue.sharpness)
        for transient in cue.transients {
            playTransient(transient)
        }
    }

    func stopAll() {
        if isContinuousPlaying {
            try? continuousPlayer?.stop(atTime: CHHapticTimeImmediate)
        }
        isContinuousPlaying = false
        lastSent = nil
    }

    /// Stops the engine. Call when leaving the pour screen.
    func shutDown() {
        stopAll()
        engine?.stop(completionHandler: nil)
        isEngineRunning = false
    }

    // MARK: - Engine

    @discardableResult
    private func startEngineIfNeeded() -> Bool {
        if engine == nil { makeEngine() }
        guard let engine else { return false }
        guard isEngineRunning == false else { return true }
        do {
            try engine.start()
            isEngineRunning = true
            return true
        } catch {
            return false
        }
    }

    private func makeEngine() {
        guard let engine = try? CHHapticEngine() else { return }
        engine.playsHapticsOnly = true
        engine.isAutoShutdownEnabled = false
        // Core Haptics calls these on its own queue; hop to the main actor.
        engine.resetHandler = { @Sendable [weak self] in
            guard let self else { return }
            Task { @MainActor in self.handleEngineReset() }
        }
        engine.stoppedHandler = { @Sendable [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.handleEngineStopped() }
        }
        self.engine = engine
    }

    /// The haptic server restarted: every player is invalid. Restart and rebuild on demand.
    private func handleEngineReset() {
        continuousPlayer = nil
        isContinuousPlaying = false
        isEngineRunning = false
        lastSent = nil
        if isEnabled { startEngineIfNeeded() }
    }

    /// The system stopped the engine (app backgrounded, audio interruption, idle).
    /// The next cue restarts it.
    private func handleEngineStopped() {
        isEngineRunning = false
        isContinuousPlaying = false
        lastSent = nil
    }

    // MARK: - Players

    private func updateContinuous(intensity: Float, sharpness: Float) {
        guard intensity > 0 else {
            stopAll()
            return
        }
        if continuousPlayer == nil {
            continuousPlayer = makeContinuousPlayer()
        }
        guard let player = continuousPlayer else { return }

        let changed = lastSent.map {
            abs($0.intensity - intensity) > 0.01 || abs($0.sharpness - sharpness) > 0.01
        } ?? true
        if changed {
            let parameters = [
                CHHapticDynamicParameter(parameterID: .hapticIntensityControl, value: intensity, relativeTime: 0),
                CHHapticDynamicParameter(
                    parameterID: .hapticSharpnessControl,
                    value: sharpness - Self.authoredSharpness,
                    relativeTime: 0
                ),
            ]
            try? player.sendParameters(parameters, atTime: CHHapticTimeImmediate)
            lastSent = (intensity, sharpness)
        }
        if isContinuousPlaying == false {
            do {
                try player.start(atTime: CHHapticTimeImmediate)
                isContinuousPlaying = true
            } catch {
                continuousPlayer = nil
            }
        }
    }

    private func makeContinuousPlayer() -> CHHapticAdvancedPatternPlayer? {
        guard let engine else { return nil }
        let event = CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: Self.authoredSharpness),
            ],
            relativeTime: 0,
            duration: Self.continuousDuration
        )
        guard let pattern = try? CHHapticPattern(events: [event], parameters: []),
              let player = try? engine.makeAdvancedPlayer(with: pattern) else { return nil }
        player.loopEnabled = true
        return player
    }

    private func playTransient(_ transient: PourHapticTransient) {
        guard let engine else { return }
        let event = CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: transient.intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: transient.sharpness),
            ],
            relativeTime: 0
        )
        guard let pattern = try? CHHapticPattern(events: [event], parameters: []),
              let player = try? engine.makePlayer(with: pattern) else { return }
        try? player.start(atTime: CHHapticTimeImmediate)
    }
}
