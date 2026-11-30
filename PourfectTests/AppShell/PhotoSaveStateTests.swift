//
//  PhotoSaveStateTests.swift
//  PourfectTests
//
//  Save to Photos: what the button and note say in each state, and the cup picture encoding.
//

import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import Pourfect

struct PhotoSaveStateTests {
    @Test func savingOnlyWhenItMakesSense() {
        #expect(PhotoSaveState.idle.allowsSaving)
        #expect(PhotoSaveState.failed.allowsSaving)
        #expect(PhotoSaveState.notAllowed.allowsSaving)
        #expect(PhotoSaveState.saving.allowsSaving == false)
        #expect(PhotoSaveState.saved.allowsSaving == false)
    }

    @Test func wording() {
        #expect(PhotoSaveState.idle.buttonTitle == "Save to Photos")
        #expect(PhotoSaveState.saved.buttonTitle == "Saved to Photos")
        #expect(PhotoSaveState.idle.statusLine == nil)
        #expect(PhotoSaveState.notAllowed.statusLine?.contains("Settings") == true)
        #expect(PhotoSaveState.failed.statusLine != nil)
    }

    @Test func encodesTheCupAsPNG() throws {
        let side = 8
        // BGRA: a warm brown everywhere.
        let pixels = Data((0..<(side * side)).flatMap { _ in [UInt8(40), 70, 110, 255] })
        let png = try #require(CupImageEncoder.png(bgra: pixels, side: side))
        let source = try #require(CGImageSourceCreateWithData(png as CFData, nil))
        let image = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil))
        #expect(image.width == side)
        #expect(image.height == side)
    }
}
