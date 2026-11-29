//
//  PourTouchEvent.swift
//  Pourfect
//
//  Raw touch data forwarded from the pour surface. Value types, so traces can be
//  recorded and replayed in tests.
//

import CoreGraphics
import Foundation

/// One touch reading.
nonisolated struct TouchSample: Sendable, Equatable {
    /// Fingertip location in the pour view's points.
    var location: CGPoint
    /// Contact radius (pt). Coarse and noisy; grows when the finger presses flatter.
    var majorRadius: Double
    /// Seconds, system uptime base (same as `UITouch.timestamp`).
    var timestamp: TimeInterval
}

nonisolated struct PourTouchEvent: Sendable, Equatable {
    nonisolated enum Phase: Sendable, Equatable {
        case began, moved, ended, cancelled
    }

    var phase: Phase
    /// In time order. A `moved` event carries the coalesced touches since the last frame.
    var samples: [TouchSample]
}
