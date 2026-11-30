//
//  PracticeStore.swift
//  Pourfect
//
//  The one place screens go for practice data: records finished pours, and answers mastery
//  progress, best pours, the streak and the reminder plan. Rules are the pure functions in
//  Mastery.swift, Streak.swift and ReminderPlan.swift; this type only stores and wires.
//
//  Put one instance in the environment (`.environment(store)`) and read it with
//  `@Environment(PracticeStore.self)`. Its `pours` array is observable, so views that read
//  progress or the streak update after every recorded pour.
//

import Foundation
import Observation
import SwiftData

@Observable
final class PracticeStore {
    @ObservationIgnored let container: ModelContainer
    @ObservationIgnored private let context: ModelContext
    let settings: PracticeSettings
    @ObservationIgnored private let scheduler: ReminderScheduler?
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: () -> Calendar

    /// Every finished pour, oldest first.
    private(set) var pours: [PourRecord] = []

    /// Bumped by `dayMayHaveChanged()`. Day-dependent queries read it, so views showing them
    /// update at midnight and when the app comes back, even with no new pour.
    private var dayStamp = 0

    /// The reminder refresh started by the last `record` call, so tests (or a caller that
    /// cares) can wait for it.
    @ObservationIgnored private(set) var reminderRefresh: Task<Void, Never>?

    /// - Parameters:
    ///   - scheduler: nil skips notifications entirely (previews, most tests).
    ///   - calendar: read on every query, so the user's current time zone always applies.
    init(container: ModelContainer, settings: PracticeSettings, scheduler: ReminderScheduler? = nil,
         now: @escaping () -> Date = Date.init, calendar: @escaping () -> Calendar = { .current }) {
        self.container = container
        context = ModelContext(container)
        context.autosaveEnabled = false
        self.settings = settings
        self.scheduler = scheduler
        self.now = now
        self.calendar = calendar
        reload()
    }

    // MARK: Containers

    /// The app's on-device store.
    static func makeContainer() throws -> ModelContainer {
        try ModelContainer(for: Schema(versionedSchema: PourfectSchemaV1.self),
                           migrationPlan: PourfectMigrationPlan.self,
                           configurations: ModelConfiguration(cloudKitDatabase: .none))
    }

    /// For tests and previews.
    static func makeInMemoryContainer() throws -> ModelContainer {
        try ModelContainer(for: Schema(versionedSchema: PourfectSchemaV1.self),
                           migrationPlan: PourfectMigrationPlan.self,
                           configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }

    // MARK: Recording

    /// Saves a finished pour and reports what it did for mastery. Call it once per pour that
    /// ended; a discarded pour is never recorded. Also re-plans reminders, which removes
    /// today's.
    ///
    /// - Parameter drillTarget: the pattern of a Practice drill from the gallery, or nil for a
    ///   free pour on Home.
    @discardableResult
    func record(_ result: PourResult, drillTarget: Pattern? = nil, image: Data? = nil) throws -> MasteryOutcome {
        let entry = PourEntry(date: now(), result: result, drillTarget: drillTarget, image: image)
        context.insert(entry)
        try context.save()
        let record = entry.record
        let outcome = MasteryRules.outcome(of: record, history: pours)
        pours.append(record)
        if let scheduler {
            scheduler.removeReminder(on: LocalDay(record.date, calendar: calendar()))
            reminderRefresh = Task { await refreshReminders() }
        }
        return outcome
    }

    /// Adds or replaces the cup image of a recorded pour.
    func setImage(_ image: Data?, forPour id: UUID) throws {
        guard let entry = entry(id: id) else { return }
        entry.image = image
        try context.save()
    }

    /// The stored pour, for its image and full result (e.g. the gallery's best pour).
    func entry(id: UUID) -> PourEntry? {
        var descriptor = FetchDescriptor<PourEntry>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    // MARK: Queries

    /// All ten patterns in catalog order, for the gallery.
    var progress: [PatternProgress] { MasteryRules.progress(from: pours) }

    func progress(for pattern: Pattern) -> PatternProgress {
        MasteryRules.progress(for: pattern, from: pours)
    }

    var streak: StreakSummary {
        _ = dayStamp
        return StreakRules.summary(pourDates: pours.map(\.date), now: now(), calendar: calendar())
    }

    var reminderPlan: ReminderPlan {
        _ = dayStamp
        return ReminderPlanner.plan(settings: settings.reminderSettings, now: now(), calendar: calendar(),
                             lastPour: pours.map(\.date).max(), firedReminders: settings.scheduledReminderDates)
    }

    /// Call at midnight and when the app becomes active: views showing the streak re-read it.
    func dayMayHaveChanged() {
        dayStamp &+= 1
    }

    // MARK: Reminders

    /// Re-plans and applies reminders. Call on launch, when the app becomes active, and after
    /// any reminder setting changes. Pausing after 7 ignored reminders happens here.
    func refreshReminders() async {
        guard let scheduler else { return }
        let date = now()
        let plan = reminderPlan
        if plan.status == .paused { settings.markRemindersPaused() }
        await scheduler.apply(plan)
        // Only reminders that can actually be delivered can be ignored.
        if plan.status == .active, await scheduler.canDeliver() {
            settings.recordScheduledReminders(plan.reminders.map(\.fireDate), now: date)
        } else {
            settings.forgetPendingReminders(now: date)
        }
    }

    /// Asks for notification permission (onboarding's **Turn on**), then turns reminders on
    /// when granted and schedules them.
    @discardableResult
    func enableReminders() async -> Bool {
        guard let scheduler else { return false }
        let granted = await scheduler.requestPermission()
        if granted { settings.remindersEnabled = true }
        await refreshReminders()
        return granted
    }

    /// Settings' reminder switch. Turning it on asks for permission first; if iOS says no,
    /// reminders stay off. Returns whether reminders are on afterwards.
    @discardableResult
    func setRemindersEnabled(_ enabled: Bool) async -> Bool {
        guard enabled else {
            settings.remindersEnabled = false
            await refreshReminders()
            return false
        }
        return await enableReminders()
    }

    /// A new reminder time from Settings: re-plans the pending reminders.
    func setReminderTime(_ time: ReminderTime) async {
        settings.reminderTime = time
        await refreshReminders()
    }

    /// Home's "reminders paused" note: turns them back on and re-plans.
    func resumeReminders() async {
        settings.resumeReminders()
        await refreshReminders()
    }

    #if DEBUG
    /// DEBUG (`-seedPractice YES`): stores a pour dated in the past, without touching
    /// reminders. Never use it outside debug seeding.
    func debugInsert(date: Date, result: PourResult, image: Data?) throws {
        context.insert(PourEntry(date: date, result: result, image: image))
        try context.save()
        reload()
    }
    #endif

    // MARK: Private

    private func reload() {
        let descriptor = FetchDescriptor<PourEntry>(sortBy: [SortDescriptor(\.date)])
        pours = ((try? context.fetch(descriptor)) ?? []).map(\.record)
    }
}
