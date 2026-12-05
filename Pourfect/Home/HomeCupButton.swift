//
//  HomeCupButton.swift
//  Pourfect
//
//  Home's one big control: the cup of espresso. Tap it (or its Pour label) to start the
//  guided pour of the pattern picked above it.
//

import SwiftUI

struct HomeCupButton: View {
    let pattern: Pattern
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 20) {
                EspressoCupView()
                    .frame(maxWidth: 320)
                    .padding(.horizontal, 8)
                Label("Pour", systemImage: "drop.fill")
                    .font(.title3.bold())
                    .foregroundStyle(Brand.onAccent)
                    .padding(.horizontal, 36)
                    .padding(.vertical, 14)
                    .background(.tint, in: .capsule)
            }
            .contentShape(.rect)
        }
        .buttonStyle(CupPressStyle())
        .accessibilityLabel("Pour")
        .accessibilityHint("Starts a pour of \(pattern.displayName).")
    }
}

/// Settles the cup a touch while pressed.
private struct CupPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}

#Preview {
    HomeCupButton(pattern: .heart, action: {})
        .padding()
        .background(Brand.background)
}
