//
//  HoldCupStepView.swift
//  Pourfect
//
//  Onboarding 1, "Hold it like a cup": the app name, a cup that tilts live with the phone,
//  which hand holds it, and one tap to set level.
//

import SwiftUI

struct HoldCupStepView: View {
    let onLevelSet: () -> Void

    @Environment(PracticeStore.self) private var store
    @State private var hold = LiveCupHold()
    @State private var isSettingLevel = false

    var body: some View {
        @Bindable var settings = store.settings
        OnboardingPage {
            VStack(spacing: 8) {
                Text("Pourfect")
                    .brandTitle(.largeTitle)
                    .foregroundStyle(Brand.espresso)
                    .accessibilityAddTraits(.isHeader)
                Text("Hold it like a cup")
                    .font(.title2.bold())
                Text("Your phone is the cup of espresso. Tilt it and the crema tilts with you.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            LiveTiltCup(hold: hold)
                // A third of the screen at most, so the page fits on short displays.
                .containerRelativeFrame(.vertical) { height, _ in min(height * 0.34, 260) }

            VStack(spacing: 10) {
                Text("Which hand holds the cup?")
                    .font(.headline)
                Picker("Cup hand", selection: $settings.cupHand) {
                    ForEach(CupHand.allCases) { hand in
                        Text(hand.title).tag(hand)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 280)
            }
        } actions: {
            Button(action: setLevel) {
                Text("Set level")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(isSettingLevel)
            Text("Hold the phone the way you'd hold the cup, then tap.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .onAppear(perform: hold.start)
        .onDisappear(perform: hold.stop)
    }

    private func setLevel() {
        isSettingLevel = true
        Task {
            let calibration = await hold.setLevel()
            store.settings.cupLevelReference = calibration.reference
            onLevelSet()
        }
    }
}
