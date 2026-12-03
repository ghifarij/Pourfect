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
        // Debug launch arguments: -pourPlayground YES (scripted pours), -exportReferencePours YES.
        if UserDefaults.standard.bool(forKey: "exportReferencePours") {
            ReferencePourExportView()
        } else if UserDefaults.standard.bool(forKey: "pourPlayground") {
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
        // -startPour heart / -startDrill heart: open straight into a pour, for the Simulator.
        .task {
            let defaults = UserDefaults.standard
            if let pattern = defaults.string(forKey: "startPour").flatMap(Pattern.init(rawValue:)) {
                router.startPour(pattern)
            } else if let pattern = defaults.string(forKey: "startDrill").flatMap(Pattern.init(rawValue:)) {
                router.startDrill(pattern)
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
