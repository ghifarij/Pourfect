//
//  RecognitionTestSupport.swift
//  PourfectTests
//
//  Reference-pour fixtures and snapshot builders for the recognition tests. CPU only.
//
//  The fixtures in Fixtures/ReferencePours are 128² foam + milk fields captured from the real
//  simulation running each scripted reference pour (DEBUG `-exportReferencePours YES`).
//

import Foundation
import simd
@testable import Pourfect

private final class FixtureBundleToken {}

enum ReferenceFixtures {
    /// Clean pours of every scripted pattern, plus a few deliberately sloppy variants.
    static let sloppy = ["monksHead-muddy", "heart-muddy", "heart-offCentre", "heart-small",
                         "simpleTulip-muddy", "rosetta-offCentre",
                         "wingedHeart-ragged", "rippleHeart-ragged", "rosetta-ragged", "basicSwan-ragged"]

    /// Real finger pours captured in the Simulator (DEBUG Documents/last-pour.pfoam): a few
    /// big swings, then a push and a cut. Both logged `highFill push wiggle×3 push cutThrough lift`.
    static let captured = ["captured-messy-wiggle-push", "captured-lumpy-wiggle-push"]
    static let capturedLog = GestureLog.of([.highFill, .push, .wiggle(count: 3), .push, .cutThrough, .lift])

    /// The simulation can't yet draw these convincingly (DECISIONS / PROGRESS): the rosetta
    /// reads as a fan with curls and the swan's wing has no separate leaves, so their clean
    /// reference pours are recognised but score below Good against the canonical shapes.
    static let simulationGaps: Set<ScriptedPattern> = [.rosetta, .basicSwan]

    /// The simulation draws no visible ripples, and ripples must show in the foam to count, so
    /// the ripple heart reference isn't recognised yet. Tests mark it as a known issue.
    static let unrecognisedSimulationGaps: Set<ScriptedPattern> = [.rippleHeart]

    static func snapshot(_ name: String) throws -> FoamSnapshot {
        let bundle = Bundle(for: FixtureBundleToken.self)
        let url = bundle.url(forResource: name, withExtension: "pfoam")
            ?? bundle.url(forResource: name, withExtension: "pfoam", subdirectory: "Fixtures/ReferencePours")
        guard let url else { throw FixtureError.missing(name) }
        return try FoamSnapshot(encoded: Data(contentsOf: url))
    }

    static func snapshot(_ pattern: ScriptedPattern) throws -> FoamSnapshot {
        try snapshot(pattern.rawValue)
    }

    static func log(_ pattern: ScriptedPattern, variant: ReferenceVariant = .clean) -> GestureLog {
        ScriptedPour(pattern: pattern, variant: variant).referenceGestureLog
    }

    enum FixtureError: Error { case missing(String) }
}

extension ScriptedPattern {
    /// The catalog pattern a scripted pour is meant to produce.
    var pattern: Pattern { Pattern(rawValue: rawValue)! }
}

extension FoamSnapshot {
    /// A snapshot of `n`² with foam given per cup-space point, and an even milky canvas.
    static func make(n: Int = 128, foam: (SIMD2<Float>) -> Float) -> FoamSnapshot {
        var values = [Float](repeating: 0, count: n * n)
        for row in 0..<n {
            for column in 0..<n {
                let p = SIMD2((Float(column) + 0.5) / Float(n) * 2 - 1, (Float(row) + 0.5) / Float(n) * 2 - 1)
                values[row * n + column] = foam(p)
            }
        }
        return FoamSnapshot(width: n, height: n, foam: values,
                            crema: [Float](repeating: 1, count: n * n), milk: [Float](repeating: 0.5, count: n * n))
    }

    /// The canonical shape of a pattern drawn as foam whose visible whiteness is exactly the
    /// shape (inverse of the renderer's opacity curve), centred in the cup.
    static func canonical(_ pattern: Pattern, scale: Float = 1.1, n: Int = 128) -> FoamSnapshot {
        let template = PatternTemplate.template(for: pattern)
        let white = TemplateMatcher.render(template, n: n, scale: scale, offset: -scale * template.centroid)
        let k = SimulationTuning.standard.foamOpacity
        return FoamSnapshot(width: n, height: n, foam: white.map { -log(max(1 - min($0, 0.999), 1e-3)) / k },
                            crema: [Float](repeating: 1, count: n * n), milk: [Float](repeating: 0.5, count: n * n))
    }

    /// The same pour moved, turned, scaled about the cup centre and/or with deterministic noise.
    func transformed(shift: SIMD2<Float> = .zero, degrees: Float = 0, scale: Float = 1,
                     noise: Float = 0, seed: UInt64 = 1) -> FoamSnapshot {
        let a = -degrees * .pi / 180
        var state = seed
        func random() -> Float {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Float(state >> 40) / Float(1 << 24)
        }
        var f = foam
        var m = milk
        for row in 0..<height {
            for column in 0..<width {
                let p = cupPoint(column: column, row: row)
                let u = (p - shift) / scale
                let q = SIMD2(cos(a) * u.x - sin(a) * u.y, sin(a) * u.x + cos(a) * u.y)
                let i = index(column: column, row: row)
                f[i] = max(0, sample(\.foam, at: q) + (noise > 0 ? (random() - 0.5) * 2 * noise : 0))
                m[i] = sample(\.milk, at: q)
            }
        }
        return FoamSnapshot(width: width, height: height, foam: f, crema: crema, milk: m)
    }

    /// Bilinear resample to another resolution.
    func resampled(to n: Int) -> FoamSnapshot {
        var f = [Float](repeating: 0, count: n * n)
        var m = f
        for row in 0..<n {
            for column in 0..<n {
                let p = SIMD2((Float(column) + 0.5) / Float(n) * 2 - 1, (Float(row) + 0.5) / Float(n) * 2 - 1)
                f[row * n + column] = sample(\.foam, at: p)
                m[row * n + column] = sample(\.milk, at: p)
            }
        }
        return FoamSnapshot(width: n, height: n, foam: f, crema: [Float](repeating: 1, count: n * n), milk: m)
    }

    /// Foam thinned toward a faint haze (a muddier pour), by `amount` 0…1.
    func hazier(by amount: Float) -> FoamSnapshot {
        FoamSnapshot(width: width, height: height, foam: foam.map { $0 * (1 - 0.85 * amount) }, crema: crema, milk: milk)
    }
}

extension GestureLog {
    static func of(_ tokens: [GestureToken], cutDuration: Double = 0.4, cutLength: Float = 0.8) -> GestureLog {
        var log = GestureLog()
        for (i, token) in tokens.enumerated() {
            let isCut = token == .cutThrough
            log.insert(GestureEvent(token: token, start: Double(i), duration: isCut ? cutDuration : 0.5,
                                    pathLength: isCut ? cutLength : 0))
        }
        return log
    }
}
