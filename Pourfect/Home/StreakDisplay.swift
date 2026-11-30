//
//  StreakDisplay.swift
//  Pourfect
//
//  The words Home uses for the streak (DECISIONS "Streak with earned rest days", "Make it
//  game-like"). Plain facts, never blame: a run that ended just starts again, rest days are
//  earned by pouring and held, and nothing nags.
//

nonisolated struct StreakDisplay: Sendable, Equatable {
    var summary: StreakSummary

    init(_ summary: StreakSummary) {
        self.summary = summary
    }

    /// The number beside the toolbar's cup.
    var toolbarValue: String { "\(summary.currentStreak)" }

    /// What VoiceOver reads for the toolbar item.
    var accessibilityLabel: String {
        var parts = ["Streak: \(Self.days(summary.currentStreak))"]
        if let rest = restDaysText { parts.append(rest) }
        return parts.joined(separator: ", ")
    }

    /// Home's line under the cup.
    var headline: String {
        if summary.currentStreak > 0 { return "\(summary.currentStreak)-day streak" }
        return summary.totalDaysPracticed == 0 ? "Your first pour starts a streak" : "Your next pour starts a new streak"
    }

    /// "Poured today", or nil while today is still open.
    var todayText: String? { summary.pouredToday ? "Poured today" : nil }

    /// "1 rest day held", or nil with none.
    var restDaysText: String? {
        switch summary.restDaysHeld {
        case 0: nil
        case 1: "1 rest day held"
        default: "\(summary.restDaysHeld) rest days held"
        }
    }

    /// The quiet line: "Longest 12 days · 30 days practiced", or nil before the first pour.
    var historyText: String? {
        guard summary.totalDaysPracticed > 0 else { return nil }
        return "Longest \(Self.days(summary.longestStreak)) · \(Self.days(summary.totalDaysPracticed)) practiced"
    }

    static func days(_ n: Int) -> String { n == 1 ? "1 day" : "\(n) days" }
}
