//
//  AppRouterTests.swift
//  PourfectTests
//
//  Navigation: Gallery and Settings push on Home; Home pours the picked pattern, the Gallery
//  and Home's hint open tutorials; closing a pour keeps the stack.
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

    @Test func homesPourIsThePickedPatternNotATutorial() {
        let router = AppRouter()
        router.startPour(.heart)
        #expect(router.pour?.kind == .pour(.heart))
        #expect(router.pour?.pattern == .heart)
        #expect(router.pour?.tutorialPattern == nil, "It counts toward mastery.")
        #expect(router.pour?.isTutorial == false)
        router.endPour()
        #expect(router.pour == nil)
        #expect(router.path.isEmpty)
    }

    #if DEBUG
    @Test func theParkedFreePourHasNoPattern() {
        let router = AppRouter()
        router.startFreePour()
        #expect(router.pour?.kind == .free)
        #expect(router.pour?.pattern == nil)
        #expect(router.pour?.isTutorial == false)
    }
    #endif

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
        router.startPour(.heart)
        let first = router.pour
        router.endPour()
        router.startPour(.heart)
        #expect(router.pour != first)
        #expect(router.pour?.kind == first?.kind)
    }
}
