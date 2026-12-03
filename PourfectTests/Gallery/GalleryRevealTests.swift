//
//  GalleryRevealTests.swift
//  PourfectTests
//
//  The reveal plays once per mastered pattern, and "revealed" survives a relaunch. Also the
//  grid's column count and the silhouette mask.
//

import Foundation
import Testing
@testable import Pourfect

@MainActor
struct GalleryRevealTests {
    private typealias F = PracticeFixtures

    private func tiles(_ pours: [PourRecord]) -> [GalleryTile] {
        MasteryRules.progress(from: pours).map(GalleryTile.init(progress:))
    }

    @Test func onlyMasteredPatternsNotYetRevealedArePending() {
        let pours = F.dailyPours(.heart, from: F.date(2026, 11, 1), count: 3)
            + F.dailyPours(.monksHead, from: F.date(2026, 11, 10), count: 3)
            + F.dailyPours(.rosetta, from: F.date(2026, 11, 20), count: 4)
        let all = tiles(pours)
        #expect(GalleryReveal.pending(all, revealed: []) == [.monksHead, .heart])
        #expect(GalleryReveal.pending(all, revealed: [.heart]) == [.monksHead])
        #expect(GalleryReveal.pending(all, revealed: [.heart, .monksHead]).isEmpty)
    }

    @Test func revealingAnUnmasteredPatternEarlyDoesNothingForIt() {
        // A stale flag never hides a reveal for a different pattern, and a started pattern
        // is never pending.
        let all = tiles(F.dailyPours(.rosetta, from: F.date(2026, 11, 20), count: 4))
        #expect(GalleryReveal.pending(all, revealed: [.heart]).isEmpty)
    }

    @Test func tutorialsNeverMasterSoNeverReveal() {
        let tutorials = (0..<5).map { F.pour(.heart, score: 95, at: F.date(2026, 11, 20 + $0), tutorial: .heart) }
        #expect(GalleryReveal.pending(tiles(tutorials), revealed: []).isEmpty)
    }

    @Test func revealedPatternsArePersisted() {
        let defaults = UserDefaults.fresh()
        let settings = PracticeSettings(defaults: defaults)
        #expect(settings.revealedPatterns.isEmpty)
        settings.markRevealed(.heart)
        settings.markRevealed(.heart)
        settings.markRevealed(.stackedHearts)
        #expect(settings.revealedPatterns == [.heart, .stackedHearts])
        #expect(PracticeSettings(defaults: defaults).revealedPatterns == [.heart, .stackedHearts])
    }

    @Test func unknownStoredPatternsAreDropped() {
        let defaults = UserDefaults.fresh()
        defaults.set(["heart", "phoenix"], forKey: "gallery.revealedPatterns")
        #expect(PracticeSettings(defaults: defaults).revealedPatterns == [.heart])
    }

    // MARK: Layout

    @Test func theGridReflowsToFewerColumnsAtAccessibilitySizes() {
        // iPhone 15 content width (393 − 32).
        #expect(GalleryLayout.columns(in: 361, isAccessibilitySize: false) == 2)
        #expect(GalleryLayout.columns(in: 361, isAccessibilitySize: true) == 1)
        // A wide window (iPhone Duo inner display, iPad) gets more.
        #expect(GalleryLayout.columns(in: 760, isAccessibilitySize: false) == 4)
        #expect(GalleryLayout.columns(in: 760, isAccessibilitySize: true) == 2)
        #expect(GalleryLayout.columns(in: 0, isAccessibilitySize: false) == 1)
    }

    // MARK: Silhouette

    @Test func theSilhouetteFillsTheShapeAndStaysInsideTheCup() {
        let side = 64
        let mask = PatternSilhouette.mask(for: .monksHead, side: side)
        #expect(mask.count == side * side)
        // Centre: inside the dot. Corner: outside the cup.
        #expect(mask[(side / 2) * side + side / 2] == 255)
        #expect(mask[0] == 0)
        #expect(mask[side * side - 1] == 0)
    }
}
