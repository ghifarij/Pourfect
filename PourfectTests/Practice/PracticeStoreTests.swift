//
//  PracticeStoreTests.swift
//  PourfectTests
//
//  The store over an in-memory SwiftData container: recording, reading back, mastery and
//  streak queries, images, and the reminder wiring with a fake notification center.
//

import Foundation
import SwiftData
import Testing
import UserNotifications
@testable import Pourfect

@MainActor
struct PracticeStoreTests {
    private typealias F = PracticeFixtures
    private let container: ModelContainer
    private let clock = TestClock(PracticeFixtures.date(2026, 11, 30, 9))
    private let settings: PracticeSettings

    init() throws {
        container = try PracticeStore.makeInMemoryContainer()
        settings = PracticeSettings(defaults: .fresh(), now: { [clock] in clock.now })
    }

    private func makeStore(center: FakeNotificationCenter? = nil) -> PracticeStore {
        PracticeStore(container: container, settings: settings,
                      scheduler: center.map { ReminderScheduler(center: $0) },
                      now: { [clock] in clock.now }, calendar: { F.newYork })
    }

    @Test func recordsAPourWithEverythingTheResultCardShowed() throws {
        let store = makeStore()
        let result = F.result(.heart, score: 84)
        let outcome = try store.record(result, image: Data([1, 2, 3]))

        let entry = try #require(store.entry(id: outcome.pour.id))
        #expect(entry.result == result)
        #expect(entry.date == clock.now)
        #expect(entry.isDrill == false)
        #expect(entry.image == Data([1, 2, 3]))
        #expect(outcome.progressLine == "Heart 1 / 3")
    }

    @Test func poursSurviveANewStoreOverTheSameContainer() throws {
        let store = makeStore()
        try store.record(F.result(.heart, score: 80))
        clock.now = F.date(2026, 11, 30, 10)
        try store.record(F.result(nil, score: 40, closest: .rosetta))

        let reopened = makeStore()
        #expect(reopened.pours.count == 2)
        #expect(reopened.pours.map(\.pattern) == [.heart, nil])
        #expect(reopened.pours.last?.closest == .rosetta)
    }

    @Test func masteryThroughTheStore() throws {
        let store = makeStore()
        var outcomes: [MasteryOutcome] = []
        for hour in [9, 10, 11] {
            clock.now = F.date(2026, 11, 30, hour)
            try store.record(F.result(.heart, score: 60))
            outcomes.append(try store.record(F.result(.heart, score: 70 + hour)))
        }
        #expect(outcomes.map(\.progressLine) == ["Heart 1 / 3", "Heart 2 / 3", "Heart 3 / 3 · Mastered"])
        let heart = store.progress(for: .heart)
        #expect(heart.isMastered)
        #expect(heart.masteredAt == F.date(2026, 11, 30, 11))
        #expect(heart.pourCount == 6)
        #expect(heart.bestPour?.score == 81)
        #expect(store.progress.count == Pattern.allCases.count)
    }

    @Test func aTutorialIsStoredKeepsTheStreakAndCountsForNoPattern() throws {
        let store = makeStore()
        let tutorial = try store.record(F.result(.rosetta, score: 95), tutorialTarget: .rosetta)
        #expect(tutorial.countedTowardMastery == false)
        #expect(tutorial.progressLine == nil)
        let entry = try #require(store.entry(id: tutorial.pour.id))
        #expect(entry.tutorialTarget == .rosetta)
        #expect(entry.isDrill, "Stored in the old drill columns, no migration.")
        #expect(entry.drillTargetRaw == "rosetta")
        #expect(store.progress(for: .rosetta).isStarted == false)
        #expect(store.progress(for: .rosetta).bestPour == nil)
        #expect(store.streak.pouredToday)
        #expect(makeStore().pours.last?.tutorialTarget == .rosetta, "Reads back as a tutorial.")
        #expect(makeStore().pours.last?.isFinishedTutorial == true)
    }

