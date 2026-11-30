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
    @State private var router = AppRouter()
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
        let store = PracticeStore(container: container, settings: PracticeSettings(), scheduler: ReminderScheduler())
        #if DEBUG
        // -seedPractice YES, -resetGalleryReveals YES (see PracticeDebugSeed).
        PracticeDebugSeed.applyLaunchArguments(to: store)
        #endif
        _store = State(initialValue: store)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(router)
                .modelContainer(store.container)
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            // Coming forward may mean a new day or a changed clock: refresh the streak and
            // re-plan reminders.
            if phase == .active {
                store.dayMayHaveChanged()
                Task { await store.refreshReminders() }
            }
        }
    }
}
