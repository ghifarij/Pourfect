//
//  HomeView.swift
//  Pourfect
//
//  The root of the app (DECISIONS "Navigation (Fuely pattern)", "Two screens only"): one tap
//  on the cup starts the guided pour of the pattern named above it, which counts toward that
//  pattern's mastery; a menu changes the pattern (DECISIONS "Home pours the picked pattern,
//  guided"). The streak sits top-left; Gallery and Settings top-right.
//  Under the cup, until the first finished tutorial, one line opens the monk's head
//  tutorial. Below that, the streak in plain words, rest days held, and the longest run and
//  total days practiced, quietly.
//

import SwiftUI

struct HomeView: View {
    @Environment(PracticeStore.self) private var store
    @Environment(AppRouter.self) private var router

    var body: some View {
        let streak = StreakDisplay(store.streak)
        let progress = store.progress
        let pattern = PracticeSettings.homePattern(chosen: store.settings.chosenHomePattern, progress: progress)
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 28) {
                    if store.settings.showsRemindersPausedNote {
                        RemindersPausedNote(turnOn: resumeReminders)
                            .transition(.opacity)
                    }
                    Spacer(minLength: 0)
                    HomePatternPicker(pattern: pattern, progress: progress) { store.settings.chosenHomePattern = $0 }
                    VStack(spacing: 8) {
                        HomeCupButton(pattern: pattern) { router.startPour(pattern) }
                        if TutorialHint.isShown(for: store.pours) {
                            HomeTutorialHint { router.startTutorial(TutorialHint.pattern) }
                        }
                    }
                    HomeStreakSummary(streak: streak)
                    Spacer(minLength: 0)
                }
                .padding()
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Brand.background)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            StreakToolbarItem(streak: streak)
            ToolbarItem(placement: .principal) {
                Text("Pourfect")
                    .brandTitle(.headline)
                    .foregroundStyle(Brand.espresso)
                    .accessibilityAddTraits(.isHeader)
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Gallery", systemImage: "square.grid.2x2", action: router.showGallery)
                Button("Settings", systemImage: "gearshape", action: router.showSettings)
            }
        }
        .animation(.smooth, value: store.settings.showsRemindersPausedNote)
    }

    private func resumeReminders() {
        Task { await store.resumeReminders() }
    }
}

#Preview("New") {
    NavigationStack {
        HomeView()
    }
    .environment(PracticeStore.preview())
    .environment(AppRouter())
}

#Preview("Streak") {
    NavigationStack {
        HomeView()
    }
    .environment(PracticeStore.preview(pours: 9))
    .environment(AppRouter())
}
