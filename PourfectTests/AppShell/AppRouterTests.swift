//
//  AppRouterTests.swift
//  PourfectTests
//
//  Navigation: Gallery and Settings push on Home; pours are free or tutorials; closing a pour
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
        #expect(router.pour?.tutorialPattern == nil)
        #expect(router.pour?.isTutorial == false)
    }

    @Test func aTutorialFromTheGalleryKeepsTheGalleryUnderneath() {
        let router = AppRouter(path: [.gallery])
        router.startTutorial(.rosetta)
        #expect(router.pour?.kind == .tutorial(.rosetta))
        #expect(router.pour?.tutorialPattern == .rosetta)
        #expect(router.pour?.isTutorial == true)
        router.endPour()
        #expect(router.pour == nil)
        #expect(router.path == [.gallery])
    }

    @Test func homesHintOpensTheMonksHeadTutorialOverHome() {
        let router = AppRouter()
        router.startTutorial(TutorialHint.pattern)
        #expect(router.pour?.kind == .tutorial(.monksHead))
        router.endPour()
        #expect(router.path.isEmpty, "Done goes back to Home.")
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
