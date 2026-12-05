//
//  HomeView.swift
//  Pourfect
//
//  The root of the app (DECISIONS "Navigation (Fuely pattern)", "Two screens only"): one tap
//  on the cup starts a free pour, which names no pattern: the hand is read as it pours
//  (DECISIONS "Free Home pour, Gallery tutorials, 9 patterns"). The streak sits top-left;
//  Gallery and Settings top-right.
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
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 28) {
                    if store.settings.showsRemindersPausedNote {
                        RemindersPausedNote(turnOn: resumeReminders)
                            .transition(.opacity)
                    }
                    Spacer(minLength: 0)
                    VStack(spacing: 8) {
                        HomeCupButton(action: router.startPour)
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
