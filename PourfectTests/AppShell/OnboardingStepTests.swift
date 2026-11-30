//
//  OnboardingStepTests.swift
//  PourfectTests
//
//  First launch is exactly two screens: hold it like a cup, then the reminder.
//

import Testing
@testable import Pourfect

struct OnboardingStepTests {
    @Test func twoScreensInOrder() {
        #expect(OnboardingStep.allCases == [.holdCup, .reminder])
        #expect(OnboardingStep.first == .holdCup)
        #expect(OnboardingStep.holdCup.next == .reminder)
        #expect(OnboardingStep.reminder.next == nil)
    }
}
