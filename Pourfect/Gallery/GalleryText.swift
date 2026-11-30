//
//  GalleryText.swift
//  Pourfect
//
//  Dates and counts as the gallery words them. Takes its calendar, locale and "now", so the
//  wording is testable and never reads the clock itself.
//

import Foundation

nonisolated struct GalleryText: Sendable {
    var calendar: Calendar
    var locale: Locale
    var now: Date

    init(calendar: Calendar = .current, locale: Locale = .current, now: Date = .now) {
        self.calendar = calendar
        self.locale = locale
        self.now = now
    }

    /// "30 Nov" this year, "30 Nov 2025" in an earlier one (tile caption).
    func shortDate(_ date: Date) -> String {
        format(date, month: .abbreviated, withYear: isThisYear(date) == false)
    }

    /// "30 November" this year, "30 November 2025" in an earlier one (VoiceOver).
    func spokenDate(_ date: Date) -> String {
        format(date, month: .wide, withYear: isThisYear(date) == false)
    }

    /// "30 November 2026" (detail card).
    func fullDate(_ date: Date) -> String {
        format(date, month: .wide, withYear: true)
    }

    /// "1 pour", "12 pours".
    func pourCount(_ count: Int) -> String {
        count == 1 ? "1 pour" : "\(count) pours"
    }

    private func isThisYear(_ date: Date) -> Bool {
        calendar.component(.year, from: date) == calendar.component(.year, from: now)
    }

    private func format(_ date: Date, month: Date.FormatStyle.Symbol.Month, withYear: Bool) -> String {
        var style = Date.FormatStyle(date: .omitted, time: .omitted, locale: locale, calendar: calendar,
                                     timeZone: calendar.timeZone)
            .day()
            .month(month)
        if withYear { style = style.year() }
        return date.formatted(style)
    }
}
