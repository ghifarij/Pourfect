//
//  ReminderSchedulerTests.swift
//  PourfectTests
//
//  The scheduler hands the plan to the notification center: our pending reminders are
//  replaced, other notifications are left alone, content is normal priority.
//

import Foundation
import Testing
import UserNotifications
@testable import Pourfect

@MainActor
struct ReminderSchedulerTests {
    private typealias F = PracticeFixtures

    private func plan(now: Date) -> ReminderPlan {
        ReminderPlanner.plan(settings: ReminderSettings(isEnabled: true, time: .standard), now: now,
                             calendar: F.newYork, lastPour: nil, firedReminders: [])
    }

    private static func otherRequest(_ id: String) -> UNNotificationRequest {
        UNNotificationRequest(identifier: id, content: UNMutableNotificationContent(), trigger: nil)
    }

    @Test func applyReplacesOurPendingRemindersOnly() async {
        let center = FakeNotificationCenter(pending: [
            Self.otherRequest("something.else"),
            Self.otherRequest("pourfect.reminder.2026-11-20"),
        ])
        let scheduler = ReminderScheduler(center: center)
        await scheduler.apply(plan(now: F.date(2026, 11, 30, 12)))
        #expect(center.pendingIdentifiers.contains("something.else"))
        #expect(center.pendingIdentifiers.contains("pourfect.reminder.2026-11-20") == false)
        #expect(center.pendingReminders.count == 7)
    }

    @Test func requestsAreNormalPriorityOneShotCalendarTriggers() async throws {
        let center = FakeNotificationCenter()
        let p = plan(now: F.date(2026, 11, 30, 12))
        await ReminderScheduler(center: center).apply(p)
        let first = try #require(center.pending.first { $0.identifier == "pourfect.reminder.2026-11-30" })
        #expect(first.content.interruptionLevel == .active)
        #expect(first.content.title == ReminderCopy.title)
        #expect(first.content.body == p.reminders[0].body)
        let trigger = try #require(first.trigger as? UNCalendarNotificationTrigger)
        #expect(trigger.repeats == false)
        #expect(trigger.dateComponents.hour == 19)
        #expect(trigger.dateComponents.day == 30)
    }

    @Test func anEmptyPlanClearsOurReminders() async {
        let center = FakeNotificationCenter()
        let scheduler = ReminderScheduler(center: center)
        await scheduler.apply(plan(now: F.date(2026, 11, 30, 12)))
        await scheduler.apply(ReminderPlan(status: .off, reminders: [], ignoredInARow: 0))
        #expect(center.pendingReminders.isEmpty)
    }

    @Test func removesOneDaysReminder() async {
        let center = FakeNotificationCenter()
        let scheduler = ReminderScheduler(center: center)
        await scheduler.apply(plan(now: F.date(2026, 11, 30, 12)))
        scheduler.removeReminder(on: F.day(2026, 11, 30))
        #expect(center.pendingReminders.count == 6)
        #expect(center.pendingIdentifiers.contains("pourfect.reminder.2026-11-30") == false)
    }

    @Test func permissionGoesThroughTheCenter() async {
        let center = FakeNotificationCenter(status: .notDetermined)
        center.grantsPermission = false
        let scheduler = ReminderScheduler(center: center)
        #expect(await scheduler.canDeliver() == false)
        #expect(await scheduler.requestPermission() == false)
        center.grantsPermission = true
        #expect(await scheduler.requestPermission())
        #expect(await scheduler.canDeliver())
        #expect(center.permissionRequests == 2)
    }
}
