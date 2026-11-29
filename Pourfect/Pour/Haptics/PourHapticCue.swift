//
//  PourHapticCue.swift
//  Pourfect
//
//  What the hand should feel for one fixed step. Decided on the simulation step, from the same
//  state the visuals use, so feel and sight stay in sync.
//

nonisolated enum PourHapticTransient: Sendable, Equatable, Hashable {
    /// Foam first floats: the soft "catch" baristas feel and see.
    case foamSurfaced
    /// A cut-through begins.
    case cutThrough
    /// The wiggle changed direction.
    case wiggleReversal

    var intensity: Float {
        switch self {
        case .foamSurfaced: 0.5
        case .cutThrough: 0.6
        case .wiggleReversal: 0.3
        }
    }

    var sharpness: Float {
        switch self {
        case .foamSurfaced: 0.2
        case .cutThrough: 0.9
        case .wiggleReversal: 0.5
        }
    }
}

nonisolated struct PourHapticCue: Sendable, Equatable {
    /// Continuous texture intensity, 0…1 (0 = silent).
    var intensity: Float
    /// Continuous texture sharpness, 0…1 (dull to crisp).
    var sharpness: Float
    var transients: [PourHapticTransient] = []

    static let silent = PourHapticCue(intensity: 0, sharpness: 0.5)
}

/// Plays pour haptics. `PourSession` feeds it one cue per step; tests use a fake.
protocol PourHapticsOutput: AnyObject {
    /// Gets ready to play (starts the engine). Called once when a pour session starts.
    func prepare()
    func apply(_ cue: PourHapticCue)
    /// Silences everything immediately (reset, pour end).
    func stopAll()
}
