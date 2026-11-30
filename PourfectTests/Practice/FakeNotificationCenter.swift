//
//  FakeNotificationCenter.swift
//  PourfectTests
//
//  Stands in for UNUserNotificationCenter: keeps pending requests in memory.
//

import Foundation
import UserNotifications
@testable import Pourfect

@MainActor
final class FakeNotificationCenter: NotificationCenterClient {
    var grantsPermission = true
    var status: UNAuthorizationStatus = .authorized
    private(set) var pending: [UNNotificationRequest] = []
    private(set) var permissionRequests = 0

    init(status: UNAuthorizationStatus = .authorized, pending: [UNNotificationRequest] = []) {
        self.status = status
        self.pending = pending
    }

    var pendingIdentifiers: [String] { pending.map(\.identifier) }
    var pendingReminders: [UNNotificationRequest] {
        pending.filter { $0.identifier.hasPrefix(ReminderPlanner.identifierPrefix) }
    }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        permissionRequests += 1
        status = grantsPermission ? .authorized : .denied
        return grantsPermission
    }

    func authorizationStatus() async -> UNAuthorizationStatus { status }

    func pendingRequestIdentifiers() async -> [String] { pendingIdentifiers }

    func add(_ request: UNNotificationRequest) async throws {
        pending.removeAll { $0.identifier == request.identifier }
        pending.append(request)
    }

    func removePendingNotificationRequests(withIdentifiers identifiers: [String]) {
        pending.removeAll { identifiers.contains($0.identifier) }
    }
}

/// A clock tests move by hand.
@MainActor
final class TestClock {
    var now: Date
    init(_ now: Date) { self.now = now }
}

extension UserDefaults {
    /// An empty, private suite for one test.
    static func fresh() -> UserDefaults {
        let name = "PourfectTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }
}
