//
//  AppRouterTests.swift
//  PourfectTests
//
//  Navigation: Gallery and Settings push on Home; pours are free or drills; closing a pour
//  keeps the stack.
//

import Testing
@testable import Pourfect

@MainActor
struct AppRouterTests {
    @Test func startsAtHomeWithNoPour() {
        let router = AppRouter()
        #expect(router.path.isEmpty)
        #expect(router.pour == nil)
    }

    @Test func pushesGalleryAndSettingsWithoutDuplicates() {
        let router = AppRouter()
        router.showGallery()
        router.showGallery()
        #expect(router.path == [.gallery])
        router.showSettings()
        #expect(router.path == [.gallery, .settings])
        router.popToHome()
        #expect(router.path.isEmpty)
    }

    @Test func aFreePourHasNoPattern() {
        let router = AppRouter()
        router.startPour()
        #expect(router.pour?.kind == .free)
        #expect(router.pour?.pattern == nil)
        #expect(router.pour?.drillTarget == nil)
        #expect(router.pour?.isDrill == false)
    }

    @Test func aDrillFromTheGalleryKeepsTheGalleryUnderneath() {
        let router = AppRouter(path: [.gallery])
        router.startDrill(.rosetta)
        #expect(router.pour?.kind == .drill(.rosetta))
        #expect(router.pour?.pattern == .rosetta)
        #expect(router.pour?.drillTarget == .rosetta)
        #expect(router.pour?.isDrill == true)
        router.endPour()
        #expect(router.pour == nil)
        #expect(router.path == [.gallery])
    }

    @Test func everyPourIsAFreshCup() {
        let router = AppRouter()
        router.startPour()
        let first = router.pour
        router.endPour()
        router.startPour()
        #expect(router.pour != first)
    }
}
