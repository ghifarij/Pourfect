//
//  AppShellPracticeTests.swift
//  PourfectTests
//
//  The practice-layer pieces the screens use: the Settings reminder switch and time, Home's
//  paused note, the saved level hold, and the midnight refresh.
//

import Foundation
import SwiftData
import Testing
import UserNotifications
import simd
@testable import Pourfect

@MainActor
struct AppShellPracticeTests {
    private typealias F = PracticeFixtures
    private let clock = TestClock(PracticeFixtures.date(2026, 11, 30, 9))

    private func makeStore(center: FakeNotificationCenter, defaults: UserDefaults = .fresh()) throws -> PracticeStore {
        let settings = PracticeSettings(defaults: defaults, now: { [clock] in clock.now })
        return PracticeStore(container: try PracticeStore.makeInMemoryContainer(), settings: settings,
                             scheduler: ReminderScheduler(center: center),
                             now: { [clock] in clock.now }, calendar: { F.newYork })
    }

    @Test func theSettingsSwitchAsksPermissionAndStaysOffIfRefused() async throws {
        let refused = FakeNotificationCenter(status: .notDetermined)
        refused.grantsPermission = false
        let store = try makeStore(center: refused)
        #expect(await store.setRemindersEnabled(true) == false)
        #expect(store.settings.remindersEnabled == false)
        #expect(refused.permissionRequests == 1)
        #expect(refused.pendingReminders.isEmpty)
    }

    @Test func theSettingsSwitchOnThenOff() async throws {
        let center = FakeNotificationCenter(status: .notDetermined)
        let store = try makeStore(center: center)
        #expect(await store.setRemindersEnabled(true))
        #expect(store.settings.remindersEnabled)
        #expect(center.pendingReminders.count == 7)
        #expect(await store.setRemindersEnabled(false) == false)
        #expect(store.settings.remindersEnabled == false)
        #expect(center.pendingReminders.isEmpty)
    }

    @Test func aNewReminderTimeReplansAtThatTime() async throws {
        let center = FakeNotificationCenter()
        let store = try makeStore(center: center)
        await store.setRemindersEnabled(true)
        await store.setReminderTime(ReminderTime(hour: 6, minute: 30))
        #expect(store.settings.reminderTime == ReminderTime(hour: 6, minute: 30))
        let hours = Set(center.pendingReminders.compactMap {
            ($0.trigger as? UNCalendarNotificationTrigger)?.dateComponents.hour
        })
        #expect(hours == [6])
    }

    @Test func homesNoteTurnsPausedRemindersBackOn() async throws {
        let center = FakeNotificationCenter()
        let store = try makeStore(center: center)
        store.settings.remindersEnabled = true
        store.settings.markRemindersPaused()
        #expect(store.settings.showsRemindersPausedNote)
        await store.resumeReminders()
        #expect(store.settings.showsRemindersPausedNote == false)
        #expect(center.pendingReminders.isEmpty == false)
    }

    @Test func theLevelHoldIsSavedAndRestored() throws {
        let defaults = UserDefaults.fresh()
        let settings = PracticeSettings(defaults: defaults)
        #expect(settings.cupLevelReference == nil)
        #expect(settings.cupLevelCalibration == .identity)

        let held = simd_normalize(SIMD3<Float>(0.1, -0.6, -0.79))
        settings.cupLevelReference = held
        let reloaded = PracticeSettings(defaults: defaults)
        let restored = try #require(reloaded.cupLevelReference)
        #expect(simd_distance(restored, held) < 1e-5)
        // Holding the phone that way now reads as level.
        let pose = reloaded.cupLevelCalibration.cupPose(gravity: held, rotationRate: .zero)
        #expect(pose.tiltAngle < 1e-3)

        reloaded.cupLevelReference = nil
        #expect(PracticeSettings(defaults: defaults).cupLevelReference == nil)
    }

    @Test func theStreakMovesOnAtMidnightWithoutANewPour() throws {
        let store = try makeStore(center: FakeNotificationCenter())
        clock.now = F.date(2026, 11, 29, 20)
        try store.record(F.result(.heart, score: 80))
        clock.now = F.date(2026, 11, 29, 21)
        #expect(store.streak.pouredToday)
        clock.now = F.date(2026, 11, 30, 0, 1)
        store.dayMayHaveChanged()
        #expect(store.streak.pouredToday == false)
        #expect(store.streak.currentStreak == 1)
    }
}
