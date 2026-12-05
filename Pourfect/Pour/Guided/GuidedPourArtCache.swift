//
//  GuidedPourArtCache.swift
//  Pourfect
//
//  Builds each pattern's `GuidedPourArt` once, off the main actor, and keeps it for the
//  session, so Pour again starts with the art ready. Art built without guides (for the free
//  pour) is rebuilt with them the first time a tutorial needs them.
//

import Foundation

@MainActor
final class GuidedPourArtCache {
    static let shared = GuidedPourArtCache()

    private struct Key: Hashable {
        var pattern: Pattern
        var side: Int
    }

    private struct BuildKey: Hashable {
        var art: Key
        var guides: Bool
    }

    private var built: [Key: GuidedPourArt] = [:]
    private var building: [BuildKey: Task<GuidedPourArt, Never>] = [:]

    /// - Parameter guides: false when the guides and outline aren't needed (the free pour).
    func art(for choreography: PourChoreography, side: Int, guides: Bool = true) async -> GuidedPourArt {
        let key = Key(pattern: choreography.pattern, side: side)
        if let art = built[key], art.hasGuides || guides == false { return art }
        let buildKey = BuildKey(art: key, guides: guides)
        if let task = building[buildKey] { return await task.value }
        if guides == false, let task = building[BuildKey(art: key, guides: true)] { return await task.value }
        let task = Task.detached(priority: .userInitiated) {
            GuidedPourArt.build(choreography, side: side, guides: guides)
        }
        building[buildKey] = task
        let art = await task.value
        if built[key]?.hasGuides != true { built[key] = art }
        building[buildKey] = nil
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
