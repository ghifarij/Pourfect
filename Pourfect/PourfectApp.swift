//
//  PourfectApp.swift
//  Pourfect
//
//  Created by Afga Ghifari on 29/11/26.
//

import OSLog
import SwiftData
import SwiftUI

@main
struct PourfectApp: App {
    @State private var store: PracticeStore
    @Environment(\.scenePhase) private var scenePhase

    init() {
        let container: ModelContainer
        do {
            container = try PracticeStore.makeContainer()
        } catch {
            // Keep the app usable for practice even if the store can't open; nothing persists.
            Logger(subsystem: "Pourfect", category: "Practice").error("Store failed to open: \(error)")
            container = try! PracticeStore.makeInMemoryContainer()
        }
        _store = State(initialValue: PracticeStore(container: container, settings: PracticeSettings(),
                                                   scheduler: ReminderScheduler()))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .modelContainer(store.container)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            // Re-plan reminders whenever the app comes forward (a new day, a changed clock).
            if phase == .active { Task { await store.refreshReminders() } }
        }
    }
}
