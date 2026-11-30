//
//  PracticeDebugSeed.swift
//  Pourfect
//
//  DEBUG only. `-seedPractice YES` fills an empty store with a few past pours so the
//  gallery's states can be checked in the Simulator without pouring by hand:
//  - Heart and Monk's head mastered, with stand-in pictures (the canonical shape in milk on
//    crema, framed like a real cup picture), so the reveal and the detail card show;
//  - Ripple heart mastered with no picture (older pours), for the fallback;
//  - Rosetta started at 2 / 5, plus one Fair pour of it;
//  - one unrecognised pour.
//  It also marks onboarding done. `-resetGalleryReveals YES` plays every reveal again.
//
//  The pictures are not simulated pours; they only stand in for the stored PNG.
//

#if DEBUG
import Foundation
import simd

enum PracticeDebugSeed {
    static func applyLaunchArguments(to store: PracticeStore) {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "resetGalleryReveals") { store.settings.forgetReveals() }
        guard defaults.bool(forKey: "seedPractice"), store.pours.isEmpty else { return }
        store.settings.hasCompletedOnboarding = true
        try? seed(store)
    }

    static func seed(_ store: PracticeStore, now: Date = .now) throws {
        let calendar = Calendar.current
        func daysAgo(_ days: Int, hour: Int = 8) -> Date {
            let day = calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now)) ?? now
            return calendar.date(byAdding: .hour, value: hour, to: day) ?? day
        }
        var pictures: [Pattern: Data] = [:]
        func pour(_ pattern: Pattern?, _ score: Int, daysAgo days: Int, picture: Bool) throws {
            let result = PourResult(pattern: pattern, closest: pattern ?? .heart, confidence: pattern == nil ? 0.3 : 0.9,
                                    score: score,
                                    breakdown: ScoreBreakdown(shape: 0.85, symmetry: 0.9, centering: 0.8, size: 1, definition: 1),
                                    tip: PourTip(.aimLeft))
            var image: Data?
            if picture, let pattern {
                image = pictures[pattern] ?? standInPicture(pattern)
                pictures[pattern] = image
            }
            try store.debugInsert(date: daysAgo(days), result: result, image: image)
        }

        try pour(.heart, 82, daysAgo: 9, picture: true)
        try pour(.heart, 96, daysAgo: 8, picture: true)
        try pour(.heart, 88, daysAgo: 7, picture: true)
        try pour(.monksHead, 91, daysAgo: 6, picture: true)
        try pour(.monksHead, 78, daysAgo: 5, picture: true)
        try pour(.monksHead, 85, daysAgo: 4, picture: true)
        try pour(.rippleHeart, 74, daysAgo: 4, picture: false)
        try pour(.rippleHeart, 80, daysAgo: 3, picture: false)
        try pour(.rippleHeart, 77, daysAgo: 3, picture: false)
        try pour(.rosetta, 72, daysAgo: 2, picture: true)
        try pour(.rosetta, 55, daysAgo: 1, picture: true)
        try pour(.rosetta, 79, daysAgo: 1, picture: true)
        try pour(nil, 38, daysAgo: 0, picture: false)
    }

    /// A square picture framed like `renderCupPNG`: table, cup lip, crema, and the pattern's
    /// canonical shape in milk.
    static func standInPicture(_ pattern: Pattern, side: Int = 512) -> Data? {
        let shape = CanonicalShapes.shape(for: pattern)
        let half = Float(side) / 2
        let radius = half * Float(PourSimulation.cupImageRadiusShare)
        let lip = radius * 1.16
        let table = SIMD3<Float>(0.93, 0.90, 0.86)
        let ceramic = SIMD3<Float>(0.97, 0.96, 0.94)
        let cremaLight = SIMD3<Float>(0.72, 0.47, 0.27)
        let cremaDark = SIMD3<Float>(0.42, 0.23, 0.11)
        let milk = SIMD3<Float>(0.98, 0.96, 0.92)
        let pixel = 1 / radius
        var bgra = Data(count: side * side * 4)
        bgra.withUnsafeMutableBytes { raw in
            let out = raw.bindMemory(to: UInt8.self)
            for row in 0..<side {
                for column in 0..<side {
                    let dx = Float(column) + 0.5 - half
                    let dy = half - (Float(row) + 0.5)
                    let r = (dx * dx + dy * dy).squareRoot()
                    var color = table
                    if r < lip { color = ceramic * (1 - 0.12 * max(0, (r - radius) / (lip - radius))) }
                    if r < radius {
                        let p = SIMD2(dx, dy) / radius
                        let t = simd_length(p)
                        var crema = simd_mix(cremaLight, cremaDark, SIMD3(repeating: min(t * t * 1.1, 1)))
                        let d = shape.distance(p)
                        let cover = 1 - DrillGuide.smoothstep(-pixel * 2, pixel * 2, d)
                        crema = simd_mix(crema, milk, SIMD3(repeating: cover))
                        color = crema
                    }
                    let i = (row * side + column) * 4
                    out[i] = UInt8(min(max(color.z, 0), 1) * 255)
                    out[i + 1] = UInt8(min(max(color.y, 0), 1) * 255)
                    out[i + 2] = UInt8(min(max(color.x, 0), 1) * 255)
                    out[i + 3] = 255
                }
            }
        }
        return CupImageEncoder.png(bgra: bgra, side: side)
    }
}
#endif
