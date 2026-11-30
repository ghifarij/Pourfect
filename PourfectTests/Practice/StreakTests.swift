//
//  StreakTests.swift
//  PourfectTests
//
//  The daily streak with earned rest days: consecutive local days with a pour, a rest day
//  for every 7th poured day of a run (at most 2 held), used automatically on a missed day,
//  restart without one. Crosses DST, month and year boundaries on purpose.
//

import Foundation
import Testing
@testable import Pourfect

struct StreakTests {
    private typealias F = PracticeFixtures
    private let calendar = PracticeFixtures.newYork

    /// Pours at noon on each given day of November 2026; "today" is `today` of that month.
    private func november(_ days: [Int], today: Int, hour: Int = 18) -> StreakSummary {
        StreakRules.summary(pourDates: days.map { F.date(2026, 11, $0) },
                            now: F.date(2026, 11, today, hour), calendar: calendar)
    }

    private func november(_ days: ClosedRange<Int>, today: Int) -> StreakSummary {
        november(Array(days), today: today)
    }

    @Test func nothingPouredIsAnEmptySummary() {
        #expect(november([], today: 30) == .empty)
        #expect(StreakSummary.empty.pouredDaysToNextRestDay == 7)
    }

    @Test func consecutiveDaysThroughToday() {
        let s = november(1...5, today: 5)
        #expect(s.currentStreak == 5)
        #expect(s.longestStreak == 5)
        #expect(s.totalDaysPracticed == 5)
        #expect(s.pouredToday)
        #expect(s.pouredDaysToNextRestDay == 2)
    }

    @Test func todayWithoutAPourYetKeepsTheStreak() {
        let s = november(1...5, today: 6)
        #expect(s.currentStreak == 5)
        #expect(s.pouredToday == false)
        #expect(s.restDays.isEmpty)
    }

    @Test func aMissedDayWithoutRestDaysRestarts() {
        let s = november([1, 2, 3, 5, 6], today: 6)
        #expect(s.currentStreak == 2)
        #expect(s.longestStreak == 3)
        #expect(s.totalDaysPracticed == 5)
    }

    @Test func yesterdayMissedWithNothingHeldMeansNoCurrentStreak() {
        let s = november(1...3, today: 5)
        #expect(s.currentStreak == 0)
        #expect(s.longestStreak == 3)
    }

    @Test func theSeventhPouredDayEarnsARestDayThatCoversAMiss() {
        let earned = november(1...7, today: 7)
        #expect(earned.restDaysHeld == 1)
        #expect(earned.pouredDaysToNextRestDay == 7)

        let s = november(Array(1...7) + [9], today: 9)
        #expect(s.currentStreak == 8, "The rest day keeps the run but doesn't add to it.")
        #expect(s.restDaysHeld == 0)
        #expect(s.restDays == [F.day(2026, 11, 8)])
    }

    @Test func sixPouredDaysEarnNothing() {
        let s = november(Array(1...6) + [8], today: 8)
        #expect(s.restDaysHeld == 0)
        #expect(s.currentStreak == 1)
    }

    @Test func restCoveredDaysDoNotCountTowardTheNextSeven() {
        // 7 poured (earns one), day 8 covered, then 6 more poured: 13 poured days, nothing new.
        let notYet = november(Array(1...7) + Array(9...14), today: 14)
        #expect(notYet.currentStreak == 13)
        #expect(notYet.restDaysHeld == 0)
        #expect(notYet.pouredDaysToNextRestDay == 1)

        let earned = november(Array(1...7) + Array(9...15), today: 15)
        #expect(earned.currentStreak == 14)
        #expect(earned.restDaysHeld == 1)
    }

    @Test func atMostTwoRestDaysAreHeld() {
        let s = november(1...28, today: 28)
        #expect(s.restDaysHeld == 2)
        #expect(s.currentStreak == 28)
    }

    @Test func aLongGapSpendsWhatIsHeldThenRestarts() {
        // 21 poured days earn 3, capped at 2. Days 22 and 23 are covered, 24 breaks the run.
        let s = november(Array(1...21) + [25], today: 25)
        #expect(s.restDays == [F.day(2026, 11, 22), F.day(2026, 11, 23)])
        #expect(s.restDaysHeld == 0)
        #expect(s.currentStreak == 1)
        #expect(s.longestStreak == 21)
    }

    @Test func twoHeldCoverTwoMissedDaysInARow() {
        let s = november(Array(1...14) + [17], today: 17)
        #expect(s.currentStreak == 15)
        #expect(s.restDays == [F.day(2026, 11, 15), F.day(2026, 11, 16)])
    }

    @Test func manyPoursOnOneDayCountOnce() {
        let dates = [F.date(2026, 11, 3, 0, 5), F.date(2026, 11, 3, 12), F.date(2026, 11, 3, 23, 55)]
        let s = StreakRules.summary(pourDates: dates, now: F.date(2026, 11, 3, 23, 59), calendar: calendar)
        #expect(s.currentStreak == 1)
        #expect(s.totalDaysPracticed == 1)
    }

