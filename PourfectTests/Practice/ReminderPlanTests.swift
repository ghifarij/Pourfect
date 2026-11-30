//
//  ReminderPlanTests.swift
//  PourfectTests
//
//  Reminder planning: the next 7 reminders at the set time, today skipped once poured or past
//  the time, a pause after 7 ignored in a row, a reset on a pour or on turning them back on,
//  and neutral copy.
//

import Foundation
import Testing
@testable import Pourfect

struct ReminderPlanTests {
    private typealias F = PracticeFixtures
    private let calendar = PracticeFixtures.newYork
    private let on = ReminderSettings(isEnabled: true, time: .standard)

    private func plan(_ settings: ReminderSettings? = nil, now: Date, lastPour: Date? = nil,
                      fired: [Date] = []) -> ReminderPlan {
        ReminderPlanner.plan(settings: settings ?? on, now: now, calendar: calendar, lastPour: lastPour,
                             firedReminders: fired)
    }

    /// Reminders that fired at 7 PM on each given day of November 2026.
    private func firedNovember(_ days: ClosedRange<Int>) -> [Date] {
        days.map { F.date(2026, 11, $0, 19) }
    }

    @Test func plansSevenDaysStartingToday() {
        let p = plan(now: F.date(2026, 11, 30, 12))
        #expect(p.status == .active)
        #expect(p.reminders.count == 7)
        #expect(p.reminders.first?.fireDate == F.date(2026, 11, 30, 19))
        #expect(p.reminders.last?.fireDate == F.date(2026, 12, 6, 19))
        #expect(p.reminders.map(\.id).first == "pourfect.reminder.2026-11-30")
        #expect(Set(p.reminders.map(\.day)).count == 7, "At most one reminder a day.")
    }

    @Test func skipsTodayOnceTheUserHasPoured() {
        let p = plan(now: F.date(2026, 11, 30, 12), lastPour: F.date(2026, 11, 30, 8))
        #expect(p.reminders.first?.day == F.day(2026, 12, 1))
        #expect(p.reminders.count == 7)
    }

    @Test(arguments: [19, 20, 23])
    func skipsTodayWhenTheTimeHasPassed(hour: Int) {
        let p = plan(now: F.date(2026, 11, 30, hour))
        #expect(p.reminders.first?.day == F.day(2026, 12, 1))
        #expect(p.reminders.count == 7)
    }

    @Test func aPourYesterdayDoesNotSkipToday() {
        let p = plan(now: F.date(2026, 11, 30, 12), lastPour: F.date(2026, 11, 29, 22))
        #expect(p.reminders.first?.day == F.day(2026, 11, 30))
    }

    @Test func usesTheSetTime() {
        let settings = ReminderSettings(isEnabled: true, time: ReminderTime(hour: 7, minute: 45))
        let p = plan(settings, now: F.date(2026, 11, 30, 6))
        #expect(p.reminders.first?.fireDate == F.date(2026, 11, 30, 7, 45))
        let c = p.reminders.first?.dateComponents
        #expect(c?.hour == 7)
        #expect(c?.minute == 45)
        #expect(c?.day == 30)
        #expect(c?.timeZone == nil, "Floating, so 7:45 stays local after travel.")
    }

    @Test func offPlansNothing() {
        let p = plan(ReminderSettings(isEnabled: false, time: .standard), now: F.date(2026, 11, 30, 12))
        #expect(p.status == .off)
        #expect(p.reminders.isEmpty)
    }

    @Test func pausesAfterSevenIgnoredInARow() {
        let p = plan(now: F.date(2026, 11, 30, 12), lastPour: F.date(2026, 11, 22), fired: firedNovember(23...29))
        #expect(p.ignoredInARow == 7)
        #expect(p.status == .paused)
        #expect(p.reminders.isEmpty)
    }

    @Test func sixIgnoredStillPlansTheLastOne() {
        let p = plan(now: F.date(2026, 11, 30, 12), lastPour: F.date(2026, 11, 23), fired: firedNovember(24...29))
        #expect(p.ignoredInARow == 6)
        #expect(p.status == .active)
        #expect(p.reminders.count == 1, "Only the remaining budget is planned, so no more than 7 go unanswered.")
    }

    @Test func aPourResetsTheCount() {
        let fired = firedNovember(23...29)
        let pouredToday = plan(now: F.date(2026, 11, 30, 12), lastPour: F.date(2026, 11, 30, 9), fired: fired)
        #expect(pouredToday.ignoredInARow == 0)
        #expect(pouredToday.status == .active)
        #expect(pouredToday.reminders.count == 7)

        // Poured on the 27th after its reminder: only the 28th and 29th are ignored.
        let midway = plan(now: F.date(2026, 11, 30, 12), lastPour: F.date(2026, 11, 27, 21), fired: fired)
        #expect(midway.ignoredInARow == 2)
    }

