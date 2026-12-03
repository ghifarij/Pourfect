//
//  PracticeTestSupport.swift
//  PourfectTests
//
//  Fixed calendars, dates and pours for the practice-rule tests. No clock reads.
//

import Foundation
@testable import Pourfect

enum PracticeFixtures {
    /// New York observes DST (2026-03-08 forward, 2026-11-01 back), which the streak and
    /// reminder tests cross on purpose.
    static let newYork: Calendar = calendar("America/New_York")

    static func calendar(_ identifier: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier)!
        return calendar
    }

    static func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0,
                     in calendar: Calendar = newYork) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    static func day(_ year: Int, _ month: Int, _ day: Int, in calendar: Calendar = newYork) -> LocalDay {
        LocalDay(date(year, month, day, in: calendar), calendar: calendar)
    }

    /// A pour at `date` that the recogniser read as `pattern` (nil = unrecognised).
    static func pour(_ pattern: Pattern?, score: Int = 80, at date: Date, tutorial: Pattern? = nil) -> PourRecord {
        PourRecord(date: date, pattern: pattern, closest: pattern ?? .heart, score: score, tutorialTarget: tutorial)
    }

    /// Pours one per day at noon starting at `start`, `count` days.
    static func dailyPours(_ pattern: Pattern?, score: Int = 80, from start: Date, count: Int,
                           calendar: Calendar = newYork) -> [PourRecord] {
        (0..<count).map { offset in
            pour(pattern, score: score, at: calendar.date(byAdding: .day, value: offset, to: start)!)
        }
    }

    static func result(_ pattern: Pattern?, score: Int, closest: Pattern? = nil) -> PourResult {
        PourResult(pattern: pattern, closest: closest ?? pattern ?? .heart, confidence: pattern == nil ? 0.3 : 0.9,
                   score: score,
                   breakdown: ScoreBreakdown(shape: 0.8, symmetry: 0.7, centering: 0.6, size: 0.9, definition: 1),
                   tip: PourTip(.followGuide))
    }
}
