//
//  PracticeSettings.swift
//  Pourfect
//
//  The app's few settings (DECISIONS "Settings contents", "Onboarding on first launch"),
//  kept in UserDefaults. Inject a suite-specific UserDefaults in tests and previews.
//  Also holds the small amount of reminder bookkeeping the planner needs (pause flag, when
//  reminders were last turned on, which reminders were scheduled).
//

import Foundation
import Observation
import simd

nonisolated enum CupHand: String, Sendable, CaseIterable, Identifiable {
    case left, right

    var id: String { rawValue }
    var title: String { self == .left ? "Left" : "Right" }
}

@Observable
final class PracticeSettings {
    private enum Key {
        static let remindersEnabled = "settings.remindersEnabled"
        static let reminderMinutes = "settings.reminderMinutesAfterMidnight"
        static let hapticsEnabled = "settings.hapticsEnabled"
        static let cupHand = "settings.cupHand"
        static let onboardingComplete = "settings.hasCompletedOnboarding"
        static let cupLevelReference = "settings.cupLevelReference"
        static let remindersPaused = "reminders.paused"
        static let remindersResumedAt = "reminders.resumedAt"
        static let scheduledReminders = "reminders.scheduledFireDates"
        static let revealedPatterns = "gallery.revealedPatterns"
        static let homePattern = "home.pattern"
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> Date

    /// The user's reminder choice. Turning it on also clears a pause and starts the ignored
    /// count again.
    var remindersEnabled: Bool {
        didSet {
            defaults.set(remindersEnabled, forKey: Key.remindersEnabled)
            if remindersEnabled, oldValue == false { restartReminderCount() }
        }
    }

    var reminderTime: ReminderTime {
        didSet { defaults.set(reminderTime.minutesAfterMidnight, forKey: Key.reminderMinutes) }
    }

