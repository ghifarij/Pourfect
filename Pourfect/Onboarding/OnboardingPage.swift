//
//  OnboardingPage.swift
//  Pourfect
//
//  The layout both onboarding screens share: content centred, actions pinned at the bottom,
//  and everything scrolls when the text is large or the screen is short.
//

import SwiftUI

struct OnboardingPage<Content: View, Actions: View>: View {
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 24) {
                    Spacer(minLength: 0)
                    content
                    Spacer(minLength: 0)
                    VStack(spacing: 12) {
                        actions
                    }
                    .frame(maxWidth: 420)
                }
                .padding(.horizontal, 24)
                .padding(.vertical)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}
