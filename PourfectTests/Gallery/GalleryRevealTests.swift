//
//  GalleryRevealTests.swift
//  PourfectTests
//
//  "Revealed" survives a relaunch. Also the grid's column count and the silhouette mask.
//

import Foundation
import Testing
@testable import Pourfect

@MainActor
struct GalleryRevealTests {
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