    /// Home's pour and the tutorial are the same guided pour; only the request differs. The
    /// pour screen records `request.tutorialPattern` as the tutorial target.
    @Test func homesGuidedPourCountsTowardItsPatternAndTheTutorialDoesNot() throws {
        let store = makeStore()
        func guidedResult() -> PourResult {
            var driver = GuidedDriver(.heart)
            driver.perfectPour()
            return GuidedPourScore(engine: driver.engine).result(for: driver.engine)
        }

        let home = PourRequest.pour(.heart)
        let result = guidedResult()
        let counted = try store.record(result, tutorialTarget: home.tutorialPattern)
        #expect(counted.countedTowardMastery)
        #expect(counted.progressLine == "Heart 1 / 3")
        let card = ResultCardModel(result: result, outcome: counted, tutorial: home.tutorialPattern)
        #expect(card.actions == .pourAgainAndSave)
        #expect(card.progressLine == "Heart 1 / 3")

        let tutorial = PourRequest.tutorial(.heart)
        let practice = try store.record(guidedResult(), tutorialTarget: tutorial.tutorialPattern)
        #expect(practice.countedTowardMastery == false)
        #expect(store.progress(for: .heart).qualifyingPours == 1)
    }

    @Test func unrecognisedPoursKeepTheStreakButNotMastery() throws {
        let store = makeStore()
        for day in 28...30 {
            clock.now = F.date(2026, 11, day, 9)
            try store.record(F.result(nil, score: 30))
        }
        #expect(store.streak.currentStreak == 3)
        #expect(store.streak.pouredToday)
        #expect(store.progress.allSatisfy { $0.isStarted == false })
    }

    /// Basic swan was dropped (DECISIONS 2026-12-03). Pours saved before that still say
    /// "basicSwan" (and its "swanNeck" tip): they read back as no pattern, show nowhere in
    /// mastery or the gallery, and still keep the streak, since each was a finished pour.
    @Test func storedBasicSwanPoursAreIgnoredButKeepTheStreak() throws {
        let context = ModelContext(container)
        for (day, isDrill) in [(28, false), (29, false), (30, true)] {
            let entry = PourEntry(date: F.date(2026, 11, day, 9), result: F.result(.heart, score: 95))
            entry.patternRaw = "basicSwan"
            entry.closestRaw = "basicSwan"
            entry.tipKindRaw = "swanNeck"
            entry.tipText = "After the wing, draw the neck."
            if isDrill {
                entry.isDrill = true
                entry.drillTargetRaw = "basicSwan"
            }
            context.insert(entry)
        }
        try context.save()

        let store = makeStore()
        #expect(store.pours.count == 3)
        #expect(store.pours.allSatisfy { $0.pattern == nil && $0.creditedPattern == nil })
        #expect(store.pours.allSatisfy { $0.countsTowardMastery == false })

        let entry = try #require(store.entry(id: store.pours[0].id))
        #expect(entry.pattern == nil)
        #expect(entry.tutorialTarget == nil)
        #expect(entry.result.pattern == nil)
        #expect(entry.result.tip.text == "After the wing, draw the neck.", "The words the user saw.")

        #expect(store.progress.count == Pattern.allCases.count)
        #expect(store.progress.allSatisfy { $0.isStarted == false && $0.bestPour == nil })
        let tiles = GallerySection.sections(from: store.progress).flatMap(\.tiles)
        #expect(tiles.count == Pattern.allCases.count)
        #expect(tiles.allSatisfy { $0.state == .locked })
        #expect(GalleryReveal.pending(tiles, revealed: []).isEmpty)

        #expect(store.streak.currentStreak == 3)
        #expect(store.streak.pouredToday)
    }

    @Test func setsTheImageLater() throws {
        let store = makeStore()
        let outcome = try store.record(F.result(.heart, score: 80))
        #expect(store.entry(id: outcome.pour.id)?.image == nil)
        try store.setImage(Data([9]), forPour: outcome.pour.id)
        #expect(makeStore().entry(id: outcome.pour.id)?.image == Data([9]))
    }

