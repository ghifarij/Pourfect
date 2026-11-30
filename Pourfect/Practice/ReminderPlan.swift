//
//  ReminderPlan.swift
//  Pourfect
//
//  Pure reminder planning (DECISIONS "Daily habit: streak + at most one reminder a day").
//  iOS can't check a condition when a notification fires, so the app plans the next reminders
//  ahead and re-plans whenever something changes (launch, a pour, a settings change).
//
//  - At most one reminder a day, at the time set in Settings (default 7:00 PM).
//  - The next 7 reminders are planned, starting today unless the user already poured today
//    or today's time has passed.
//  - A reminder is ignored when its day ended without a pour. After 7 ignored in a row the
//    reminders pause, and Home shows a note to turn them back on. A pour, or turning them
//    back on, starts the count again. While some are already ignored, only the remaining
//    budget (7 − ignored) is planned, so no more than 7 can ever go unanswered.
//  - Copy is neutral and rotates by day: no guilt, no streak threats, no exclamation marks.
//

import Foundation

nonisolated struct ReminderTime: Sendable, Equatable, Codable {
    var hour: Int
    var minute: Int

    init(hour: Int, minute: Int) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
    }

    /// 7:00 PM.
    static let standard = ReminderTime(hour: 19, minute: 0)

    /// The hour and minute of `date` in `calendar`, e.g. from a time picker.
    init(_ date: Date, calendar: Calendar) {
        let c = calendar.dateComponents([.hour, .minute], from: date)
        self.init(hour: c.hour ?? 19, minute: c.minute ?? 0)
    }

    /// This time on `day`. On a DST spring-forward day a time that doesn't exist moves to
    /// the next valid time.
    func date(on day: LocalDay, calendar: Calendar) -> Date? {
        calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day.startDate(in: calendar))
    }

    var minutesAfterMidnight: Int { hour * 60 + minute }
}

nonisolated struct ReminderSettings: Sendable, Equatable {
    /// The user's choice in Settings or onboarding.
    var isEnabled: Bool
    var time: ReminderTime
    /// Set automatically after 7 ignored reminders; cleared when the user turns them back on.
    var isPaused: Bool = false
    /// When the user last turned reminders on (or back on). Reminders that fired before this
    /// don't count as ignored.
    var resumedAt: Date?
}

nonisolated struct PlannedReminder: Sendable, Equatable, Identifiable {
    /// `ReminderPlanner.identifierPrefix` + the day, e.g. "pourfect.reminder.2026-11-30".
    var id: String
    var day: LocalDay
    var fireDate: Date
    /// What the notification trigger matches: the day, hour and minute in the user's calendar,
    /// with no time zone, so a reminder stays at 7 PM local after travel.
    var dateComponents: DateComponents
    var title: String
    var body: String
}

nonisolated struct ReminderPlan: Sendable, Equatable {
    enum Status: Sendable, Equatable {
        /// Turned off by the user.
        case off
        /// Paused after 7 ignored reminders: Home shows a note to turn them back on.
        case paused
        case active
    }

    var status: Status
    var reminders: [PlannedReminder]
    /// Reminders in a row whose day ended without a pour.
    var ignoredInARow: Int
}

nonisolated enum ReminderPlanner {
    static let remindersAhead = 7
    static let pauseAfterIgnored = 7
    static let identifierPrefix = "pourfect.reminder."

    /// - Parameters:
    ///   - lastPour: the most recent finished pour, if any.
    ///   - firedReminders: the fire dates of reminders scheduled earlier (any order). Only
    ///     those already past count.
    static func plan(settings: ReminderSettings, now: Date, calendar: Calendar,
                     lastPour: Date?, firedReminders: [Date]) -> ReminderPlan {
        let ignored = ignoredInARow(firedReminders: firedReminders, lastPour: lastPour,
                                    resumedAt: settings.resumedAt, now: now, calendar: calendar)
        guard settings.isEnabled else { return ReminderPlan(status: .off, reminders: [], ignoredInARow: ignored) }
        guard settings.isPaused == false, ignored < pauseAfterIgnored else {
            return ReminderPlan(status: .paused, reminders: [], ignoredInARow: ignored)
        }

        let today = LocalDay(now, calendar: calendar)
        let pouredToday = lastPour.map { LocalDay($0, calendar: calendar) >= today } ?? false
        let count = min(remindersAhead, pauseAfterIgnored - ignored)
        var reminders: [PlannedReminder] = []
        // Today may be skipped, so look one day further than the count.
        for offset in 0...remindersAhead where reminders.count < count {
            let day = today.advanced(by: offset)
            if offset == 0, pouredToday { continue }
            guard let fire = settings.time.date(on: day, calendar: calendar), fire > now else { continue }
            reminders.append(reminder(on: day, at: fire, calendar: calendar))
        }
        return ReminderPlan(status: .active, reminders: reminders, ignoredInARow: ignored)
    }

    /// Past reminders, newest back, whose day ended with no pour on or after it, and that
    /// fired after reminders were last turned on. Duplicates on one day count once.
    static func ignoredInARow(firedReminders: [Date], lastPour: Date?, resumedAt: Date?,
                              now: Date, calendar: Calendar) -> Int {
        let today = LocalDay(now, calendar: calendar)
        let lastPourDay = lastPour.map { LocalDay($0, calendar: calendar) }
        let days = firedReminders.compactMap { fire -> LocalDay? in
            guard fire <= now else { return nil }
            if let resumedAt, fire < resumedAt { return nil }
            let day = LocalDay(fire, calendar: calendar)
            guard day < today else { return nil }
            if let lastPourDay, day <= lastPourDay { return nil }
            return day
        }
        return Set(days).count
    }

    static func identifier(for day: LocalDay) -> String { identifierPrefix + day.description }

    private static func reminder(on day: LocalDay, at fire: Date, calendar: Calendar) -> PlannedReminder {
        var components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        components.calendar = calendar
        return PlannedReminder(id: identifier(for: day), day: day, fireDate: fire, dateComponents: components,
                               title: ReminderCopy.title, body: ReminderCopy.body(for: day))
    }
}

/// Neutral, rotating reminder wording. An invitation, never a warning: no guilt or shame, no
/// streak-loss threat, no urgency, no exclamation marks (a test enforces this).
nonisolated enum ReminderCopy {
    static let title = "Pourfect"

    static let bodies = [
        "A cup is ready whenever you are.",
        "Time for a pour, if you feel like it.",
        "Your espresso is waiting for some milk.",
        "A quiet minute for one pour.",
        "Fancy drawing a heart?",
        "The pitcher is warm when you want it.",
        "One pour, at your own pace.",
    ]

    /// Consecutive days get different lines.
    static func body(for day: LocalDay) -> String {
        let n = bodies.count
        return bodies[((day.number % n) + n) % n]
    }
}
