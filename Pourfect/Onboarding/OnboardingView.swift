//
//  OnboardingView.swift
//  Pourfect
//
//  First launch only, two screens (DECISIONS "Onboarding on first launch"): hold it like a
//  cup (live tilt, hand, one tap to set level), then the reminder. Then Home.
//

import SwiftUI

struct OnboardingView: View {
    @Environment(PracticeStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = OnboardingStep.first

    var body: some View {
        ZStack {
            switch step {
            case .holdCup:
                HoldCupStepView(onLevelSet: advance)
                    .transition(stepTransition)
            case .reminder:
                ReminderStepView(onFinish: finish)
                    .transition(stepTransition)
            }
        }
        .background(Brand.background)
    }

    private var stepTransition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                              removal: .move(edge: .leading).combined(with: .opacity))
    }

    private func advance() {
        guard let next = step.next else { return finish() }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .smooth) { step = next }
    }

    private func finish() {
        withAnimation(.smooth) { store.settings.hasCompletedOnboarding = true }
    }
}

#Preview {
    OnboardingView()
        .environment(PracticeStore.preview(onboarded: false))
}
