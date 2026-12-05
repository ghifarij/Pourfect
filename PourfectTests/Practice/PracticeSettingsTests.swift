//
//  PracticeSettingsTests.swift
//  PourfectTests
//
//  Settings defaults, persistence across instances, and the reminder pause bookkeeping.
//

import Foundation
import Testing
@testable import Pourfect

@MainActor
struct PracticeSettingsTests {
    private typealias F = PracticeFixtures

    @Test func defaults() {
        let settings = PracticeSettings(defaults: .fresh())
        #expect(settings.remindersEnabled == false)
        #expect(settings.reminderTime == ReminderTime(hour: 19, minute: 0))
        #expect(settings.hapticsEnabled)
        #expect(settings.cupHand == .left)
        #expect(settings.hasCompletedOnboarding == false)
        #expect(settings.remindersPaused == false)
        #expect(settings.showsRemindersPausedNote == false)
    }

    @Test func homesOldPatternPickIsDroppedSafely() {
        // Home picked a pattern before the free pour (2026-12-03); a stored pick, valid or not,
        // is ignored and cleared.
        for stored in ["rosetta", "basicSwan", "nonsense"] {
            let defaults = UserDefaults.fresh()
            defaults.set(stored, forKey: "home.pattern")
            let settings = PracticeSettings(defaults: defaults)
            #expect(settings.hasCompletedOnboarding == false)
            #expect(defaults.object(forKey: "home.pattern") == nil)
        }
    }

    @Test func valuesPersistAcrossInstances() {
        let defaults = UserDefaults.fresh()
        let settings = PracticeSettings(defaults: defaults)
        settings.remindersEnabled = true
        settings.reminderTime = ReminderTime(hour: 6, minute: 40)
        settings.hapticsEnabled = false
        settings.cupHand = .right
        settings.hasCompletedOnboarding = true

        let reloaded = PracticeSettings(defaults: defaults)
        #expect(reloaded.remindersEnabled)
        #expect(reloaded.reminderTime == ReminderTime(hour: 6, minute: 40))
        #expect(reloaded.hapticsEnabled == false)
        #expect(reloaded.cupHand == .right)
        #expect(reloaded.hasCompletedOnboarding)
    }

    @Test func turningRemindersOnClearsAPauseAndRestartsTheCount() {
        let clock = TestClock(F.date(2026, 11, 30, 9))
        let settings = PracticeSettings(defaults: .fresh(), now: { clock.now })
        settings.remindersEnabled = true
        settings.markRemindersPaused()
        #expect(settings.showsRemindersPausedNote)

        settings.remindersEnabled = false
        clock.now = F.date(2026, 11, 30, 10)
        settings.remindersEnabled = true
        #expect(settings.remindersPaused == false)
        #expect(settings.remindersResumedAt == F.date(2026, 11, 30, 10))
    }

    @Test func resumeFromTheHomeNote() {
        let clock = TestClock(F.date(2026, 11, 30, 9))
        let settings = PracticeSettings(defaults: .fresh(), now: { clock.now })
        settings.remindersEnabled = true
        settings.markRemindersPaused()
        clock.now = F.date(2026, 11, 30, 11)
        settings.resumeReminders()
        #expect(settings.remindersEnabled)
        #expect(settings.remindersPaused == false)
        #expect(settings.reminderSettings.resumedAt == F.date(2026, 11, 30, 11))
    }

    @Test func scheduledRemindersKeepWhatFiredAndReplaceWhatIsPending() {
        let defaults = UserDefaults.fresh()
        let settings = PracticeSettings(defaults: defaults)
        let now = F.date(2026, 11, 30, 12)
        let old = F.date(2026, 10, 1, 19)
        let fired = F.date(2026, 11, 29, 19)
        let pending = F.date(2026, 11, 30, 19)
        settings.recordScheduledReminders([old, fired, pending], now: F.date(2026, 9, 1))
        settings.recordScheduledReminders([F.date(2026, 12, 1, 19)], now: now)
        #expect(settings.scheduledReminderDates == [fired, F.date(2026, 12, 1, 19)],
                "Pending ones are replaced; reminders older than 4 weeks are dropped.")
        #expect(PracticeSettings(defaults: defaults).scheduledReminderDates == settings.scheduledReminderDates)
    }
}
