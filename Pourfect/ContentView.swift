//
//  ContentView.swift
//  Pourfect
//
//  The root: onboarding on first launch, then Home in a navigation stack with Gallery and
//  Settings pushed on it, and the pour as a full-screen cover over everything.
//

import SwiftUI

struct ContentView: View {
    @Environment(PracticeStore.self) private var store
    @Environment(AppRouter.self) private var router

    var body: some View {
        #if DEBUG
        // Debug launch argument: -pourPlayground YES (scripted pours).
        if UserDefaults.standard.bool(forKey: "pourPlayground") {
            SimulationPlayground()
        } else {
            app
        }
        #else
        app
        #endif
    }

    private var app: some View {
        @Bindable var router = router
        return ZStack {
            if store.settings.hasCompletedOnboarding {
                NavigationStack(path: $router.path) {
                    HomeView()
                        .navigationDestination(for: AppRoute.self) { route in
                            switch route {
                            case .gallery: GalleryView()
                            case .settings: SettingsView(settings: store.settings)
                            }
                        }
                }
                .fullScreenCover(item: $router.pour) { request in
                    PourScreen(request: request, settings: store.settings)
                }
                .transition(.opacity)
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
        }
        .task(watchForNewDay)
        #if DEBUG
        // -startPour heart: that pattern's tutorial. -startPour home:heart: Home's pour of it.
        // -startPour free: the parked free pour. Opens straight into it, for the Simulator.
        .task {
            let argument = UserDefaults.standard.string(forKey: "startPour") ?? ""
            if argument == "free" {
                router.startFreePour()
            } else if argument.hasPrefix("home:"), let pattern = Pattern(rawValue: String(argument.dropFirst(5))) {
                router.startPour(pattern)
            } else if let pattern = Pattern(rawValue: argument) {
                router.startTutorial(pattern)
            }
        }
        #endif
    }

    /// Midnight while the app is open: refresh the streak and re-plan reminders.
    private func watchForNewDay() async {
        for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged) {
            store.dayMayHaveChanged()
            await store.refreshReminders()
        }
    }
}

#Preview {
    ContentView()
        .environment(PracticeStore.preview())
        .environment(AppRouter())
}
