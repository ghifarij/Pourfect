//
//  Streak.swift
//  Pourfect
//
//  The daily streak with earned rest days (DECISIONS "Daily habit", "Streak with earned rest
//  days", "Practice data and rules implementation choices"). Derived from pour dates every
//  time, never stored, so it can't drift from the pours.
//
//  - A day counts when it has at least one finished pour, recognised or not, at any score.
//    Discarded pours were never recorded, so they don't exist here.
//  - The streak is the number of poured days in the current run. A rest day keeps the run
//    alive but doesn't add to it.
//  - Every 7th poured day of a run earns one rest day, if fewer than 2 are held. Rest-covered
//    days don't count toward the 7, and poured days while 2 are held earn nothing extra.
//  - A day that ended without a pour spends a held rest day automatically. With none held,
//    the run restarts at 0. A long gap spends what's held day by day, as it would have in real
//    time, then restarts: the spent days stay listed as rest days.
//  - Today is still open: no pour yet today never breaks anything.
//  - Days are local calendar days in the user's current calendar time zone (start of day,
//    so DST shifts don't matter). Pours are stored as instants, so after a time-zone change a
//    pour belongs to whatever local day it falls on now. Pours dated after today (the clock
//    was moved back) are ignored until their day comes.
//

import Foundation

/// A local calendar day as a plain day number (days since 1970-01-01 in the proleptic
/// Gregorian calendar), so consecutive days always differ by exactly 1.
nonisolated struct LocalDay: Hashable, Comparable, Sendable, Strideable, CustomStringConvertible {
    var number: Int

    init(number: Int) { self.number = number }

    /// The local day `date` falls on, using `calendar`'s time zone.
    init(_ date: Date, calendar: Calendar) {
        let c = Self.gregorian(calendar).dateComponents([.year, .month, .day], from: date)
        number = Self.daysFromCivil(year: c.year!, month: c.month!, day: c.day!)
    }

    /// Start of this day in `calendar`.
    func startDate(in calendar: Calendar) -> Date {
        let (y, m, d) = Self.civilFromDays(number)
        let noon = Self.gregorian(calendar).date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
        return calendar.startOfDay(for: noon)
    }

    static func < (a: LocalDay, b: LocalDay) -> Bool { a.number < b.number }
    func distance(to other: LocalDay) -> Int { other.number - number }
    func advanced(by n: Int) -> LocalDay { LocalDay(number: number + n) }

    var description: String {
        let (y, m, d) = Self.civilFromDays(number)
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    private static func gregorian(_ calendar: Calendar) -> Calendar {
        var g = Calendar(identifier: .gregorian)
        g.timeZone = calendar.timeZone
        return g
    }

    // Howard Hinnant's civil-date algorithms.
    private static func daysFromCivil(year: Int, month: Int, day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = (month + 9) % 12
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    private static func civilFromDays(_ z0: Int) -> (Int, Int, Int) {
        let z = z0 + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (m <= 2 ? 1 : 0), m, d)
    }
}

nonisolated struct StreakSummary: Sendable, Equatable {
    /// Poured days in the current run (0 when it restarted or nothing was ever poured).
    var currentStreak: Int
    var longestStreak: Int
    /// Distinct days with at least one pour.
    var totalDaysPracticed: Int
    /// 0…2.
    var restDaysHeld: Int
    /// Past days a rest day covered, oldest first.
    var restDays: [LocalDay]
    var pouredToday: Bool
    /// Poured days left until the run earns its next rest day (1…7).
    var pouredDaysToNextRestDay: Int

    static let empty = StreakSummary(currentStreak: 0, longestStreak: 0, totalDaysPracticed: 0,
                                     restDaysHeld: 0, restDays: [], pouredToday: false,
                                     pouredDaysToNextRestDay: StreakRules.pouredDaysPerRestDay)
}

nonisolated enum StreakRules {
    static let pouredDaysPerRestDay = 7
    static let maximumRestDaysHeld = 2

    static func summary(pourDates: some Sequence<Date>, now: Date, calendar: Calendar) -> StreakSummary {
        let today = LocalDay(now, calendar: calendar)
        let days = Set(pourDates.lazy.map { LocalDay($0, calendar: calendar) }.filter { $0 <= today })
        return summary(pouredDays: days, today: today)
    }

    static func summary(pouredDays days: Set<LocalDay>, today: LocalDay) -> StreakSummary {
        guard let first = days.min() else { return .empty }
        var current = 0
        var longest = 0
        var held = 0
        var restDays: [LocalDay] = []
        for day in first...today {
            if days.contains(day) {
                current += 1
                longest = max(longest, current)
                if current % pouredDaysPerRestDay == 0, held < maximumRestDaysHeld { held += 1 }
            } else if day == today {
                continue
            } else if held > 0 {
                held -= 1
                restDays.append(day)
            } else {
                current = 0
            }
        }
        return StreakSummary(
            currentStreak: current, longestStreak: longest, totalDaysPracticed: days.count,
            restDaysHeld: held, restDays: restDays, pouredToday: days.contains(today),
            pouredDaysToNextRestDay: pouredDaysPerRestDay - current % pouredDaysPerRestDay
        )
    }
}
