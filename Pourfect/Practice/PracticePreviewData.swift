//
//  PracticePreviewData.swift
//  Pourfect
//
//  DEBUG only: an in-memory store and sample outcomes for SwiftUI previews.
//

#if DEBUG
import Foundation

extension PracticeStore {
    /// An in-memory store with throwaway settings, optionally seeded with Home pours of
    /// `pattern` on consecutive days ending today.
    static func preview(pours: Int = 0, pattern: Pattern = .heart, score: Int = 82,
                        onboarded: Bool = true) -> PracticeStore {
        let defaults = UserDefaults(suiteName: "PourfectPreview.\(UUID().uuidString)") ?? .standard
        let settings = PracticeSettings(defaults: defaults)
        settings.hasCompletedOnboarding = onboarded
        let container = try! PracticeStore.makeInMemoryContainer()
        let calendar = Calendar.current
        var day = calendar.date(byAdding: .day, value: -pours, to: .now) ?? .now
        let store = PracticeStore(container: container, settings: settings, now: { day })
        for _ in 0..<pours {
            day = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            let result = PourResult(pattern: pattern, closest: pattern, confidence: 0.9, score: score,
                                    breakdown: ScoreBreakdown(shape: 0.8, symmetry: 0.9, centering: 0.8, size: 1, definition: 1),
                                    tip: PourTip(.followGuide))
            _ = try? store.record(result)
        }
        return store
    }
}

extension MasteryOutcome {
    /// A Home pour of `pattern` that moved it from `before` to `before + 1` qualifying pours.
    static func preview(_ pattern: Pattern = .heart, before: Int, score: Int = 82) -> MasteryOutcome {
        let record = PourRecord(date: .now, pattern: pattern, closest: pattern, score: score)
        func progress(_ n: Int) -> PatternProgress {
            PatternProgress(pattern: pattern, qualifyingPours: n, pourCount: n,
                            masteredAt: n >= pattern.masteryThreshold ? .now : nil, bestPour: record)
        }
        return MasteryOutcome(pour: record, before: progress(before), after: progress(before + 1))
    }
}
#endif