    @Test func turningRemindersBackOnResetsTheCount() {
        var settings = on
        settings.resumedAt = F.date(2026, 11, 29, 20)
        let p = plan(settings, now: F.date(2026, 11, 30, 12), lastPour: F.date(2026, 11, 1), fired: firedNovember(20...29))
        #expect(p.ignoredInARow == 0)
        #expect(p.status == .active)
    }

    @Test func aStoredPauseHoldsUntilTurnedBackOn() {
        var settings = on
        settings.isPaused = true
        let p = plan(settings, now: F.date(2026, 11, 30, 12), lastPour: F.date(2026, 11, 30, 9))
        #expect(p.status == .paused)
        #expect(p.reminders.isEmpty)
    }

    @Test func todaysReminderIsNotIgnoredUntilTheDayEnds() {
        let fired = firedNovember(24...30)
        let evening = plan(now: F.date(2026, 11, 30, 22), lastPour: F.date(2026, 11, 23), fired: fired)
        #expect(evening.ignoredInARow == 6)
        let nextMorning = plan(now: F.date(2026, 12, 1, 8), lastPour: F.date(2026, 11, 23), fired: fired)
        #expect(nextMorning.ignoredInARow == 7)
        #expect(nextMorning.status == .paused)
    }

    @Test func pendingRemindersAndDuplicatesDoNotCount() {
        let fired = [F.date(2026, 11, 28, 19), F.date(2026, 11, 28, 19), F.date(2026, 12, 2, 19)]
        let p = plan(now: F.date(2026, 11, 30, 12), lastPour: F.date(2026, 11, 20), fired: fired)
        #expect(p.ignoredInARow == 1)
    }

    @Test func plansAcrossTheFallBackDSTChange() {
        let p = plan(now: F.date(2026, 10, 29, 12))
        #expect(p.reminders.map { calendar.component(.hour, from: $0.fireDate) } == Array(repeating: 19, count: 7))
        #expect(p.reminders.map(\.day) == (0..<7).map { F.day(2026, 10, 29).advanced(by: $0) })
    }

    @Test func aTimeThatSpringsForwardStillGetsAReminder() {
        let settings = ReminderSettings(isEnabled: true, time: ReminderTime(hour: 2, minute: 30))
        let p = plan(settings, now: F.date(2026, 3, 7, 12))
        #expect(p.reminders.count == 7)
        #expect(p.reminders.map(\.day) == (1...7).map { F.day(2026, 3, 7).advanced(by: $0) })
        let dstDay = p.reminders.first { $0.day == F.day(2026, 3, 8) }
        #expect(dstDay.map { LocalDay($0.fireDate, calendar: calendar) } == F.day(2026, 3, 8))
    }

    @Test func plansAcrossTheYearBoundary() {
        let p = plan(now: F.date(2026, 12, 28, 12))
        #expect(p.reminders.map(\.id) == [
            "pourfect.reminder.2026-12-28", "pourfect.reminder.2026-12-29", "pourfect.reminder.2026-12-30",
            "pourfect.reminder.2026-12-31", "pourfect.reminder.2027-01-01", "pourfect.reminder.2027-01-02",
            "pourfect.reminder.2027-01-03",
        ])
    }

    @Test func reminderTimeClampsAndReadsFromAPicker() {
        #expect(ReminderTime.standard == ReminderTime(hour: 19, minute: 0))
        #expect(ReminderTime(hour: 25, minute: -3) == ReminderTime(hour: 23, minute: 0))
        #expect(ReminderTime(F.date(2026, 11, 30, 6, 15), calendar: calendar) == ReminderTime(hour: 6, minute: 15))
    }

    // MARK: Copy

    @Test(arguments: ReminderCopy.bodies)
    func copyIsNeutral(line: String) {
        let banned = ["lose", "lost", "miss", "don't break", "dont break", "break your", "shame", "lazy", "!",
                      "streak", "hurry", "last chance", "before it's too late", "forgot", "disappoint", "should"]
        let lower = line.lowercased()
        for word in banned {
            #expect(lower.contains(word) == false, "\"\(line)\" contains \"\(word)\"")
        }
        #expect(line.count <= 60)
    }

    @Test func copyRotatesDayByDay() {
        let p = plan(now: F.date(2026, 11, 30, 12))
        #expect(Set(p.reminders.map(\.body)).count == 7)
        #expect(p.reminders.allSatisfy { $0.title == "Pourfect" && ReminderCopy.bodies.contains($0.body) })
        #expect(ReminderCopy.title.contains("!") == false)
    }
}