    // MARK: Reminders

    @Test func pouringRemovesTodaysReminderAndPlansFromTomorrow() async throws {
        let center = FakeNotificationCenter()
        settings.remindersEnabled = true
        let store = makeStore(center: center)
        await store.refreshReminders()
        #expect(center.pendingIdentifiers.contains("pourfect.reminder.2026-11-30"))

        try store.record(F.result(.heart, score: 80))
        #expect(center.pendingIdentifiers.contains("pourfect.reminder.2026-11-30") == false,
                "Today's reminder goes as soon as the pour is recorded.")
        await store.reminderRefresh?.value
        #expect(center.pendingReminders.count == 7)
        #expect(center.pendingIdentifiers.first == "pourfect.reminder.2026-12-01")
    }

    @Test func pausesAfterSevenIgnoredAndResumesWhenTurnedBackOn() async throws {
        let center = FakeNotificationCenter()
        settings.remindersEnabled = true
        let store = makeStore(center: center)
        try store.record(F.result(.heart, score: 80))
        await store.reminderRefresh?.value
        #expect(store.reminderPlan.reminders.first?.day == F.day(2026, 12, 1))

        // A week passes without a pour: Dec 1–7 all fired and went unanswered.
        clock.now = F.date(2026, 12, 8, 9)
        await store.refreshReminders()
        #expect(store.reminderPlan.status == .paused)
        #expect(settings.showsRemindersPausedNote)
        #expect(center.pendingReminders.isEmpty)

        // A pour alone doesn't resume them; the user turns them back on from Home.
        try store.record(F.result(.heart, score: 80))
        await store.reminderRefresh?.value
        #expect(center.pendingReminders.isEmpty)

        settings.resumeReminders()
        await store.refreshReminders()
        #expect(store.reminderPlan.status == .active)
        #expect(center.pendingReminders.count == 7)
    }

    @Test func aPourMidweekKeepsRemindersGoing() async throws {
        let center = FakeNotificationCenter()
        settings.remindersEnabled = true
        let store = makeStore(center: center)
        await store.refreshReminders()
        clock.now = F.date(2026, 12, 4, 21)
        try store.record(F.result(nil, score: 20))
        await store.reminderRefresh?.value
        clock.now = F.date(2026, 12, 6, 9)
        await store.refreshReminders()
        #expect(store.reminderPlan.ignoredInARow == 1)
        #expect(store.reminderPlan.status == .active)
    }

    @Test func undeliverableRemindersNeverCountAsIgnored() async throws {
        let center = FakeNotificationCenter(status: .denied)
        settings.remindersEnabled = true
        let store = makeStore(center: center)
        await store.refreshReminders()
        clock.now = F.date(2026, 12, 20, 9)
        await store.refreshReminders()
        #expect(store.reminderPlan.status == .active)
        #expect(settings.remindersPaused == false)
    }

    @Test func enablingAsksPermissionThenSchedules() async {
        let center = FakeNotificationCenter(status: .notDetermined)
        let store = makeStore(center: center)
        #expect(await store.enableReminders())
        #expect(settings.remindersEnabled)
        #expect(center.pendingReminders.count == 7)

        let declined = FakeNotificationCenter(status: .notDetermined)
        declined.grantsPermission = false
        let other = PracticeSettings(defaults: .fresh())
        let store2 = PracticeStore(container: container, settings: other,
                                   scheduler: ReminderScheduler(center: declined), now: { [clock] in clock.now },
                                   calendar: { F.newYork })
        #expect(await store2.enableReminders() == false)
        #expect(other.remindersEnabled == false)
        #expect(declined.pendingReminders.isEmpty)
    }

    @Test func turningRemindersOffClearsThem() async {
        let center = FakeNotificationCenter()
        settings.remindersEnabled = true
        let store = makeStore(center: center)
        await store.refreshReminders()
        settings.remindersEnabled = false
        await store.refreshReminders()
        #expect(center.pendingReminders.isEmpty)
        #expect(store.reminderPlan.status == .off)
    }
}
