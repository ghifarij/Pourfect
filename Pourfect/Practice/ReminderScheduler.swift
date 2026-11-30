//
//  ReminderScheduler.swift
//  Pourfect
//
//  Applies a `ReminderPlan` to the system notification center. Thin on purpose: all the
//  rules live in `ReminderPlanner`. Tests swap the center for a fake.
//

import Foundation
import UserNotifications

/// The slice of `UNUserNotificationCenter` the scheduler uses.
protocol NotificationCenterClient: AnyObject {
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
    func authorizationStatus() async -> UNAuthorizationStatus
    func pendingRequestIdentifiers() async -> [String]
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
}

extension UNUserNotificationCenter: NotificationCenterClient {
    func authorizationStatus() async -> UNAuthorizationStatus {
        await notificationSettings().authorizationStatus
    }

    func pendingRequestIdentifiers() async -> [String] {
        await pendingNotificationRequests().map(\.identifier)
    }
}

final class ReminderScheduler {
    private let center: any NotificationCenterClient

    init(center: any NotificationCenterClient = UNUserNotificationCenter.current()) {
        self.center = center
    }

    /// Shows the system permission prompt the first time; later calls return the stored answer.
    @discardableResult
    func requestPermission() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// Whether reminders can be delivered (authorized or provisional).
    func canDeliver() async -> Bool {
        switch await center.authorizationStatus() {
        case .authorized, .provisional, .ephemeral: true
        default: false
        }
    }

    /// Replaces every pending Pourfect reminder with the plan's. Other notifications are left
    /// alone.
    func apply(_ plan: ReminderPlan) async {
        let ours = await center.pendingRequestIdentifiers().filter { $0.hasPrefix(ReminderPlanner.identifierPrefix) }
        if ours.isEmpty == false { center.removePendingNotificationRequests(withIdentifiers: ours) }
        for reminder in plan.reminders {
            try? await center.add(Self.request(for: reminder))
        }
    }

    /// Removes the reminder for `day`, e.g. today's as soon as the user pours.
    func removeReminder(on day: LocalDay) {
        center.removePendingNotificationRequests(withIdentifiers: [ReminderPlanner.identifier(for: day)])
    }

    static func request(for reminder: PlannedReminder) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = reminder.title
        content.body = reminder.body
        content.sound = .default
        // Normal delivery, never Time Sensitive (DECISIONS "Daily habit").
        content.interruptionLevel = .active
        let trigger = UNCalendarNotificationTrigger(dateMatching: reminder.dateComponents, repeats: false)
        return UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger)
    }
}