    var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Key.hapticsEnabled) }
    }

    /// The hand that holds the phone (the cup); the other hand pours.
    var cupHand: CupHand {
        didSet { defaults.set(cupHand.rawValue, forKey: Key.cupHand) }
    }

    /// The pattern Home's cup pours, once the user has picked one. nil = follow the ladder
    /// (`PracticeSettings.homePattern(chosen:progress:)`).
    var chosenHomePattern: Pattern? {
        didSet { defaults.set(chosenHomePattern?.rawValue, forKey: Key.homePattern) }
    }

    /// The pattern Home pours: the user's pick, or else the first pattern in ladder order not
    /// yet mastered (the last one once everything is).
    nonisolated static func homePattern(chosen: Pattern?, progress: [PatternProgress]) -> Pattern {
        if let chosen { return chosen }
        let mastered = Set(progress.filter(\.isMastered).map(\.pattern))
        return Pattern.allCases.first { mastered.contains($0) == false } ?? Pattern.allCases[Pattern.allCases.count - 1]
    }

    var hasCompletedOnboarding: Bool {
        didSet { defaults.set(hasCompletedOnboarding, forKey: Key.onboardingComplete) }
    }

    /// Device-frame gravity of the hold the user set as level (onboarding's **Set level**,
    /// Settings' **Recalibrate tilt**). nil until it's set, which means "phone flat".
    var cupLevelReference: SIMD3<Float>? {
        didSet {
            if let reference = cupLevelReference {
                defaults.set([reference.x, reference.y, reference.z].map(Double.init), forKey: Key.cupLevelReference)
            } else {
                defaults.removeObject(forKey: Key.cupLevelReference)
            }
        }
    }

    /// The saved level hold, ready for a motion source.
    var cupLevelCalibration: CupLevelCalibration {
        cupLevelReference.map(CupLevelCalibration.init(reference:)) ?? .identity
    }

    /// Set by `PracticeStore` after 7 ignored reminders. Home shows a note while this is true
    /// and reminders are enabled.
    private(set) var remindersPaused: Bool {
        didSet { defaults.set(remindersPaused, forKey: Key.remindersPaused) }
    }

    private(set) var remindersResumedAt: Date? {
        didSet { defaults.set(remindersResumedAt, forKey: Key.remindersResumedAt) }
    }

    /// Fire dates of scheduled reminders, past and pending. Kept short (the last few weeks).
    @ObservationIgnored private(set) var scheduledReminderDates: [Date] {
        didSet { defaults.set(scheduledReminderDates, forKey: Key.scheduledReminders) }
    }

    /// Mastered patterns whose gallery reveal has played (DECISIONS "Gallery = locked
    /// silhouettes, your own best pour revealed"): it plays once per pattern.
    private(set) var revealedPatterns: Set<Pattern> {
        didSet { defaults.set(revealedPatterns.map(\.rawValue).sorted(), forKey: Key.revealedPatterns) }
    }

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = Date.init) {
        self.defaults = defaults
        self.now = now
        remindersEnabled = defaults.bool(forKey: Key.remindersEnabled)
        let minutes = defaults.object(forKey: Key.reminderMinutes) as? Int ?? ReminderTime.standard.minutesAfterMidnight
        reminderTime = ReminderTime(hour: minutes / 60, minute: minutes % 60)
        hapticsEnabled = defaults.object(forKey: Key.hapticsEnabled) as? Bool ?? true
        // Most people pour with their right hand, so the left holds the cup.
        cupHand = defaults.string(forKey: Key.cupHand).flatMap(CupHand.init(rawValue:)) ?? .left
        hasCompletedOnboarding = defaults.bool(forKey: Key.onboardingComplete)
        // A pattern removed from the catalog later is simply dropped (back to the ladder).
        chosenHomePattern = defaults.string(forKey: Key.homePattern).flatMap(Pattern.init(rawValue:))
        if let stored = defaults.array(forKey: Key.cupLevelReference) as? [Double], stored.count == 3 {
            cupLevelReference = SIMD3(Float(stored[0]), Float(stored[1]), Float(stored[2]))
        } else {
            cupLevelReference = nil
        }
        remindersPaused = defaults.bool(forKey: Key.remindersPaused)
        remindersResumedAt = defaults.object(forKey: Key.remindersResumedAt) as? Date
        scheduledReminderDates = defaults.array(forKey: Key.scheduledReminders) as? [Date] ?? []
        // A pattern removed from the catalog later is simply dropped.
        revealedPatterns = Set((defaults.stringArray(forKey: Key.revealedPatterns) ?? []).compactMap(Pattern.init(rawValue:)))
    }

    /// Reminders are on but paused after 7 ignored: Home shows the note.
    var showsRemindersPausedNote: Bool { remindersEnabled && remindersPaused }

    /// For the Home note's button: turns reminders back on and starts the count again.
    func resumeReminders() {
        if remindersEnabled {
            restartReminderCount()
        } else {
            remindersEnabled = true
        }
    }

    var reminderSettings: ReminderSettings {
        ReminderSettings(isEnabled: remindersEnabled, time: reminderTime,
                         isPaused: remindersPaused, resumedAt: remindersResumedAt)
    }

    /// The gallery played `pattern`'s reveal; it won't play again.
    func markRevealed(_ pattern: Pattern) {
        if revealedPatterns.contains(pattern) == false { revealedPatterns.insert(pattern) }
    }

    #if DEBUG
    /// DEBUG (`-resetGalleryReveals YES`): play every reveal again.
    func forgetReveals() {
        revealedPatterns = []
    }
    #endif

    // MARK: Bookkeeping, written by PracticeStore

    func markRemindersPaused() {
        if remindersPaused == false { remindersPaused = true }
    }

    /// Keeps the reminders that already fired (up to 4 weeks back) and replaces the pending
    /// ones with `planned`.
    func recordScheduledReminders(_ planned: [Date], now date: Date) {
        let cutoff = date.addingTimeInterval(-28 * 24 * 3600)
        scheduledReminderDates = scheduledReminderDates.filter { $0 <= date && $0 >= cutoff } + planned
    }

    /// Drops pending reminders without recording new ones (reminders off, or not allowed).
    func forgetPendingReminders(now date: Date) {
        recordScheduledReminders([], now: date)
    }

    private func restartReminderCount() {
        remindersPaused = false
        remindersResumedAt = now()
    }
}
