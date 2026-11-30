//
//  StreakDisplayTests.swift
//  PourfectTests
//
//  Home's streak words: plain facts, singular and plural right, no blame when a run restarts.
//

import Testing
@testable import Pourfect

struct StreakDisplayTests {
    private func summary(current: Int = 0, longest: Int = 0, total: Int = 0, rest: Int = 0,
                         today: Bool = false) -> StreakSummary {
        StreakSummary(currentStreak: current, longestStreak: longest, totalDaysPracticed: total,
                      restDaysHeld: rest, restDays: [], pouredToday: today, pouredDaysToNextRestDay: 7)
    }

    @Test func beforeTheFirstPour() {
        let display = StreakDisplay(.empty)
        #expect(display.toolbarValue == "0")
        #expect(display.headline == "Your first pour starts a streak")
        #expect(display.todayText == nil)
        #expect(display.restDaysText == nil)
        #expect(display.historyText == nil)
        #expect(display.accessibilityLabel == "Streak: 0 days")
    }

    @Test func anOngoingRun() {
        let display = StreakDisplay(summary(current: 5, longest: 12, total: 30, rest: 1, today: true))
        #expect(display.toolbarValue == "5")
        #expect(display.headline == "5-day streak")
        #expect(display.todayText == "Poured today")
        #expect(display.restDaysText == "1 rest day held")
        #expect(display.historyText == "Longest 12 days · 30 days practiced")
        #expect(display.accessibilityLabel == "Streak: 5 days, 1 rest day held")
    }

    @Test func singularAndPlural() {
        let one = StreakDisplay(summary(current: 1, longest: 1, total: 1))
        #expect(one.headline == "1-day streak")
        #expect(one.historyText == "Longest 1 day · 1 day practiced")
        #expect(one.accessibilityLabel == "Streak: 1 day")
        #expect(StreakDisplay(summary(current: 9, longest: 9, total: 9, rest: 2)).restDaysText == "2 rest days held")
    }

    @Test func aRestartedRunHasNoBlame() {
        let display = StreakDisplay(summary(current: 0, longest: 8, total: 20))
        #expect(display.headline == "Your next pour starts a new streak")
        let words = [display.headline, display.historyText ?? "", display.accessibilityLabel].joined(separator: " ").lowercased()
        for banned in ["lost", "lose", "broke", "miss", "failed", "shame", "!"] {
            #expect(words.contains(banned) == false, "\(banned)")
        }
    }

    @Test func todayStillOpenSaysNothing() {
        #expect(StreakDisplay(summary(current: 3, longest: 3, total: 3, today: false)).todayText == nil)
    }
}