    @Test func longestStreakIsTheBestRunEver() {
        let s = november([1, 2, 4, 5, 6, 7, 9, 10], today: 10)
        #expect(s.longestStreak == 4)
        #expect(s.currentStreak == 2)
    }

    @Test func poursDatedAfterTodayAreIgnored() {
        let dates = [F.date(2026, 11, 5), F.date(2026, 11, 20)]
        let s = StreakRules.summary(pourDates: dates, now: F.date(2026, 11, 5, 18), calendar: calendar)
        #expect(s.currentStreak == 1)
        #expect(s.totalDaysPracticed == 1)
    }

    // MARK: Calendar edges

    @Test func springForwardDayIsOneDay() {
        // 2026-03-08 has 23 hours in New York.
        let dates = [F.date(2026, 3, 7, 23, 50), F.date(2026, 3, 8, 0, 10), F.date(2026, 3, 8, 23, 50),
                     F.date(2026, 3, 9, 0, 10)]
        let s = StreakRules.summary(pourDates: dates, now: F.date(2026, 3, 9, 8), calendar: calendar)
        #expect(s.currentStreak == 3)
        #expect(s.totalDaysPracticed == 3)
    }

    @Test func fallBackDayIsOneDay() {
        // 2026-11-01 has 25 hours in New York; 1:30 AM happens twice.
        let early = F.date(2026, 11, 1, 0, 30)
        let late = F.date(2026, 11, 1, 23, 30)
        #expect(late.timeIntervalSince(early) == 24 * 3600, "A 25-hour day.")
        let dates = [F.date(2026, 10, 31, 23, 30), early, late, F.date(2026, 11, 2, 0, 30)]
        let s = StreakRules.summary(pourDates: dates, now: F.date(2026, 11, 2, 9), calendar: calendar)
        #expect(s.currentStreak == 3)
        #expect(s.totalDaysPracticed == 3)
    }

    @Test func aRestDayCanCoverTheDSTDay() {
        let dates = (1...7).map { F.date(2026, 3, $0) } + [F.date(2026, 3, 9)]
        let s = StreakRules.summary(pourDates: dates, now: F.date(2026, 3, 9, 20), calendar: calendar)
        #expect(s.currentStreak == 8)
        #expect(s.restDays == [F.day(2026, 3, 8)])
    }

    @Test func monthBoundaries() {
        let dates = [F.date(2026, 1, 31), F.date(2026, 2, 1), F.date(2026, 2, 28), F.date(2026, 3, 1),
                     F.date(2026, 4, 30), F.date(2026, 5, 1)]
        // Each pair is consecutive; the gaps between pairs restart the run.
        let s = StreakRules.summary(pourDates: dates, now: F.date(2026, 5, 1, 20), calendar: calendar)
        #expect(s.currentStreak == 2)
        #expect(s.longestStreak == 2)
        #expect(s.totalDaysPracticed == 6)
    }

    @Test func yearBoundaryAndLeapDay() {
        let newYear = [F.date(2026, 12, 30), F.date(2026, 12, 31), F.date(2027, 1, 1), F.date(2027, 1, 2)]
        let s = StreakRules.summary(pourDates: newYear, now: F.date(2027, 1, 2, 20), calendar: calendar)
        #expect(s.currentStreak == 4)

        let leap = [F.date(2028, 2, 28), F.date(2028, 2, 29), F.date(2028, 3, 1)]
        let l = StreakRules.summary(pourDates: leap, now: F.date(2028, 3, 1, 20), calendar: calendar)
        #expect(l.currentStreak == 3)

        let noLeap = [F.date(2027, 2, 28), F.date(2027, 3, 1)]
        let n = StreakRules.summary(pourDates: noLeap, now: F.date(2027, 3, 1, 20), calendar: calendar)
        #expect(n.currentStreak == 2)
    }

    @Test func daysFollowTheCalendarTimeZone() {
        // 2026-11-30 20:00 in New York is 2026-12-01 10:00 in Tokyo.
        let instant = F.date(2026, 11, 30, 20)
        let tokyo = F.calendar("Asia/Tokyo")
        #expect(LocalDay(instant, calendar: calendar).description == "2026-11-30")
        #expect(LocalDay(instant, calendar: tokyo).description == "2026-12-01")
    }

    @Test(arguments: [(2026, 3, 8), (2026, 11, 1), (2026, 12, 31), (2028, 2, 29), (1970, 1, 1), (2100, 3, 1)])
    func localDayRoundTripsToStartOfDay(year: Int, month: Int, day: Int) {
        let d = F.day(year, month, day)
        let start = d.startDate(in: calendar)
        #expect(start == calendar.startOfDay(for: F.date(year, month, day)))
        #expect(LocalDay(start, calendar: calendar) == d)
        #expect(LocalDay(start.addingTimeInterval(-1), calendar: calendar) == d.advanced(by: -1))
        #expect(d.description == String(format: "%04d-%02d-%02d", year, month, day))
    }
}
