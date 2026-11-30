//
//  OnboardingStep.swift
//  Pourfect
//
//  First launch, two screens (DECISIONS "Onboarding on first launch"): hold it like a cup,
//  then the reminder. No guided pour, no rating prompt.
//

nonisolated enum OnboardingStep: Int, CaseIterable, Sendable, Hashable {
    case holdCup
    case reminder

    /// The step after this one, or nil when onboarding is done and Home comes next.
    var next: OnboardingStep? { OnboardingStep(rawValue: rawValue + 1) }

    static let first: OnboardingStep = .holdCup
}
