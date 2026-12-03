//
//  GuidedPourArtCache.swift
//  Pourfect
//
//  Builds each pattern's `GuidedPourArt` once, off the main actor, and keeps it for the
//  session, so Pour again starts with the art ready.
//

import Foundation

@MainActor
final class GuidedPourArtCache {
    static let shared = GuidedPourArtCache()

    private struct Key: Hashable {
        var pattern: Pattern
        var side: Int
    }

    private var built: [Key: GuidedPourArt] = [:]
    private var building: [Key: Task<GuidedPourArt, Never>] = [:]

    func art(for choreography: PourChoreography, side: Int) async -> GuidedPourArt {
        let key = Key(pattern: choreography.pattern, side: side)
        if let art = built[key] { return art }
        if let task = building[key] { return await task.value }
        let task = Task.detached(priority: .userInitiated) {
            GuidedPourArt.build(choreography, side: side)
        }
        building[key] = task
        let art = await task.value
        built[key] = art
        building[key] = nil
        return art
    }

    /// Art side for a quality tier: sharp on the iPhone 15's cup, lighter on older GPUs.
    nonisolated static func side(for quality: SimulationQuality) -> Int {
        switch quality {
        case .standard: 768
        case .reduced: 512
        }
    }
}
